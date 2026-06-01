// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {MockProvider} from "../mocks/MockProvider.sol";
import {MockERC20} from "../mocks/MockERC20.sol";

/// @title HalmosAccessControl
/// @notice Symbolic verification that Provider access control holds for ALL possible callers.
/// @dev Unlike fuzz tests that check random addresses, Halmos symbolically proves that no
///      address other than the authorized vault can call restricted Provider functions.
///      This is a formal proof — not probabilistic sampling.
contract HalmosAccessControl is Test {
    MockProvider public provider;
    MockERC20 public usdc;

    address constant VAULT = address(0xBEEF);

    function setUp() public {
        usdc = new MockERC20("USDC", "USDC", 6);
        provider = new MockProvider(VAULT, address(usdc));
    }

    /// @notice No address other than the vault can call Provider.deposit
    function check_onlyVaultCanDeposit(address caller, uint256 amount) public {
        vm.assume(caller != VAULT);
        vm.assume(amount > 0);

        vm.prank(caller);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(amount);
    }

    /// @notice No address other than the vault can call Provider.withdraw
    function check_onlyVaultCanWithdraw(address caller, uint256 amount) public {
        vm.assume(caller != VAULT);
        vm.assume(amount > 0);

        vm.prank(caller);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(amount);
    }

    /// @notice No address other than the vault can call Provider.withdrawAll
    function check_onlyVaultCanWithdrawAll(address caller) public {
        vm.assume(caller != VAULT);

        vm.prank(caller);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdrawAll();
    }

    /// @notice No address other than the vault can call Provider.harvest
    function check_onlyVaultCanHarvest(address caller, address recipient) public {
        vm.assume(caller != VAULT);

        vm.prank(caller);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.harvest(recipient);
    }

    /// @notice Provider deposit correctly updates totalDeposited accounting
    function check_depositUpdatesAccounting(uint256 amount) public {
        vm.assume(amount > 0 && amount <= type(uint128).max);

        usdc.mint(VAULT, amount);
        vm.prank(VAULT);
        usdc.approve(address(provider), amount);

        uint256 depositedBefore = provider.totalDeposited();

        vm.prank(VAULT);
        provider.deposit(amount);

        assert(provider.totalDeposited() == depositedBefore + amount);
    }

    /// @notice Provider withdraw correctly updates totalDeposited accounting
    function check_withdrawUpdatesAccounting(uint256 depositAmount, uint256 withdrawAmount) public {
        vm.assume(depositAmount > 0 && depositAmount <= type(uint128).max);
        vm.assume(withdrawAmount > 0 && withdrawAmount <= depositAmount);

        // Setup: deposit first
        usdc.mint(VAULT, depositAmount);
        vm.prank(VAULT);
        usdc.approve(address(provider), depositAmount);
        vm.prank(VAULT);
        provider.deposit(depositAmount);

        uint256 depositedBefore = provider.totalDeposited();

        vm.prank(VAULT);
        provider.withdraw(withdrawAmount);

        assert(provider.totalDeposited() == depositedBefore - withdrawAmount);
    }

    /// @notice Provider harvest does not change totalDeposited (only yield is extracted)
    function check_harvestDoesNotChangeTotalDeposited(uint256 depositAmount, uint256 yieldAmount) public {
        vm.assume(depositAmount > 0 && depositAmount <= type(uint128).max);
        vm.assume(yieldAmount > 0 && yieldAmount <= type(uint128).max);

        // Setup: deposit
        usdc.mint(VAULT, depositAmount);
        vm.prank(VAULT);
        usdc.approve(address(provider), depositAmount);
        vm.prank(VAULT);
        provider.deposit(depositAmount);

        // Simulate yield accrual
        usdc.mint(address(provider), yieldAmount);
        provider.simulateYield(yieldAmount);

        uint256 depositedBefore = provider.totalDeposited();

        // Harvest
        vm.prank(VAULT);
        provider.harvest(VAULT);

        assert(provider.totalDeposited() == depositedBefore);
    }
}
