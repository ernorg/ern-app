// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {IProvider} from "../src/interfaces/IProvider.sol";
import {IRescuable} from "../src/interfaces/IRescuable.sol";
import {HodlProvider} from "../src/providers/HodlProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";

/// @notice Minimal AccessControl mock to simulate a Vault with an admin
contract MockVaultForRescue is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

contract HodlProviderTest is Test {
    HodlProvider public provider;
    MockERC20 public usdc;

    address public vaultAddr;
    address public alice;

    function setUp() public {
        vaultAddr = makeAddr("vault");
        alice = makeAddr("alice");

        usdc = new MockERC20("USD Coin", "USDC", 6);
        provider = new HodlProvider(vaultAddr, address(usdc));

        usdc.mint(vaultAddr, 1_000_000e6);
        vm.prank(vaultAddr);
        usdc.approve(address(provider), type(uint256).max);
    }

    // ========== constructor ==========

    function test_constructor_setsVaultAndAsset() public view {
        assertEq(provider.vault(), vaultAddr);
        assertEq(provider.asset(), address(usdc));
    }

    function test_constructor_revertsOnZeroVault() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new HodlProvider(address(0), address(usdc));
    }

    function test_constructor_revertsOnZeroAsset() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new HodlProvider(vaultAddr, address(0));
    }

    // ========== name ==========

    function test_name_returnsHodl() public view {
        assertEq(provider.name(), "Reserve Provider");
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

    function test_deposit_totalAssetsEqualsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);
        assertEq(provider.totalAssets(), provider.totalDeposited());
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

    function test_withdraw_revertsIfExceedsTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(600e6);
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

    function test_withdrawAll_noOpWhenEmpty() public {
        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 0);
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== harvest ==========

    function test_harvest_returnsZero_whenFunded() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, 0);
        assertEq(provider.totalAssets(), provider.totalDeposited());
    }

    function test_harvest_returnsZero_whenEmpty() public {
        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, 0);
    }

    function test_harvest_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.harvest(vaultAddr);
    }

    // ========== no yield generation ==========

    function test_noYield_totalAssetsAlwaysEqualsTotalDeposited() public {
        vm.startPrank(vaultAddr);

        provider.deposit(1000e6);
        assertEq(provider.totalAssets(), provider.totalDeposited(), "after deposit");

        provider.withdraw(300e6);
        assertEq(provider.totalAssets(), provider.totalDeposited(), "after withdraw");

        provider.deposit(200e6);
        assertEq(provider.totalAssets(), provider.totalDeposited(), "after second deposit");

        vm.stopPrank();
    }

    // ========== donation (unsolicited transfer) ==========

    function test_donation_breaksInvariant() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Direct transfer bypasses deposit accounting
        usdc.mint(address(provider), 50e6);

        assertEq(provider.totalDeposited(), 1000e6);
        assertEq(provider.totalAssets(), 1050e6);
        assertGt(provider.totalAssets(), provider.totalDeposited());
    }

    function test_donation_recoverableViaHarvest() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Donate tokens directly to provider
        usdc.mint(address(provider), 50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);
        uint256 depositedBefore = provider.totalDeposited();

        // harvest() succeeds because totalAssets > totalDeposited
        vm.expectEmit(address(provider));
        emit IProvider.Harvested(50e6);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, 50e6);
        assertEq(provider.totalDeposited(), depositedBefore);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 50e6);
        // Invariant restored after harvest
        assertEq(provider.totalAssets(), provider.totalDeposited());
    }

    function test_donation_harvestThenNoopAfterSurplusCleared() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(provider), 25e6);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);
        assertEq(harvested, 25e6);

        vm.prank(vaultAddr);
        uint256 secondHarvest = provider.harvest(vaultAddr);
        assertEq(secondHarvest, 0);
    }

    // ========== rescue ==========

    function test_rescue_revertsForUnderlyingAsset() public {
        address owner = makeAddr("owner");
        address treasury = makeAddr("treasury");

        MockVaultForRescue mockVault = new MockVaultForRescue(owner);
        HodlProvider rescueProvider = new HodlProvider(address(mockVault), address(usdc));

        // Deposit some USDC into the provider
        usdc.mint(address(mockVault), 1000e6);
        vm.prank(address(mockVault));
        usdc.approve(address(rescueProvider), type(uint256).max);
        vm.prank(address(mockVault));
        rescueProvider.deposit(1000e6);

        // Attempting to rescue the underlying asset should revert
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(usdc)));
        rescueProvider.rescue(address(usdc), treasury);
    }

    // ========== ERC-165 ==========

    function test_supportsInterface_IProvider() public view {
        assertTrue(provider.supportsInterface(type(IProvider).interfaceId));
    }

    function test_supportsInterface_IERC165() public view {
        assertTrue(provider.supportsInterface(0x01ffc9a7)); // IERC165 interface ID
    }

    // ========== multiple operations ==========

    function test_multipleOperations_trackingAccurate() public {
        vm.startPrank(vaultAddr);
        provider.deposit(500e6);
        provider.deposit(300e6);
        provider.withdraw(100e6);
        provider.deposit(50e6);
        provider.withdraw(250e6);
        vm.stopPrank();

        // 500 + 300 - 100 + 50 - 250 = 500
        assertEq(provider.totalDeposited(), 500e6);
        assertEq(provider.totalAssets(), 500e6);
        assertEq(usdc.balanceOf(address(provider)), 500e6);
    }

    // ========== view functions ==========

    function test_totalAssets_returnsZeroInitially() public view {
        assertEq(provider.totalAssets(), 0);
    }

    function test_totalDeposited_returnsZeroInitially() public view {
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== zero-amount boundaries ==========

    function test_deposit_zeroAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(0);

        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
        assertEq(usdc.balanceOf(address(provider)), 0);
    }

    function test_withdraw_zeroAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        vm.prank(vaultAddr);
        provider.withdraw(0);

        assertEq(provider.totalDeposited(), 500e6);
        assertEq(provider.totalAssets(), 500e6);
        assertEq(usdc.balanceOf(address(provider)), 500e6);
    }

    // ========== fuzz ==========

    function testFuzz_deposit_withdraw_roundTrip(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e6);

        vm.prank(vaultAddr);
        provider.deposit(amount);

        assertEq(provider.totalAssets(), amount);
        assertEq(provider.totalDeposited(), amount);
        assertEq(usdc.balanceOf(address(provider)), amount);

        vm.prank(vaultAddr);
        provider.withdraw(amount);

        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
        assertEq(usdc.balanceOf(address(provider)), 0);
    }

    function testFuzz_deposit_withdrawAll_roundTrip(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e6);

        vm.prank(vaultAddr);
        provider.deposit(amount);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, amount);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    function testFuzz_noYield_invariant(uint256 depositAmt, uint256 withdrawAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);
        withdrawAmt = bound(withdrawAmt, 0, depositAmt);

        vm.startPrank(vaultAddr);
        provider.deposit(depositAmt);
        if (withdrawAmt > 0) provider.withdraw(withdrawAmt);
        vm.stopPrank();

        assertEq(provider.totalAssets(), provider.totalDeposited(), "hodl invariant: no yield");
    }
}
