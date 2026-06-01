// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";

/// @notice PoC for Pashov audit [M-08] "Possible inflation attack in EarnVaultV2".
///
///         Under min(deposited, assets), donations do not inflate vault.totalAssets() because
///         totalAssets is capped at totalDeposited. This makes the inflation attack unprofitable
///         regardless of seeding — the attacker cannot inflate the share price via donation.
contract PashovAuditM08InflationAttackTest is BaseTest {
    uint256 constant DONATION = 10_000e6;
    uint256 constant BOB_DEPOSIT = 10_000e6;

    /// @dev Run the full attack flow (steps 1-7). Returns Alice and Bob PnL.
    function _runAttack() internal returns (int256 alicePnL, int256 bobPnL) {
        // Step 1: Alice deposits 10 wei
        _deposit(alice, 10);

        // Step 2: Alice donates 10,000 USDC directly to providerA (inflates totalAssets)
        usdc.mint(address(providerA), DONATION);
        providerA.simulateYield(DONATION);

        // Step 3: Bob deposits 10,000 USDC (gets fewer shares due to inflated price)
        _deposit(bob, BOB_DEPOSIT);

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
        uint256 aliceTotalCost = 10 + DONATION;
        uint256 aliceTotalReturn = vault.convertToAssets(vault.balanceOf(alice)) + vault.earned(alice);
        alicePnL = int256(aliceTotalReturn) - int256(aliceTotalCost);

        uint256 bobTotalReturn = vault.maxWithdraw(bob) + vault.earned(bob);
        bobPnL = int256(bobTotalReturn) - int256(BOB_DEPOSIT);
    }

    // =========================================================================
    //  WITHOUT SEEDING — attack is now unprofitable under min(deposited, assets)
    // =========================================================================

    /// @notice Steps 1-6 alone are unprofitable for Alice (DECIMALS_OFFSET works).
    function test_M08_withoutSeeding_basicAttackUnprofitable() public {
        // Step 1: Alice deposits 10 wei
        _deposit(alice, 10);

        // Step 2: Donate
        usdc.mint(address(providerA), DONATION);
        providerA.simulateYield(DONATION);

        // Step 3: Bob deposits
        _deposit(bob, BOB_DEPOSIT);

        // Step 4: Alice redeems
        uint256 aliceRedeemed = _redeem(alice, vault.balanceOf(alice));

        // Alice spent 10 wei + 10,000 USDC, got back ~9,091 USDC
        int256 alicePnL = int256(aliceRedeemed) - int256(10 + DONATION);
        assertLt(alicePnL, 0, "Steps 1-6 must be unprofitable for Alice");
    }

    /// @notice Under min(deposited, assets), full attack (steps 1-7) is UNprofitable — donation
    ///         does not inflate vault.totalAssets(), so the attacker cannot profit.
    function test_M08_withoutSeeding_fullAttackUnprofitable() public {
        (int256 alicePnL, int256 bobPnL) = _runAttack();

        emit log_named_int("Alice PnL", alicePnL);
        emit log_named_int("Bob PnL", bobPnL);

        // Under min(deposited, assets), donation is invisible to share price — attack is unprofitable.
        // Bob actually PROFITS because the donated yield flows into the reward stream and Bob
        // earns a proportional share of it.
        assertLe(alicePnL, int256(0), "Alice must NOT be profitable with re-deposit attack");
        assertGe(bobPnL, int256(0), "Bob must NOT lose from the attack (actually profits from donated yield)");
    }

    // =========================================================================
    //  WITH SEEDING — attack is neutralized
    // =========================================================================

    /// @notice When the vault is seeded at deployment, the inflation attack becomes
    ///         unprofitable even with the re-deposit step.
    function test_M08_withSeeding_fullAttackUnprofitable() public {
        // Seed: deployer deposits 1 USDC and burns shares (sends to dead address)
        address deployer = makeAddr("deployer");
        uint256 seedAmount = 1e6; // 1 USDC
        usdc.mint(deployer, seedAmount);
        vm.prank(deployer);
        usdc.approve(address(vault), type(uint256).max);

        vm.prank(deployer);
        uint256 seedShares = vault.deposit(seedAmount, address(0xdead));

        emit log_named_uint("Seed shares (burned)", seedShares);
        emit log_named_uint("Vault totalAssets after seed", vault.totalAssets());

        // Now run the same attack
        (int256 alicePnL, int256 bobPnL) = _runAttack();

        emit log_named_int("Alice PnL (with seeding)", alicePnL);
        emit log_named_int("Bob PnL (with seeding)", bobPnL);

        // With seeding, Alice cannot get a dominant share position cheaply
        assertLt(alicePnL, 0, "Attack must be unprofitable when vault is seeded");
    }

    // =========================================================================
    //  DONATION VECTOR — no longer inflates vault.totalAssets()
    // =========================================================================

    /// @notice Under min(deposited, assets), donations to the provider do NOT inflate
    ///         vault.totalAssets() — it stays capped at totalDeposited.
    function test_M08_donationDoesNotInflateVaultTotalAssets() public {
        uint256 vaultTotalAssetsBefore = vault.totalAssets();

        usdc.mint(address(providerA), DONATION);
        providerA.simulateYield(DONATION);

        // Provider's internal totalAssets increases, but vault.totalAssets() uses min(deposited, assets)
        assertEq(providerA.totalDeposited(), 0, "Donation must not affect totalDeposited");
        assertEq(providerA.totalAssets(), DONATION, "Provider sees the donation in its totalAssets");

        // Under min(deposited, assets), vault.totalAssets() stays unchanged
        assertEq(vault.totalAssets(), vaultTotalAssetsBefore, "Vault totalAssets must NOT be inflated by donation");
    }
}
