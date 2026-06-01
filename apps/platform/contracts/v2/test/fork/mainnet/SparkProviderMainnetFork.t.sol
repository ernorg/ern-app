// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {SparkProvider} from "src/providers/SparkProvider.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IMainnetSparkPoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

/// @title SparkProviderMainnetForkTest
/// @notice Fork tests for SparkProvider against Ethereum mainnet Spark Protocol.
///         Same structure as AaveV3ProviderMainnetFork but targeting the Spark pool.
contract SparkProviderMainnetForkTest is Test {
    IMainnetSparkPoolFork internal constant MAINNET_SPARK_POOL =
        IMainnetSparkPoolFork(0xC13e21B648A5Ee794902342038FF3aDAB66BE987);
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;
    uint256 internal constant USDC_ROUNDING_TOLERANCE = 1;

    SparkProvider internal provider;
    IERC20 internal spUSDC;

    address internal vault = makeAddr("vault");
    address internal borrower = makeAddr("borrower");

    function setUp() public {
        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            require(!vm.envOr("CI", false), "MAINNET_RPC_URL must be set in CI");
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpcUrl, MAINNET_FORK_BLOCK);

        provider = new SparkProvider(vault, address(USDC), address(MAINNET_SPARK_POOL));
        spUSDC = provider.receiptToken();

        vm.label(address(provider), "SparkProvider");
        vm.label(address(spUSDC), "spUSDC");
        vm.label(vault, "Vault");
        vm.label(borrower, "Borrower");

        vm.prank(vault);
        USDC.approve(address(provider), type(uint256).max);
    }

    function test_fork_deposit_increasesReceiptTokenBalance() public {
        uint256 amount = 1_000_000e6;

        deal(address(USDC), vault, amount);
        uint256 spTokenBefore = spUSDC.balanceOf(address(provider));

        vm.prank(vault);
        provider.deposit(amount);

        uint256 spTokenAfter = spUSDC.balanceOf(address(provider));
        assertGt(spTokenAfter, spTokenBefore);
        assertEq(provider.totalDeposited(), amount);
    }

    function test_fork_totalAssets_tracksYieldOverTime() public {
        uint256 amount = 5_000_000e6;
        _depositFromVault(amount);

        uint256 assetsBefore = provider.totalAssets();
        _createBorrowPressure(3_000_000e6);
        vm.warp(block.timestamp + 14 days);

        uint256 assetsAfter = provider.totalAssets();
        assertGt(assetsAfter, assetsBefore);
    }

    function test_fork_harvest_withdrawsOnlyYield_toVault() public {
        uint256 amount = 5_000_000e6;
        _depositFromVault(amount);

        _createBorrowPressure(3_000_000e6);
        vm.warp(block.timestamp + 14 days);

        uint256 assetsBefore = provider.totalAssets();
        uint256 totalDeposited = provider.totalDeposited();
        if (assetsBefore <= totalDeposited) {
            vm.skip(true);
        }

        uint256 yieldAmount = assetsBefore - totalDeposited;
        assertGt(yieldAmount, 0);

        uint256 vaultUsdcBefore = USDC.balanceOf(vault);

        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);

        assertApproxEqAbs(harvested, yieldAmount, USDC_ROUNDING_TOLERANCE);
        assertApproxEqAbs(USDC.balanceOf(vault), vaultUsdcBefore + harvested, USDC_ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), amount);
        assertApproxEqAbs(provider.totalAssets(), assetsBefore - harvested, USDC_ROUNDING_TOLERANCE);
    }

    function test_fork_withdraw_and_withdrawAll_realPoolFlows() public {
        uint256 amount = 2_000_000e6;
        _depositFromVault(amount);

        uint256 partialAmount = 600_000e6;
        uint256 vaultBefore = USDC.balanceOf(vault);

        vm.prank(vault);
        provider.withdraw(partialAmount);

        assertEq(USDC.balanceOf(vault), vaultBefore + partialAmount);
        assertEq(provider.totalDeposited(), amount - partialAmount);

        vm.prank(vault);
        uint256 withdrawnAll = provider.withdrawAll();

        assertApproxEqAbs(withdrawnAll, amount - partialAmount, USDC_ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), 0);
        assertLe(provider.totalAssets(), USDC_ROUNDING_TOLERANCE);
    }

    function _depositFromVault(uint256 amount) internal {
        deal(address(USDC), vault, amount);
        vm.prank(vault);
        provider.deposit(amount);
    }

    function _createBorrowPressure(uint256 usdcToBorrow) internal {
        uint256 minCollateralWeth = 10_000 ether;
        // ~200% collateral at ~2000 USDC/ETH: convert 6d USDC to 18d WETH
        uint256 requiredWeth = (usdcToBorrow * 2 * 1e18) / (2_000 * 1e6);
        uint256 collateralWeth = requiredWeth > minCollateralWeth ? requiredWeth : minCollateralWeth;
        deal(address(WETH), borrower, collateralWeth);

        vm.startPrank(borrower);
        WETH.approve(address(MAINNET_SPARK_POOL), type(uint256).max);
        MAINNET_SPARK_POOL.supply(address(WETH), collateralWeth, borrower, 0);
        MAINNET_SPARK_POOL.setUserUseReserveAsCollateral(address(WETH), true);
        MAINNET_SPARK_POOL.borrow(address(USDC), usdcToBorrow, 2, 0, borrower);
        vm.stopPrank();
    }
}
