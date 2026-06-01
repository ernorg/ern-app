// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

import {UniswapV3TwapSwapRouter} from "src/swap/UniswapV3TwapSwapRouter.sol";
import {UniswapV3BaseSwapRouter} from "src/swap/UniswapV3BaseSwapRouter.sol";
import {IUniswapV3} from "src/interfaces/IUniswapV3.sol";
import {OracleLib} from "src/libs/OracleLib.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockDex} from "./mocks/MockDex.sol";
import {MockUniswapV3Factory} from "./mocks/MockUniswapV3Factory.sol";
import {MockUniswapV3Pool} from "./mocks/MockUniswapV3Pool.sol";

contract UniswapV3TwapSwapRouterTest is Test {
    UniswapV3TwapSwapRouter public router;
    MockDex public dex;
    MockUniswapV3Factory public factory;
    MockUniswapV3Pool public pool;
    MockERC20 public usdc;
    MockERC20 public wbtc;

    address public owner = makeAddr("owner");
    address public caller = makeAddr("caller");

    uint24 public constant FEE_MEDIUM = 3000;
    uint32 public constant TWAP_WINDOW = 1800; // 30 minutes
    uint16 public constant MAX_DEVIATION_BPS = 100; // 1%

    // Rate: 1 USDC = 0.00001 WBTC (i.e. 1 BTC = 100,000 USDC)
    uint256 public constant USDC_TO_WBTC_RATE = 0.00001e18;

    // The tick corresponding to 1 USDC = 0.00001 WBTC
    // In Uniswap V3: price = 1.0001^tick, where price is token1/token0
    // For USDC (token0, lower address) / WBTC (token1, higher address):
    // price = WBTC/USDC = 100_000 (in human terms, adjusted for decimals)
    // With USDC 6 decimals, WBTC 8 decimals:
    // raw price = 100_000 * 1e8 / 1e6 = 1e7
    // tick = log(1e7) / log(1.0001) ≈ 161_180
    // But since we want USDC→WBTC, and USDC < WBTC by address (in our mock),
    // the tick for token0→token1 is the direct tick.
    // For this test, we use the mock pool which returns exact ticks.
    // We'll compute the correct tick from the mock DEX rate.
    int24 public MOCK_TICK;

    function setUp() public {
        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        dex = new MockDex();
        factory = new MockUniswapV3Factory();

        dex.setRate(address(usdc), address(wbtc), USDC_TO_WBTC_RATE);

        // Determine token ordering for the pool
        address token0Addr = address(usdc) < address(wbtc) ? address(usdc) : address(wbtc);
        address token1Addr = address(usdc) < address(wbtc) ? address(wbtc) : address(usdc);
        pool = new MockUniswapV3Pool(token0Addr, token1Addr, FEE_MEDIUM);

        // Register the pool in the mock factory
        factory.setPool(address(usdc), address(wbtc), FEE_MEDIUM, address(pool));

        // Find the tick that gives us the correct USDC→WBTC rate
        // We'll use a binary search approach: find tick where getQuoteAtTick matches the DEX rate
        MOCK_TICK = _findTickForRate(1_000e6, address(usdc), address(wbtc));
        pool.setMockTick(MOCK_TICK);

        router = new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, MAX_DEVIATION_BPS, owner);
        vm.prank(owner);
        router.setTwapPool(address(usdc), address(wbtc), address(pool));
        router.addApproval(address(usdc));

        // Fund caller
        usdc.mint(caller, 10_000_000e6);
    }

    /// @dev Find a tick that produces approximately the correct output for the given rate.
    ///      Uses the DEX mock to compute the expected output, then searches for a matching tick.
    function _findTickForRate(uint256 amountIn, address tokenIn, address tokenOut) internal view returns (int24) {
        return _findTickForRateWithPrice(amountIn, tokenIn, tokenOut, dex.rates(tokenIn, tokenOut));
    }

    function _findTickForRateWithPrice(uint256 amountIn, address tokenIn, address tokenOut, uint256 rate)
        internal
        view
        returns (int24)
    {
        // Compute expected output from the given rate
        uint256 inDecimals = MockERC20(tokenIn).decimals();
        uint256 outDecimals = MockERC20(tokenOut).decimals();
        uint256 normalized;
        if (inDecimals < 18) {
            normalized = amountIn * 10 ** (18 - inDecimals);
        } else {
            normalized = amountIn;
        }
        uint256 normalizedOut = (normalized * rate) / 1e18;
        uint256 expectedOut;
        if (outDecimals < 18) {
            expectedOut = normalizedOut / 10 ** (18 - outDecimals);
        } else {
            expectedOut = normalizedOut;
        }

        // Binary search for the tick
        int24 low = -887272;
        int24 high = 887272;
        int24 bestTick = 0;
        uint256 bestDiff = type(uint256).max;

        for (uint256 i; i < 50; ++i) {
            int24 mid = (low + high) / 2;
            uint256 quote = OracleLib.getQuoteAtTick(mid, uint128(amountIn), tokenIn, tokenOut);

            uint256 diff = quote > expectedOut ? quote - expectedOut : expectedOut - quote;
            if (diff < bestDiff) {
                bestDiff = diff;
                bestTick = mid;
            }

            if (quote < expectedOut) {
                // Need higher tick if tokenIn < tokenOut (price = 1.0001^tick increases)
                if (tokenIn < tokenOut) {
                    low = mid + 1;
                } else {
                    high = mid - 1;
                }
            } else {
                if (tokenIn < tokenOut) {
                    high = mid - 1;
                } else {
                    low = mid + 1;
                }
            }
        }
        return bestTick;
    }

    // ========== HELPERS ==========

    function _swapData(uint24 feeTier) internal view returns (bytes memory) {
        return abi.encode(feeTier, block.timestamp + 300);
    }

    // ========== CONSTRUCTION ==========

    function test_constructor_setsImmutables() public view {
        assertEq(address(router.uniswapRouter()), address(dex));
        assertEq(address(router.uniswapFactory()), address(factory));
        assertEq(router.twapWindow(), TWAP_WINDOW);
        assertEq(router.maxDeviationBps(), MAX_DEVIATION_BPS);
    }

    function test_constructor_revertsOnZeroRouter() public {
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        new UniswapV3TwapSwapRouter(address(0), address(factory), TWAP_WINDOW, MAX_DEVIATION_BPS, owner);
    }

    function test_constructor_revertsOnZeroFactory() public {
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(0), TWAP_WINDOW, MAX_DEVIATION_BPS, owner);
    }

    function test_constructor_revertsOnZeroTwapWindow() public {
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidTwapWindow.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(factory), 0, MAX_DEVIATION_BPS, owner);
    }

    function test_constructor_revertsOnTwapWindowBelowMinimum() public {
        uint32 minWindow = router.MIN_TWAP_WINDOW();
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidTwapWindow.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(factory), minWindow - 1, MAX_DEVIATION_BPS, owner);
    }

    function test_constructor_acceptsExactMinTwapWindow() public {
        uint32 minWindow = router.MIN_TWAP_WINDOW();
        UniswapV3TwapSwapRouter r =
            new UniswapV3TwapSwapRouter(address(dex), address(factory), minWindow, MAX_DEVIATION_BPS, owner);
        assertEq(r.twapWindow(), minWindow);
    }

    function test_constructor_revertsOnZeroMaxDeviation() public {
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, 0, owner);
    }

    function test_constructor_revertsOnMaxDeviationEqualsToBps() public {
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, 10_000, owner);
    }

    function test_constructor_revertsOnMaxDeviationExceedsBps() public {
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, 10_001, owner);
    }

    // ========== NAME ==========

    function test_name_returnsUniswapV3Twap() public view {
        assertEq(router.name(), "Ern SwapRouter - UniswapV3 TWAP");
    }

    // ========== SET TWAP POOL ==========

    function test_setTwapPool_storesPool() public view {
        assertEq(address(router.getTwapPool(address(usdc), address(wbtc))), address(pool));
    }

    function test_setTwapPool_orderIndependent() public view {
        // Should return the same pool regardless of token order
        assertEq(address(router.getTwapPool(address(wbtc), address(usdc))), address(pool));
    }

    function test_setTwapPool_revertsOnZeroToken() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.setTwapPool(address(0), address(wbtc), address(pool));
    }

    function test_setTwapPool_revertsOnZeroPool() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.setTwapPool(address(usdc), address(wbtc), address(0));
    }

    function test_setTwapPool_revertsForNonOwner() public {
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        router.setTwapPool(address(usdc), address(wbtc), address(pool));
    }

    function test_setTwapPool_revertsOnTokenMismatch() public {
        MockERC20 dai = new MockERC20("Dai", "DAI", 18);

        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.PoolNotSet.selector);
        router.setTwapPool(address(dai), address(wbtc), address(pool));
    }

    function test_setTwapPool_supportsMultiplePools() public {
        MockERC20 usdt = new MockERC20("Tether", "USDT", 6);

        address t0 = address(usdt) < address(wbtc) ? address(usdt) : address(wbtc);
        address t1 = address(usdt) < address(wbtc) ? address(wbtc) : address(usdt);
        MockUniswapV3Pool usdtPool = new MockUniswapV3Pool(t0, t1, FEE_MEDIUM);
        factory.setPool(address(usdt), address(wbtc), FEE_MEDIUM, address(usdtPool));

        vm.prank(owner);
        router.setTwapPool(address(usdt), address(wbtc), address(usdtPool));

        // Both pools should be set
        assertEq(address(router.getTwapPool(address(usdc), address(wbtc))), address(pool));
        assertEq(address(router.getTwapPool(address(usdt), address(wbtc))), address(usdtPool));
    }

    function test_setTwapPool_emitsEvent() public {
        MockERC20 usdt = new MockERC20("Tether", "USDT", 6);
        address t0 = address(usdt) < address(wbtc) ? address(usdt) : address(wbtc);
        address t1 = address(usdt) < address(wbtc) ? address(wbtc) : address(usdt);
        MockUniswapV3Pool usdtPool = new MockUniswapV3Pool(t0, t1, FEE_MEDIUM);
        factory.setPool(address(usdt), address(wbtc), FEE_MEDIUM, address(usdtPool));

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit UniswapV3TwapSwapRouter.TwapPoolSet(address(usdt), address(wbtc), address(usdtPool));
        router.setTwapPool(address(usdt), address(wbtc), address(usdtPool));
    }

    function test_setTwapPool_revertsForPoolNotFromFactory() public {
        MockUniswapV3Pool fakePool = new MockUniswapV3Pool(
            address(usdc) < address(wbtc) ? address(usdc) : address(wbtc),
            address(usdc) < address(wbtc) ? address(wbtc) : address(usdc),
            FEE_MEDIUM
        );
        // Do NOT register fakePool in factory

        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.PoolNotFromFactory.selector);
        router.setTwapPool(address(usdc), address(wbtc), address(fakePool));
    }

    // ========== ADD APPROVAL ==========

    function test_addApproval_setsMaxAllowance() public view {
        assertEq(usdc.allowance(address(router), address(dex)), type(uint256).max);
    }

    function test_addApproval_revertsOnZeroAddress() public {
        vm.expectRevert(UniswapV3BaseSwapRouter.ZeroAddress.selector);
        router.addApproval(address(0));
    }

    // ========== SWAP: TWAP PROTECTION ==========

    function test_swap_succeedsWhenDexPriceMatchesTwap() public {
        uint256 amountIn = 1_000e6; // 1000 USDC

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));

        // Should succeed and return non-zero
        assertGt(amountOut, 0);
    }

    function test_swap_revertsWhenDexPriceFarBelowTwap() public {
        uint256 amountIn = 1_000e6;

        // Set DEX to return 50% of TWAP price (way below 1% deviation)
        dex.setRate(address(usdc), address(wbtc), USDC_TO_WBTC_RATE / 2);

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        vm.expectRevert(MockDex.InsufficientOutput.selector);
        router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
    }

    function test_swap_succeedsWhenDexPriceSlightlyBelowTwap() public {
        uint256 amountIn = 1_000e6;

        // Set DEX rate to 99.5% of TWAP (within 1% deviation)
        uint256 slightlyLowerRate = (USDC_TO_WBTC_RATE * 995) / 1000;
        dex.setRate(address(usdc), address(wbtc), slightlyLowerRate);

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        assertGt(amountOut, 0);
    }

    function test_swap_sendsOutputDirectlyToCaller() public {
        uint256 amountIn = 1_000e6;
        uint256 callerWbtcBefore = wbtc.balanceOf(caller);

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));

        assertEq(wbtc.balanceOf(caller), callerWbtcBefore + amountOut);
        assertEq(wbtc.balanceOf(address(router)), 0);
    }

    // ========== SWAP: POOL NOT SET ==========

    function test_swap_revertsWhenPoolNotSet() public {
        MockERC20 dai = new MockERC20("Dai", "DAI", 18);
        uint256 amountIn = 1_000e6;

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        // No pool registered for USDC/DAI
        vm.prank(caller);
        vm.expectRevert(UniswapV3TwapSwapRouter.PoolNotSet.selector);
        router.swap(address(usdc), address(dai), amountIn, _swapData(FEE_MEDIUM));
    }

    // ========== SWAP: ZERO EFFECTIVE MIN ==========

    function test_swap_revertsWhenEffectiveMinIsZero() public {
        // Set TWAP tick to 0 (price = 1:1 in raw terms), but with a tiny amountIn
        // that rounds the TWAP floor to 0
        pool.setMockTick(0);
        // At tick 0, sqrtPrice = 1 in Q96, so price = 1. With 1 wei of USDC (6 dec) → WBTC (8 dec)
        // the quote rounds to 0 due to decimal mismatch
        uint256 tinyAmount = 1; // 1 wei of USDC

        vm.prank(caller);
        usdc.transfer(address(router), tinyAmount);

        vm.prank(caller);
        vm.expectRevert(UniswapV3TwapSwapRouter.ZeroEffectiveMin.selector);
        router.swap(address(usdc), address(wbtc), tinyAmount, _swapData(FEE_MEDIUM));
    }

    // ========== SWAP: INPUT VALIDATION ==========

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

    // ========== SWAP: DEVIATION LEVELS ==========

    function test_swap_tightDeviation_rejectsLargerSlippage() public {
        // Create router with 0.1% max deviation (very tight)
        UniswapV3TwapSwapRouter tightRouter =
            new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, 10, owner);
        vm.prank(owner);
        tightRouter.setTwapPool(address(usdc), address(wbtc), address(pool));
        tightRouter.addApproval(address(usdc));

        uint256 amountIn = 1_000e6;

        // Set DEX rate to 99% of TWAP (1% below, exceeds 0.1% tolerance)
        dex.setRate(address(usdc), address(wbtc), (USDC_TO_WBTC_RATE * 99) / 100);

        vm.prank(caller);
        usdc.transfer(address(tightRouter), amountIn);

        vm.prank(caller);
        vm.expectRevert(MockDex.InsufficientOutput.selector);
        tightRouter.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
    }

    function test_swap_wideDeviation_acceptsLargerSlippage() public {
        // Create router with 5% max deviation
        UniswapV3TwapSwapRouter wideRouter =
            new UniswapV3TwapSwapRouter(address(dex), address(factory), TWAP_WINDOW, 500, owner);
        vm.prank(owner);
        wideRouter.setTwapPool(address(usdc), address(wbtc), address(pool));
        wideRouter.addApproval(address(usdc));

        uint256 amountIn = 1_000e6;

        // Set DEX rate to 96% of TWAP (4% below, within 5% tolerance)
        dex.setRate(address(usdc), address(wbtc), (USDC_TO_WBTC_RATE * 96) / 100);

        vm.prank(caller);
        usdc.transfer(address(wideRouter), amountIn);

        vm.prank(caller);
        uint256 amountOut = wideRouter.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        assertGt(amountOut, 0);
    }

    // ========== SWAP: ORACLE-EXECUTION POOL MISMATCH ==========

    function test_swap_revertsWhenFeeTierMismatchesOraclePool() public {
        uint256 amountIn = 1_000e6;

        // Create a second pool with a different fee tier and register it in the factory
        uint24 altFee = 10_000;
        address t0 = address(usdc) < address(wbtc) ? address(usdc) : address(wbtc);
        address t1 = address(usdc) < address(wbtc) ? address(wbtc) : address(usdc);
        MockUniswapV3Pool altPool = new MockUniswapV3Pool(t0, t1, altFee);
        factory.setPool(address(usdc), address(wbtc), altFee, address(altPool));

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        // Oracle pool has fee 3000 (0.30%), but caller passes 10000 (1.00%)
        // Factory returns a valid but different pool, triggering the mismatch
        vm.prank(caller);
        vm.expectRevert(UniswapV3TwapSwapRouter.OracleExecutionPoolMismatch.selector);
        router.swap(address(usdc), address(wbtc), amountIn, _swapData(altFee));
    }

    function test_swap_succeedsWhenFeeTierMatchesOraclePool() public {
        uint256 amountIn = 1_000e6;

        vm.prank(caller);
        usdc.transfer(address(router), amountIn);

        // Fee tier matches oracle pool (both 3000)
        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        assertGt(amountOut, 0);
    }

    // ========== SWAP: REVERSE DIRECTION (WBTC → USDC) ==========

    function test_swap_revertsWhenFeeTierMismatchesOraclePool_reverseDirection() public {
        uint24 altFee = 10_000;
        address t0 = address(usdc) < address(wbtc) ? address(usdc) : address(wbtc);
        address t1 = address(usdc) < address(wbtc) ? address(wbtc) : address(usdc);
        MockUniswapV3Pool altPool = new MockUniswapV3Pool(t0, t1, altFee);
        factory.setPool(address(usdc), address(wbtc), altFee, address(altPool));

        uint256 amountIn = 1e8; // 1 WBTC
        wbtc.mint(caller, amountIn);

        vm.prank(caller);
        wbtc.transfer(address(router), amountIn);

        vm.prank(caller);
        vm.expectRevert(UniswapV3TwapSwapRouter.OracleExecutionPoolMismatch.selector);
        router.swap(address(wbtc), address(usdc), amountIn, _swapData(altFee));
    }

    function test_swap_succeedsWhenFeeTierMatchesOraclePool_reverseDirection() public {
        // Set up reverse rate and approval
        dex.setRate(address(wbtc), address(usdc), 100_000e18); // 1 WBTC = 100,000 USDC
        router.addApproval(address(wbtc));

        // Find correct tick for reverse direction
        int24 reverseTick = _findTickForRate(1e8, address(wbtc), address(usdc));
        pool.setMockTick(reverseTick);

        uint256 amountIn = 1e8; // 1 WBTC
        wbtc.mint(caller, amountIn);

        vm.prank(caller);
        wbtc.transfer(address(router), amountIn);

        vm.prank(caller);
        uint256 amountOut = router.swap(address(wbtc), address(usdc), amountIn, _swapData(FEE_MEDIUM));
        assertGt(amountOut, 0);
    }

    // ========== AMOUNT OVERFLOW ==========

    function test_swap_revertsWhenAmountInExceedsUint128() public {
        uint256 hugeAmount = uint256(type(uint128).max) + 1;

        vm.prank(caller);
        vm.expectRevert(UniswapV3TwapSwapRouter.AmountInOverflow.selector);
        router.swap(address(usdc), address(wbtc), hugeAmount, _swapData(FEE_MEDIUM));
    }

    // ========== FUZZ ==========

    function testFuzz_swap_twapFloorScalesWithInput(uint256 amountIn) public {
        amountIn = bound(amountIn, 1e6, 1_000_000e6); // 1 to 1M USDC

        usdc.mint(caller, amountIn);
        vm.startPrank(caller);
        usdc.transfer(address(router), amountIn);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        vm.stopPrank();

        assertGt(amountOut, 0);
    }

    function testFuzz_swap_revertsWhenDexPriceTooLow(uint256 rateMultiplier) public {
        // Rate multiplier: 1% to 90% of TWAP (all should be rejected with 1% deviation tolerance)
        rateMultiplier = bound(rateMultiplier, 1, 90);

        dex.setRate(address(usdc), address(wbtc), (USDC_TO_WBTC_RATE * rateMultiplier) / 100);

        uint256 amountIn = 1_000e6;
        usdc.mint(caller, amountIn);

        vm.startPrank(caller);
        usdc.transfer(address(router), amountIn);
        vm.expectRevert(MockDex.InsufficientOutput.selector);
        router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        vm.stopPrank();
    }

    // ========== SET TWAP WINDOW ==========

    function test_setTwapWindow_updatesValue() public {
        uint32 newWindow = 3600; // 1 hour
        vm.prank(owner);
        router.setTwapWindow(newWindow);
        assertEq(router.twapWindow(), newWindow);
    }

    function test_setTwapWindow_emitsEvent() public {
        uint32 newWindow = 3600;
        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit UniswapV3TwapSwapRouter.TwapWindowUpdated(TWAP_WINDOW, newWindow);
        router.setTwapWindow(newWindow);
    }

    function test_setTwapWindow_revertsOnBelowMinimum() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidTwapWindow.selector);
        router.setTwapWindow(0);
    }

    function test_setTwapWindow_acceptsExactMinimum() public {
        uint32 minWindow = router.MIN_TWAP_WINDOW();
        vm.prank(owner);
        router.setTwapWindow(minWindow);
        assertEq(router.twapWindow(), minWindow);
    }

    function test_setTwapWindow_revertsForNonOwner() public {
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        router.setTwapWindow(3600);
    }

    // ========== SET MAX DEVIATION BPS ==========

    function test_setMaxDeviationBps_updatesValue() public {
        uint16 newDeviation = 200; // 2%
        vm.prank(owner);
        router.setMaxDeviationBps(newDeviation);
        assertEq(router.maxDeviationBps(), newDeviation);
    }

    function test_setMaxDeviationBps_emitsEvent() public {
        uint16 newDeviation = 200;
        vm.prank(owner);
        vm.expectEmit(false, false, false, true);
        emit UniswapV3TwapSwapRouter.MaxDeviationBpsUpdated(MAX_DEVIATION_BPS, newDeviation);
        router.setMaxDeviationBps(newDeviation);
    }

    function test_setMaxDeviationBps_revertsOnZero() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        router.setMaxDeviationBps(0);
    }

    function test_setMaxDeviationBps_revertsOnBpsBase() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        router.setMaxDeviationBps(10_000);
    }

    function test_setMaxDeviationBps_revertsAboveBpsBase() public {
        vm.prank(owner);
        vm.expectRevert(UniswapV3TwapSwapRouter.InvalidMaxDeviation.selector);
        router.setMaxDeviationBps(10_001);
    }

    function test_setMaxDeviationBps_revertsForNonOwner() public {
        vm.prank(caller);
        vm.expectRevert(abi.encodeWithSelector(Ownable.OwnableUnauthorizedAccount.selector, caller));
        router.setMaxDeviationBps(200);
    }

    /// @notice Verify that updating maxDeviationBps affects swap behavior at runtime.
    function test_setMaxDeviationBps_affectsSwapBehavior() public {
        uint256 amountIn = 1_000e6;

        // Set DEX rate to 96% of TWAP (4% below)
        dex.setRate(address(usdc), address(wbtc), (USDC_TO_WBTC_RATE * 96) / 100);

        // With default 1% deviation, this should fail
        usdc.mint(caller, amountIn);
        vm.prank(caller);
        usdc.transfer(address(router), amountIn);
        vm.prank(caller);
        vm.expectRevert(MockDex.InsufficientOutput.selector);
        router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));

        // Widen deviation to 5%, same swap should now succeed
        vm.prank(owner);
        router.setMaxDeviationBps(500);

        usdc.mint(caller, amountIn);
        vm.prank(caller);
        usdc.transfer(address(router), amountIn);
        vm.prank(caller);
        uint256 amountOut = router.swap(address(usdc), address(wbtc), amountIn, _swapData(FEE_MEDIUM));
        assertGt(amountOut, 0);
    }
}
