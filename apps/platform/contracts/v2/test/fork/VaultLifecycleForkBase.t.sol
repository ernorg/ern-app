// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";
import {IAavePool} from "src/interfaces/IAavePool.sol";

interface IPoolFork is IAavePool {
    function borrow(address asset, uint256 amount, uint256 interestRateMode, uint16 referralCode, address onBehalfOf)
        external;
    function setUserUseReserveAsCollateral(address asset, bool useAsCollateral) external;
}

/// @title VaultLifecycleForkBase
/// @notice Abstract base for vault lifecycle fork tests. Override chain-specific getters.
///         Covers: deploy, deposit, yield accrual, harvest (real swap), reward streaming,
///         claim rewards, withdraw, and solvency assertions.
abstract contract VaultLifecycleForkBase is Test {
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

    // ──────────────────────────────────────────────
    //  Chain-specific — override in concrete tests
    // ──────────────────────────────────────────────
    function _rpcEnvVar() internal pure virtual returns (string memory);
    function _aavePool() internal pure virtual returns (address);
    function _usdc() internal pure virtual returns (address);
    function _weth() internal pure virtual returns (address);
    function _wbtc() internal pure virtual returns (address);
    function _uniswapV3Router() internal pure virtual returns (address);
    function _uniswapFeeTier() internal pure virtual returns (uint24);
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

        // Deploy swap router
        swapRouter = new UniswapV3SwapRouter(_uniswapV3Router(), owner);
        swapRouter.addApproval(_usdc());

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
        aaveProvider = new AaveV3Provider(address(vault), _usdc(), _aavePool());
        hodlProvider = new HodlProvider(address(vault), _usdc());

        address[] memory providers = new address[](2);
        providers[0] = address(aaveProvider);
        providers[1] = address(hodlProvider);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000; // 100% to Aave, 0% to Hodl

        vault.initialize(
            _usdc(),
            _wbtc(),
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
        deal(_usdc(), alice, DEPOSIT_AMOUNT);
        vm.prank(alice);
        IERC20(_usdc()).approve(address(vault), type(uint256).max);

        // Labels
        vm.label(address(vault), "Vault");
        vm.label(address(aaveProvider), "AaveProvider");
        vm.label(address(hodlProvider), "HodlProvider");
        vm.label(address(swapRouter), "SwapRouter");
        vm.label(_usdc(), "USDC");
        vm.label(_wbtc(), "WBTC");
        vm.label(_uniswapV3Router(), "UniswapV3Router");
    }

    /// @notice Full lifecycle: deposit -> yield -> harvest (real swap) -> stream -> claim -> withdraw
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

        bytes memory swapData = abi.encode(_uniswapFeeTier(), type(uint256).max);

        vm.prank(harvester);
        vault.harvest(harvestProviders, 1, address(swapRouter), swapData);

        // 4. Warp 1 second so rewardPerToken updates
        vm.warp(block.timestamp + 1);
        assertGt(vault.rewardPerToken(), 0, "rewardPerToken should be non-zero after harvest");

        // 5. Warp partial duration to accrue rewards
        vm.warp(block.timestamp + 3.5 days);

        uint256 earnedRewards = vault.earned(alice);
        assertGt(earnedRewards, 0, "Alice should have earned rewards");

        // 6. Claim rewards — verify real reward token received
        uint256 wbtcBefore = IERC20(_wbtc()).balanceOf(alice);
        vm.prank(alice);
        uint256 claimed = vault.claimRewards();

        assertGt(claimed, 0, "Should claim non-zero rewards");
        assertEq(IERC20(_wbtc()).balanceOf(alice), wbtcBefore + claimed, "Should receive reward tokens");

        // 7. Harvest again to sweep yield accrued during the 3.5-day warp
        swapData = abi.encode(_uniswapFeeTier(), block.timestamp + 300);
        vm.prank(harvester);
        vault.harvest(harvestProviders, 1, address(swapRouter), swapData);

        // 8. Withdraw — verify USDC returned
        uint256 aliceUsdcBefore = IERC20(_usdc()).balanceOf(alice);

        vm.prank(alice);
        vault.redeem(shares, alice, alice);

        uint256 received = IERC20(_usdc()).balanceOf(alice) - aliceUsdcBefore;
        assertGe(received, (DEPOSIT_AMOUNT * 999) / 1000, "Should recover nearly full deposit");

        // 9. Solvency: vault should be empty
        assertEq(vault.totalSupply(), 0, "No shares should remain");
        assertLe(aaveProvider.totalAssets(), 2, "Provider should be ~empty (rounding dust ok)");
    }

    /// @notice Share price should not drop during deposit/withdraw
    function test_fork_sharePriceStability() public {
        vm.prank(alice);
        uint256 shares = vault.deposit(DEPOSIT_AMOUNT, alice);

        uint256 sharePriceBefore = vault.convertToAssets(1e12);

        _createBorrowPressure(5_000_000e6);
        vm.warp(block.timestamp + 7 days);

        uint256 sharePriceAfter = vault.convertToAssets(1e12);
        assertGe(sharePriceAfter, sharePriceBefore, "Share price should not decrease");

        // Bob deposits — share price shouldn't drop
        address bob = makeAddr("bob");
        deal(_usdc(), bob, DEPOSIT_AMOUNT);
        vm.prank(bob);
        IERC20(_usdc()).approve(address(vault), type(uint256).max);

        uint256 sharePriceBeforeBob = vault.convertToAssets(1e12);
        vm.prank(bob);
        vault.deposit(DEPOSIT_AMOUNT, bob);
        uint256 sharePriceAfterBob = vault.convertToAssets(1e12);

        assertApproxEqAbs(sharePriceAfterBob, sharePriceBeforeBob, 1, "Share price should be stable after new deposit");

        // Withdraw alice
        vm.prank(alice);
        vault.redeem(shares, alice, alice);

        if (vault.totalSupply() > 0) {
            uint256 sharePriceAfterAlice = vault.convertToAssets(1e12);
            assertGe(sharePriceAfterAlice, sharePriceBeforeBob - 1, "Share price should not drop after withdrawal");
        }
    }

    /// @notice Measure gas for core operations and log them
    function test_fork_gasProfile() public {
        deal(_usdc(), alice, DEPOSIT_AMOUNT);

        // Deposit gas
        vm.prank(alice);
        uint256 gasStart = gasleft();
        uint256 shares = vault.deposit(DEPOSIT_AMOUNT, alice);
        uint256 depositGas = gasStart - gasleft();
        emit log_named_uint("Deposit gas", depositGas);

        // Withdraw gas
        uint256 maxW = vault.maxWithdraw(alice);
        vm.prank(alice);
        gasStart = gasleft();
        vault.withdraw(maxW, alice, alice);
        uint256 withdrawGas = gasStart - gasleft();
        emit log_named_uint("Withdraw gas", withdrawGas);

        // L2s should be reasonable (lower block gas limits, but operations are the same)
        assertLt(depositGas, 1_000_000, "Deposit gas should be < 1M");
        assertLt(withdrawGas, 1_000_000, "Withdraw gas should be < 1M");
    }

    // ──────────────────────────
    //  Helpers
    // ──────────────────────────

    function _createBorrowPressure(uint256 usdcToBorrow) internal {
        IPoolFork pool = IPoolFork(_aavePool());
        address weth = _weth();

        uint256 minCollateralWeth = 10_000 ether;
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
}
