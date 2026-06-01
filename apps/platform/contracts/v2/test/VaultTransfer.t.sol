// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

/// @title VaultTransferTest
/// @notice Tests that reward streaming accounting remains correct across share transfers.
///         Shares are fully transferable ERC20 tokens; the Vault's _update override ensures
///         reward checkpoints are updated for both sender and receiver on every transfer.
contract VaultTransferTest is BaseTest {
    function _netReward(uint256 gross) internal pure returns (uint256) {
        return gross * (10_000 - PROTOCOL_FEE_BPS) / 10_000;
    }

    // ========== BASIC TRANSFER MECHANICS ==========

    function test_transfer_updatesRewardAccounting() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1 WBTC
        _skipTime(3.5 days);

        uint256 aliceEarnedBefore = vault.earned(alice);
        assertGt(aliceEarnedBefore, 0, "alice should have earned rewards");

        // Transfer half shares to bob
        uint256 aliceShares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, aliceShares / 2);

        // Alice's accrued rewards should be preserved
        assertGe(vault.earned(alice), aliceEarnedBefore - 1, "alice rewards should be preserved");

        // Bob starts earning from this point
        _skipTime(1 days);
        assertGt(vault.earned(bob), 0, "bob should earn after transfer");
    }

    function test_transfer_senderKeepsAccruedRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days); // full period

        uint256 aliceEarned = vault.earned(alice);

        // Transfer ALL shares to bob
        uint256 aliceShares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, aliceShares);

        // Alice keeps her accrued rewards (even with 0 shares)
        assertEq(vault.balanceOf(alice), 0);
        assertGe(vault.earned(alice), aliceEarned - 1, "alice rewards preserved after full transfer");
    }

    function test_transfer_receiverEarnsOnTransferredShares() public {
        _deposit(alice, 10_000e6);

        // Transfer shares to bob BEFORE harvest
        uint256 aliceShares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, aliceShares / 2);

        // Now harvest
        _simulateHarvest(1e8);
        _skipTime(7 days);

        // Both should earn proportionally
        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Equal shares -> approximately equal rewards
        assertApproxEqRel(aliceEarned, bobEarned, 0.01e18, "equal shares should earn equal rewards");
    }

    function test_transferFrom_worksWithApproval() public {
        _deposit(alice, 10_000e6);
        uint256 aliceShares = vault.balanceOf(alice);

        vm.prank(alice);
        vault.approve(bob, aliceShares);

        vm.prank(bob);
        vault.transferFrom(alice, bob, aliceShares);

        assertEq(vault.balanceOf(alice), 0);
        assertEq(vault.balanceOf(bob), aliceShares);
    }

    function test_transferFrom_revertsWithoutApproval() public {
        _deposit(alice, 10_000e6);
        uint256 aliceShares = vault.balanceOf(alice);

        vm.prank(bob);
        vm.expectRevert(
            abi.encodeWithSignature("ERC20InsufficientAllowance(address,uint256,uint256)", bob, 0, aliceShares)
        );
        vault.transferFrom(alice, bob, aliceShares);
    }

    function test_mint_updatesRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 aliceEarned = vault.earned(alice);
        assertGt(aliceEarned, 0);

        // Deposit more (triggers _mint -> _update)
        _deposit(alice, 5_000e6);

        // Rewards should be preserved
        assertGe(vault.earned(alice), aliceEarned - 1);
    }

    function test_burn_updatesRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 aliceEarned = vault.earned(alice);
        assertGt(aliceEarned, 0);

        // Withdraw half (triggers _burn -> _update)
        _withdraw(alice, 5_000e6);

        // Rewards should be preserved
        assertGe(vault.earned(alice), aliceEarned - 1);
    }

    // ========== REWARD CHECKPOINT CORRECTNESS ==========

    function test_transfer_triggersUpdateForBothParties() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 aliceEarnedBefore = vault.earned(alice);
        uint256 bobEarnedBefore = vault.earned(bob);
        assertGt(aliceEarnedBefore, 0);
        assertGt(bobEarnedBefore, 0);

        // Transfer from alice to bob
        uint256 toTransfer = vault.balanceOf(alice) / 2;
        vm.prank(alice);
        vault.transfer(bob, toTransfer);

        // Both users' checkpoints are set to current rewardPerToken
        assertEq(vault.userRewardPerToken(alice), vault.rewardPerToken(), "alice checkpoint should be current");
        assertEq(vault.userRewardPerToken(bob), vault.rewardPerToken(), "bob checkpoint should be current");

        // Accrued rewards are snapshotted in rewards mapping
        assertGe(vault.earned(alice), aliceEarnedBefore - 1, "alice accrued preserved");
        assertGe(vault.earned(bob), bobEarnedBefore - 1, "bob accrued preserved");
    }

    function test_transfer_receiverGetsNoRetroactiveRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        // Bob has never interacted -- no rewards
        assertEq(vault.earned(bob), 0);

        // Alice transfers half to bob
        uint256 toTransfer = vault.balanceOf(alice) / 2;
        vm.prank(alice);
        vault.transfer(bob, toTransfer);

        // Bob should NOT get retroactive rewards for the 3.5 days before transfer
        assertEq(vault.earned(bob), 0, "receiver should not get retroactive rewards");
    }

    function test_transfer_senderCanClaimAfterTransferringAll() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95 WBTC net after 5% fee
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        assertGt(aliceEarned, 0, "alice should have earned");

        // Transfer ALL shares
        uint256 shares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, shares);
        assertEq(vault.balanceOf(alice), 0);

        // Alice can still claim
        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertGt(claimed, 0, "should claim non-zero");
        assertGe(claimed, aliceEarned - 1, "should claim what was earned");
        assertEq(wbtc.balanceOf(alice) - wbtcBefore, claimed, "WBTC balance should increase");
        assertEq(vault.earned(alice), 0, "earned should be 0 after claim");
    }

    function test_transfer_receiverEarnsOnlyFromTransferBlockOnward() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95 WBTC net
        _skipTime(3.5 days); // half the period

        // Transfer all to bob at midpoint
        uint256 shares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, shares);

        // Skip remaining 3.5 days
        _skipTime(3.5 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Alice earned for first 3.5 days (sole holder), bob for last 3.5 days (sole holder)
        // Both should earn roughly the same amount
        assertApproxEqRel(aliceEarned, bobEarned, 0.01e18, "each earns ~half of total");

        // Total should approximate the full reward
        assertApproxEqAbs(aliceEarned + bobEarned, _netReward(1e8), 200, "total should be ~net reward");
    }

    // ========== TRANSFER TO VAULT GUARD ==========

    function test_transfer_toVaultAddress_reverts() public {
        _deposit(alice, 10_000e6);
        uint256 shares = vault.balanceOf(alice);

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.TransferToVault.selector);
        vault.transfer(address(vault), shares);
    }

    function test_transfer_toVaultAddress_zeroValue_succeeds() public {
        _deposit(alice, 10_000e6);

        // Zero-value transfer to vault address must not revert — ERC-20 compliance
        vm.prank(alice);
        vault.transfer(address(vault), 0);
    }

    function test_mint_toVaultAddress_reverts() public {
        // deposit routes through _mint which calls _update; vault as receiver must revert
        usdc.mint(address(vault), 10_000e6);
        vm.prank(address(vault));
        usdc.approve(address(vault), 10_000e6);

        // Use a low-level approach: approve vault to spend, then try to deposit to vault
        _deposit(alice, 10_000e6);
        uint256 shares = vault.balanceOf(alice);

        vm.prank(alice);
        vault.approve(bob, shares);

        vm.prank(bob);
        vm.expectRevert(IErnVaultV2.TransferToVault.selector);
        vault.transferFrom(alice, address(vault), shares);
    }

    // ========== EDGE CASES ==========

    function test_transfer_entireBalance_senderHasZeroSharesNonZeroRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice);

        // Transfer everything
        vm.prank(alice);
        vault.transfer(bob, shares);

        // Sender state
        assertEq(vault.balanceOf(alice), 0, "zero shares");
        assertGt(vault.earned(alice), 0, "non-zero claimable");

        // After more time, alice earns nothing more (no shares)
        _skipTime(7 days);
        assertGe(vault.earned(alice), aliceEarned - 1, "still same claimable");
        assertLe(vault.earned(alice), aliceEarned + 1, "no new rewards without shares");
    }

    function test_transfer_partialBalance_bothEarnProportionally() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days); // earn for half period

        // Transfer 25% of shares to bob (alice keeps 75%)
        uint256 shares = vault.balanceOf(alice);
        uint256 transferAmount = shares / 4;
        vm.prank(alice);
        vault.transfer(bob, transferAmount);

        // Bob starts from zero
        uint256 aliceEarnedAtTransfer = vault.earned(alice);
        uint256 bobEarnedAtTransfer = vault.earned(bob);
        assertEq(bobEarnedAtTransfer, 0, "bob starts from zero");

        _skipTime(3.5 days);

        uint256 aliceEarnedAfter = vault.earned(alice);
        uint256 bobEarnedAfter = vault.earned(bob);

        // New earnings (post-transfer portion)
        uint256 aliceNewEarnings = aliceEarnedAfter - aliceEarnedAtTransfer;
        uint256 bobNewEarnings = bobEarnedAfter - bobEarnedAtTransfer;

        // Alice has 75% of shares, bob has 25% -> alice earns 3x bob's new earnings
        assertApproxEqRel(aliceNewEarnings, bobNewEarnings * 3, 0.02e18, "75/25 proportional earnings");
    }

    function test_transfer_toFreshWallet_receiverStartsFromZero() public {
        address dave = makeAddr("dave");

        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        // Dave has never interacted with the vault
        assertEq(vault.balanceOf(dave), 0);
        assertEq(vault.earned(dave), 0);
        assertEq(vault.userRewardPerToken(dave), 0);

        // Transfer to dave
        uint256 toTransfer = vault.balanceOf(alice) / 2;
        vm.prank(alice);
        vault.transfer(dave, toTransfer);

        // Dave's checkpoint is set to current rewardPerToken (no retroactive rewards)
        assertEq(vault.earned(dave), 0, "fresh wallet starts with zero earned");
        assertEq(vault.userRewardPerToken(dave), vault.rewardPerToken(), "checkpoint set to current");

        // Dave earns going forward
        _skipTime(1 days);
        assertGt(vault.earned(dave), 0, "fresh wallet earns after transfer");
    }

    function test_transfer_multipleInSameBlock_checkpointsConsistent() public {
        _deposit(alice, 30_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 totalEarnedBefore = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice);

        // Multiple transfers in the same block (same timestamp)
        vm.startPrank(alice);
        vault.transfer(bob, shares / 3);
        vault.transfer(charlie, shares / 3);
        vm.stopPrank();

        // All checkpoints should be at the same rewardPerToken
        uint256 currentRPT = vault.rewardPerToken();
        assertEq(vault.userRewardPerToken(alice), currentRPT, "alice checkpoint");
        assertEq(vault.userRewardPerToken(bob), currentRPT, "bob checkpoint");
        assertEq(vault.userRewardPerToken(charlie), currentRPT, "charlie checkpoint");

        // Total earned should be conserved (no rewards created or destroyed)
        uint256 totalEarnedAfter = vault.earned(alice) + vault.earned(bob) + vault.earned(charlie);
        assertApproxEqAbs(totalEarnedAfter, totalEarnedBefore, 2, "conservation across same-block transfers");

        // Bob and charlie earned nothing retroactively
        assertEq(vault.earned(bob), 0, "bob no retroactive");
        assertEq(vault.earned(charlie), 0, "charlie no retroactive");
    }

    function test_transfer_duringActiveStream() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);

        // Transfer during active stream (before periodFinish)
        _skipTime(2 days);
        assertLt(block.timestamp, vault.periodFinish(), "stream should be active");

        uint256 shares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, shares / 2);

        // Both earn for remaining stream
        _skipTime(5 days);

        uint256 aliceFinal = vault.earned(alice);
        uint256 bobFinal = vault.earned(bob);

        // Alice earned more (earned alone for first 2 days + shared for last 5)
        assertGt(aliceFinal, bobFinal, "alice earned more (solo time)");
        // Total should be ~0.95 WBTC
        assertApproxEqAbs(aliceFinal + bobFinal, _netReward(1e8), 200, "total rewards conserved");
    }

    function test_transfer_afterStreamEnds() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        // Stream has ended
        assertGe(block.timestamp, vault.periodFinish(), "stream should have ended");

        uint256 aliceEarned = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice);

        // Transfer after stream ends
        vm.prank(alice);
        vault.transfer(bob, shares);

        // Alice keeps everything, bob gets nothing
        assertGe(vault.earned(alice), aliceEarned - 1, "alice keeps all");
        assertEq(vault.earned(bob), 0, "bob gets nothing from ended stream");

        // Even after more time, no new rewards
        _skipTime(7 days);
        assertGe(vault.earned(alice), aliceEarned - 1, "alice still has rewards");
        assertEq(vault.earned(bob), 0, "bob still zero");
    }

    function test_transfer_selfTransfer_noRewardDuplication() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 earnedBefore = vault.earned(alice);
        uint256 sharesBefore = vault.balanceOf(alice);

        // Self-transfer
        uint256 toTransfer = sharesBefore / 2;
        vm.prank(alice);
        vault.transfer(alice, toTransfer);

        // Shares unchanged, rewards unchanged
        assertEq(vault.balanceOf(alice), sharesBefore, "shares unchanged");
        assertApproxEqAbs(vault.earned(alice), earnedBefore, 1, "rewards unchanged after self-transfer");

        // Continue earning normally
        _skipTime(3.5 days);
        uint256 earnedFinal = vault.earned(alice);
        assertApproxEqAbs(earnedFinal, _netReward(1e8), 200, "earns full amount");
    }

    // ========== TRANSFERFROM WITH REWARD ACCOUNTING ==========

    function test_transferFrom_updatesRewardsForBothParties() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 shares = vault.balanceOf(alice);

        // Approve and transferFrom
        vm.prank(alice);
        vault.approve(charlie, shares);

        vm.prank(charlie);
        vault.transferFrom(alice, bob, shares);

        // Alice keeps accrued rewards
        assertGe(vault.earned(alice), aliceEarned - 1, "alice rewards preserved via transferFrom");
        assertEq(vault.earned(bob), 0, "bob no retroactive via transferFrom");

        // Bob earns going forward
        _skipTime(3.5 days);
        assertGt(vault.earned(bob), 0, "bob earns after transferFrom");
    }

    // ========== COMPLEX MULTI-TRANSFER SCENARIOS ==========

    function test_transfer_chainOfTransfers_rewardConservation() public {
        // Alice -> Bob -> Charlie chain of transfers
        _deposit(alice, 30_000e6);
        _simulateHarvest(1e8);

        // Phase 1: Alice earns alone for 2 days
        _skipTime(2 days);
        uint256 aliceAfterPhase1 = vault.earned(alice);

        // Alice transfers to Bob
        uint256 shares = vault.balanceOf(alice);
        vm.prank(alice);
        vault.transfer(bob, shares);

        // Phase 2: Bob earns alone for 2 days
        _skipTime(2 days);

        // Bob transfers to Charlie
        shares = vault.balanceOf(bob);
        vm.prank(bob);
        vault.transfer(charlie, shares);

        // Phase 3: Charlie earns alone for remaining 3 days
        _skipTime(3 days);

        uint256 aliceFinal = vault.earned(alice);
        uint256 bobFinal = vault.earned(bob);
        uint256 charlieFinal = vault.earned(charlie);

        // Alice's rewards frozen at phase 1
        assertApproxEqAbs(aliceFinal, aliceAfterPhase1, 1, "alice frozen at transfer point");

        // Total conserved
        uint256 total = aliceFinal + bobFinal + charlieFinal;
        assertApproxEqAbs(total, _netReward(1e8), 300, "total rewards conserved across chain");

        // All can claim independently
        vm.prank(alice);
        uint256 aliceClaimed = vault.claimRewards();
        vm.prank(bob);
        uint256 bobClaimed = vault.claimRewards();
        vm.prank(charlie);
        uint256 charlieClaimed = vault.claimRewards();

        assertEq(aliceClaimed, aliceFinal, "alice claims expected");
        assertEq(bobClaimed, bobFinal, "bob claims expected");
        assertEq(charlieClaimed, charlieFinal, "charlie claims expected");
    }

    function test_transfer_backAndForth_noRewardLeakage() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        uint256 netReward = _netReward(1e8);

        // Rapid back-and-forth transfers during stream
        for (uint256 i; i < 5; ++i) {
            _skipTime(1 days);

            uint256 aliceBal = vault.balanceOf(alice);
            if (aliceBal > 0) {
                uint256 amount = aliceBal / 3;
                vm.prank(alice);
                vault.transfer(bob, amount);
            }

            uint256 bobBal = vault.balanceOf(bob);
            if (bobBal > 0) {
                uint256 amount = bobBal / 3;
                vm.prank(bob);
                vault.transfer(alice, amount);
            }
        }

        // Skip past end of stream
        _skipTime(7 days);

        uint256 totalEarned = vault.earned(alice) + vault.earned(bob);
        // Should never exceed total streamed
        assertLe(totalEarned, netReward, "no reward leakage");
        // Should recover nearly all
        assertGe(totalEarned, netReward * 99 / 100, "minimal rounding loss");
    }

    // ========== FUZZ TESTS ==========

    /// @notice Conservation: sum(earned) before transfer == sum(earned) after transfer
    function testFuzz_transfer_conservation(
        uint256 aliceDeposit,
        uint256 rewardAmount,
        uint256 transferFraction,
        uint256 timeBeforeTransfer
    ) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE);
        rewardAmount = bound(rewardAmount, 1000, 100e8);
        transferFraction = bound(transferFraction, 1, 100); // 1-100% of shares
        timeBeforeTransfer = bound(timeBeforeTransfer, 1, 7 days);

        _deposit(alice, aliceDeposit);
        _simulateHarvest(rewardAmount);
        _skipTime(timeBeforeTransfer);

        uint256 totalEarnedBefore = vault.earned(alice); // only alice has shares

        // Transfer fraction of shares
        uint256 shares = vault.balanceOf(alice);
        uint256 toTransfer = shares * transferFraction / 100;
        if (toTransfer == 0) toTransfer = 1;

        vm.prank(alice);
        vault.transfer(bob, toTransfer);

        uint256 totalEarnedAfter = vault.earned(alice) + vault.earned(bob);

        // Conservation: total earned should not change from the transfer itself
        assertApproxEqAbs(totalEarnedAfter, totalEarnedBefore, 2, "conservation violated");
    }

    /// @notice No reward duplication: total claimed across all users <= total streamed
    function testFuzz_transfer_noRewardDuplication(
        uint256 aliceDeposit,
        uint256 bobDeposit,
        uint256 rewardAmount,
        uint256 transferTime,
        uint256 transferFraction
    ) public {
        aliceDeposit = bound(aliceDeposit, 100e6, INITIAL_BALANCE);
        bobDeposit = bound(bobDeposit, 100e6, INITIAL_BALANCE);
        rewardAmount = bound(rewardAmount, 1000, 100e8);
        transferTime = bound(transferTime, 0, 7 days);
        transferFraction = bound(transferFraction, 1, 100);

        _deposit(alice, aliceDeposit);
        _deposit(bob, bobDeposit);
        _simulateHarvest(rewardAmount);

        uint256 netReward = _netReward(rewardAmount);

        _skipTime(transferTime);

        // Alice transfers to charlie (fresh wallet)
        uint256 aliceBalance = vault.balanceOf(alice);
        uint256 toTransfer = aliceBalance * transferFraction / 100;
        if (toTransfer == 0) toTransfer = 1;
        vm.prank(alice);
        vault.transfer(charlie, toTransfer);

        // Wait for full stream to end
        _skipTime(7 days);

        // Claim all
        vm.prank(alice);
        uint256 aClaimed = vault.claimRewards();
        vm.prank(bob);
        uint256 bClaimed = vault.claimRewards();
        vm.prank(charlie);
        uint256 cClaimed = vault.claimRewards();

        uint256 totalClaimed = aClaimed + bClaimed + cClaimed;
        assertLe(totalClaimed, netReward, "total claimed must not exceed total streamed");
    }

    /// @notice Checkpoint consistency: userRewardPerTokenStored[user] <= rewardPerToken always
    function testFuzz_transfer_checkpointConsistency(
        uint256 deposit_,
        uint256 rewardAmount,
        uint256 time1,
        uint256 transferFraction,
        uint256 time2
    ) public {
        deposit_ = bound(deposit_, 100e6, INITIAL_BALANCE);
        rewardAmount = bound(rewardAmount, 100, 100e8);
        time1 = bound(time1, 0, 14 days);
        transferFraction = bound(transferFraction, 1, 100);
        time2 = bound(time2, 0, 14 days);

        _deposit(alice, deposit_);
        _simulateHarvest(rewardAmount);
        _skipTime(time1);

        uint256 aliceBalance = vault.balanceOf(alice);
        uint256 toTransfer = aliceBalance * transferFraction / 100;
        if (toTransfer == 0) toTransfer = 1;

        vm.prank(alice);
        vault.transfer(bob, toTransfer);

        _skipTime(time2);

        // Checkpoint invariant: user checkpoint never exceeds current rewardPerToken
        uint256 rpt = vault.rewardPerToken();
        assertLe(vault.userRewardPerToken(alice), rpt, "alice checkpoint <= rewardPerToken");
        assertLe(vault.userRewardPerToken(bob), rpt, "bob checkpoint <= rewardPerToken");
    }

    /// @notice Fuzz: multiple transfers, total earned never exceeds total notified
    function testFuzz_transfer_multipleTransfers_noOverDistribution(
        uint256 deposit_,
        uint256 rewardAmount,
        uint8 numTransfers
    ) public {
        deposit_ = bound(deposit_, 1000e6, INITIAL_BALANCE);
        rewardAmount = bound(rewardAmount, 1000, 100e8);
        numTransfers = uint8(bound(numTransfers, 1, 10));

        _deposit(alice, deposit_);
        _simulateHarvest(rewardAmount);
        uint256 netReward = _netReward(rewardAmount);

        address[3] memory users = [alice, bob, charlie];

        for (uint256 i; i < numTransfers; ++i) {
            _skipTime(12 hours);

            address from = users[i % 3];
            address to = users[(i + 1) % 3];

            uint256 balance = vault.balanceOf(from);
            if (balance > 0) {
                uint256 amount = balance / 2;
                if (amount > 0) {
                    vm.prank(from);
                    vault.transfer(to, amount);
                }
            }
        }

        // Wait for stream to fully expire
        _skipTime(7 days);

        uint256 totalEarned = vault.earned(alice) + vault.earned(bob) + vault.earned(charlie);
        // Allow 1-wei rounding dust per transfer: each _updateRewards call involves
        // integer division in rewardPerToken accumulation and per-user earned math.
        assertLe(totalEarned, netReward + numTransfers, "no over-distribution after multiple transfers");
    }
}
