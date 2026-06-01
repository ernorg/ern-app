// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

/// @notice Gas benchmarking for key Vault functions.
///         Run with: forge test --mc GasBenchmark --gas-report
contract GasBenchmarkTest is BaseTest {
    function setUp() public override {
        super.setUp();
        // Seed vault: alice deposits 10k USDC, a harvest runs, time passes.
        _deposit(alice, 10_000e6);
        _simulateHarvest(100e6); // 100 USDC yield
        _skipTime(1 days);
    }

    // ── deposit ──────────────────────────────────────────────

    function test_gas_deposit_simple() public {
        _deposit(bob, 1_000e6);
    }

    function test_gas_deposit_withClaimRewards() public {
        // alice already has accrued rewards from setUp
        _depositWithOpts(alice, 1_000e6, true);
    }

    // ── withdraw ─────────────────────────────────────────────

    function test_gas_withdraw_simple() public {
        _withdraw(alice, 1_000e6);
    }

    function test_gas_withdraw_withClaimRewards() public {
        _withdrawWithOpts(alice, 1_000e6, true);
    }

    function test_gas_withdraw_withRatios() public {
        vm.prank(owner);
        vault.setAllocationMargin(500);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;
        _withdrawWithRatios(alice, 1_000e6, ratios);
    }

    // ── redeem ───────────────────────────────────────────────

    function test_gas_redeem_simple() public {
        uint256 shares = vault.balanceOf(alice) / 2;
        _redeem(alice, shares);
    }

    // ── harvest ──────────────────────────────────────────────

    function test_gas_harvest_singleProvider() public {
        // inject more yield for a second harvest
        usdc.mint(address(providerA), 50e6);
        providerA.simulateYield(50e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function test_gas_harvest_allProviders() public {
        usdc.mint(address(providerA), 50e6);
        providerA.simulateYield(50e6);
        usdc.mint(address(providerB), 30e6);
        providerB.simulateYield(30e6);

        address[] memory providers = new address[](2);
        providers[0] = address(providerA);
        providers[1] = address(providerB);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    // ── rebalance ────────────────────────────────────────────

    function test_gas_rebalance() public {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        vault.rebalance(ratios);
    }

    // ── claimRewards ─────────────────────────────────────────

    function test_gas_claimRewards() public {
        vm.prank(alice);
        vault.claimRewards();
    }

    // ── view functions ───────────────────────────────────────

    function test_gas_earned() public view {
        vault.earned(alice);
    }
}
