// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";

contract ProviderTest is Test {
    MockProvider public provider;
    MockERC20 public usdc;

    address public vaultAddr;
    address public alice;

    function setUp() public {
        vaultAddr = makeAddr("vault");
        alice = makeAddr("alice");

        usdc = new MockERC20("USD Coin", "USDC", 6);
        provider = _createProvider(vaultAddr, address(usdc));

        // Give the vault some USDC and approve the provider
        usdc.mint(vaultAddr, 1_000_000e6);
        vm.prank(vaultAddr);
        usdc.approve(address(provider), type(uint256).max);
    }

    function _createProvider(address vault_, address asset_) internal returns (MockProvider) {
        return new MockProvider(vault_, asset_);
    }

    // ========== constructor ==========

    function test_constructor_revertsOnZeroVault() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new MockProvider(address(0), address(usdc));
    }

    function test_constructor_revertsOnZeroAsset() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new MockProvider(vaultAddr, address(0));
    }

    // ========== onlyVault ==========

    function test_deposit_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(100e6);
    }

    function test_withdraw_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(100e6);
    }

    function test_withdrawAll_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdrawAll();
    }

    function test_harvest_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.harvest(vaultAddr);
    }

    // ========== deposit ==========

    function test_deposit_transfersAssetsFromVault() public {
        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.deposit(500e6);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore - 500e6);
        assertEq(usdc.balanceOf(address(provider)), 500e6);
    }

    function test_deposit_incrementsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);
        assertEq(provider.totalDeposited(), 500e6);

        vm.prank(vaultAddr);
        provider.deposit(300e6);
        assertEq(provider.totalDeposited(), 800e6);
    }

    function test_deposit_updatesTotalAssets() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);
        assertEq(provider.totalAssets(), 500e6);
    }

    // ========== withdraw ==========

    function test_withdraw_transfersAssetsToVault() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(200e6);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 200e6);
        assertEq(usdc.balanceOf(address(provider)), 300e6);
    }

    function test_withdraw_decrementsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdraw(200e6);

        assertEq(provider.totalDeposited(), 300e6);
    }

    function test_withdraw_updatesTotalAssets() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdraw(200e6);

        assertEq(provider.totalAssets(), 300e6);
    }

    // ========== withdrawAll ==========

    function test_withdrawAll_returnsAllAssets() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 500e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 500e6);
        assertEq(usdc.balanceOf(address(provider)), 0);
    }

    function test_withdrawAll_resetsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdrawAll();

        assertEq(provider.totalDeposited(), 0);
    }

    function test_withdrawAll_resetsTotalAssets() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdrawAll();

        assertEq(provider.totalAssets(), 0);
    }

    // ========== withdraw guards ==========

    function test_withdraw_revertsIfExceedsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(600e6);
    }

    // ========== withdrawAll edge cases ==========

    function test_withdrawAll_noOpWhenEmpty() public {
        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 0);
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== harvest ==========

    function test_harvest_withdrawsYieldAndTransfersToVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Simulate 50 USDC yield
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 50e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 50e6);
        // After harvest, totalAssets should equal totalDeposited
        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    function test_harvest_callableByVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 50e6);
    }

    function test_harvest_revertsIfNotVault_withYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.harvest(vaultAddr);
    }

    function test_harvest_returnsZeroIfNoYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertEq(yieldAmount, 0);
    }

    function test_harvest_returnsZeroIfNoDeposits() public {
        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertEq(yieldAmount, 0);
    }

    function test_harvest_emitsEvent() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        vm.prank(vaultAddr);
        vm.expectEmit(false, false, false, true);
        emit IProvider.Harvested(50e6);
        provider.harvest(vaultAddr);
    }

    function test_harvest_doesNotAffectTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        uint256 depositedBefore = provider.totalDeposited();

        vm.prank(vaultAddr);
        provider.harvest(vaultAddr);

        assertEq(provider.totalDeposited(), depositedBefore);
    }

    function test_harvest_multipleHarvests() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // First harvest
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);
        vm.prank(vaultAddr);
        uint256 yield1 = provider.harvest(vaultAddr);

        // Second harvest
        usdc.mint(address(provider), 30e6);
        provider.simulateYield(30e6);
        vm.prank(vaultAddr);
        uint256 yield2 = provider.harvest(vaultAddr);

        assertEq(yield1, 50e6);
        assertEq(yield2, 30e6);

        // Vault received both harvests as underlying
        assertEq(provider.totalAssets(), 1000e6);
    }

    // ========== totalDeposited tracking ==========

    function test_totalDeposited_accurateAfterMultipleOperations() public {
        vm.startPrank(vaultAddr);
        provider.deposit(500e6);
        provider.deposit(300e6);
        provider.withdraw(100e6);
        provider.deposit(50e6);
        provider.withdraw(250e6);
        vm.stopPrank();

        // 500 + 300 - 100 + 50 - 250 = 500
        assertEq(provider.totalDeposited(), 500e6);
    }

    // ========== yield tracking ==========

    function test_yieldTracking_totalAssetsExceedsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Simulate 50 USDC of yield from the lending protocol
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        assertEq(provider.totalDeposited(), 1000e6);
        assertEq(provider.totalAssets(), 1050e6);
    }

    function test_harvest_returnsYieldToVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, 50e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 50e6);
        assertEq(provider.totalDeposited(), 1000e6);
        assertEq(provider.totalAssets(), 1000e6);
    }

    function test_harvest_returnsZeroWithoutYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);
        assertEq(harvested, 0);
    }

    // ========== withdrawAll with yield ==========

    function test_withdrawAll_includesYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Simulate 50 USDC of yield
        usdc.mint(address(provider), 50e6);
        provider.simulateYield(50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 1050e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1050e6);
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    // ========== zero amount edge cases ==========

    function test_deposit_zeroAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(0);

        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_withdraw_zeroAmount() public {
        vm.prank(vaultAddr);
        provider.withdraw(0);

        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_withdraw_zeroAmountAfterDeposit() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdraw(0);

        assertEq(provider.totalDeposited(), 500e6);
        assertEq(provider.totalAssets(), 500e6);
    }

    // ========== dust amount edge cases ==========

    function test_deposit_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        assertEq(provider.totalDeposited(), 1);
        assertEq(provider.totalAssets(), 1);
        assertEq(usdc.balanceOf(address(provider)), 1);
    }

    function test_withdraw_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        vm.prank(vaultAddr);
        provider.withdraw(1);

        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_harvest_dustYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Simulate 1 micro-USDC of yield
        usdc.mint(address(provider), 1);
        provider.simulateYield(1);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 1);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1);
        assertEq(provider.totalAssets(), 1000e6);
    }

    // ========== name ==========

    function test_name_returnsMock() public view {
        assertEq(provider.name(), "Ern Provider - Mock");
    }

    // ========== view functions ==========

    function test_vault_returnsCorrectAddress() public view {
        assertEq(provider.vault(), vaultAddr);
    }

    function test_asset_returnsCorrectAddress() public view {
        assertEq(provider.asset(), address(usdc));
    }

    function test_totalAssets_returnsZeroInitially() public view {
        assertEq(provider.totalAssets(), 0);
    }

    function test_totalDeposited_returnsZeroInitially() public view {
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== fuzz ==========

    function testFuzz_deposit_withdraw_roundtrip(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e6);

        vm.prank(vaultAddr);
        provider.deposit(amount);

        assertEq(provider.totalDeposited(), amount);
        assertEq(provider.totalAssets(), amount);

        vm.prank(vaultAddr);
        provider.withdraw(amount);

        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function testFuzz_deposit_partialWithdraw(uint256 depositAmt, uint256 withdrawAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);
        withdrawAmt = bound(withdrawAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);

        vm.prank(vaultAddr);
        provider.withdraw(withdrawAmt);

        uint256 remaining = depositAmt - withdrawAmt;
        assertEq(provider.totalDeposited(), remaining);
        assertEq(provider.totalAssets(), remaining);
    }

    function testFuzz_harvest_yieldAmount(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);

        usdc.mint(address(provider), yieldAmt);
        provider.simulateYield(yieldAmt);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, yieldAmt);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + yieldAmt);
        assertEq(provider.totalDeposited(), depositAmt);
        assertEq(provider.totalAssets(), depositAmt);
    }

    function testFuzz_withdrawAll_includesYield(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 0, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);

        usdc.mint(address(provider), yieldAmt);
        provider.simulateYield(yieldAmt);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, depositAmt + yieldAmt);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + depositAmt + yieldAmt);
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }
}
