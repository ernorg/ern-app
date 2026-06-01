// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

import {IRescuable} from "src/interfaces/IRescuable.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {SparkProvider} from "src/providers/SparkProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockAavePool} from "./mocks/MockAavePool.sol";

/// @notice Minimal vault with AccessControl for rescue authorization
contract RescueVault is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

/// @title ProviderRescueProtection
/// @notice Fuzz and invariant tests verifying that every token held during normal Provider
///         operations is protected from rescue. Covers AaveV3Provider, SparkProvider, and
///         HodlProvider per ERN-398.
contract ProviderRescueProtection is Test {
    AaveV3Provider public aaveProvider;
    SparkProvider public sparkProvider;
    HodlProvider public hodlProvider;

    RescueVault public vault;
    MockERC20 public usdc;
    MockAavePool public aavePool;
    MockAavePool public sparkPool;

    address public admin;
    address public treasury;

    function setUp() public {
        admin = makeAddr("admin");
        treasury = makeAddr("treasury");

        vault = new RescueVault(admin);
        usdc = new MockERC20("USD Coin", "USDC", 6);

        // Aave pool + provider
        aavePool = new MockAavePool();
        aavePool.addReserve(address(usdc));
        aaveProvider = new AaveV3Provider(address(vault), address(usdc), address(aavePool));

        // Spark pool + provider (separate pool instance)
        sparkPool = new MockAavePool();
        sparkPool.addReserve(address(usdc));
        sparkProvider = new SparkProvider(address(vault), address(usdc), address(sparkPool));

        // Hodl provider
        hodlProvider = new HodlProvider(address(vault), address(usdc));

        // Fund vault and approve all providers
        usdc.mint(address(vault), 10_000_000e6);
        vm.startPrank(address(vault));
        usdc.approve(address(aaveProvider), type(uint256).max);
        usdc.approve(address(sparkProvider), type(uint256).max);
        usdc.approve(address(hodlProvider), type(uint256).max);
        vm.stopPrank();
    }

    // ========== AaveV3Provider: receipt token is protected ==========

    function test_aave_rescue_revertsForReceiptToken() public {
        // Deposit so the provider holds aTokens
        vm.prank(address(vault));
        aaveProvider.deposit(1000e6);

        address rt = address(aaveProvider.receiptToken());
        assertGt(IERC20(rt).balanceOf(address(aaveProvider)), 0, "provider should hold receipt tokens");

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);
    }

    function test_aave_rescue_allowsUnderlying() public {
        usdc.mint(address(aaveProvider), 1000e6);

        vm.prank(admin);
        aaveProvider.rescue(address(usdc), treasury);

        assertEq(usdc.balanceOf(treasury), 1000e6);
        assertEq(usdc.balanceOf(address(aaveProvider)), 0);
    }

    function testFuzz_aave_rescue_revertsForReceiptToken(uint256 depositAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);

        vm.prank(address(vault));
        aaveProvider.deposit(depositAmt);

        address rt = address(aaveProvider.receiptToken());

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);
    }

    function testFuzz_aave_rescue_allowsUnderlying(uint256 depositAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);

        vm.prank(address(vault));
        aaveProvider.deposit(depositAmt);

        // Simulate idle underlying sitting in the provider
        uint256 idleAmount = 500e6;
        usdc.mint(address(aaveProvider), idleAmount);

        vm.prank(admin);
        aaveProvider.rescue(address(usdc), treasury);

        assertEq(usdc.balanceOf(treasury), idleAmount);
        assertEq(usdc.balanceOf(address(aaveProvider)), 0);
    }

    /// @notice After deposit + yield, receipt token remains protected; underlying can be rescued
    function testFuzz_aave_rescue_protectedAfterYield(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        vm.prank(address(vault));
        aaveProvider.deposit(depositAmt);

        aavePool.simulateYield(address(usdc), address(aaveProvider), yieldAmt);

        address rt = address(aaveProvider.receiptToken());

        vm.startPrank(admin);

        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);

        vm.stopPrank();
    }

    // ========== SparkProvider: receipt token is protected ==========

    function test_spark_rescue_revertsForReceiptToken() public {
        vm.prank(address(vault));
        sparkProvider.deposit(1000e6);

        address rt = address(sparkProvider.receiptToken());
        assertGt(IERC20(rt).balanceOf(address(sparkProvider)), 0, "provider should hold receipt tokens");

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        sparkProvider.rescue(rt, treasury);
    }

    function test_spark_rescue_allowsUnderlying() public {
        usdc.mint(address(sparkProvider), 1000e6);

        vm.prank(admin);
        sparkProvider.rescue(address(usdc), treasury);

        assertEq(usdc.balanceOf(treasury), 1000e6);
        assertEq(usdc.balanceOf(address(sparkProvider)), 0);
    }

    function testFuzz_spark_rescue_revertsForReceiptToken(uint256 depositAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);

        vm.prank(address(vault));
        sparkProvider.deposit(depositAmt);

        address rt = address(sparkProvider.receiptToken());

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        sparkProvider.rescue(rt, treasury);
    }

    function testFuzz_spark_rescue_allowsUnderlying(uint256 depositAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);

        vm.prank(address(vault));
        sparkProvider.deposit(depositAmt);

        // Simulate idle underlying sitting in the provider
        uint256 idleAmount = 500e6;
        usdc.mint(address(sparkProvider), idleAmount);

        vm.prank(admin);
        sparkProvider.rescue(address(usdc), treasury);

        assertEq(usdc.balanceOf(treasury), idleAmount);
        assertEq(usdc.balanceOf(address(sparkProvider)), 0);
    }

    function testFuzz_spark_rescue_protectedAfterYield(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        vm.prank(address(vault));
        sparkProvider.deposit(depositAmt);

        sparkPool.simulateYield(address(usdc), address(sparkProvider), yieldAmt);

        address rt = address(sparkProvider.receiptToken());

        vm.startPrank(admin);

        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        sparkProvider.rescue(rt, treasury);

        vm.stopPrank();
    }

    // ========== HodlProvider: underlying is protected ==========

    function test_hodl_rescue_revertsForUnderlying() public {
        vm.prank(address(vault));
        hodlProvider.deposit(1000e6);

        assertGt(usdc.balanceOf(address(hodlProvider)), 0, "provider should hold underlying");

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(usdc)));
        hodlProvider.rescue(address(usdc), treasury);
    }

    function testFuzz_hodl_rescue_revertsForUnderlying(uint256 depositAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);

        vm.prank(address(vault));
        hodlProvider.deposit(depositAmt);

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(usdc)));
        hodlProvider.rescue(address(usdc), treasury);
    }

    // ========== Stray tokens CAN be rescued across all providers ==========

    function testFuzz_aave_rescue_allowsStrayToken(uint256 amount) public {
        amount = bound(amount, 1, type(uint128).max);

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(aaveProvider), amount);

        vm.prank(admin);
        aaveProvider.rescue(address(stray), treasury);

        assertEq(stray.balanceOf(address(aaveProvider)), 0);
        assertEq(stray.balanceOf(treasury), amount);
    }

    function testFuzz_spark_rescue_allowsStrayToken(uint256 amount) public {
        amount = bound(amount, 1, type(uint128).max);

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(sparkProvider), amount);

        vm.prank(admin);
        sparkProvider.rescue(address(stray), treasury);

        assertEq(stray.balanceOf(address(sparkProvider)), 0);
        assertEq(stray.balanceOf(treasury), amount);
    }

    function testFuzz_hodl_rescue_allowsStrayToken(uint256 amount) public {
        amount = bound(amount, 1, type(uint128).max);

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(hodlProvider), amount);

        vm.prank(admin);
        hodlProvider.rescue(address(stray), treasury);

        assertEq(stray.balanceOf(address(hodlProvider)), 0);
        assertEq(stray.balanceOf(treasury), amount);
    }

    // ========== Cross-provider: deposit then attempt rescue across lifecycle ==========

    /// @notice Full lifecycle: deposit → yield → harvest → attempt rescue at each step
    function testFuzz_aave_rescue_protectedThroughLifecycle(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        address rt = address(aaveProvider.receiptToken());

        // Step 1: deposit
        vm.prank(address(vault));
        aaveProvider.deposit(depositAmt);

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);

        // Step 2: yield accrues
        aavePool.simulateYield(address(usdc), address(aaveProvider), yieldAmt);

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);

        // Step 3: harvest
        vm.prank(address(vault));
        aaveProvider.harvest(address(vault));

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        aaveProvider.rescue(rt, treasury);

        // Step 4: partial withdraw
        uint256 withdrawAmt = depositAmt / 2;
        if (withdrawAmt > 0) {
            vm.prank(address(vault));
            aaveProvider.withdraw(withdrawAmt);

            vm.prank(admin);
            vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
            aaveProvider.rescue(rt, treasury);
        }
    }
}
