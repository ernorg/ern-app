// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

contract VaultRewardsTest is BaseTest {
    // ========== HARVEST ACCESS CONTROL ==========

    function test_harvest_revertsForNonHarvester() public {
        _deposit(alice, 10_000e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(alice);
        vm.expectRevert(IErnVaultV2.NotHarvester.selector);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function test_harvest_revertsOnZeroMinRate() public {
        _deposit(alice, 10_000e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vm.expectRevert(IErnVaultV2.ZeroMinRate.selector);
        vault.harvest(providers, 0, address(swapRouter), "");
    }

    function test_harvest_revertsOnInvalidProvider() public {
        _deposit(alice, 10_000e6);

        address[] memory providers = new address[](1);
        providers[0] = makeAddr("invalidProvider");

        vm.prank(harvester);
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function test_harvest_revertsOnDuplicateProvider() public {
        _deposit(alice, 10_000e6);

        // Give providerA yield so the first harvest call succeeds before hitting the duplicate
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerA);

        vm.prank(harvester);
        vm.expectRevert(IErnVaultV2.DuplicateProvider.selector);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    // ========== HARVEST CORE ==========

    function test_harvest_singleProvider_callsProviderHarvestAndReceivesYield() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertEq(providerA.totalAssets(), providerA.totalDeposited(), "providerA yield should be harvested");
    }

    function test_harvest_triggersNotifyRewardWithCorrectAmount() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1e8 USDC yield → 1e8 WBTC (1:1 mock rate)

        assertGt(vault.rewardRate(), 0, "rewardRate should be set");
        assertGt(vault.periodFinish(), block.timestamp, "periodFinish should be in the future");

        _skipTime(1 days);
        assertGt(vault.earned(alice), 0, "stream should progress after harvest");
    }

    function test_harvest_multipleProviders_singleSwap() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 200e6);
        providerA.simulateYield(200e6);
        usdc.mint(address(providerB), 100e6);
        providerB.simulateYield(100e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        // totalYield = 300e6, swap 1:1 → 300e6 WBTC, fee = 5% of 300e6 = 15e6
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.Harvest(300e6, 300e6, 15e6, REWARD_DURATION);

        // minRate = 1e18 → require at least 1:1 rate (300e6 >= 300e6 * 1e18 / 1e18)
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertEq(providerA.totalAssets(), providerA.totalDeposited(), "providerA yield should be harvested");
        assertEq(providerB.totalAssets(), providerB.totalDeposited(), "providerB yield should be harvested");

        _skipTime(1 days);
        assertGt(vault.earned(alice), 0, "stream should progress after harvest");
    }

    function test_harvest_subsetProviders_leavesOthersUntouched() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 120e6);
        providerA.simulateYield(120e6);
        usdc.mint(address(providerB), 80e6);
        providerB.simulateYield(80e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertEq(providerA.totalAssets(), providerA.totalDeposited(), "providerA should be harvested");
        assertEq(providerB.totalAssets(), providerB.totalDeposited() + 80e6, "providerB should remain untouched");
    }

    function test_harvest_zeroYield_noopAtProvider() public {
        _deposit(alice, 10_000e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        assertEq(vault.rewardRate(), 0);
        assertEq(vault.periodFinish(), 0);
        assertEq(vault.earned(alice), 0);
    }

    function test_harvest_revertsOnSlippage() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        // Set a poor swap rate: 0.5:1 → 100e6 USDC → 50e6 WBTC
        swapRouter.setRate(0.5e18);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        // Yield = 100e6 USDC → 50e6 WBTC (0.5:1 rate). minRate = 1e18 → check: 50e6 >= 100e6 → revert
        vm.prank(harvester);
        vm.expectRevert(IErnVaultV2.HarvestSlippage.selector);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Reset rate for other tests
        swapRouter.setRate(1e18);
    }

    function test_harvest_emitsCorrectEvent() public {
        _deposit(alice, 10_000e6);

        usdc.mint(address(providerA), 500e6);
        providerA.simulateYield(500e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        // 500e6 yield → 500e6 WBTC, fee = 25e6 (5%)
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.Harvest(500e6, 500e6, 25e6, REWARD_DURATION);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    // ========== REWARD STREAMING ==========

    function test_reward_noRewardsInitially() public {
        _deposit(alice, 10_000e6);
        assertEq(vault.earned(alice), 0);
    }

    function test_reward_singleUserFullPeriod() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 1e8 yield → 1e8 WBTC → 0.95e8 net after 5% fee
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        // 95% of 1e8 = 0.95e8
        assertApproxEqAbs(earned, 0.95e8, 100, "should earn ~0.95 WBTC");
    }

    function test_reward_singleUserPartialPeriod() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days); // half period

        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 0.475e8, 100, "should earn ~half of streamed rewards");
    }

    function test_reward_twoUsersEqualShares() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        assertApproxEqAbs(aliceEarned, 0.475e8, 100, "alice gets half");
        assertApproxEqAbs(bobEarned, 0.475e8, 100, "bob gets half");
    }

    function test_reward_twoUsersUnequalShares() public {
        _deposit(alice, 30_000e6);
        _deposit(bob, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // 0.95e8 total: alice 75%, bob 25%
        assertApproxEqAbs(aliceEarned, 0.7125e8, 100, "alice gets 75%");
        assertApproxEqAbs(bobEarned, 0.2375e8, 100, "bob gets 25%");
    }

    function test_reward_lateJoiner() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95e8 net
        _skipTime(3.5 days); // half period

        _deposit(bob, 10_000e6);
        _skipTime(3.5 days); // remaining half

        uint256 aliceEarned = vault.earned(alice);
        uint256 bobEarned = vault.earned(bob);

        // Alice earns for 7 days: first half alone (0.475), second half shared (0.2375) = ~0.7125
        // Bob earns for 3.5 days shared: ~0.2375
        assertApproxEqAbs(aliceEarned, 0.7125e8, 200);
        assertApproxEqAbs(bobEarned, 0.2375e8, 200);
    }

    function test_reward_overlappingHarvests() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 0.95e8 net

        uint256 rateAfterFirst = vault.rewardRate();

        _skipTime(1 days); // 1/7 of period elapsed

        // Second harvest: adds new rewards + leftover from first
        _simulateHarvest(1e8); // another 0.95e8 net

        uint256 rateAfterSecond = vault.rewardRate();
        assertGt(rateAfterSecond, rateAfterFirst, "rate should increase with leftover + new");
    }

    function test_reward_claimRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        uint256 wbtcBefore = wbtc.balanceOf(alice);

        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertEq(claimed, earned, "claimed should equal earned");
        assertEq(wbtc.balanceOf(alice) - wbtcBefore, earned, "should receive WBTC");
        assertEq(vault.earned(alice), 0, "earned should be 0 after claim");
    }

    function test_reward_claimZero() public {
        _deposit(alice, 10_000e6);

        vm.prank(alice);
        uint256 claimed = vault.claimRewards();
        assertEq(claimed, 0);
    }

    function test_reward_protocolFee() public {
        _deposit(alice, 10_000e6);

        uint256 ownerWbtcBefore = wbtc.balanceOf(owner);
        _simulateHarvest(1e8); // 1e8 yield → 1e8 WBTC → 5% fee = 0.05e8

        uint256 ownerWbtcAfter = wbtc.balanceOf(owner);
        assertEq(ownerWbtcAfter - ownerWbtcBefore, 0.05e8, "owner gets 5% fee");
    }

    function test_reward_precision_smallReward() public {
        _deposit(alice, 10_000e6);

        // Small reward: 0.001 WBTC = 1e5 sats (from 1e5 USDC yield at 1:1 rate)
        _simulateHarvest(1e5);
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        // 95% of 1e5 = 95000
        assertApproxEqAbs(earned, 95_000, 10, "small rewards should not lose precision");
    }

    function test_reward_precision_largeTVL() public {
        // $1B TVL = 1e15 USDC (6 decimals)
        usdc.mint(alice, 1e15);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);
        _deposit(alice, 1e15);

        _simulateHarvest(100e8); // 100 WBTC worth of yield
        _skipTime(7 days);

        uint256 earned = vault.earned(alice);
        assertApproxEqAbs(earned, 95e8, 1000, "large TVL precision");
    }

    function test_reward_afterFullPeriod_noExtraRewards() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedAtEnd = vault.earned(alice);
        _skipTime(7 days); // another 7 days past period

        assertEq(vault.earned(alice), earnedAtEnd, "no extra rewards after period ends");
    }

    function test_reward_zeroTotalSupply() public {
        // Harvest while no depositors
        _simulateHarvest(1e8);
        _skipTime(7 days);

        // Alice deposits after — should NOT receive those lost rewards
        _deposit(alice, 10_000e6);
        assertEq(vault.earned(alice), 0, "late depositor shouldn't get old rewards");
    }

    function test_reward_antiFrontrunning() public {
        _deposit(alice, 10_000e6);
        _skipTime(1 days);

        // Harvest happens
        _simulateHarvest(1e8);

        // Bob deposits immediately after harvest and withdraws immediately
        _deposit(bob, 10_000e6);
        uint256 bobEarned = vault.earned(bob);

        // Bob's earned should be near-zero (streaming spreads rewards over 7 days)
        assertLt(bobEarned, 100, "frontrunner should earn near-zero");
    }

    function test_reward_multipleClaimsOverTime() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);

        // Claim at halfway
        _skipTime(3.5 days);
        vm.prank(alice);
        uint256 firstClaim = vault.claimRewards();
        assertGt(firstClaim, 0);

        // Claim at end
        _skipTime(3.5 days);
        vm.prank(alice);
        uint256 secondClaim = vault.claimRewards();
        assertGt(secondClaim, 0);

        // Total should approximately equal full period rewards
        uint256 total = firstClaim + secondClaim;
        assertApproxEqAbs(total, 0.95e8, 200, "total claims should equal full period");
    }

    function test_earned_viewFunction() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        // Call earned multiple times — should return same value (pure view)
        uint256 first = vault.earned(alice);
        uint256 second = vault.earned(alice);
        assertEq(first, second, "earned should be idempotent");
    }

    function test_rewardPerToken_viewFunction() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        _skipTime(3.5 days);

        uint256 rpt = vault.rewardPerToken();
        assertGt(rpt, 0, "rewardPerToken should be > 0 during streaming");
    }

    // ========== REWARD DURATION ==========

    function test_setRewardDuration_updatesForNextHarvest() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);

        uint256 rateAfterFirst = vault.rewardRate();
        uint256 periodFinishAfterFirst = vault.periodFinish();

        // Change duration mid-stream — should NOT affect current stream
        vm.prank(owner);
        vault.setRewardDuration(14 days);

        // Current stream continues unchanged
        assertEq(vault.rewardRate(), rateAfterFirst, "rate should be unchanged");
        assertEq(vault.periodFinish(), periodFinishAfterFirst, "periodFinish should be unchanged");

        // Fast forward and do another harvest — new duration should apply
        _skipTime(3 days);
        _simulateHarvest(1e8);

        // New period finish should be now + 14 days (not 7 days)
        assertEq(vault.periodFinish(), block.timestamp + 14 days, "new duration should apply");
    }

    function test_setRewardDuration_revertsOnZero() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.InvalidRewardDuration.selector);
        vault.setRewardDuration(0);
    }

    function test_setRewardDuration_onlyAdmin() public {
        vm.prank(alice);
        vm.expectRevert();
        vault.setRewardDuration(14 days);
    }

    // ========== HARVEST TOTALASSETS CONSISTENCY ==========

    function test_harvest_doesNotAffectTotalAssets() public {
        _deposit(alice, 10_000e6);

        // Before yield accrual
        uint256 totalAssetsBefore = vault.totalAssets();

        // Simulate yield in providerA
        usdc.mint(address(providerA), 200e6);
        providerA.simulateYield(200e6);

        // Under min(deposited, assets), yield is invisible — totalAssets unchanged
        uint256 totalAssetsWithYield = vault.totalAssets();
        assertEq(totalAssetsWithYield, totalAssetsBefore, "totalAssets should NOT include yield (invisible under min)");

        // After harvest — yield is swapped out, but totalAssets was already at deposited level
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        uint256 totalAssetsAfterHarvest = vault.totalAssets();
        assertEq(totalAssetsAfterHarvest, totalAssetsBefore, "totalAssets unchanged - was already at deposited level");
    }
}
