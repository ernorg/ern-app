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

/// @title VaultEmergencyForkTest
/// @notice Emergency operations against real Aave pools: deposit, emergency exit,
///         verify full recovery from healthy pool, share price conservation,
///         and subsequent operations via HodlProvider.
contract VaultEmergencyForkTest is Test {
    IMainnetAavePoolFork internal constant MAINNET_AAVE_POOL =
        IMainnetAavePoolFork(0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2);
    address internal constant UNISWAP_V3_ROUTER = 0xE592427A0AEce92De3Edee1F18E0157C05861564;
    IERC20 internal constant USDC = IERC20(0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48);
    IERC20 internal constant WBTC = IERC20(0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599);
    IERC20 internal constant WETH = IERC20(0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2);
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;

    ErnVaultV2 internal vault;
    AaveV3Provider internal aaveProvider;
    HodlProvider internal hodlProvider;
    UniswapV3SwapRouter internal swapRouter;
    TimelockController internal timelock;

    address internal owner = makeAddr("owner");
    address internal harvester = makeAddr("harvester");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");
    address internal borrower = makeAddr("borrower");

    uint256 internal constant DEPOSIT_AMOUNT = 5_000_000e6;
    uint256 internal constant REWARD_DURATION = 7 days;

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

        // Deploy vault
        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        // Providers
        aaveProvider = new AaveV3Provider(address(vault), address(USDC), address(MAINNET_AAVE_POOL));
        hodlProvider = new HodlProvider(address(vault), address(USDC));

        address[] memory providers = new address[](2);
        providers[0] = address(aaveProvider);
        providers[1] = address(hodlProvider);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000; // 100% to Aave

        vault.initialize(
            address(USDC),
            address(WBTC),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            0, // no protocol fee for simplicity
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vm.stopPrank();

        // Fund users
        deal(address(USDC), alice, DEPOSIT_AMOUNT);
        vm.prank(alice);
        USDC.approve(address(vault), type(uint256).max);

        deal(address(USDC), bob, DEPOSIT_AMOUNT);
        vm.prank(bob);
        USDC.approve(address(vault), type(uint256).max);

        // Labels
        vm.label(address(vault), "Vault");
        vm.label(address(aaveProvider), "AaveProvider");
        vm.label(address(hodlProvider), "HodlProvider");
    }

    /// @notice Emergency exit from real Aave: deposit, exit, verify funds move to HodlProvider
    function test_fork_emergencyExit_fullRecovery() public {
        // 1. Alice and Bob deposit
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);
        vm.prank(bob);
        vault.deposit(DEPOSIT_AMOUNT, bob);

        uint256 totalDeposited = DEPOSIT_AMOUNT * 2;
        assertEq(aaveProvider.totalDeposited(), totalDeposited);

        // 2. Warp for some yield
        _createBorrowPressure(3_000_000e6);
        vm.warp(block.timestamp + 7 days);

        // Under min(deposited, assets), yield is invisible to totalAssets() — verify at provider level
        uint256 providerAssetsBeforeExit = aaveProvider.totalAssets();
        assertGt(providerAssetsBeforeExit, totalDeposited, "Provider should have yield");
        assertEq(vault.totalAssets(), totalDeposited, "totalAssets capped at deposited (yield invisible)");

        uint256 sharePriceBefore = vault.convertToAssets(1e12);

        // 3. Emergency exit Aave provider
        vm.prank(owner);
        vault.emergencyExitProvider(address(aaveProvider));

        // 4. Verify provider is exited
        assertEq(
            uint256(vault.providerStatus(address(aaveProvider))),
            uint256(IErnVaultV2.ProviderStatus.Exited),
            "Aave should be exited"
        );

        // 5. Funds should have moved to HodlProvider
        assertGt(hodlProvider.totalAssets(), 0, "HodlProvider should have recovered funds");
        assertEq(aaveProvider.totalDeposited(), 0, "Aave should have 0 deposited");

        // 6. After emergency exit, withdrawAll() captures yield as principal in HodlProvider
        uint256 totalAssetsAfter = vault.totalAssets();
        // totalAssets now includes captured yield (deposited + yield became HodlProvider principal)
        assertApproxEqAbs(totalAssetsAfter, providerAssetsBeforeExit, 2, "totalAssets should match recovered assets");
        assertGe(totalAssetsAfter, totalDeposited, "totalAssets must not decrease");

        // 7. Share price should increase slightly (yield captured as principal)
        uint256 sharePriceAfter = vault.convertToAssets(1e12);
        assertGe(sharePriceAfter, sharePriceBefore, "Share price must not decrease after emergency exit");

        // 8. Users can still withdraw
        uint256 aliceShares = vault.balanceOf(alice);
        vm.prank(alice);
        uint256 aliceReceived = vault.redeem(aliceShares, alice, alice);
        assertGt(aliceReceived, 0, "Alice should receive USDC");

        uint256 bobShares = vault.balanceOf(bob);
        vm.prank(bob);
        uint256 bobReceived = vault.redeem(bobShares, bob, bob);
        assertGt(bobReceived, 0, "Bob should receive USDC");

        // 9. Solvency — vault empty
        assertEq(vault.totalSupply(), 0, "No shares should remain");
    }

    /// @notice After emergency exit, deposits/withdrawals only go through HodlProvider
    function test_fork_emergencyExit_subsequentOpsUseHodl() public {
        // Deposit and exit
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);

        vm.prank(owner);
        vault.emergencyExitProvider(address(aaveProvider));

        // New deposit from bob should go to HodlProvider only
        uint256 hodlBefore = hodlProvider.totalDeposited();
        vm.prank(bob);
        vault.deposit(DEPOSIT_AMOUNT, bob);
        uint256 hodlAfter = hodlProvider.totalDeposited();
        assertEq(hodlAfter - hodlBefore, DEPOSIT_AMOUNT, "New deposits should go to HodlProvider");

        // Withdrawal should come from HodlProvider
        uint256 bobShares = vault.balanceOf(bob);
        vm.prank(bob);
        vault.redeem(bobShares, bob, bob);

        assertGt(USDC.balanceOf(bob), 0, "Bob should receive USDC back");
    }

    /// @notice Pause then emergency exit flow
    function test_fork_pauseThenEmergencyExit() public {
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);

        // 1. Pause
        vm.prank(owner);
        vault.pauseProvider(address(aaveProvider));
        assertEq(
            uint256(vault.providerStatus(address(aaveProvider))),
            uint256(IErnVaultV2.ProviderStatus.Paused),
            "Should be paused"
        );

        // 2. totalAssets still includes paused provider
        uint256 totalWhilePaused = vault.totalAssets();
        assertApproxEqAbs(totalWhilePaused, DEPOSIT_AMOUNT, 1, "totalAssets should include paused provider");

        // 3. Emergency exit from paused state
        vm.prank(owner);
        vault.emergencyExitProvider(address(aaveProvider));

        // 4. Funds recovered to HodlProvider
        assertGt(hodlProvider.totalAssets(), 0, "HodlProvider should have funds");

        // 5. User can still withdraw
        uint256 aliceShares = vault.balanceOf(alice);
        vm.prank(alice);
        uint256 received = vault.redeem(aliceShares, alice, alice);
        assertApproxEqAbs(received, DEPOSIT_AMOUNT, 2, "Alice should recover full deposit");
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
