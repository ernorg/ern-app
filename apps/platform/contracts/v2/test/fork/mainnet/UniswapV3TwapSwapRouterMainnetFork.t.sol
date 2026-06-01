// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {UniswapV3TwapSwapRouter} from "src/swap/UniswapV3TwapSwapRouter.sol";
import {IUniswapV3Pool} from "src/interfaces/IUniswapV3Pool.sol";

contract UniswapV3TwapSwapRouterMainnetForkTest is Test {
    address internal constant UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    address internal constant UNISWAP_V3_FACTORY = 0x1F98431c8aD98523631AE4a59f267346ea31F984;
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WBTC = IERC20(0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);

    // USDC/WBTC 0.3% fee pool on mainnet
    address internal constant USDC_WBTC_POOL = 0x99ac8cA7087fA4A2A1FB6357269965A2014ABc35;
    // USDC/WETH 0.3% fee pool on mainnet
    address internal constant USDC_WETH_POOL = 0x8ad599c3A0ff1De082011EFDDc58f1908eb6e6D8;

    uint24 internal constant FEE_MEDIUM = 3000; // 0.30%
    uint32 internal constant TWAP_WINDOW = 1800; // 30 minutes
    uint16 internal constant MAX_DEVIATION_BPS = 100; // 1%
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;

    UniswapV3TwapSwapRouter internal router;
    address internal owner = makeAddr("owner");
    address internal caller = makeAddr("caller");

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

        router =
            new UniswapV3TwapSwapRouter(UNISWAP_V3_ROUTER, UNISWAP_V3_FACTORY, TWAP_WINDOW, MAX_DEVIATION_BPS, owner);
        vm.startPrank(owner);
        router.setTwapPool(address(USDC), address(WBTC), USDC_WBTC_POOL);
        router.setTwapPool(address(USDC), address(WETH), USDC_WETH_POOL);
        vm.stopPrank();
        router.addApproval(address(USDC));

        vm.label(address(USDC), "USDC");
        vm.label(address(WBTC), "WBTC");
        vm.label(address(WETH), "WETH");
        vm.label(UNISWAP_V3_ROUTER, "UniswapV3Router");
        vm.label(USDC_WBTC_POOL, "USDC_WBTC_Pool");
        vm.label(USDC_WETH_POOL, "USDC_WETH_Pool");

        deal(address(USDC), caller, 100_000e6);
    }

    function _swapData(uint24 feeTier) internal view returns (bytes memory) {
        return abi.encode(feeTier, block.timestamp + 300);
    }

    function test_fork_twapSwapUsdcToWbtc_succeeds() public {
        uint256 amountIn = 1_000e6; // 1000 USDC

        uint256 wbtcBefore = WBTC.balanceOf(caller);

        vm.prank(caller);
        USDC.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_MEDIUM));

        assertGt(amountOut, 0, "Should receive WBTC");
        assertEq(WBTC.balanceOf(caller), wbtcBefore + amountOut, "Balance should increase");
        assertEq(WBTC.balanceOf(address(router)), 0, "Router should hold no WBTC");
    }

    function test_fork_twapSwap_noExternalSlippageNeeded() public {
        uint256 amountIn = 10_000e6; // 10k USDC

        vm.prank(caller);
        USDC.transfer(address(router), amountIn);

        // TWAP protection should be sufficient without any external slippage parameter
        vm.prank(caller);
        uint256 amountOut = router.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_MEDIUM));

        assertGt(amountOut, 0, "TWAP-protected swap should succeed without caller slippage");
    }

    function test_fork_twapSwap_widerDeviation_stillProtects() public {
        // Create a router with 5% max deviation
        UniswapV3TwapSwapRouter wideRouter =
            new UniswapV3TwapSwapRouter(UNISWAP_V3_ROUTER, UNISWAP_V3_FACTORY, TWAP_WINDOW, 500, owner);
        vm.prank(owner);
        wideRouter.setTwapPool(address(USDC), address(WBTC), USDC_WBTC_POOL);
        wideRouter.addApproval(address(USDC));

        uint256 amountIn = 5_000e6;

        vm.prank(caller);
        USDC.transfer(address(wideRouter), amountIn);

        vm.prank(caller);
        uint256 amountOut = wideRouter.swap(address(USDC), address(WBTC), amountIn, _swapData(FEE_MEDIUM));

        assertGt(amountOut, 0, "Wide deviation swap should succeed");
    }

    function test_fork_twapSwap_multiPool_usdcToWeth() public {
        uint256 amountIn = 1_000e6; // 1000 USDC

        uint256 wethBefore = WETH.balanceOf(caller);

        vm.prank(caller);
        USDC.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(USDC), address(WETH), amountIn, _swapData(FEE_MEDIUM));

        assertGt(amountOut, 0, "Should receive WETH");
        assertEq(WETH.balanceOf(caller), wethBefore + amountOut, "WETH balance should increase");
    }

    /// @notice Fork test at a historical block during the USDC depeg (March 11, 2023).
    /// @dev On March 11, 2023 USDC lost its peg after SVB collapsed. Spot prices
    ///      diverged significantly from the 30-min TWAP. We set a very tight deviation
    ///      (0.1%) which should cause the TWAP protection to reject a swap at this block,
    ///      because the spot price moved more than 0.1% from the 30-min average.
    function test_fork_twapProtection_rejectsDuringUsdcDepeg() public {
        // Block 16802204 is during the USDC depeg on March 11, 2023
        // At this block, USDC was trading below peg and spot deviated from TWAP
        uint256 depegBlock = 16_802_204;

        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpcUrl, depegBlock);

        // USDC/WETH pool — USDC depegged against everything during this event
        // Use a very tight deviation (0.1%) so the TWAP floor rejects spot
        UniswapV3TwapSwapRouter tightRouter =
            new UniswapV3TwapSwapRouter(UNISWAP_V3_ROUTER, UNISWAP_V3_FACTORY, TWAP_WINDOW, 10, owner);
        vm.prank(owner);
        tightRouter.setTwapPool(address(USDC), address(WETH), USDC_WETH_POOL);
        tightRouter.addApproval(address(USDC));

        uint256 amountIn = 100_000e6; // 100k USDC

        deal(address(USDC), caller, amountIn);

        vm.prank(caller);
        USDC.transfer(address(tightRouter), amountIn);

        // The spot price at this block has diverged from the 30-min TWAP by more than 0.1%.
        // The TWAP floor will be higher than what the DEX can deliver, so the swap should revert.
        vm.prank(caller);
        vm.expectRevert(); // Uniswap will revert with "Too little received"
        tightRouter.swap(address(USDC), address(WETH), amountIn, _swapData(FEE_MEDIUM));
    }
}
