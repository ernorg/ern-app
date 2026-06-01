// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

import {SparkProvider} from "src/providers/SparkProvider.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @notice Minimal vault with AccessControl for fork tests
contract MockVaultForFork is AccessControl {
    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
    }
}

/// @title SparkProviderForkTest
/// @notice Fork tests for SparkProvider against Ethereum mainnet Spark Protocol
contract SparkProviderForkTest is Test {
    // Mainnet addresses
    address constant SPARK_POOL = 0xC13e21B648A5Ee794902342038FF3aDAB66BE987;
    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant SP_USDC = 0x377C3bd93f2a2984E1E7bE6A5C22c525eD4A4815;

    // Pinned block for deterministic fork tests
    uint256 constant FORK_BLOCK = 24_543_900;

    SparkProvider public provider;
    MockVaultForFork public mockVault;
    IERC20 public usdc;
    IERC20 public spUsdc;

    address public owner;

    function setUp() public {
        owner = address(this);

        // Create fork — use MAINNET_RPC_URL if set, otherwise fall back to public RPC
        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            rpcUrl = "https://ethereum-rpc.publicnode.com";
        }

        uint256 forkId = vm.createFork(rpcUrl);
        vm.rollFork(forkId, FORK_BLOCK);
        vm.selectFork(forkId);

        usdc = IERC20(USDC);
        spUsdc = IERC20(SP_USDC);

        // Deploy mock vault and provider
        mockVault = new MockVaultForFork();
        provider = new SparkProvider(address(mockVault), USDC, SPARK_POOL);

        // Fund the mock vault with USDC
        deal(USDC, address(mockVault), 1_000_000e6);

        // Approve provider from vault
        vm.prank(address(mockVault));
        usdc.approve(address(provider), type(uint256).max);

        // Labels for trace readability
        vm.label(SPARK_POOL, "SparkPool");
        vm.label(USDC, "USDC");
        vm.label(SP_USDC, "spUSDC");
        vm.label(address(mockVault), "MockVault");
        vm.label(address(provider), "SparkProvider");
    }

    // ========== deposit ==========

    function test_fork_deposit_suppliesToSparkPool() public {
        uint256 depositAmount = 10_000e6;

        uint256 vaultUsdcBefore = usdc.balanceOf(address(mockVault));
        uint256 spTokenBefore = spUsdc.balanceOf(address(provider));

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        // USDC moved from vault
        assertEq(usdc.balanceOf(address(mockVault)), vaultUsdcBefore - depositAmount);
        // Provider received spTokens
        assertApproxEqAbs(spUsdc.balanceOf(address(provider)), spTokenBefore + depositAmount, 1);
        // totalAssets reflects the deposit
        assertApproxEqAbs(provider.totalAssets(), depositAmount, 1);
        // totalDeposited tracks the principal
        assertEq(provider.totalDeposited(), depositAmount);
    }

    function test_fork_deposit_multipleDeposits() public {
        vm.startPrank(address(mockVault));
        provider.deposit(5_000e6);
        provider.deposit(3_000e6);
        provider.deposit(2_000e6);
        vm.stopPrank();

        assertEq(provider.totalDeposited(), 10_000e6);
        assertApproxEqAbs(provider.totalAssets(), 10_000e6, 2);
    }

    // ========== yield accrual ==========

    function test_fork_yieldAccrual_totalAssetsGrowsOverTime() public {
        uint256 depositAmount = 100_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        uint256 assetsBefore = provider.totalAssets();

        // Fast-forward 30 days
        vm.warp(block.timestamp + 30 days);
        // Roll forward blocks too (approximate: 1 block every 12s)
        vm.roll(block.number + (30 days / 12));

        uint256 assetsAfter = provider.totalAssets();

        // totalAssets should have grown due to interest
        assertGt(assetsAfter, assetsBefore, "totalAssets should grow over time");
        // totalDeposited should remain unchanged
        assertEq(provider.totalDeposited(), depositAmount);
        // yield = totalAssets - totalDeposited
        uint256 yield_ = assetsAfter - depositAmount;
        assertGt(yield_, 0, "yield should be positive");
    }

    // ========== withdraw ==========

    function test_fork_withdraw_returnsCorrectAmount() public {
        uint256 depositAmount = 50_000e6;
        uint256 withdrawAmount = 20_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        uint256 vaultUsdcBefore = usdc.balanceOf(address(mockVault));

        vm.prank(address(mockVault));
        provider.withdraw(withdrawAmount);

        assertEq(usdc.balanceOf(address(mockVault)), vaultUsdcBefore + withdrawAmount);
        assertEq(provider.totalDeposited(), depositAmount - withdrawAmount);
        assertApproxEqAbs(provider.totalAssets(), depositAmount - withdrawAmount, 1);
    }

    function test_fork_withdraw_fullPrincipal() public {
        uint256 depositAmount = 50_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        uint256 vaultUsdcBefore = usdc.balanceOf(address(mockVault));

        vm.prank(address(mockVault));
        provider.withdraw(depositAmount);

        assertEq(usdc.balanceOf(address(mockVault)), vaultUsdcBefore + depositAmount);
        assertEq(provider.totalDeposited(), 0);
    }

    function test_fork_withdraw_revertsIfExceedsTotalDeposited() public {
        vm.prank(address(mockVault));
        provider.deposit(10_000e6);

        vm.prank(address(mockVault));
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(15_000e6);
    }

    // ========== withdrawAll ==========

    function test_fork_withdrawAll_includesAccruedYield() public {
        uint256 depositAmount = 100_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        // Fast-forward to accrue yield
        vm.warp(block.timestamp + 30 days);
        vm.roll(block.number + (30 days / 12));

        uint256 totalAssetsBeforeWithdraw = provider.totalAssets();
        assertGt(totalAssetsBeforeWithdraw, depositAmount, "yield should have accrued");

        uint256 vaultUsdcBefore = usdc.balanceOf(address(mockVault));

        vm.prank(address(mockVault));
        uint256 withdrawn = provider.withdrawAll();

        // Should withdraw principal + yield
        assertGt(withdrawn, depositAmount, "withdrawAll should include yield");
        assertApproxEqAbs(withdrawn, totalAssetsBeforeWithdraw, 1);
        assertEq(usdc.balanceOf(address(mockVault)), vaultUsdcBefore + withdrawn);
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_fork_withdrawAll_withoutYield() public {
        uint256 depositAmount = 50_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        uint256 vaultUsdcBefore = usdc.balanceOf(address(mockVault));

        vm.prank(address(mockVault));
        uint256 withdrawn = provider.withdrawAll();

        // Without time warp, should get back approximately what was deposited
        assertApproxEqAbs(withdrawn, depositAmount, 1);
        assertEq(usdc.balanceOf(address(mockVault)), vaultUsdcBefore + withdrawn);
    }

    // ========== deposit + yield + partial withdraw ==========

    function test_fork_depositYieldWithdrawCycle() public {
        uint256 depositAmount = 100_000e6;

        // Step 1: Deposit
        vm.prank(address(mockVault));
        provider.deposit(depositAmount);
        assertApproxEqAbs(provider.totalAssets(), depositAmount, 1);

        // Step 2: Accrue yield
        vm.warp(block.timestamp + 30 days);
        vm.roll(block.number + (30 days / 12));

        uint256 totalWithYield = provider.totalAssets();
        uint256 yield_ = totalWithYield - depositAmount;
        assertGt(yield_, 0, "should have accrued yield");

        // Step 3: Partial withdraw (half of principal)
        vm.prank(address(mockVault));
        provider.withdraw(50_000e6);

        // totalDeposited should be half
        assertEq(provider.totalDeposited(), 50_000e6);
        // totalAssets should still include remaining principal + full yield
        assertGt(provider.totalAssets(), 50_000e6, "should still have yield on remaining");

        // Step 4: WithdrawAll to get remaining principal + yield
        vm.prank(address(mockVault));
        uint256 remaining = provider.withdrawAll();

        assertGt(remaining, 50_000e6, "remaining should include accrued yield");
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    // ========== harvest ==========

    function test_fork_harvest_withdrawsYieldToVault() public {
        uint256 depositAmount = 100_000e6;

        vm.prank(address(mockVault));
        provider.deposit(depositAmount);

        // Fast-forward to accrue yield
        vm.warp(block.timestamp + 30 days);
        vm.roll(block.number + (30 days / 12));

        uint256 totalBefore = provider.totalAssets();
        assertGt(totalBefore, depositAmount, "yield should have accrued");

        uint256 vaultBefore = usdc.balanceOf(address(mockVault));

        vm.prank(address(mockVault));
        uint256 yieldAmount = provider.harvest(address(mockVault));

        assertGt(yieldAmount, 0, "harvest should return yield");
        assertEq(usdc.balanceOf(address(mockVault)), vaultBefore + yieldAmount);
        // After harvest, totalAssets should equal totalDeposited
        assertApproxEqAbs(provider.totalAssets(), depositAmount, 1);
        assertEq(provider.totalDeposited(), depositAmount);
    }

    // ========== access control ==========

    function test_fork_onlyVault_deposit() public {
        vm.prank(address(0xdead));
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(1000e6);
    }

    function test_fork_onlyVault_withdraw() public {
        vm.prank(address(0xdead));
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(1000e6);
    }

    function test_fork_onlyVault_withdrawAll() public {
        vm.prank(address(0xdead));
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdrawAll();
    }

    // ========== view functions ==========

    function test_fork_viewFunctions() public view {
        assertEq(provider.vault(), address(mockVault));
        assertEq(provider.asset(), USDC);
        assertEq(address(provider.pool()), SPARK_POOL);
        assertEq(address(provider.receiptToken()), SP_USDC);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }
}
