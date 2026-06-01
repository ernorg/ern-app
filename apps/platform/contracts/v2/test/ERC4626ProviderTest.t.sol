// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {ERC4626Provider} from "src/providers/ERC4626Provider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockERC4626Vault} from "./mocks/MockERC4626Vault.sol";

/// @notice Minimal concrete ERC4626Provider for testing the abstract base logic
contract TestERC4626Provider is ERC4626Provider {
    constructor(address vault_, address asset_, address externalVault_)
        ERC4626Provider(vault_, asset_, externalVault_)
    {}
}

/// @notice Minimal vault with AccessControl for rescue tests
contract MockVaultAC is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

contract ERC4626ProviderTest is Test {
    ERC4626Provider public provider;
    MockERC20 public usdc;
    MockERC4626Vault public externalVault;

    address public vaultAddr;
    address public alice;

    /// @dev ERC4626 previewRedeem/redeem may round down, so yield-related assertions allow 1 wei tolerance
    uint256 internal constant ROUNDING_TOLERANCE = 1;

    function setUp() public {
        vaultAddr = makeAddr("vault");
        alice = makeAddr("alice");

        usdc = new MockERC20("USD Coin", "USDC", 6);
        externalVault = new MockERC4626Vault(address(usdc));

        provider = new TestERC4626Provider(vaultAddr, address(usdc), address(externalVault));

        // Fund vault and approve
        usdc.mint(vaultAddr, 10_000_000e6);
        vm.prank(vaultAddr);
        usdc.approve(address(provider), type(uint256).max);
    }

    // ========== constructor ==========

    function test_constructor_setsImmutables() public view {
        assertEq(provider.vault(), vaultAddr);
        assertEq(provider.asset(), address(usdc));
        assertEq(address(provider.externalVault()), address(externalVault));
    }

    function test_constructor_revertsOnZeroExternalVault() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new TestERC4626Provider(vaultAddr, address(usdc), address(0));
    }

    function test_constructor_revertsOnAssetMismatch() public {
        MockERC20 weth = new MockERC20("Wrapped ETH", "WETH", 18);
        MockERC4626Vault wrongVault = new MockERC4626Vault(address(weth));

        vm.expectRevert(IProvider.AssetMismatch.selector);
        new TestERC4626Provider(vaultAddr, address(usdc), address(wrongVault));
    }

    function test_constructor_approvesExternalVault() public view {
        uint256 allowance = usdc.allowance(address(provider), address(externalVault));
        assertEq(allowance, type(uint256).max);
    }

    // ========== name ==========

    function test_name_includesExternalVaultName() public view {
        // MockERC4626Vault is named "Mock ERC4626 Vault"
        assertEq(provider.name(), "Ern Provider - ERC4626 - Mock ERC4626 Vault");
    }

    // ========== deposit ==========

    function test_deposit_depositsIntoExternalVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);
        assertEq(usdc.balanceOf(address(provider)), 0);
        assertEq(usdc.balanceOf(address(externalVault)), 1000e6);
    }

    function test_deposit_multipleDeposits() public {
        vm.startPrank(vaultAddr);
        provider.deposit(1000e6);
        provider.deposit(500e6);
        vm.stopPrank();

        assertEq(provider.totalAssets(), 1500e6);
        assertEq(provider.totalDeposited(), 1500e6);
    }

    function test_deposit_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(1000e6);
    }

    // ========== withdraw ==========

    function test_withdraw_withdrawsFromExternalVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(400e6);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 400e6);
        assertEq(provider.totalAssets(), 600e6);
        assertEq(provider.totalDeposited(), 600e6);
    }

    function test_withdraw_revertsIfExceedsDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(1001e6);
    }

    function test_withdraw_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(100e6);
    }

    // ========== withdrawAll ==========

    function test_withdrawAll_withdrawsEverything() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Simulate yield
        usdc.mint(address(externalVault), 50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        // withdrawAll redeems all shares — ERC4626 redeem may round down by 1 wei
        assertApproxEqAbs(withdrawn, 1050e6, ROUNDING_TOLERANCE);
        assertApproxEqAbs(usdc.balanceOf(vaultAddr), vaultBefore + 1050e6, ROUNDING_TOLERANCE);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    function test_withdrawAll_noOpWhenEmpty() public {
        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 0);
    }

    // ========== totalAssets / yield tracking ==========

    function test_totalAssets_reflectsYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        assertEq(provider.totalAssets(), 1000e6);

        // Simulate yield by minting underlying to the external vault
        usdc.mint(address(externalVault), 50e6);

        // ERC4626 previewRedeem rounds down — allow 1 wei tolerance
        assertApproxEqAbs(provider.totalAssets(), 1050e6, ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    function test_totalAssets_returnsZeroInitially() public view {
        assertEq(provider.totalAssets(), 0);
    }

    // ========== harvest ==========

    function test_harvest_withdrawsYieldAndTransfers() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(externalVault), 50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        // ERC4626 previewRedeem rounds down — yield may be 1 wei less
        assertApproxEqAbs(yieldAmount, 50e6, ROUNDING_TOLERANCE);
        assertApproxEqAbs(usdc.balanceOf(vaultAddr), vaultBefore + 50e6, ROUNDING_TOLERANCE);
        assertApproxEqAbs(provider.totalAssets(), 1000e6, ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    function test_harvest_revertsIfNotVault() public {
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
        usdc.mint(address(externalVault), 50e6);

        // Compute expected yield (subject to rounding)
        uint256 expectedYield = provider.totalAssets() - provider.totalDeposited();

        vm.prank(vaultAddr);
        vm.expectEmit(false, false, false, true);
        emit IProvider.Harvested(expectedYield);
        provider.harvest(vaultAddr);
    }

    function test_harvest_doesNotAffectTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        usdc.mint(address(externalVault), 50e6);

        uint256 depositedBefore = provider.totalDeposited();

        vm.prank(vaultAddr);
        provider.harvest(vaultAddr);

        assertEq(provider.totalDeposited(), depositedBefore);
    }

    function test_harvest_multipleHarvests() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(externalVault), 50e6);
        vm.prank(vaultAddr);
        uint256 yield1 = provider.harvest(vaultAddr);

        usdc.mint(address(externalVault), 30e6);
        vm.prank(vaultAddr);
        uint256 yield2 = provider.harvest(vaultAddr);

        assertApproxEqAbs(yield1, 50e6, ROUNDING_TOLERANCE);
        assertApproxEqAbs(yield2, 30e6, ROUNDING_TOLERANCE);

        assertApproxEqAbs(provider.totalAssets(), 1000e6, ROUNDING_TOLERANCE * 2);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    // ========== rescue ==========

    function test_rescue_revertsForExternalVaultShares() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        ERC4626Provider acProvider = new TestERC4626Provider(address(acVault), address(usdc), address(externalVault));

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(externalVault)));
        acProvider.rescue(address(externalVault), admin);
    }

    function test_rescue_allowsUnderlying() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        ERC4626Provider acProvider = new TestERC4626Provider(address(acVault), address(usdc), address(externalVault));

        usdc.mint(address(acProvider), 500e6);

        vm.prank(admin);
        acProvider.rescue(address(usdc), admin);

        assertEq(usdc.balanceOf(admin), 500e6);
        assertEq(usdc.balanceOf(address(acProvider)), 0);
    }

    function test_rescue_allowsStrayToken() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        ERC4626Provider acProvider = new TestERC4626Provider(address(acVault), address(usdc), address(externalVault));

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(acProvider), 100e18);

        vm.prank(admin);
        acProvider.rescue(address(stray), admin);

        assertEq(stray.balanceOf(admin), 100e18);
        assertEq(stray.balanceOf(address(acProvider)), 0);
    }

    // ========== dust amount edge cases ==========

    function test_deposit_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        assertEq(provider.totalDeposited(), 1);
        assertEq(provider.totalAssets(), 1);
    }

    function test_deposit_revertsOnZeroSharesMinted() public {
        // First deposit to establish a position, then inflate share price
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Inject massive yield so share price is very high (1 share >> 1 wei of assets)
        usdc.mint(address(externalVault), 1000e6);

        // Now try to deposit 1 wei — should mint 0 shares and revert
        vm.prank(vaultAddr);
        vm.expectRevert(IProvider.ZeroSharesMinted.selector);
        provider.deposit(1);
    }

    function test_withdraw_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(1);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1);
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_harvest_dustYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(externalVault), 1);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        // 1 wei of yield may round to 0 in previewRedeem — both 0 and 1 are acceptable
        assertLe(yieldAmount, 1);
    }

    function test_harvest_dustYieldAfterSharePriceIncrease() public {
        // Deposit a meaningful amount, then inject yield to increase share price
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        // Inject large yield to significantly increase share price
        usdc.mint(address(externalVault), 500e6);

        // Harvest the yield — even with increased share price, principal should be preserved
        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertApproxEqAbs(yieldAmount, 500e6, ROUNDING_TOLERANCE);
        // totalAssets should still cover totalDeposited (no principal donation)
        assertGe(provider.totalAssets() + ROUNDING_TOLERANCE, provider.totalDeposited());
    }

    function test_withdraw_dustAfterSharePriceIncrease() public {
        // Deposit, inject yield to raise share price, then withdraw 1 wei
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        usdc.mint(address(externalVault), 500e6);

        vm.prank(vaultAddr);
        provider.withdraw(1);

        // totalAssets should still cover totalDeposited (no principal donated)
        assertGe(provider.totalAssets() + ROUNDING_TOLERANCE, provider.totalDeposited());
    }

    // ========== full cycle integration ==========

    function test_depositWithdrawHarvest_fullCycle() public {
        vm.prank(vaultAddr);
        provider.deposit(5000e6);
        assertEq(provider.totalAssets(), 5000e6);

        usdc.mint(address(externalVault), 100e6);
        assertApproxEqAbs(provider.totalAssets(), 5100e6, ROUNDING_TOLERANCE);

        vm.prank(vaultAddr);
        provider.withdraw(2000e6);
        assertEq(provider.totalDeposited(), 3000e6);
        assertApproxEqAbs(provider.totalAssets(), 3100e6, ROUNDING_TOLERANCE);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);
        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertApproxEqAbs(yieldAmount, 100e6, ROUNDING_TOLERANCE);
        assertApproxEqAbs(usdc.balanceOf(vaultAddr), vaultBefore + 100e6, ROUNDING_TOLERANCE);

        assertApproxEqAbs(provider.totalAssets(), 3000e6, ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), 3000e6);

        usdc.mint(address(externalVault), 25e6);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();
        assertApproxEqAbs(withdrawn, 3025e6, ROUNDING_TOLERANCE);
    }

    // ========== fuzz tests ==========

    function testFuzz_deposit_withdraw_roundtrip(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e6);

        vm.prank(vaultAddr);
        provider.deposit(amount);

        assertEq(provider.totalAssets(), amount);
        assertEq(provider.totalDeposited(), amount);

        vm.prank(vaultAddr);
        provider.withdraw(amount);

        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    function testFuzz_harvest_yieldAmount(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);
        usdc.mint(address(externalVault), yieldAmt);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        // ERC4626 rounding: harvested may be up to 1 wei less than yieldAmt
        assertApproxEqAbs(harvested, yieldAmt, ROUNDING_TOLERANCE);
        assertApproxEqAbs(usdc.balanceOf(vaultAddr), vaultBefore + yieldAmt, ROUNDING_TOLERANCE);
        assertApproxEqAbs(provider.totalAssets(), depositAmt, ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), depositAmt);
    }

    function testFuzz_deposit_partialWithdraw(uint256 depositAmt, uint256 withdrawAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);
        withdrawAmt = bound(withdrawAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);

        vm.prank(vaultAddr);
        provider.withdraw(withdrawAmt);

        uint256 remaining = depositAmt - withdrawAmt;
        assertEq(provider.totalAssets(), remaining);
        assertEq(provider.totalDeposited(), remaining);
    }
}
