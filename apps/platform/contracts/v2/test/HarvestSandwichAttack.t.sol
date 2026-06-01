// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

/// @notice PoC for ERN-643: Harvest sandwich attack is closed.
///
///         Under min(deposited, assets), yield is invisible to share price so
///         withdrawing before harvest and redepositing after gives no advantage.
///         The attacker gets the same price before and after harvest, making the
///         sandwich break-even or unprofitable.
contract HarvestSandwichAttackTest is BaseTest {
    /// @dev Simulate yield accruing in providerA (without triggering harvest).
    function _accrueYield(uint256 yieldAmount) internal {
        usdc.mint(address(providerA), yieldAmount);
        providerA.simulateYield(yieldAmount);
    }

    /// @dev Execute harvest across all providers.
    function _harvest() internal {
        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodlProviderContract);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    // =========================================================================
    //  CORE PoC — sandwich vs honest holder
    // =========================================================================

    /// @notice Proves that withdrawing before harvest and redepositing after does NOT
    ///         give the attacker more shares — under min(deposited, assets), yield is
    ///         invisible to share price so the sandwich is break-even.
    function test_sandwichAttack_aliceDoesNotGainExtraShares() public {
        uint256 DEPOSIT = 10_000e6;
        uint256 YIELD = 1_000e6;

        // --- Setup: Alice and Bob each deposit 10k USDC (50/50 split) ---
        _deposit(alice, DEPOSIT);
        _deposit(bob, DEPOSIT);

        uint256 aliceSharesBefore = vault.balanceOf(alice);
        uint256 bobSharesBefore = vault.balanceOf(bob);
        uint256 totalSupplyBefore = vault.totalSupply();

        emit log_named_uint("Alice shares before", aliceSharesBefore);
        emit log_named_uint("Bob shares before", bobSharesBefore);
        emit log_named_uint("Total supply before", totalSupplyBefore);

        // --- Yield accrues in providerA ---
        _accrueYield(YIELD);

        uint256 totalAssetsWithYield = vault.totalAssets();
        emit log_named_uint("Total assets with yield", totalAssetsWithYield);

        // --- Step 1: Alice withdraws everything BEFORE harvest ---
        uint256 aliceWithdrawn = _redeem(alice, aliceSharesBefore);
        emit log_named_uint("Alice withdrawn (USDC)", aliceWithdrawn);

        // Under min(deposited, assets), yield is invisible to share price — Alice gets back her deposit
        assertApproxEqAbs(aliceWithdrawn, DEPOSIT, 10, "Alice withdraws approx her deposit (no yield extracted)");

        // --- Step 2: Harvest executes ---
        _harvest();

        uint256 totalAssetsAfterHarvest = vault.totalAssets();
        emit log_named_uint("Total assets after harvest", totalAssetsAfterHarvest);

        // --- Step 3: Alice redeposits the same USDC ---
        uint256 aliceSharesAfter = _deposit(alice, aliceWithdrawn);

        emit log_named_uint("Alice shares after redeposit", aliceSharesAfter);
        emit log_named_uint("Bob shares (unchanged)", bobSharesBefore);

        // --- PROOF: Alice does NOT gain extra shares under min(deposited, assets) ---
        assertApproxEqAbs(aliceSharesAfter, aliceSharesBefore, 10, "Alice must NOT gain extra shares from sandwich");

        // --- PROOF: Alice's ownership % is approximately unchanged ---
        uint256 totalSupplyAfter = vault.totalSupply();
        uint256 aliceOwnershipBefore = aliceSharesBefore * 1e18 / totalSupplyBefore;
        uint256 aliceOwnershipAfter = aliceSharesAfter * 1e18 / totalSupplyAfter;

        emit log_named_uint("Alice ownership before (bps-like)", aliceOwnershipBefore);
        emit log_named_uint("Alice ownership after  (bps-like)", aliceOwnershipAfter);

        // Under min(deposited, assets), yield is invisible to share price
        assertApproxEqAbs(
            aliceOwnershipAfter, aliceOwnershipBefore, 1e10, "Alice ownership must not increase from sandwich"
        );
    }

    /// @notice Proves the attacker does NOT capture more WBTC rewards than an honest holder.
    function test_sandwichAttack_aliceDoesNotGainMoreRewards() public {
        uint256 DEPOSIT = 10_000e6;
        uint256 YIELD = 1_000e6;

        // --- Setup: Alice and Bob each deposit 10k ---
        _deposit(alice, DEPOSIT);
        _deposit(bob, DEPOSIT);

        uint256 aliceSharesBefore = vault.balanceOf(alice);

        // --- Yield accrues ---
        _accrueYield(YIELD);

        // --- Alice sandwiches the harvest ---
        uint256 aliceWithdrawn = _redeem(alice, aliceSharesBefore);

        _harvest();

        _deposit(alice, aliceWithdrawn);

        // --- Wait for full reward stream ---
        _skipTime(7 days + 1);

        // --- Compare rewards ---
        uint256 aliceRewards = vault.earned(alice);
        uint256 bobRewards = vault.earned(bob);

        emit log_named_uint("Alice rewards (WBTC)", aliceRewards);
        emit log_named_uint("Bob rewards (WBTC)", bobRewards);

        // Under min(deposited, assets), yield is invisible to share price — sandwich gives no reward advantage
        assertApproxEqAbs(aliceRewards, bobRewards, 10, "Alice must NOT earn more rewards than Bob via sandwich");
    }

    /// @notice Compare sandwich vs honest hold side-by-side in the same vault.
    ///         Charlie holds through harvest as the control. Alice sandwiches.
    ///         Both start with identical deposits — under min(deposited, assets) they end equal.
    function test_sandwichAttack_noAdvantageOverHonestHolder() public {
        uint256 DEPOSIT = 10_000e6;
        uint256 YIELD = 1_000e6;

        // --- Setup: Alice, Bob, Charlie each deposit 10k (33% each) ---
        _deposit(alice, DEPOSIT);
        _deposit(bob, DEPOSIT);
        _deposit(charlie, DEPOSIT);

        uint256 aliceSharesBefore = vault.balanceOf(alice);
        uint256 charlieSharesBefore = vault.balanceOf(charlie);

        // --- Yield accrues ---
        _accrueYield(YIELD);

        // --- Alice sandwiches, Charlie holds ---
        uint256 aliceWithdrawn = _redeem(alice, aliceSharesBefore);

        _harvest();

        _deposit(alice, aliceWithdrawn);

        // --- Wait for full reward stream ---
        _skipTime(7 days + 1);

        // --- Compare Alice (attacker) vs Charlie (honest holder) ---
        uint256 aliceUnderlying = vault.maxWithdraw(alice);
        uint256 aliceRewards = vault.earned(alice);
        uint256 charlieUnderlying = vault.maxWithdraw(charlie);
        uint256 charlieRewards = vault.earned(charlie);

        emit log_named_uint("Alice underlying", aliceUnderlying);
        emit log_named_uint("Alice rewards", aliceRewards);
        emit log_named_uint("Charlie underlying", charlieUnderlying);
        emit log_named_uint("Charlie rewards", charlieRewards);

        int256 aliceTotalPnL = int256(aliceUnderlying + aliceRewards) - int256(DEPOSIT);
        int256 charlieTotalPnL = int256(charlieUnderlying + charlieRewards) - int256(DEPOSIT);

        emit log_named_int("Alice total PnL", aliceTotalPnL);
        emit log_named_int("Charlie total PnL", charlieTotalPnL);

        // Under min(deposited, assets), yield is invisible to share price — sandwich gives no advantage
        assertApproxEqAbs(
            aliceUnderlying + aliceRewards,
            charlieUnderlying + charlieRewards,
            10, // 10 wei dust tolerance
            "Attacker must NOT end up with more total value than honest holder"
        );

        // Alice's shares should be approximately equal to Charlie's (no extra shares from sandwich)
        assertGt(aliceSharesBefore, 0); // sanity
        assertApproxEqAbs(
            vault.balanceOf(alice), charlieSharesBefore, 10, "Attacker must NOT have more shares than honest holder"
        );
    }

    // =========================================================================
    //  SCALING — attack scales with yield-to-deposit ratio
    // =========================================================================

    /// @notice Under min(deposited, assets), yield size does not affect ownership gain — attack gives zero gain regardless.
    function test_sandwichAttack_doesNotScaleWithYield() public {
        uint256 DEPOSIT = 10_000e6;
        uint256 SMALL_YIELD = 100e6; // 1% yield
        uint256 LARGE_YIELD = 5_000e6; // 50% yield

        // --- Run with small yield ---
        _deposit(alice, DEPOSIT);
        _deposit(bob, DEPOSIT);
        uint256 aliceShares1 = vault.balanceOf(alice);

        _accrueYield(SMALL_YIELD);
        uint256 withdrawn1 = _redeem(alice, aliceShares1);
        _harvest();
        usdc.mint(alice, withdrawn1);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);
        uint256 aliceSharesAfter1 = _deposit(alice, withdrawn1);

        uint256 totalSupply1 = vault.totalSupply();
        // Use int256 to handle case where shares decrease slightly due to rounding
        int256 ownershipGain1 = (int256(aliceSharesAfter1) - int256(aliceShares1)) * 1e18 / int256(totalSupply1);

        emit log_named_int("Small yield - ownership gain (scaled)", ownershipGain1);

        // --- Reset: redeploy vault ---
        setUp();

        // --- Run with large yield ---
        _deposit(alice, DEPOSIT);
        _deposit(bob, DEPOSIT);
        uint256 aliceShares2 = vault.balanceOf(alice);

        _accrueYield(LARGE_YIELD);
        uint256 withdrawn2 = _redeem(alice, aliceShares2);
        _harvest();
        usdc.mint(alice, withdrawn2);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);
        uint256 aliceSharesAfter2 = _deposit(alice, withdrawn2);

        uint256 totalSupply2 = vault.totalSupply();
        // Use int256 to handle case where shares decrease slightly due to rounding
        int256 ownershipGain2 = (int256(aliceSharesAfter2) - int256(aliceShares2)) * 1e18 / int256(totalSupply2);

        emit log_named_int("Large yield - ownership gain (scaled)", ownershipGain2);

        // Under min(deposited, assets), yield is invisible to share price — no ownership gain regardless of yield size
        assertApproxEqAbs(ownershipGain1, int256(0), uint256(1e10), "Small yield must give zero ownership gain");
        assertApproxEqAbs(ownershipGain2, int256(0), uint256(1e10), "Large yield must give zero ownership gain");
    }

    // =========================================================================
    //  COMPOUNDING — 30 days of daily harvests with 10% APY
    // =========================================================================

    /// @dev Run a daily-harvest simulation. If `bobExploits` is true, Bob sandwiches
    ///      every harvest; otherwise both Alice and Bob hold passively.
    ///      When `logEveryNDays > 0`, emits Alice's and Bob's individual values on those days.
    function _runSimulation(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 dailyYield,
        uint256 numDays,
        bool bobExploits,
        uint256 logEveryNDays
    ) internal returns (int256 alicePnL, int256 bobPnL) {
        // Top up balances if the test deposits exceed the default INITIAL_BALANCE
        if (usdc.balanceOf(alice) < aliceDeposit) {
            usdc.mint(alice, aliceDeposit - usdc.balanceOf(alice));
        }
        if (usdc.balanceOf(bob) < bobDeposit) {
            usdc.mint(bob, bobDeposit - usdc.balanceOf(bob));
        }

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);

        for (uint256 day = 1; day <= numDays; day++) {
            _skipTime(1 days);
            _accrueYield(dailyYield);

            if (bobExploits) {
                uint256 bobWithdrawn = _redeem(bob, vault.balanceOf(bob));
                _harvest();
                _deposit(bob, bobWithdrawn);
            } else {
                _harvest();
            }

            if (logEveryNDays > 0 && day % logEveryNDays == 0) {
                uint256 aliceValue = vault.maxWithdraw(alice) + vault.earned(alice);
                uint256 bobValue = vault.maxWithdraw(bob) + vault.earned(bob);
                emit log_named_uint(string.concat("Day ", vm.toString(day), " Alice value"), aliceValue);
                emit log_named_uint(string.concat("Day ", vm.toString(day), " Bob value"), bobValue);
            }
        }

        // Wait for the final reward stream to fully drain
        _skipTime(7 days + 1);

        alicePnL = int256(vault.maxWithdraw(alice) + vault.earned(alice)) - int256(aliceDeposit);
        bobPnL = int256(vault.maxWithdraw(bob) + vault.earned(bob)) - int256(bobDeposit);
    }

    /// @notice Simulates 30 days of daily harvests at 10% APY with equal deposits.
    ///         Under min(deposited, assets), sandwiching gives no advantage — Bob's PnL
    ///         is approximately equal whether he sandwiches or holds.
    function test_sandwichAttack_30dayCompounding_noAdvantage() public {
        uint256 DEPOSIT = 10_000e6;
        uint256 DAILY_YIELD = 5_479_452; // 10% APY of 20k / 365 days

        // --- Scenario 1: Bob sandwiches every harvest (daily logging) ---
        emit log_string("=== EXPLOIT: Bob sandwiches every harvest ===");
        (int256 exploitAlicePnL, int256 exploitBobPnL) = _runSimulation(DEPOSIT, DEPOSIT, DAILY_YIELD, 30, true, 1);

        emit log_named_int("[EXPLOIT] Alice final PnL", exploitAlicePnL);
        emit log_named_int("[EXPLOIT] Bob final PnL", exploitBobPnL);

        // --- Reset state for the baseline run ---
        setUp();

        // --- Scenario 2: Baseline — Bob holds passively, no exploit ---
        emit log_string("=== BASELINE: Both hold passively ===");
        (int256 baselineAlicePnL, int256 baselineBobPnL) = _runSimulation(DEPOSIT, DEPOSIT, DAILY_YIELD, 30, false, 0);

        emit log_named_int("[BASELINE] Alice final PnL", baselineAlicePnL);
        emit log_named_int("[BASELINE] Bob final PnL", baselineBobPnL);

        // --- Compare exploit vs baseline ---
        int256 aliceHarm = baselineAlicePnL - exploitAlicePnL;
        int256 bobGain = exploitBobPnL - baselineBobPnL;

        emit log_named_int("Alice harm from exploit (baseline - exploit)", aliceHarm);
        emit log_named_int("Bob gain from exploit (exploit - baseline)", bobGain);

        // Under min(deposited, assets), yield is invisible to share price — sandwich gives no advantage.
        // Tolerance of 50 accounts for ~0.5 wei of Synthetix streaming rounding per daily harvest (30 cycles).
        assertApproxEqAbs(exploitBobPnL, exploitAlicePnL, 50, "Sandwicher must NOT outperform holder");
        assertApproxEqAbs(exploitBobPnL, baselineBobPnL, 50, "Bob must NOT earn more by exploiting than by holding");
        assertApproxEqAbs(exploitAlicePnL, baselineAlicePnL, 50, "Alice must NOT earn less when Bob exploits");
        assertLe(aliceHarm, int256(50), "Alice must NOT be materially harmed by the exploit");
        assertLe(bobGain, int256(50), "Bob must NOT materially gain from the exploit");
    }

    /// @notice Small-exploiter-vs-honest-pool scenario: Alice ($950k) represents the
    ///         aggregate of all honest depositors in the pool, while Bob ($50k, 5% of
    ///         the vault) sandwiches every harvest for 60 days at 5% APY. Under
    ///         min(deposited, assets), the sandwich gives no advantage.
    function test_sandwichAttack_60day_smallExploiterVsHonestPool_noAdvantage() public {
        uint256 ALICE_DEPOSIT = 950_000e6;
        uint256 BOB_DEPOSIT = 50_000e6;
        // 5% APY of 1M total / 365 ≈ 136.986301 USDC/day
        uint256 DAILY_YIELD = 136_986_301;

        // --- Scenario 1: Bob (exploiter) sandwiches the honest pool (Alice) for 60 days ---
        emit log_string("=== EXPLOIT: Bob ($50k) sandwiches honest pool ($950k) for 60 days ===");
        (int256 exploitAlicePnL, int256 exploitBobPnL) =
            _runSimulation(ALICE_DEPOSIT, BOB_DEPOSIT, DAILY_YIELD, 60, true, 5);

        emit log_named_int("[EXPLOIT] Alice final PnL", exploitAlicePnL);
        emit log_named_int("[EXPLOIT] Bob final PnL", exploitBobPnL);

        // --- Reset state for the baseline run ---
        setUp();

        // --- Scenario 2: Baseline — Bob holds passively for 60 days ---
        emit log_string("=== BASELINE: Both hold passively for 60 days ===");
        (int256 baselineAlicePnL, int256 baselineBobPnL) =
            _runSimulation(ALICE_DEPOSIT, BOB_DEPOSIT, DAILY_YIELD, 60, false, 5);

        emit log_named_int("[BASELINE] Alice final PnL", baselineAlicePnL);
        emit log_named_int("[BASELINE] Bob final PnL", baselineBobPnL);

        // --- Compare exploit vs baseline ---
        int256 aliceHarm = baselineAlicePnL - exploitAlicePnL;
        int256 bobGain = exploitBobPnL - baselineBobPnL;

        emit log_named_int("Alice harm from exploit (baseline - exploit)", aliceHarm);
        emit log_named_int("Bob gain from exploit (exploit - baseline)", bobGain);

        // Under min(deposited, assets), yield is invisible to share price — sandwich gives no advantage.
        // Tolerance of 100 accounts for ~0.5 wei of Synthetix streaming rounding per daily harvest (60 cycles).
        assertApproxEqAbs(exploitBobPnL, baselineBobPnL, 100, "Bob must NOT earn more by exploiting than by holding");
        assertApproxEqAbs(exploitAlicePnL, baselineAlicePnL, 100, "Alice must NOT earn less when Bob exploits");
        assertLe(aliceHarm, int256(100), "Alice must NOT be materially harmed by the exploit");
        assertLe(bobGain, int256(100), "Bob must NOT materially gain from the exploit");
    }

    /// @notice External-protocol-integration scenario: imagine an external protocol that
    ///         deposits its users' funds into our vault and builds tooling to optimize
    ///         their yield by automatically sandwiching every harvest. Under
    ///         min(deposited, assets), the sandwich gives no advantage — the integrator
    ///         cannot extract value from honest users regardless of TVL share.
    function test_sandwichAttack_60day_externalProtocolIntegration_noAdvantage() public {
        uint256 ALICE_DEPOSIT = 350_000e6; // honest direct depositors (35%)
        uint256 BOB_DEPOSIT = 650_000e6; // external protocol's users (65%)
        // 7% APY of 1M total / 365 ≈ 191.780821 USDC/day
        uint256 DAILY_YIELD = 191_780_821;

        // --- Scenario 1: External protocol auto-sandwiches every harvest for its users ---
        emit log_string("=== EXPLOIT: External protocol ($650k) sandwiches honest pool ($350k) for 60 days ===");
        (int256 exploitAlicePnL, int256 exploitBobPnL) =
            _runSimulation(ALICE_DEPOSIT, BOB_DEPOSIT, DAILY_YIELD, 60, true, 5);

        emit log_named_int("[EXPLOIT] Alice (honest pool) final PnL", exploitAlicePnL);
        emit log_named_int("[EXPLOIT] Bob (external protocol) final PnL", exploitBobPnL);

        // --- Reset state for the baseline run ---
        setUp();

        // --- Scenario 2: Baseline — external protocol just holds, no sandwich tooling ---
        emit log_string("=== BASELINE: Both hold passively for 60 days ===");
        (int256 baselineAlicePnL, int256 baselineBobPnL) =
            _runSimulation(ALICE_DEPOSIT, BOB_DEPOSIT, DAILY_YIELD, 60, false, 5);

        emit log_named_int("[BASELINE] Alice (honest pool) final PnL", baselineAlicePnL);
        emit log_named_int("[BASELINE] Bob (external protocol) final PnL", baselineBobPnL);

        // --- Compare exploit vs baseline ---
        int256 aliceHarm = baselineAlicePnL - exploitAlicePnL;
        int256 bobGain = exploitBobPnL - baselineBobPnL;

        emit log_named_int("Honest-pool harm from exploit (baseline - exploit)", aliceHarm);
        emit log_named_int("External-protocol gain from exploit (exploit - baseline)", bobGain);

        // Under min(deposited, assets), yield is invisible to share price — sandwich gives no advantage.
        // Tolerance of 100 accounts for ~0.5 wei of Synthetix streaming rounding per daily harvest (60 cycles).
        assertApproxEqAbs(exploitBobPnL, baselineBobPnL, 100, "External protocol must NOT earn more by sandwiching");
        assertApproxEqAbs(exploitAlicePnL, baselineAlicePnL, 100, "Honest pool must NOT earn less when sandwiched");
        assertLe(aliceHarm, int256(100), "Honest pool must NOT be materially harmed by the exploit");
        assertLe(bobGain, int256(100), "External protocol must NOT materially gain from the exploit");
    }
}
