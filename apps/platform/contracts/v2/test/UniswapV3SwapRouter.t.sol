// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";
import {UniswapV3BaseSwapRouter} from "src/swap/UniswapV3BaseSwapRouter.sol";
import {IUniswapV3} from "src/interfaces/IUniswapV3.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockDex} from "./mocks/MockDex.sol";

contract UniswapV3SwapRouterTest is Test {
    UniswapV3SwapRouter public router;
    MockDex public dex;
    MockERC20 public usdc;
    MockERC20 public wbtc;

    address public caller = makeAddr("caller");
    address public owner = makeAddr("owner");

    uint24 public constant FEE_MEDIUM = 3000;
    uint24 public constant FEE_LOW = 500;
    uint24 public constant FEE_HIGH = 10_000;

    // Rate: 1 USDC = 0.00001 WBTC (i.e. 1 BTC = 100,000 USDC)
    uint256 public constant USDC_TO_WBTC_RATE = 0.00001e18;

    function setUp() public {
        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        dex = new MockDex();

        dex.setRate(address(usdc), address(wbtc), USDC_TO_WBTC_RATE);

        router = new UniswapV3SwapRouter(address(dex), owner);
        router.addApproval(address(usdc));

        // Fund caller
        usdc.mint(caller, 1_000_000e6);
    }

    // ========== HELPERS ==========

    function _swapData(uint24 feeTier) internal view returns (bytes memory) {
        return abi.encode(feeTier, block.timestamp + 300);
    }

    // ========== CONSTRUCTION ==========

    function test_constructor_setsImmutables() public view {
        assertEq(address(router.uniswapRouter()), address(dex));
    }

    function test_constructor_revertsOnZeroRouter() public {
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        new UniswapV3SwapRouter(address(0), owner);
    }

    // ========== NAME ==========

    function test_name_returnsUniswapV3() public view {
        assertEq(router.name(), "Ern SwapRouter - UniswapV3");
    }

    // ========== ADD APPROVAL ==========

    function test_addApproval_setsMaxAllowance() public view {
        assertEq(usdc.allowance(address(router), address(dex)), type(uint256).max);
    }

    function test_addApproval_worksForMultipleTokens() public {
        MockERC20 dai = new MockERC20("Dai", "DAI", 18);
        router.addApproval(address(dai));
        assertEq(dai.allowance(address(router), address(dex)), type(uint256).max);
        // USDC approval still intact
        assertEq(usdc.allowance(address(router), address(dex)), type(uint256).max);
    }

    function test_addApproval_revertsOnZeroAddress() public {
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.addApproval(address(0));
    }

    function test_addApproval_idempotent() public {
        router.addApproval(address(usdc));
        assertEq(usdc.allowance(address(router), address(dex)), type(uint256).max);
    }

    // ========== SWAP ==========

    function test_swap_returnsCorrectAmountOut() public {
        uint256 amountIn = 1_000e6; // 1000 USDC

        // Push tokens to router (push pattern)
        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));

        // 1000 USDC * 0.00001 = 0.01 WBTC = 1_000_000 sats
        assertEq(amountOut, 0.01e8);
        assertEq(wbtc.balanceOf(caller), 0.01e8);
    }

    function test_swap_revertsWithZeroAmountIn() public {
        vm.prank(caller);
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAmountIn.selector);
        router.swap(address(usdc), address(wbtc), 0, _swapData(FEE_MEDIUM));
    }

    function test_swap_revertsWithZeroTokenIn() public {
        vm.prank(caller);
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.swap(address(0), address(wbtc), 1_000e6, _swapData(FEE_MEDIUM));
    }

    function test_swap_revertsWithZeroTokenOut() public {
        vm.prank(caller);
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.swap(address(usdc), address(0), 1_000e6, _swapData(FEE_MEDIUM));
    }

    function test_swap_revertsWithInvalidSwapData() public {
        vm.prank(caller);
        vm.expectRevert(UniswapV3BaseSwapRouter.InvalidSwapData.selector);
        router.swap(address(usdc), address(wbtc), 1_000e6, "");

        vm.prank(caller);
        vm.expectRevert(UniswapV3BaseSwapRouter.InvalidSwapData.selector);
        router.swap(address(usdc), address(wbtc), 1_000e6, abi.encode(uint24(3000)));
    }

    function test_swap_worksWithDifferentFeeTiers() public {
        uint256 amountIn = 1_000e6;

        // Low fee tier
        vm.prank(caller);
        usdc.transfer(address(router), amountIn);
        vm.prank(caller);
        uint256 outLow = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_LOW));
        assertGt(outLow, 0);

        // High fee tier
        usdc.mint(caller, amountIn);
        vm.prank(caller);
        usdc.transfer(address(router), amountIn);
        vm.prank(caller);
        uint256 outHigh = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_HIGH));
        assertGt(outHigh, 0);
    }

    function test_swap_sendsOutputDirectlyToCaller() public {
        uint256 amountIn = 1_000e6;
        uint256 callerWbtcBefore = wbtc.balanceOf(caller);

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));

        assertEq(wbtc.balanceOf(caller), callerWbtcBefore + amountOut);
        // Router should not hold output tokens
        assertEq(wbtc.balanceOf(address(router)), 0);
    }

    // ========== FUZZ ==========

    function testFuzz_swap_outputScalesLinearly(uint256 amountIn) public {
        amountIn = bound(amountIn, 1e6, 100_000e6); // 1 to 100k USDC

        usdc.mint(caller, amountIn);
        vm.startPrank(caller);
        usdc.transfer(address(router), amountIn);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        vm.stopPrank();

        // At 0.00001 rate: amountOut = amountIn * 1e-5 adjusted for decimals
        // USDC 6 decimals -> WBTC 8 decimals
        // amountIn (6 dec) -> normalized to 18 dec -> * rate / 1e18 -> denormalized to 8 dec
        uint256 expected = (amountIn * 10 ** 12 * USDC_TO_WBTC_RATE / 1e18) / 10 ** 10;
        assertEq(amountOut, expected);
    }
}
