// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @title VaultFinancialFuzzTest
/// @notice Fuzz tests for vault-level financial logic required by ERN-362.
///         Covers: withdrawal value bounds, allocation split conservation,
///         random deposit/withdraw/claim sequences, and anti-frontrunning.
contract VaultFinancialFuzzTest is BaseTest {
    function _netReward(uint256 gross) internal pure returns (uint256) {
        return gross * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
    }

    // ========== WITHDRAWAL: NO VALUE CREATION ==========

    /// @notice A single user who deposits and immediately withdraws gets back <= their deposit
    function testFuzz_withdraw_noValueCreation_immediate(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);

        uint256 shares = _deposit(alice, depositAmount);
        uint256 assets = _redeem(alice, shares);

        assertLe(assets, depositAmount, "immediate redeem should not create value");
    }

    /// @notice A user who deposits, waits, and withdraws gets back <= deposit (no yield harvested)
    function testFuzz_withdraw_noValueCreation_afterTime(uint256 depositAmount, uint256 timeElapsed) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);
        timeElapsed = bound(timeElapsed, 0, 30 days);

        uint256 shares = _deposit(alice, depositAmount);
        _skipTime(timeElapsed);

        // Without any harvest, user should never get back more than deposited
        uint256 assets = _redeem(alice, shares);
        assertLe(assets, depositAmount, "redeem without harvest should not create value");
    }

    /// @notice Multi-user: sum of all withdrawals <= sum of all deposits (no yield harvested)
    function testFuzz_withdraw_noValueCreation_multiUser(
        uint256 aliceAmount,
        uint256 bobAmount,
        uint256 charlieAmount,
        uint256 time1,
        uint256 time2
    ) public {
        aliceAmount = bound(aliceAmount, 1e6, INITIAL_BALANCE / 3);
        bobAmount = bound(bobAmount, 1e6, INITIAL_BALANCE / 3);
        charlieAmount = bound(charlieAmount, 1e6, INITIAL_BALANCE / 3);
        time1 = bound(time1, 0, 7 days);
        time2 = bound(time2, 0, 7 days);

        _deposit(alice, aliceAmount);
        _skipTime(time1);
        _deposit(bob, bobAmount);
        _deposit(charlie, charlieAmount);
        _skipTime(time2);

        uint256 totalDeposited = aliceAmount + bobAmount + charlieAmount;

        // Everyone redeems
        uint256 totalWithdrawn;
        totalWithdrawn += _redeem(alice, vault.balanceOf(alice));
        totalWithdrawn += _redeem(bob, vault.balanceOf(bob));
        totalWithdrawn += _redeem(charlie, vault.balanceOf(charlie));

        assertLe(totalWithdrawn, totalDeposited, "multi-user withdrawals should not create value");
    }

    /// @notice After harvest, user gets back at most deposit + their proportional share of yield
    function testFuzz_withdraw_boundedByDepositPlusYield(
        uint256 depositAmount,
        uint256 yieldAmount,
        uint256 timeAfterHarvest
    ) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);
        yieldAmount = bound(yieldAmount, 1e4, 1e12);
        timeAfterHarvest = bound(timeAfterHarvest, 0, 14 days);

        uint256 shares = _deposit(alice, depositAmount);
        _simulateHarvest(yieldAmount);
        _skipTime(timeAfterHarvest);

        // Redeem
        uint256 assets = _redeem(alice, shares);

        // Underlying assets: user gets back at most what was deposited
        // (yield goes to reward token, not underlying)
        assertLe(assets, depositAmount, "redeem should return at most deposited underlying");
    }

    // ========== ALLOCATION SPLITS: NO FUNDS LOST TO ROUNDING ==========

    /// @notice Deposited amounts across providers always sum to total deposit
    function testFuzz_allocation_sumsToTotalDeposit(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);

        _deposit(alice, depositAmount);

        uint256 totalInProviders = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalInProviders, depositAmount, "allocation split: funds lost to rounding");
    }

    /// @notice Multiple deposits: providers always hold exactly the sum of all deposits
    function testFuzz_allocation_multipleDeposits(uint256 amount1, uint256 amount2, uint256 amount3) public {
        amount1 = bound(amount1, 1e6, INITIAL_BALANCE / 3);
        amount2 = bound(amount2, 1e6, INITIAL_BALANCE / 3);
        amount3 = bound(amount3, 1e6, INITIAL_BALANCE / 3);

        _deposit(alice, amount1);
        _deposit(bob, amount2);
        _deposit(charlie, amount3);

        uint256 totalDeposited = amount1 + amount2 + amount3;
        uint256 totalInProviders = providerA.totalDeposited() + providerB.totalDeposited();
        assertEq(totalInProviders, totalDeposited, "allocation: provider sum != total deposited");
    }

    /// @notice After deposit + partial withdrawal, providers still hold correct amount
    function testFuzz_allocation_afterPartialWithdrawal(uint256 depositAmount, uint256 withdrawFraction) public {
        depositAmount = bound(depositAmount, 10e6, INITIAL_BALANCE);
        withdrawFraction = bound(withdrawFraction, 1, 99);

        _deposit(alice, depositAmount);
        uint256 withdrawAmount = depositAmount * withdrawFraction / 100;
        if (withdrawAmount == 0) withdrawAmount = 1e6;
        if (withdrawAmount >= depositAmount) withdrawAmount = depositAmount - 1e6;

        _withdraw(alice, withdrawAmount);

        uint256 totalInProviders = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 expectedRemaining = depositAmount - withdrawAmount;

        // Allow 1 wei per provider for rounding dust in proportional withdrawal
        assertApproxEqAbs(totalInProviders, expectedRemaining, 2, "allocation: provider sum != expected remaining");
    }

    /// @notice Allocation ratios are respected within rounding tolerance
    function testFuzz_allocation_respectsTargetRatios(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 100e6, INITIAL_BALANCE);

        _deposit(alice, depositAmount);

        uint256 providerADeposited = providerA.totalDeposited();
        uint256 expectedA = depositAmount * 6000 / 10_000;

        // Dust goes to last provider, so providerA should be exact and providerB gets remainder
        assertEq(providerADeposited, expectedA, "providerA should match 60% target exactly");

        uint256 providerBDeposited = providerB.totalDeposited();
        assertEq(providerBDeposited, depositAmount - expectedA, "providerB should get remainder");
    }

    // ========== RANDOM DEPOSIT/WITHDRAW/CLAIM SEQUENCES ==========

    /// @notice Random deposit/withdraw/claim: total distributed <= total notified
    function testFuzz_sequence_totalDistributedBounded(
        uint256 deposit1,
        uint256 deposit2,
        uint256 yieldAmount,
        uint256 withdrawFrac,
        uint256 time1,
        uint256 time2,
        uint256 time3
    ) public {
        deposit1 = bound(deposit1, 1e6, INITIAL_BALANCE / 2);
        deposit2 = bound(deposit2, 1e6, INITIAL_BALANCE / 2);
        yieldAmount = bound(yieldAmount, 1e4, 1e12);
        withdrawFrac = bound(withdrawFrac, 1, 100);
        time1 = bound(time1, 0, 7 days);
        time2 = bound(time2, 0, 7 days);
        time3 = bound(time3, 0, 7 days);

        // Alice deposits
        _deposit(alice, deposit1);
        _skipTime(time1);

        // Harvest
        _simulateHarvest(yieldAmount);
        uint256 netReward = _netReward(yieldAmount); // MockSwapRouter is 1:1

        // Bob deposits
        _deposit(bob, deposit2);
        _skipTime(time2);

        // Alice partially withdraws with claim
        uint256 aliceClaimedOnRedeem;
        uint256 aliceBalance = vault.balanceOf(alice);
        uint256 toRedeem = aliceBalance * withdrawFrac / 100;
        if (toRedeem > 0) {
            uint256 rewardBefore = wbtc.balanceOf(alice);
            _redeemWithOpts(alice, toRedeem, true);
            aliceClaimedOnRedeem = wbtc.balanceOf(alice) - rewardBefore;
        }

        _skipTime(time3);

        // Everyone claims
        vm.prank(alice);
        uint256 aliceClaimed = vault.claimRewards();
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();

        uint256 totalDistributed =
            aliceClaimedOnRedeem + aliceClaimed + bobClaimed + vault.earned(alice) + vault.earned(bob);
        // +1 tolerance: _netReward helper can underestimate actual net by 1 due to floor-division
        assertLe(totalDistributed, netReward + 1, "sequence: total distributed > notified");
    }

    /// @notice Three users, two harvests, random timing: rewards conserved
    function testFuzz_sequence_threeUsersDoubleHarvest(
        uint256 aliceAmt,
        uint256 bobAmt,
        uint256 charlieAmt,
        uint256 yield1,
        uint256 yield2,
        uint256 t1,
        uint256 t2,
        uint256 t3
    ) public {
        aliceAmt = bound(aliceAmt, 1e6, INITIAL_BALANCE / 3);
        bobAmt = bound(bobAmt, 1e6, INITIAL_BALANCE / 3);
        charlieAmt = bound(charlieAmt, 1e6, INITIAL_BALANCE / 3);
        yield1 = bound(yield1, 1e4, 1e10);
        yield2 = bound(yield2, 1e4, 1e10);
        t1 = bound(t1, 1, 7 days);
        t2 = bound(t2, 1, 7 days);
        t3 = bound(t3, 1, 7 days);

        _deposit(alice, aliceAmt);
        _deposit(bob, bobAmt);
        _skipTime(t1);

        _simulateHarvest(yield1);
        uint256 totalNet = _netReward(yield1);

        _deposit(charlie, charlieAmt);
        _skipTime(t2);

        _simulateHarvest(yield2);
        totalNet += _netReward(yield2);

        _skipTime(t3);

        // Everyone claims
        uint256 totalClaimed;
        vm.prank(alice);
        totalClaimed += vault.claimRewards();
        vm.prank(bob);
        totalClaimed += vault.claimRewards();
        vm.prank(charlie);
        totalClaimed += vault.claimRewards();

        uint256 totalEarned = vault.earned(alice) + vault.earned(bob) + vault.earned(charlie);
        // Allow 1 wei per harvest for rounding between _netReward helper and Math.mulDiv in vault
        assertLe(totalClaimed + totalEarned, totalNet + 2, "3-user double harvest: over-distribution");
    }

    // ========== ANTI-FRONTRUNNING ==========

    /// @notice A user who deposits right before harvest and withdraws immediately after
    ///         should earn negligible rewards compared to a user who held the entire time.
    function testFuzz_antiFrontrunning_depositBeforeHarvest(
        uint256 honestDeposit,
        uint256 frontrunnerDeposit,
        uint256 yieldAmount
    ) public {
        honestDeposit = bound(honestDeposit, 1e6, INITIAL_BALANCE / 2);
        frontrunnerDeposit = bound(frontrunnerDeposit, 1e6, INITIAL_BALANCE / 2);
        yieldAmount = bound(yieldAmount, 1e4, 1e10);

        // Alice (honest) deposits early
        _deposit(alice, honestDeposit);
        _skipTime(1 days);

        // Bob (frontrunner) deposits right before harvest
        _deposit(bob, frontrunnerDeposit);

        // Harvest happens
        _simulateHarvest(yieldAmount);

        // Bob immediately withdraws
        uint256 bobShares = vault.balanceOf(bob);
        _redeem(bob, bobShares);

        // Bob's earned rewards should be ~0 (stream just started, near-zero elapsed)
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();
        uint256 bobTotal = bobClaimed + vault.earned(bob);

        // After 7 days, alice claims
        _skipTime(7 days);
        uint256 aliceEarned = vault.earned(alice);

        // Frontrunner should earn negligible amount (< 0.1% of total rewards)
        uint256 netReward = _netReward(yieldAmount);
        if (netReward > 1000) {
            assertLe(bobTotal, netReward / 1000, "frontrunner earned too much");
        }

        // Honest holder should earn the bulk
        assertGt(aliceEarned, netReward * 90 / 100, "honest holder should earn >90% of rewards");
    }

    /// @notice No single user can extract more rewards than rewardRate * timeHeld * (shares / totalSupply)
    ///         with a generous tolerance for rounding.
    function testFuzz_antiFrontrunning_rewardBoundedByShareTime(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 yieldAmount,
        uint256 claimTime
    ) public {
        aliceDeposit = bound(aliceDeposit, 1e6, INITIAL_BALANCE / 2);
        bobDeposit = bound(bobDeposit, 1e6, INITIAL_BALANCE / 2);
        yieldAmount = bound(yieldAmount, 1e4, 1e10);
        claimTime = bound(claimTime, 1, 14 days);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);
        _simulateHarvest(yieldAmount);

        _skipTime(claimTime);

        uint256 aliceShares = vault.balanceOf(alice);
        uint256 totalSupply = vault.totalSupply();
        uint256 netReward = _netReward(yieldAmount);

        // Alice's theoretical maximum: her share proportion * elapsed fraction of stream
        uint256 effectiveTime = claimTime > REWARD_DURATION ? REWARD_DURATION : claimTime;
        uint256 maxAliceReward = Math.mulDiv(netReward, aliceShares, totalSupply);
        maxAliceReward = Math.mulDiv(maxAliceReward, effectiveTime, REWARD_DURATION);

        uint256 aliceEarned = vault.earned(alice);

        // Allow 1% tolerance for rounding, plus 1 unit absolute
        assertLe(aliceEarned, maxAliceReward + maxAliceReward / 100 + 1, "user earned more than share-time bound");
    }

    // ========== ERC4626 ACCOUNTING ==========

    /// @notice convertToShares(convertToAssets(shares)) <= shares (no free shares) at Vault level
    function testFuzz_erc4626_roundtripNoFreeShares(uint256 depositAmount, uint256 shareFraction) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);
        shareFraction = bound(shareFraction, 1, 100);

        _deposit(alice, depositAmount);

        uint256 aliceShares = vault.balanceOf(alice);
        uint256 testShares = aliceShares * shareFraction / 100;
        if (testShares == 0) return;

        uint256 assets = vault.convertToAssets(testShares);
        uint256 sharesBack = vault.convertToShares(assets);

        assertLe(sharesBack, testShares, "ERC4626: free shares from roundtrip");
    }

    /// @notice previewDeposit and previewRedeem are internally consistent
    function testFuzz_erc4626_previewConsistency(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);

        // Seed vault
        _deposit(alice, 10_000e6);

        uint256 shares = vault.previewDeposit(depositAmount);
        if (shares == 0) return;

        uint256 assetsBack = vault.previewRedeem(shares);

        // Depositing X assets then redeeming the shares should return <= X
        assertLe(assetsBack, depositAmount, "ERC4626: preview redeem > preview deposit");
    }

    /// @notice previewWithdraw returns shares >= previewDeposit for same assets (favorable rounding)
    function testFuzz_erc4626_withdrawSharesCostMore(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, INITIAL_BALANCE);

        // Seed vault
        _deposit(alice, 10_000e6);

        uint256 depositShares = vault.previewDeposit(depositAmount);
        uint256 withdrawShares = vault.previewWithdraw(depositAmount);

        // Withdrawing X assets costs >= shares than depositing X assets mints
        // (rounding favors the protocol)
        assertGe(withdrawShares, depositShares, "ERC4626: withdraw cheaper than deposit");
    }
}
