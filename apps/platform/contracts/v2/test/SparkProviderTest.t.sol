// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {SparkProvider} from "src/providers/SparkProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockAavePool} from "./mocks/MockAavePool.sol";

/// @notice Minimal vault with AccessControl for rescue tests
contract MockVaultForSparkRescue is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

/// @title SparkProviderTest
/// @notice Smoke tests for SparkProvider. Full Provider logic is covered by AaveV3ProviderTest;
///         these tests verify SparkProvider deploys correctly and basic operations pass through.
contract SparkProviderTest is Test {
    SparkProvider public provider;
    MockERC20 public usdc;
    MockAavePool public pool;

    address public vaultAddr;

    function setUp() public {
        vaultAddr = makeAddr("vault");

        usdc = new MockERC20("USD Coin", "USDC", 6);

        pool = new MockAavePool();
        pool.addReserve(address(usdc));

        provider = new SparkProvider(vaultAddr, address(usdc), address(pool));

        usdc.mint(vaultAddr, 1_000_000e6);
        vm.prank(vaultAddr);
        usdc.approve(address(provider), type(uint256).max);
    }

    // ========== constructor ==========

    function test_constructor_setsImmutables() public view {
        assertEq(provider.vault(), vaultAddr);
        assertEq(provider.asset(), address(usdc));
        assertEq(address(provider.pool()), address(pool));
        assertEq(address(provider.receiptToken()), pool.getReserveData(address(usdc)).aTokenAddress);
    }

    function test_constructor_approvesPool() public view {
        uint256 allowance = usdc.allowance(address(provider), address(pool));
        assertEq(allowance, type(uint256).max);
    }

    function test_constructor_revertsOnZeroPool() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new SparkProvider(vaultAddr, address(usdc), address(0));
    }

    // ========== name ==========

    function test_name_returnsSpark() public view {
        assertEq(provider.name(), "Ern Provider - Spark");
    }

    // ========== deposit / withdraw smoke ==========

    function test_deposit_and_withdraw() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        assertEq(provider.totalAssets(), 500e6);
        assertEq(provider.totalDeposited(), 500e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(200e6);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 200e6);
        assertEq(provider.totalAssets(), 300e6);
        assertEq(provider.totalDeposited(), 300e6);
    }

    function test_withdrawAll_includesYield() public {
        vm.prank(vaultAddr);
        provider.deposit(500e6);

        pool.simulateYield(address(usdc), address(provider), 25e6);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 525e6);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== harvest smoke ==========

    function test_harvest_withdrawsYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        pool.simulateYield(address(usdc), address(provider), 50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 50e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 50e6);
        assertEq(provider.totalAssets(), 1000e6);
    }

    // ========== rescue (receipt token protection) ==========

    function test_rescue_revertsForReceiptToken() public {
        address admin = makeAddr("admin");
        MockVaultForSparkRescue acVault = new MockVaultForSparkRescue(admin);

        SparkProvider acProvider = new SparkProvider(address(acVault), address(usdc), address(pool));

        address rt = address(acProvider.receiptToken());

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        acProvider.rescue(rt, admin);
    }

    function test_rescue_allowsUnderlying() public {
        address admin = makeAddr("admin");
        MockVaultForSparkRescue acVault = new MockVaultForSparkRescue(admin);

        SparkProvider acProvider = new SparkProvider(address(acVault), address(usdc), address(pool));

        usdc.mint(address(acProvider), 500e6);

        vm.prank(admin);
        acProvider.rescue(address(usdc), admin);

        assertEq(usdc.balanceOf(admin), 500e6);
        assertEq(usdc.balanceOf(address(acProvider)), 0);
    }

    function test_rescue_allowsStrayToken() public {
        address admin = makeAddr("admin");
        MockVaultForSparkRescue acVault = new MockVaultForSparkRescue(admin);

        SparkProvider acProvider = new SparkProvider(address(acVault), address(usdc), address(pool));

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(acProvider), 100e18);

        vm.prank(admin);
        acProvider.rescue(address(stray), admin);

        assertEq(stray.balanceOf(admin), 100e18);
        assertEq(stray.balanceOf(address(acProvider)), 0);
    }
}
