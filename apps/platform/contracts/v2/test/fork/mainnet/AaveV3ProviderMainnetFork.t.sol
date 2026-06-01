// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IMainnetAavePoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

contract AaveV3ProviderMainnetForkTest is Test {
    IMainnetAavePoolFork internal constant MAINNET_AAVE_POOL =
        IMainnetAavePoolFork(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2);
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;
    uint256 internal constant USDC_ROUNDING_TOLERANCE = 1;

    AaveV3Provider internal provider;
    IERC20 internal aUSDC;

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

        provider = new AaveV3Provider(vault, address(USDC), address(MAINNET_AAVE_POOL));
        aUSDC = provider.receiptToken();

        vm.label(address(provider), "AaveV3Provider");
        vm.label(address(aUSDC), "aUSDC");
        vm.label(vault, "Vault");
        vm.label(borrower, "Borrower");

        vm.prank(vault);
        USDC.approve(address(provider), type(uint256).max);
    }

    function test_fork_deposit_increasesReceiptTokenBalance() public {
        uint256 amount = 1_000_000e6;

        deal(address(USDC), vault, amount);
        uint256 aTokenBefore = aUSDC.balanceOf(address(provider));

        vm.prank(vault);
        provider.deposit(amount);

        uint256 aTokenAfter = aUSDC.balanceOf(address(provider));
        assertGt(aTokenAfter, aTokenBefore);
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

    function test_fork_withdraw_reverts_when_poolLiquidityConstrained() public {
        uint256 amount = 12_000_000e6;
        _depositFromVault(amount);

        uint256 poolLiquidity = USDC.balanceOf(address(aUSDC));
        if (poolLiquidity <= amount) {
            vm.skip(true);
        }

        uint256 drainTarget = poolLiquidity - amount + 1;
        bool pressureCreated = _tryCreateBorrowPressure(drainTarget);
        if (!pressureCreated) {
            vm.skip(true);
        }

        uint256 liquidityAfterDrain = USDC.balanceOf(address(aUSDC));
        if (liquidityAfterDrain >= amount) {
            vm.skip(true);
        }

        vm.prank(vault);
        vm.expectRevert();
        provider.withdraw(amount);
    }

    function _depositFromVault(uint256 amount) internal {
        deal(address(USDC), vault, amount);
        vm.prank(vault);
        provider.deposit(amount);
    }

    function _createBorrowPressure(uint256 usdcToBorrow) internal {
        uint256 minCollateralWeth = 10_000 ether;
        uint256 dynamicCollateralWeth = (usdcToBorrow * 20) / 1e9;
        uint256 collateralWeth = dynamicCollateralWeth > minCollateralWeth ? dynamicCollateralWeth : minCollateralWeth;
        deal(address(WETH), borrower, collateralWeth);

        vm.startPrank(borrower);
        WETH.approve(address(MAINNET_AAVE_POOL), type(uint256).max);
        MAINNET_AAVE_POOL.supply(address(WETH), collateralWeth, borrower, 0);
        MAINNET_AAVE_POOL.setUserUseReserveAsCollateral(address(WETH), true);
        MAINNET_AAVE_POOL.borrow(address(USDC), usdcToBorrow, 2, 0, borrower);
        vm.stopPrank();
    }

    function _tryCreateBorrowPressure(uint256 usdcToBorrow) internal returns (bool) {
        try this.createBorrowPressureExternal(usdcToBorrow) {
            return true;
        } catch {
            return false;
        }
    }

    function createBorrowPressureExternal(uint256 usdcToBorrow) external {
        require(msg.sender == address(this));
        _createBorrowPressure(usdcToBorrow);
    }
}
