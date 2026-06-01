// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IAavePoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

/// @title AaveV3ProviderForkBase
/// @notice Abstract base for Aave V3 provider fork tests. Override the virtual getters
///         to target a specific chain. Each concrete test contract only needs ~20 lines.
abstract contract AaveV3ProviderForkBase is Test {
    uint256 internal constant USDC_ROUNDING_TOLERANCE = 1;

    AaveV3Provider internal provider;
    IERC20 internal receiptToken;

    address internal vault = makeAddr("vault");
    address internal borrower = makeAddr("borrower");

    // ──────────────────────────────────────────────
    //  Chain-specific — override in concrete tests
    // ──────────────────────────────────────────────
    function _rpcEnvVar() internal pure virtual returns (string memory);
    function _pool() internal pure virtual returns (address);
    function _usdc() internal pure virtual returns (address);
    function _weth() internal pure virtual returns (address);
    function _forkBlock() internal pure virtual returns (uint256); // 0 = latest

    function setUp() public {
        string memory rpcUrl;
        try vm.envString(_rpcEnvVar()) returns (string memory url) {
            rpcUrl = url;
        } catch {
            require(!vm.envOr("CI", false), string.concat(_rpcEnvVar(), " must be set in CI"));
            vm.skip(true);
            return;
        }

        uint256 blockNum = _forkBlock();
        if (blockNum > 0) {
            vm.createSelectFork(rpcUrl, blockNum);
        } else {
            vm.createSelectFork(rpcUrl);
        }

        provider = new AaveV3Provider(vault, _usdc(), _pool());
        receiptToken = provider.receiptToken();

        vm.label(address(provider), "AaveV3Provider");
        vm.label(address(receiptToken), "receiptToken");
        vm.label(vault, "Vault");
        vm.label(borrower, "Borrower");

        vm.prank(vault);
        IERC20(_usdc()).approve(address(provider), type(uint256).max);
    }

    function test_fork_deposit_increasesReceiptTokenBalance() public {
        uint256 amount = 1_000_000e6;

        deal(_usdc(), vault, amount);
        uint256 receiptBefore = receiptToken.balanceOf(address(provider));

        vm.prank(vault);
        provider.deposit(amount);

        uint256 receiptAfter = receiptToken.balanceOf(address(provider));
        assertGt(receiptAfter, receiptBefore);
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

        uint256 vaultUsdcBefore = IERC20(_usdc()).balanceOf(vault);

        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);

        assertApproxEqAbs(harvested, yieldAmount, USDC_ROUNDING_TOLERANCE);
        assertApproxEqAbs(IERC20(_usdc()).balanceOf(vault), vaultUsdcBefore + harvested, USDC_ROUNDING_TOLERANCE);
        assertEq(provider.totalDeposited(), amount);
        assertApproxEqAbs(provider.totalAssets(), assetsBefore - harvested, USDC_ROUNDING_TOLERANCE);
    }

    function test_fork_withdraw_and_withdrawAll_realPoolFlows() public {
        uint256 amount = 2_000_000e6;
        _depositFromVault(amount);

        uint256 partialAmount = 600_000e6;
        uint256 vaultBefore = IERC20(_usdc()).balanceOf(vault);

        vm.prank(vault);
        provider.withdraw(partialAmount);

        assertEq(IERC20(_usdc()).balanceOf(vault), vaultBefore + partialAmount);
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

        uint256 poolLiquidity = IERC20(_usdc()).balanceOf(address(receiptToken));
        if (poolLiquidity <= amount) {
            vm.skip(true);
        }

        uint256 drainTarget = poolLiquidity - amount + 1;
        bool pressureCreated = _tryCreateBorrowPressure(drainTarget);
        if (!pressureCreated) {
            vm.skip(true);
        }

        uint256 liquidityAfterDrain = IERC20(_usdc()).balanceOf(address(receiptToken));
        if (liquidityAfterDrain >= amount) {
            vm.skip(true);
        }

        vm.prank(vault);
        vm.expectRevert();
        provider.withdraw(amount);
    }

    // ──────────────────────────
    //  Helpers
    // ──────────────────────────

    function _depositFromVault(uint256 amount) internal {
        deal(_usdc(), vault, amount);
        vm.prank(vault);
        provider.deposit(amount);
    }

    function _createBorrowPressure(uint256 usdcToBorrow) internal {
        IAavePoolFork pool = IAavePoolFork(_pool());
        address weth = _weth();

        uint256 minCollateralWeth = 10_000 ether;
        // ~200% collateral at ~2000 USDC/ETH: convert 6d USDC to 18d WETH
        uint256 requiredWeth = (usdcToBorrow * 2 * 1e18) / (2_000 * 1e6);
        uint256 collateralWeth = requiredWeth > minCollateralWeth ? requiredWeth : minCollateralWeth;
        deal(weth, borrower, collateralWeth);

        vm.startPrank(borrower);
        IERC20(weth).approve(address(pool), type(uint256).max);
        pool.supply(weth, collateralWeth, borrower, 0);
        pool.setUserUseReserveAsCollateral(weth, true);
        pool.borrow(_usdc(), usdcToBorrow, 2, 0, borrower);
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
