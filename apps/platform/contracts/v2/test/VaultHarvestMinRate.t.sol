// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @title VaultHarvestMinRateTest
/// @notice Proves that `minRate` is a swap-rate parameter (reward-token wei per underlying-token
///         wei, scaled by 1e18), NOT a simple percentage. Tests use realistic BTC/USDC pricing
///         at multiple price points to demonstrate correct behavior.
///         Ref: audit finding [L-30] — false positive.
contract VaultHarvestMinRateTest is BaseTest {
    // ====================================================================
    // RATE DERIVATION
    // ====================================================================
    //
    //   Asset  : USDC  (6 decimals, $1)
    //   Reward : WBTC  (8 decimals, $BTC_PRICE)
    //
    //   MockSwapRouter: amountOut = amountIn × rate / 1e18
    //
    //   For 1 USDC (1e6 USDC-wei) → (1e8 / BTC_PRICE) WBTC-wei:
    //     rate = 1e8 × 1e18 / (BTC_PRICE × 1e6) = 1e20 / BTC_PRICE
    //
    //   Examples:
    //     BTC = $80 000  → rate = 1e20 / 80_000  = 1.25e15
    //     BTC = $100 000 → rate = 1e20 / 100_000 = 1e15
    //     BTC = $112 000 → rate = 1e20 / 112_000 ≈ 8.928e14

    /// @dev Compute MockSwapRouter rate for a given BTC/USD price.
    function _rateForBtcPrice(uint256 btcPrice) internal pure returns (uint256) {
        return 1e20 / btcPrice;
    }

    // ====================================================================
    // HELPERS
    // ====================================================================

    function _harvestProviderA(uint256 minRate) internal {
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, minRate, address(swapRouter), "");
    }

    function _harvestProviderAExpectRevert(uint256 minRate, bytes4 err) internal {
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vm.expectRevert(err);
        vault.harvest(providers, minRate, address(swapRouter), "");
    }

    function _accrueYield(uint256 amount) internal {
        usdc.mint(address(providerA), amount);
        providerA.simulateYield(amount);
    }

    // ====================================================================
    // HAPPY PATH — BTC @ $80k
    // ====================================================================

    /// @dev 10 000 USDC yield at BTC = $80k → 0.125 WBTC (1.25e7 WBTC-wei).
    function test_harvest_btc80k_exactRate() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(80_000); // 1.25e15
        swapRouter.setRate(rate);

        _harvestProviderA(rate);

        // Expected gross WBTC out: 10_000e6 * 1.25e15 / 1e18 = 1.25e7
        // After protocol fee: gross * (10_000 - PROTOCOL_FEE_BPS) / 10_000
        uint256 grossOut = 10_000e6 * rate / 1e18;
        uint256 expectedNet = grossOut * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
        _skipTime(REWARD_DURATION);
        assertApproxEqAbs(vault.earned(alice), expectedNet, 100, "earned ~0.11875 WBTC at $80k");

        swapRouter.setRate(1e18);
    }

    /// @dev 5% slippage tolerance at $80k.
    function test_harvest_btc80k_5pctSlippage() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(80_000);
        swapRouter.setRate(rate);

        _harvestProviderA(rate * 95 / 100);

        _skipTime(REWARD_DURATION);
        assertGt(vault.earned(alice), 0);

        swapRouter.setRate(1e18);
    }

    // ====================================================================
    // HAPPY PATH — BTC @ $100k
    // ====================================================================

    /// @dev 10 000 USDC yield at BTC = $100k → 0.1 WBTC (1e7 WBTC-wei).
    function test_harvest_btc100k_exactRate() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(100_000); // 1e15
        swapRouter.setRate(rate);

        _harvestProviderA(rate);

        // Expected: 1e7 WBTC-wei, after protocol fee
        uint256 grossOut100k = 10_000e6 * rate / 1e18;
        uint256 expectedNet100k = grossOut100k * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
        _skipTime(REWARD_DURATION);
        assertApproxEqAbs(vault.earned(alice), expectedNet100k, 100, "earned ~0.095 WBTC at $100k");

        swapRouter.setRate(1e18);
    }

    /// @dev Large harvest at $100k: 1M USDC → 10 WBTC.
    function test_harvest_btc100k_largeYield() public {
        _deposit(alice, 10_000e6);
        _accrueYield(1_000_000e6);

        uint256 rate = _rateForBtcPrice(100_000);
        swapRouter.setRate(rate);

        _harvestProviderA(rate);

        // 1_000_000e6 * 1e15 / 1e18 = 1e9 (10 WBTC), after protocol fee
        uint256 grossLarge = 1_000_000e6 * rate / 1e18;
        uint256 expectedNetLarge = grossLarge * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
        _skipTime(REWARD_DURATION);
        assertApproxEqAbs(vault.earned(alice), expectedNetLarge, 1000, "earned ~9.5 WBTC at $100k");

        swapRouter.setRate(1e18);
    }

    // ====================================================================
    // HAPPY PATH — BTC @ $112k
    // ====================================================================

    /// @dev 10 000 USDC yield at BTC = $112k → ~0.0893 WBTC.
    function test_harvest_btc112k_exactRate() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(112_000); // ≈ 8.928e14
        swapRouter.setRate(rate);

        _harvestProviderA(rate);

        // Expected: 10_000e6 * rate / 1e18 WBTC-wei, after 5% fee
        uint256 expectedGross = Math.mulDiv(10_000e6, rate, 1e18);
        uint256 expectedNet = expectedGross * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
        _skipTime(REWARD_DURATION);
        assertApproxEqAbs(vault.earned(alice), expectedNet, 100, "earned correct WBTC at $112k");

        swapRouter.setRate(1e18);
    }

    /// @dev 5% slippage tolerance at $112k.
    function test_harvest_btc112k_5pctSlippage() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(112_000);
        swapRouter.setRate(rate);

        _harvestProviderA(rate * 95 / 100);

        _skipTime(REWARD_DURATION);
        assertGt(vault.earned(alice), 0);

        swapRouter.setRate(1e18);
    }

    // ====================================================================
    // REVERT — slippage exceeded
    // ====================================================================

    /// @dev Actual swap gives 20% worse rate than expected at $80k → revert.
    function test_harvest_btc80k_revertsOnWorseRate() public {
        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        uint256 rate = _rateForBtcPrice(80_000);
        swapRouter.setRate(rate * 80 / 100); // 20% worse

        _harvestProviderAExpectRevert(rate, IErnVaultV2.HarvestSlippage.selector);

        swapRouter.setRate(1e18);
    }

    /// @dev Using minRate as a percentage (0.95e18) with realistic pricing MUST revert.
    ///      This is exactly the auditor's [L-30] scenario — it fails because the caller
    ///      misused the parameter as a percentage instead of a rate.
    function test_harvest_btc100k_percentageMisuse_reverts() public {
        _deposit(alice, 10_000e6);
        _accrueYield(100_000e6); // $100k → should buy ~1 WBTC (1e8 wei)

        swapRouter.setRate(_rateForBtcPrice(100_000));

        // WRONG: 0.95e18 is a "95%" percentage, not a rate.
        // Check: 1e8 >= mulDiv(1e11, 0.95e18, 1e18) = 9.5e10 → false → revert ✓
        _harvestProviderAExpectRevert(0.95e18, IErnVaultV2.HarvestSlippage.selector);

        swapRouter.setRate(1e18);
    }

    /// @dev Same percentage misuse at $112k — also reverts.
    function test_harvest_btc112k_percentageMisuse_reverts() public {
        _deposit(alice, 10_000e6);
        _accrueYield(112_000e6);

        swapRouter.setRate(_rateForBtcPrice(112_000));

        _harvestProviderAExpectRevert(0.95e18, IErnVaultV2.HarvestSlippage.selector);

        swapRouter.setRate(1e18);
    }

    // ====================================================================
    // FUZZ — arbitrary rates
    // ====================================================================

    /// @dev Fuzz: for any valid swap rate, setting minRate <= actual rate succeeds.
    function testFuzz_harvest_minRateEnforcement(uint256 actualRate, uint256 slippageBps) public {
        // Bound to realistic range: 1e10 to 1e18 (avoids zero-output edge cases)
        actualRate = bound(actualRate, 1e10, 1e18);
        slippageBps = bound(slippageBps, 0, 500); // 0–5%

        _deposit(alice, 10_000e6);
        _accrueYield(10_000e6);

        swapRouter.setRate(actualRate);

        // minRate with slippage tolerance should always succeed
        uint256 minRate = Math.mulDiv(actualRate, 10_000 - slippageBps, 10_000);

        _harvestProviderA(minRate);

        _skipTime(REWARD_DURATION);
        assertGt(vault.earned(alice), 0, "harvest with valid minRate should produce rewards");

        swapRouter.setRate(1e18);
    }
}
