// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @notice Tests for ERC-4626 donation attack protection.
///         Mitigation: OpenZeppelin `_decimalsOffset()` pattern (offset = 6).
contract VaultInflationTest is BaseTest {
    uint256 constant OFFSET = 6;
    uint256 constant VIRTUAL = 10 ** OFFSET;

    // ========== UNIT: VIRTUAL OFFSET ==========

    /// @notice The vault's share decimals should reflect the offset
    function test_decimals_includesOffset() public view {
        assertEq(vault.decimals(), 12, "shares should have underlying_decimals + offset = 12");
    }

    /// @notice First deposit yields shares scaled by virtual offset
    function test_firstDeposit_sharesScaledByOffset() public {
        uint256 assets = 1e6; // 1 USDC
        uint256 shares = _deposit(alice, assets);
        // shares = assets * (0 + VIRTUAL) / (0 + 1) = 1e6 * 1e6 / 1 = 1e12
        assertEq(shares, 1e12, "first 1 USDC deposit should yield 1e12 shares");
    }

    /// @notice Direct token transfer (donation) to Provider does not inflate share price
    ///         for the next depositor due to the virtual offset making the attack too expensive.
    function test_donation_doesNotInflateSharePrice() public {
        // 1. Attacker deposits 1 wei of USDC
        uint256 attackerShares = _deposit(alice, 1);

        // 2. Attacker "donates" 10_000 USDC by inflating provider balance
        uint256 donation = 10_000e6;
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // 3. Victim deposits 10_000 USDC
        uint256 victimDeposit = 10_000e6;
        uint256 victimShares = _deposit(bob, victimDeposit);

        // Victim MUST receive shares
        assertGt(victimShares, 0, "victim must receive shares");

        // With offset=6, victim gets nearly proportional shares.
        // Victim's redeemable value should be very close to their deposit.
        uint256 redeemable = vault.previewRedeem(victimShares);
        uint256 loss = victimDeposit > redeemable ? victimDeposit - redeemable : 0;

        // Loss should be negligible (< 1 USDC) even with a 10k donation
        assertLe(loss, 1e6, "victim loss must be < 1 USDC with offset=6");
    }

    /// @notice With virtual shares offset: donation of N tokens requires attacker to burn
    ///         proportionally large value — attacker cannot profit.
    function test_donation_attackerCannotProfit() public {
        // 1. Attacker deposits 1 wei
        uint256 attackerShares = _deposit(alice, 1);

        // 2. Attacker donates 10_000 USDC
        uint256 donation = 10_000e6;
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // 3. Victim deposits 10_000 USDC
        _deposit(bob, 10_000e6);

        // 4. Attacker redeems
        uint256 attackerAssets = _redeem(alice, attackerShares);

        // Attacker spent 1 wei + 10_000e6 donation, must not profit
        uint256 attackerCost = 1 + donation;
        assertLe(attackerAssets, attackerCost, "attacker must not profit");
    }

    // ========== FUZZ: DONATION AMOUNTS ==========

    /// @notice Fuzz donation amounts: convertToShares(assets) for new depositor is never
    ///         less than expected (within rounding tolerance).
    function testFuzz_donation_sharesNeverLessThanExpected(uint256 donation, uint256 victimDeposit) public {
        donation = bound(donation, 1, 100_000_000e6);
        victimDeposit = bound(victimDeposit, 1e6, 100_000_000e6);

        usdc.mint(alice, donation + 1);
        usdc.mint(bob, victimDeposit);

        // Attacker deposits 1 wei
        _deposit(alice, 1);

        // Attacker donates
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // Preview victim's shares
        uint256 expectedShares = vault.previewDeposit(victimDeposit);

        if (expectedShares == 0) {
            // Deposit would revert — victim is unharmed
            return;
        }

        // Victim deposits
        uint256 actualShares = _deposit(bob, victimDeposit);
        assertEq(actualShares, expectedShares, "actual shares must match preview");
    }

    /// @notice Fuzz deposit amounts after donation: first depositor is never diluted
    ///         beyond rounding tolerance.
    function testFuzz_donation_victimNeverDiluted(uint256 donation, uint256 victimDeposit) public {
        donation = bound(donation, 1, 10_000_000e6);
        victimDeposit = bound(victimDeposit, 1e6, 10_000_000e6);

        usdc.mint(alice, donation + 1);
        usdc.mint(bob, victimDeposit);

        // Attacker deposits 1 wei
        _deposit(alice, 1);

        // Donate
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // Victim deposits — may revert if shares round to 0
        uint256 victimShares;
        try vault.deposit(victimDeposit, bob) returns (uint256 shares) {
            victimShares = shares;
        } catch {
            return; // victim unharmed
        }

        assertGt(victimShares, 0, "if deposit succeeds, victim has shares");

        // Victim's redeemable value: with offset=6, loss is bounded to donation/VIRTUAL
        uint256 redeemable = vault.previewRedeem(victimShares);
        uint256 maxAcceptableLoss = Math.mulDiv(donation, 1, VIRTUAL) + 1; // + 1 for rounding
        uint256 actualLoss = victimDeposit > redeemable ? victimDeposit - redeemable : 0;
        assertLe(actualLoss, maxAcceptableLoss, "victim loss must be bounded by donation/VIRTUAL");
    }

    // ========== INVARIANT / PROPERTY TESTS ==========

    /// @notice Invariant: convertToShares(convertToAssets(shares)) <= shares always (no free shares)
    function testFuzz_invariant_roundtripSharesNonIncreasing(uint256 depositAmount) public {
        depositAmount = bound(depositAmount, 1e6, 100_000_000e6);

        // Seed vault with initial deposit
        _deposit(alice, 10_000e6);

        // Get shares for deposit amount
        uint256 shares = vault.previewDeposit(depositAmount);
        if (shares == 0) return;

        // Roundtrip: shares -> assets -> shares
        uint256 assets = vault.convertToAssets(shares);
        uint256 sharesBack = vault.convertToShares(assets);

        assertLe(sharesBack, shares, "roundtrip must not create free shares");
    }

    /// @notice Property: donation of X tokens followed by deposit of Y tokens:
    ///         depositor's shares are worth >= Y tokens (within rounding tolerance).
    function testFuzz_property_depositorSharesWorthDeposit(uint256 donation, uint256 depositAmount) public {
        donation = bound(donation, 1, 1_000_000e6);
        depositAmount = bound(depositAmount, 1e6, 1_000_000e6);

        // Seed vault
        usdc.mint(alice, 10_000e6 + 1);
        _deposit(alice, 10_000e6);

        // Donate
        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        // Deposit
        usdc.mint(bob, depositAmount);
        uint256 shares;
        try vault.deposit(depositAmount, bob) returns (uint256 s) {
            shares = s;
        } catch {
            return; // deposit reverted, depositor unharmed
        }

        // Depositor's shares should be worth at least depositAmount minus rounding
        uint256 redeemable = vault.previewRedeem(shares);
        // With offset=6, rounding loss is at most donation/VIRTUAL + 1
        uint256 tolerance = Math.mulDiv(donation, 1, VIRTUAL) + 2;
        assertGe(redeemable + tolerance, depositAmount, "depositor shares must be worth >= deposit (within tolerance)");
    }

    /// @notice Fuzz: share price monotonicity — larger deposits always yield >= shares
    function testFuzz_sharePrice_monotonic(uint256 smallDeposit, uint256 largeDeposit) public {
        smallDeposit = bound(smallDeposit, 1e6, 50_000_000e6);
        largeDeposit = bound(largeDeposit, smallDeposit, 100_000_000e6);

        _deposit(alice, 10_000e6);

        uint256 smallShares = vault.previewDeposit(smallDeposit);
        uint256 largeShares = vault.previewDeposit(largeDeposit);

        assertGe(largeShares, smallShares, "more assets must yield >= shares");
    }

    /// @notice Fuzz: attacker never profits from inflation attack
    function testFuzz_inflationAttack_neverProfitable(uint256 donation, uint256 victimDeposit) public {
        donation = bound(donation, 1, 100_000_000e6);
        victimDeposit = bound(victimDeposit, 1e6, 100_000_000e6);

        usdc.mint(alice, donation + 1);
        usdc.mint(bob, victimDeposit);

        uint256 attackerShares = _deposit(alice, 1);

        usdc.mint(address(providerA), donation);
        providerA.simulateYield(donation);

        try vault.deposit(victimDeposit, bob) returns (uint256) {}
        catch {
            return; // victim unharmed
        }

        uint256 attackerAssets = _redeem(alice, attackerShares);
        assertLe(attackerAssets, 1 + donation, "attacker must not profit");
    }
}
