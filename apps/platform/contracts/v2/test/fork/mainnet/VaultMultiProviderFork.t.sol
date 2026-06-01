// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {SparkProvider} from "src/providers/SparkProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IMainnetPoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

/// @title VaultMultiProviderForkTest
/// @notice Vault with real Aave + real Spark providers: deposit with 60/40 split,
///         accrue yield on both, harvest both in single call, rebalance to 50/50,
///         and verify aToken/spToken rounding doesn't break accounting.
contract VaultMultiProviderForkTest is Test {
    // Mainnet addresses
    IMainnetPoolFork internal constant MAINNET_AAVE_POOL = IMainnetPoolFork(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2);
    IMainnetPoolFork internal constant MAINNET_SPARK_POOL =
        IMainnetPoolFork(0xC13e21B648A5Ee794902342038FF3aDAB66BE987);
    address internal constant UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WBTC = IERC20(0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;
    uint24 internal constant UNISWAP_FEE_TIER = 3000;

    ErnVaultV2 internal vault;
    AaveV3Provider internal aaveProvider;
    SparkProvider internal sparkProvider;
    HodlProvider internal hodlProvider;
    UniswapV3SwapRouter internal swapRouter;
    TimelockController internal timelock;

    address internal owner = makeAddr("owner");
    address internal harvester = makeAddr("harvester");
    address internal alice = makeAddr("alice");
    address internal aaveBorrower = makeAddr("aaveBorrower");
    address internal sparkBorrower = makeAddr("sparkBorrower");

    uint256 internal constant DEPOSIT_AMOUNT = 10_000_000e6; // 10M USDC
    uint256 internal constant REWARD_DURATION = 7 days;
    uint16 internal constant PROTOCOL_FEE_BPS = 500;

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

        // Deploy swap router
        swapRouter = new UniswapV3SwapRouter(UNISWAP_V3_ROUTER, owner);
        swapRouter.addApproval(address(USDC));

        vm.startPrank(owner);

        // Timelock
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);

        // Deploy vault proxy
        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        // Deploy providers with real pools
        aaveProvider = new AaveV3Provider(address(vault), address(USDC), address(MAINNET_AAVE_POOL));
        sparkProvider = new SparkProvider(address(vault), address(USDC), address(MAINNET_SPARK_POOL));
        hodlProvider = new HodlProvider(address(vault), address(USDC));

        address[] memory providers = new address[](3);
        providers[0] = address(aaveProvider);
        providers[1] = address(sparkProvider);
        providers[2] = address(hodlProvider);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000; // 60% Aave
        allocations[1] = 4000; // 40% Spark
        // HodlProvider implicitly 0%

        vault.initialize(
            address(USDC),
            address(WBTC),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vm.stopPrank();

        // Fund alice
        deal(address(USDC), alice, DEPOSIT_AMOUNT);
        vm.prank(alice);
        USDC.approve(address(vault), type(uint256).max);

        // Labels
        vm.label(address(vault), "Vault");
        vm.label(address(aaveProvider), "AaveProvider");
        vm.label(address(sparkProvider), "SparkProvider");
        vm.label(address(hodlProvider), "HodlProvider");
        vm.label(address(swapRouter), "SwapRouter");
    }

    /// @notice Deposit 60/40, accrue yield on both, harvest both in single call, verify combined swap
    function test_fork_multiProvider_depositAndHarvest() public {
        // 1. Deposit — split across Aave (60%) and Spark (40%)
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);

        uint256 aaveDeposited = aaveProvider.totalDeposited();
        uint256 sparkDeposited = sparkProvider.totalDeposited();
        assertEq(aaveDeposited, 6_000_000e6, "Aave should receive 60%");
        assertEq(sparkDeposited, 4_000_000e6, "Spark should receive 40%");

        // 2. Create borrow pressure on both pools and warp
        _createAaveBorrowPressure(3_000_000e6);
        _createSparkBorrowPressure(2_000_000e6);
        vm.warp(block.timestamp + 14 days);

        // 3. Verify yield accrued on both
        assertGt(aaveProvider.totalAssets(), aaveDeposited, "Aave should have yield");
        assertGt(sparkProvider.totalAssets(), sparkDeposited, "Spark should have yield");

        // 4. Harvest both in single call
        address[] memory harvestProviders = new address[](2);
        harvestProviders[0] = address(aaveProvider);
        harvestProviders[1] = address(sparkProvider);

        bytes memory swapData = abi.encode(UNISWAP_FEE_TIER, type(uint256).max);
        uint256 wbtcBefore = WBTC.balanceOf(address(vault));

        vm.prank(harvester);
        vault.harvest(harvestProviders, 1, address(swapRouter), swapData);

        // Vault should have received WBTC from the combined swap
        uint256 wbtcAfter = WBTC.balanceOf(address(vault));
        assertGt(wbtcAfter, wbtcBefore, "Vault should have WBTC after harvest");

        // Reward streaming should be active (warp 1s so rewardPerToken updates)
        vm.warp(block.timestamp + 1);
        assertGt(vault.rewardPerToken(), 0, "Reward streaming should start");

        // Provider deposited amounts should be unchanged
        assertEq(aaveProvider.totalDeposited(), aaveDeposited, "Aave deposited unchanged after harvest");
        assertEq(sparkProvider.totalDeposited(), sparkDeposited, "Spark deposited unchanged after harvest");

        // Provider totalAssets should be close to deposited (yield was harvested).
        // Interest continues accruing in real pools so allow larger tolerance.
        uint256 YIELD_TOLERANCE = 10_000; // 0.01 USDC — interest still ticks
        assertApproxEqAbs(
            aaveProvider.totalAssets(), aaveDeposited, YIELD_TOLERANCE, "Aave totalAssets ~= deposited after harvest"
        );
        assertApproxEqAbs(
            sparkProvider.totalAssets(), sparkDeposited, YIELD_TOLERANCE, "Spark totalAssets ~= deposited after harvest"
        );
    }

    /// @notice Rebalance from 60/40 to 50/50, verify no ConservationFailed (real protocol rounding)
    function test_fork_multiProvider_rebalance() public {
        // 1. Deposit
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);

        // 2. Accrue some yield to make rounding interesting
        _createAaveBorrowPressure(3_000_000e6);
        _createSparkBorrowPressure(2_000_000e6);
        vm.warp(block.timestamp + 7 days);

        uint256 totalAssetsBefore = vault.totalAssets();

        // 3. Rebalance to 50/50
        uint256[] memory newRatios = new uint256[](2);
        newRatios[0] = 5000;
        newRatios[1] = 5000;

        vm.prank(owner);
        vault.rebalance(newRatios);

        // 4. Verify no ConservationFailed — the call succeeded

        // 5. Verify allocations are approximately 50/50
        uint256 aaveAfter = aaveProvider.totalDeposited();
        uint256 sparkAfter = sparkProvider.totalDeposited();
        uint256 totalDeposited = aaveAfter + sparkAfter;

        if (totalDeposited > 0) {
            uint256 aavePct = (aaveAfter * 10_000) / totalDeposited;
            uint256 sparkPct = (sparkAfter * 10_000) / totalDeposited;
            // Allow 1 bps tolerance for rounding
            assertApproxEqAbs(aavePct, 5000, 1, "Aave should be ~50%");
            assertApproxEqAbs(sparkPct, 5000, 1, "Spark should be ~50%");
        }

        // 6. totalAssets should be conserved (within rounding tolerance).
        //    Real pool index drift during rebalance can shift totalAssets by a few base units.
        uint256 totalAssetsAfter = vault.totalAssets();
        assertApproxEqAbs(totalAssetsAfter, totalAssetsBefore, 10_000, "totalAssets should be conserved");
    }

    /// @notice Verify aToken/spToken rounding doesn't break provider accounting across operations.
    ///         Multiple deposit/withdraw cycles accumulate rounding; verify solvency throughout.
    function test_fork_multiProvider_roundingAccumulation() public {
        // Multiple rounds of deposit + partial withdraw to accumulate rounding
        for (uint256 i; i < 5; ++i) {
            uint256 depositAmt = (i + 1) * 1_000e6; // 1k, 2k, 3k, 4k, 5k USDC
            deal(address(USDC), alice, depositAmt);
            vm.prank(alice);
            vault.deposit(depositAmt, alice);
        }
        // Total deposited: 15k USDC

        // Withdraw small amounts using maxWithdraw to stay safe
        for (uint256 i; i < 3; ++i) {
            uint256 maxW = vault.maxWithdraw(alice);
            uint256 toWithdraw = maxW / 5; // 20% of withdrawable each time
            if (toWithdraw > 0) {
                vm.prank(alice);
                vault.withdraw(toWithdraw, alice, alice);
            }
        }

        // Verify solvency: totalAssets should cover remaining shares
        uint256 remainingShares = vault.balanceOf(alice);
        assertGt(remainingShares, 0, "Should have remaining shares");

        // Full exit via maxWithdraw to avoid exceeding deposited
        uint256 maxW = vault.maxWithdraw(alice);
        assertGt(maxW, 0, "Should have withdrawable assets");

        vm.prank(alice);
        vault.withdraw(maxW, alice, alice);

        // Remaining shares should be 0 or negligible dust
        uint256 finalShares = vault.balanceOf(alice);
        if (finalShares > 0) {
            // Dust shares from rounding — value should be ~0
            uint256 dustValue = vault.convertToAssets(finalShares);
            assertLe(dustValue, 2, "Dust share value should be negligible");
        }
    }

    // ========== HELPERS ==========

    function _createAaveBorrowPressure(uint256 usdcToBorrow) internal {
        _createBorrowPressureOnPool(MAINNET_AAVE_POOL, aaveBorrower, usdcToBorrow);
    }

    function _createSparkBorrowPressure(uint256 usdcToBorrow) internal {
        _createBorrowPressureOnPool(MAINNET_SPARK_POOL, sparkBorrower, usdcToBorrow);
    }

    function _createBorrowPressureOnPool(IMainnetPoolFork pool, address borrowerAddr, uint256 usdcToBorrow) internal {
        uint256 minCollateralWeth = 10_000 ether;
        // ~200% collateral at ~2000 USDC/ETH: convert 6d USDC to 18d WETH
        uint256 requiredWeth = (usdcToBorrow * 2 * 1e18) / (2_000 * 1e6);
        uint256 collateralWeth = requiredWeth > minCollateralWeth ? requiredWeth : minCollateralWeth;
        deal(address(WETH), borrowerAddr, collateralWeth);

        vm.startPrank(borrowerAddr);
        WETH.approve(address(pool), type(uint256).max);
        pool.supply(address(WETH), collateralWeth, borrowerAddr, 0);
        pool.setUserUseReserveAsCollateral(address(WETH), true);
        pool.borrow(address(USDC), usdcToBorrow, 2, 0, borrowerAddr);
        vm.stopPrank();
    }
}
