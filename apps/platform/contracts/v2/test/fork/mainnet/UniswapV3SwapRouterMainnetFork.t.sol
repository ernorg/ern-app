// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";

contract UniswapV3SwapRouterMainnetForkTest is Test {
    address internal constant UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WBTC = IERC20(0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599);

    uint24 internal constant FEE_LOW = 500; // 0.05%
    uint24 internal constant FEE_MEDIUM = 3000; // 0.30%
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;

    UniswapV3SwapRouter internal router;
    address internal caller = makeAddr("caller");
    address internal owner = makeAddr("owner");

    function setUp() public {
        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            require(!vm.envOr("CI", false), "MAINNET_RPC_URL must be set in CI");
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpcUrl, MAINNET_FORK_BLOCK);

        router = new UniswapV3SwapRouter(UNISWAP_V3_ROUTER, owner);
        router.addApproval(address(USDC));

        vm.label(address(USDC), "USDC");
        vm.label(address(WBTC), "WBTC");
        vm.label(UNISWAP_V3_ROUTER, "UniswapV3Router");

        deal(address(USDC), caller, 100_000e6);
    }

    function _swapData(uint24 feeTier) internal view returns (bytes memory) {
        return abi.encode(feeTier, block.timestamp + 300);
    }

    function test_fork_swapUsdcToWbtc_returnsNonZeroOutput() public {
        uint256 amountIn = 1_000e6; // 1000 USDC

        uint256 wbtcBefore = WBTC.balanceOf(caller);

        // Push tokens to router
        vm.prank(caller);
        USDC.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_MEDIUM));

        assertGt(amountOut, 0, "Should receive WBTC");
        assertEq(WBTC.balanceOf(caller), wbtcBefore + amountOut, "Should receive WBTC");
        assertEq(WBTC.balanceOf(address(router)), 0, "Router should hold no WBTC");
    }

    function test_fork_multipleFeeTiers_mediumAndLow() public {
        uint256 amountIn = 1_000e6;

        // Medium fee tier (0.30%)
        vm.prank(caller);
        USDC.transfer(address(router), amountIn);
        vm.prank(caller);
        uint256 outMedium = router.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_MEDIUM));

        // Low fee tier (0.05%)
        deal(address(USDC), caller, amountIn);
        vm.prank(caller);
        USDC.transfer(address(router), amountIn);
        vm.prank(caller);
        uint256 outLow = router.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_LOW));

        // Both should produce non-zero output and differ (fee tier affects routing)
        assertGt(outMedium, 0, "Medium tier should return WBTC");
        assertGt(outLow, 0, "Low tier should return WBTC");
        assertNotEq(outMedium, outLow, "Fee tier should affect output on this fork block");
    }
}
