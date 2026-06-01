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
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IMainnetAavePoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

/// @title VaultLifecycleForkTest
/// @notice Full vault lifecycle with real AaveV3Provider + real UniswapV3SwapRouter.
///         Covers: deploy, deposit, yield accrual, harvest (real swap USDC→WBTC), reward streaming,
///         claim rewards, withdraw, and solvency assertions throughout.
contract VaultLifecycleForkTest is Test {
    // Mainnet addresses
    IMainnetAavePoolFork internal constant MAINNET_AAVE_POOL =
        IMainnetAavePoolFork(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2);
    address internal constant UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WBTC = IERC20(0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;
    uint24 internal constant UNISWAP_FEE_TIER = 3000; // 0.30%

    ErnVaultV2 internal vault;
    AaveV3Provider internal aaveProvider;
    HodlProvider internal hodlProvider;
    UniswapV3SwapRouter internal swapRouter;
    TimelockController internal timelock;

    address internal owner = makeAddr("owner");
    address internal harvester = makeAddr("harvester");
    address internal alice = makeAddr("alice");
    address internal borrower = makeAddr("borrower");

    uint256 internal constant DEPOSIT_AMOUNT = 10_000_000e6; // 10M USDC
    uint256 internal constant REWARD_DURATION = 7 days;
    uint16 internal constant PROTOCOL_FEE_BPS = 500; // 5%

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

        // Deploy providers with real Aave pool
        aaveProvider = new AaveV3Provider(address(vault), address(USDC), address(MAINNET_AAVE_POOL));
        hodlProvider = new HodlProvider(address(vault), address(USDC));

        address[] memory providers = new address[](2);
        providers[0] = address(aaveProvider);
        providers[1] = address(hodlProvider);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000; // 100% to Aave, 0% to Hodl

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
        vm.label(address(hodlProvider), "HodlProvider");
        vm.label(address(swapRouter), "SwapRouter");
        vm.label(address(USDC), "USDC");
        vm.label(address(WBTC), "WBTC");
        vm.label(UNISWAP_V3_ROUTER, "UniswapV3Router");
    }

    /// @notice Full lifecycle: deposit → yield → harvest (real swap) → stream → claim → withdraw
    function test_fork_fullLifecycle() public {
        // 1. Deposit
        vm.prank(alice);
        uint256 shares = vault.deposit(DEPOSIT_AMOUNT, alice);
        assertGt(shares, 0, "Should receive shares");
        assertApproxEqAbs(vault.totalAssets(), DEPOSIT_AMOUNT, 1, "totalAssets should match deposit");
        assertEq(aaveProvider.totalDeposited(), DEPOSIT_AMOUNT, "Provider should have full deposit");

        // 2. Create borrow pressure and warp for yield
        _createBorrowPressure(5_000_000e6);
        vm.warp(block.timestamp + 14 days);

        // Under min(deposited, assets), yield is invisible to totalAssets() — verify at provider level
        assertGt(aaveProvider.totalAssets(), DEPOSIT_AMOUNT, "Provider should have accrued yield");
        assertEq(vault.totalAssets(), DEPOSIT_AMOUNT, "totalAssets capped at deposited (yield invisible)");

        // 3. Harvest with real Uniswap swap
        address[] memory harvestProviders = new address[](1);
        harvestProviders[0] = address(aaveProvider);

        // Use a very low minRate to ensure the swap goes through (fork block prices)
        bytes memory swapData = abi.encode(UNISWAP_FEE_TIER, type(uint256).max);
        uint256 wbtcBefore = WBTC.balanceOf(alice);

        vm.prank(harvester);
        vault.harvest(harvestProviders, 1, address(swapRouter), swapData);

        // 4. Warp 1 second so rewardPerToken updates (it's 0 at harvest timestamp)
        vm.warp(block.timestamp + 1);
        assertGt(vault.rewardPerToken(), 0, "rewardPerToken should be non-zero after harvest");

        // 5. Warp partial duration to accrue rewards
        vm.warp(block.timestamp + 3.5 days);

        uint256 earnedRewards = vault.earned(alice);
        assertGt(earnedRewards, 0, "Alice should have earned rewards");

        // 6. Claim rewards — verify real WBTC received
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertGt(claimed, 0, "Should claim non-zero rewards");
        assertEq(WBTC.balanceOf(alice), wbtcBefore + claimed, "Should receive real WBTC");

        // 7. Harvest again to sweep yield accrued during the 3.5-day warp
        //    (otherwise redeem tries to pull yield from provider, hitting WithdrawExceedsDeposited)
        swapData = abi.encode(UNISWAP_FEE_TIER, block.timestamp + 300);
        vm.prank(harvester);
        vault.harvest(harvestProviders, 1, address(swapRouter), swapData);

        // 8. Withdraw — verify USDC returned
        uint256 aliceUsdcBefore = USDC.balanceOf(alice);

        vm.prank(alice);
        vault.redeem(shares, alice, alice);

        uint256 aliceUsdcAfter = USDC.balanceOf(alice);
        uint256 received = aliceUsdcAfter - aliceUsdcBefore;
        // Should recover at least ~99.9% of original deposit (yield was harvested, minimal rounding)
        assertGe(received, (DEPOSIT_AMOUNT * 999) / 1000, "Should recover nearly full deposit");

        // 9. Solvency: vault should be empty
        assertEq(vault.totalSupply(), 0, "No shares should remain");
        // Provider may have dust from aToken rounding
        assertLe(aaveProvider.totalAssets(), 2, "Provider should be ~empty (rounding dust ok)");
    }

    /// @notice Verify share price doesn't change during deposit/withdraw (no yield stolen)
    function test_fork_sharePriceStability() public {
        // Alice deposits
        vm.prank(alice);
        uint256 shares = vault.deposit(DEPOSIT_AMOUNT, alice);

        uint256 sharePriceBefore = vault.convertToAssets(1e12); // 1 share in 12-decimal

        // Create yield
        _createBorrowPressure(5_000_000e6);
        vm.warp(block.timestamp + 7 days);

        uint256 sharePriceAfter = vault.convertToAssets(1e12);

        // Share price should increase (yield accrued) — but only from real aToken rebasing
        assertGe(sharePriceAfter, sharePriceBefore, "Share price should not decrease");

        // Bob deposits — share price shouldn't drop
        address bob = makeAddr("bob");
        deal(address(USDC), bob, DEPOSIT_AMOUNT);
        vm.prank(bob);
        USDC.approve(address(vault), type(uint256).max);

        uint256 sharePriceBeforeBobDeposit = vault.convertToAssets(1e12);
        vm.prank(bob);
        vault.deposit(DEPOSIT_AMOUNT, bob);
        uint256 sharePriceAfterBobDeposit = vault.convertToAssets(1e12);

        // Share price should remain stable (within 1 wei of rounding)
        assertApproxEqAbs(
            sharePriceAfterBobDeposit, sharePriceBeforeBobDeposit, 1, "Share price should be stable after new deposit"
        );

        // Withdraw alice — share price for remaining holders shouldn't drop
        vm.prank(alice);
        vault.redeem(shares, alice, alice);

        if (vault.totalSupply() > 0) {
            uint256 sharePriceAfterAliceWithdraw = vault.convertToAssets(1e12);
            assertGe(
                sharePriceAfterAliceWithdraw,
                sharePriceBeforeBobDeposit - 1,
                "Share price should not drop after withdrawal"
            );
        }
    }

    // ========== HELPERS ==========

    function _createBorrowPressure(uint256 usdcToBorrow) internal {
        uint256 minCollateralWeth = 10_000 ether;
        // ~200% collateral at ~2000 USDC/ETH: convert 6d USDC to 18d WETH
        uint256 requiredWeth = (usdcToBorrow * 2 * 1e18) / (2_000 * 1e6);
        uint256 collateralWeth = requiredWeth > minCollateralWeth ? requiredWeth : minCollateralWeth;
        deal(address(WETH), borrower, collateralWeth);

        vm.startPrank(borrower);
        WETH.approve(address(MAINNET_AAVE_POOL), type(uint256).max);
        MAINNET_AAVE_POOL.supply(address(WETH), collateralWeth, borrower, 0);
        MAINNET_AAVE_POOL.setUserUseReserveAsCollateral(address(WETH), true);
        MAINNET_AAVE_POOL.borrow(address(USDC), usdcToBorrow, 2, 0, borrower);
        vm.stopPrank();
    }
}
