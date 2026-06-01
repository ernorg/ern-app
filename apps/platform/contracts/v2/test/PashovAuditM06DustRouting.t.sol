// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

/// @notice PoC for ERN-618 (M-06): Dust routing in _pullFromProviders can exceed
///         provider's _totalDeposited cap.
///
///         When 3+ providers have equal deposits, floor-rounding on intermediate
///         providers accumulates dust that is assigned to the last provider. If the
///         accumulated dust pushes the last provider's withdrawal above its
///         _totalDeposited, the WithdrawExceedsDeposited guard reverts.
///
///         Fix: intermediate providers use Math.Rounding.Ceil and are clamped to
///         totalAssets, so the last provider's `remaining` never exceeds its cap.
contract PashovAuditM06DustRoutingTest is BaseTest {
    uint256 constant DEPOSIT = 3_000_000e6; // 3M USDC

    /// @dev Rebalance to roughly equal allocation across all 3 providers (A, B, HodlProvider).
    function _rebalanceTo3EqualProviders() internal {
        vm.prank(owner);
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 3334; // providerA: 33.34%
        ratios[1] = 3333; // providerB: 33.33%
        ratios[2] = 3333; // hodlProvider: 33.33%
        vault.rebalance(ratios);
    }

    /// @dev Mint extra USDC so the user can deposit the large test amounts.
    function _fundUser(address user, uint256 amount) internal {
        usdc.mint(user, amount);
        vm.prank(user);
        usdc.approve(address(vault), type(uint256).max);
    }

    /// @notice Exact scenario from the ticket: 3 providers with ~1M each, withdraw
    ///         2,999,999 USDC. Without the fix, floor rounding causes the last provider
    ///         to receive remaining = 1,000,001 which exceeds its _totalDeposited of ~1M.
    ///         With ceil rounding + clamp, the withdrawal succeeds.
    function test_M06_dustRouting_doesNotRevert() public {
        // 1. Deposit 3M USDC (splits 60/40 between A/B)
        _fundUser(alice, DEPOSIT);
        _deposit(alice, DEPOSIT);

        // 2. Rebalance to ~33/33/33 across all 3 providers
        _rebalanceTo3EqualProviders();

        // Verify all 3 providers have deposits
        assertGt(providerA.totalDeposited(), 0, "A should have deposits");
        assertGt(providerB.totalDeposited(), 0, "B should have deposits");
        assertGt(hodlProviderContract.totalDeposited(), 0, "Hodl should have deposits");

        uint256 totalDeposited =
            providerA.totalDeposited() + providerB.totalDeposited() + hodlProviderContract.totalDeposited();
        assertEq(totalDeposited, DEPOSIT, "Total deposited must equal initial deposit");

        // 3. Withdraw an amount that triggers rounding dust (total - 1)
        uint256 withdrawAmount = DEPOSIT - 1e6;

        // This would revert with the old floor-rounding approach due to
        // WithdrawExceedsDeposited on the last provider. With ceil rounding, it succeeds.
        uint256 sharesBurned = _withdraw(alice, withdrawAmount);

        assertGt(sharesBurned, 0, "Should have burned shares");
        // Alice started with INITIAL_BALANCE + minted DEPOSIT, deposited DEPOSIT, then withdrew.
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE + withdrawAmount, "Alice should receive withdrawn USDC");
    }

    /// @notice Verify that small withdrawals (single unit) also work without dust issues.
    function test_M06_dustRouting_singleUnitWithdraw() public {
        _fundUser(alice, DEPOSIT);
        _deposit(alice, DEPOSIT);
        _rebalanceTo3EqualProviders();

        // Withdraw 1 USDC -- should not revert
        uint256 sharesBurned = _withdraw(alice, 1e6);
        assertGt(sharesBurned, 0, "Should burn shares for 1 USDC withdrawal");
    }

    /// @notice Verify full withdrawal (all assets) works -- no rounding issue when
    ///         withdrawing the exact total.
    function test_M06_dustRouting_fullWithdraw() public {
        _fundUser(alice, DEPOSIT);
        _deposit(alice, DEPOSIT);
        _rebalanceTo3EqualProviders();

        // Redeem all shares
        uint256 aliceShares = vault.balanceOf(alice);
        uint256 assets = _redeem(alice, aliceShares);

        assertEq(assets, DEPOSIT, "Should receive full deposit back");
        assertEq(vault.totalAssets(), 0, "Vault should be empty");
    }

    /// @notice Multiple partial withdrawals that each leave rounding dust.
    ///         Ensures cumulative rounding does not brick the vault.
    function test_M06_dustRouting_multiplePartialWithdrawals() public {
        _fundUser(alice, DEPOSIT);
        _deposit(alice, DEPOSIT);
        _rebalanceTo3EqualProviders();

        // 5 partial withdrawals, each leaving a non-round remainder
        for (uint256 i; i < 5; i++) {
            uint256 maxW = vault.maxWithdraw(alice);
            if (maxW == 0) break;
            uint256 toWithdraw = maxW > 100e6 ? 100e6 : maxW;
            _withdraw(alice, toWithdraw);
        }

        // Final redeem of remaining shares
        uint256 remaining = vault.balanceOf(alice);
        if (remaining > 0) {
            _redeem(alice, remaining);
        }

        assertEq(vault.totalSupply(), 0, "All shares should be redeemed");
    }

    /// @notice Two depositors with different share amounts. Withdrawal routing must
    ///         handle dust correctly for both.
    function test_M06_dustRouting_twoDepositors() public {
        _fundUser(alice, 2_000_000e6);
        _fundUser(bob, 1_000_000e6);
        _deposit(alice, 2_000_000e6);
        _deposit(bob, 1_000_000e6);
        _rebalanceTo3EqualProviders();

        // Alice withdraws an amount that triggers rounding dust
        _withdraw(alice, 1_999_999e6);

        // Bob redeems all remaining shares
        uint256 bobShares = vault.balanceOf(bob);
        uint256 bobAssets = _redeem(bob, bobShares);
        assertGt(bobAssets, 0, "Bob should receive assets");

        // Alice redeems remaining
        uint256 aliceShares = vault.balanceOf(alice);
        if (aliceShares > 0) {
            _redeem(alice, aliceShares);
        }
    }
}
