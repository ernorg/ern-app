// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

/// @notice Extended PoC for Pashov audit [M-08] "Possible inflation attack in EarnVaultV2".
///
///         Under min(deposited, assets), donations do not inflate vault.totalAssets() because
///         totalAssets is capped at totalDeposited. This makes the inflation attack unprofitable
///         regardless of seed size, attacker deposit, donation, or victim deposit. All parameter
///         combinations result in the attacker being unprofitable.
contract PashovAuditM08InflationAttackExtraTest is BaseTest {
    /// @dev Seed the vault by depositing `seedAmount` USDC and burning shares to 0xdead.
    function _seedVault(uint256 seedAmount) internal {
        address deployer = makeAddr("deployer");
        usdc.mint(deployer, seedAmount);
        vm.prank(deployer);
        usdc.approve(address(vault), type(uint256).max);

        vm.prank(deployer);
        uint256 seedShares = vault.deposit(seedAmount, address(0xdead));

        emit log_named_uint("Seed amount", seedAmount);
        emit log_named_uint("Seed shares (burned)", seedShares);
    }

    /// @dev Run the full attack flow (steps 1-7) with configurable parameters.
    function _runAttack(uint256 aliceDeposit, uint256 donation, uint256 bobDeposit)
        internal
        returns (int256 alicePnL, int256 bobPnL)
    {
        // Step 1: Alice deposits
        _deposit(alice, aliceDeposit);

        // Step 2: Alice donates directly to providerA (inflates totalAssets)
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // Step 3: Bob deposits (gets fewer shares due to inflated price)
        _deposit(bob, bobDeposit);

        // Step 4: Alice redeems all shares
        uint256 aliceRedeemed = _redeem(alice, vault.balanceOf(alice));

        // Step 5-6: Harvest — donated funds become yield, streamed as WBTC
        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodlProviderContract);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        // Step 7: Alice re-deposits into the depleted vault (gets dominant share position)
        _deposit(alice, aliceRedeemed);

        // Wait for full reward stream
        _skipTime(7 days + 1);

        // Final accounting
        uint256 aliceTotalCost = aliceDeposit + donation;
        uint256 aliceTotalReturn = vault.maxWithdraw(alice) + vault.earned(alice);
        alicePnL = int256(aliceTotalReturn) - int256(aliceTotalCost);

        uint256 bobTotalReturn = vault.maxWithdraw(bob) + vault.earned(bob);
        bobPnL = int256(bobTotalReturn) - int256(bobDeposit);

        emit log_named_int("Alice PnL", alicePnL);
        emit log_named_int("Bob PnL", bobPnL);
    }

    // =========================================================================
    //  PREVIOUSLY ALICE PROFITABLE — now unprofitable under min(deposited, assets)
    // =========================================================================

    /// @notice Seed 100, Alice 1000 — under min(deposited, assets), donation is invisible.
    function test_M08_seed100_alice1000_don10k_bob10k() public {
        _seedVault(100e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(1000e6, 10_000e6, 10_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    /// @notice Seed 100, Alice 10000 — under min(deposited, assets), donation is invisible.
    function test_M08_seed100_alice10000_don10k_bob10k() public {
        _seedVault(100e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(10_000e6, 10_000e6, 10_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    /// @notice Seed 1000, Alice 10000 — under min(deposited, assets), donation is invisible.
    function test_M08_seed1000_alice10000_don10k_bob10k() public {
        _seedVault(1000e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(10_000e6, 10_000e6, 10_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    // =========================================================================
    //  ALICE UNPROFITABLE — always unprofitable under min(deposited, assets)
    // =========================================================================

    /// @notice Seed 100, Alice 100 — equal seed neutralizes the attack.
    function test_M08_seed100_alice100_don10k_bob10k() public {
        _seedVault(100e6);
        (int256 alicePnL,) = _runAttack(100e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed == deposit");
    }

    /// @notice Seed 1000, Alice 100 — seed 10x Alice's deposit.
    function test_M08_seed1000_alice100_don10k_bob10k() public {
        _seedVault(1000e6);
        (int256 alicePnL,) = _runAttack(100e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed 10x deposit");
    }

    /// @notice Seed 1000, Alice 1000 — equal seed neutralizes the attack.
    function test_M08_seed1000_alice1000_don10k_bob10k() public {
        _seedVault(1000e6);
        (int256 alicePnL,) = _runAttack(1000e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed == deposit");
    }

    /// @notice Seed 10000, Alice 100 — seed 100x Alice's deposit.
    function test_M08_seed10000_alice100_don10k_bob10k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(100e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed 100x deposit");
    }

    /// @notice Seed 10000, Alice 1000 — seed 10x Alice's deposit.
    function test_M08_seed10000_alice1000_don10k_bob10k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(1000e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed 10x deposit");
    }

    /// @notice Seed 10000, Alice 10000 — equal seed neutralizes the attack.
    function test_M08_seed10000_alice10000_don10k_bob10k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(10_000e6, 10_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed == deposit");
    }

    // =========================================================================
    //  LARGER DONATION — no longer amplifies attack under min(deposited, assets)
    // =========================================================================

    /// @notice Seed 10000, Alice 1000, donation 20k — always unprofitable under min().
    function test_M08_seed10000_alice1000_don20k_bob10k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(1000e6, 20_000e6, 10_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: donation invisible under min()");
    }

    /// @notice Seed 10000, Alice 10000, donation 20k — under min(deposited, assets), bigger
    ///         donation does NOT overwhelm seed because donation is invisible to vault.totalAssets().
    function test_M08_seed10000_alice10000_don20k_bob10k() public {
        _seedVault(10_000e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(10_000e6, 20_000e6, 10_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    // =========================================================================
    //  LARGER VICTIM — more Bob capital at stake
    // =========================================================================

    /// @notice Seed 1000, Alice 1000, bob 50k — bigger victim, seed still protects.
    function test_M08_seed1000_alice1000_don10k_bob50k() public {
        _seedVault(1000e6);
        (int256 alicePnL,) = _runAttack(1000e6, 10_000e6, 50_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed == deposit, bigger victim still protected");
    }

    /// @notice Seed 10000, Alice 10000, bob 50k — bigger victim with equal seed.
    function test_M08_seed10000_alice10000_don10k_bob50k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(10_000e6, 10_000e6, 50_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed == deposit, large victim protected");
    }

    // =========================================================================
    //  SEED & ALICE > BOB — attack unprofitable under min(deposited, assets)
    // =========================================================================

    /// @notice Seed 10000, Alice 10000, bob 5k — under min(deposited, assets), donation
    ///         is invisible to vault.totalAssets() so attack is unprofitable regardless.
    function test_M08_seed10000_alice10000_don10k_bob5k() public {
        _seedVault(10_000e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(10_000e6, 10_000e6, 5_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    /// @notice Seed 10000, Alice 10000, donation 20k, bob 5k — under min(deposited, assets),
    ///         bigger donation does NOT help because it is invisible to vault.totalAssets().
    function test_M08_seed10000_alice10000_don20k_bob5k() public {
        _seedVault(10_000e6);
        (int256 alicePnL, int256 bobPnL) = _runAttack(10_000e6, 20_000e6, 5_000e6);
        // Under min(deposited, assets), donation does not inflate vault.totalAssets()
        assertLe(alicePnL, int256(0), "Alice unprofitable: donation invisible under min()");
        assertGe(bobPnL, int256(0), "Bob must not lose from the attack (profits from donated yield)");
    }

    /// @notice Seed 10000, Alice 1000, bob 5k — seed 10x alice, both exceed Bob.
    function test_M08_seed10000_alice1000_don10k_bob5k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(1000e6, 10_000e6, 5_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed 10x deposit, small victim still protected");
    }

    /// @notice Seed 10000, Alice 100, bob 5k — seed 100x alice, small victim.
    function test_M08_seed10000_alice100_don10k_bob5k() public {
        _seedVault(10_000e6);
        (int256 alicePnL,) = _runAttack(100e6, 10_000e6, 5_000e6);
        assertLt(alicePnL, 0, "Alice unprofitable: seed 100x deposit, small victim still protected");
    }
}
