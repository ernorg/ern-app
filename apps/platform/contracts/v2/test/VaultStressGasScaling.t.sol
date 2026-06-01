// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test, console} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

/// @title VaultStressGasScaling
/// @notice Stress tests measuring gas cost scaling as provider count increases.
///         Deploys vaults with 2, 5, 10, 20, and 50 providers, then measures gas for
///         deposit, withdraw (proportional + hints), rebalance, harvest, and view functions.
contract VaultStressGasScaling is Test {
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockSwapRouter public swapRouter;

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");
    address public alice = makeAddr("alice");

    uint256 public constant REWARD_DURATION = 7 days;
    uint16 public constant PROTOCOL_FEE_BPS = 500;
    uint256 public constant DEPOSIT_AMOUNT = 100_000e6; // 100k USDC
    uint256 public constant WITHDRAW_AMOUNT = 10_000e6; // 10k USDC

    function setUp() public {
        vm.warp(1_700_000_000);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();
    }

    // ========== GAS SCALING TESTS ==========

    function test_gasScaling_2_providers() public {
        _runGasBenchmark(2);
    }

    function test_gasScaling_5_providers() public {
        _runGasBenchmark(5);
    }

    function test_gasScaling_10_providers() public {
        _runGasBenchmark(10);
    }

    function test_gasScaling_20_providers() public {
        _runGasBenchmark(20);
    }

    function test_gasScaling_50_providers() public {
        _runGasBenchmark(50);
    }

    // ========== CORE BENCHMARK RUNNER ==========

    function _runGasBenchmark(uint256 providerCount) internal {
        console.log("");
        console.log("========================================");
        console.log("  Provider count:", providerCount);
        console.log("========================================");

        (ErnVaultV2 vault, MockProvider[] memory providers) = _deployVault(providerCount);

        // Fund alice
        usdc.mint(alice, DEPOSIT_AMOUNT * 10);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);

        _benchmarkDeposits(vault, providerCount);
        _benchmarkViews(vault, providerCount);
        _benchmarkWithdrawals(vault, providers, providerCount);
        _benchmarkHarvest(vault, providers, providerCount);
        _benchmarkRebalance(vault, providerCount);
        _benchmarkRedeemAll(vault);
    }

    function _benchmarkDeposits(ErnVaultV2 vault, uint256 providerCount) internal {
        // Cold deposit (first deposit, writes storage for the first time)
        uint256 gasBefore = gasleft();
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);
        uint256 gasCold = gasBefore - gasleft();
        console.log("  deposit (cold):          ", gasCold);

        // Warm deposit (subsequent deposit, storage already initialized)
        gasBefore = gasleft();
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);
        uint256 gasWarm = gasBefore - gasleft();
        console.log("  deposit (warm):          ", gasWarm);
        console.log("  deposit per-provider:    ", gasWarm / providerCount);
        console.log("  deposit %% block limit:   ", gasWarm * 100 / 30_000_000, "%");
    }

    function _benchmarkViews(ErnVaultV2 vault, uint256 providerCount) internal view {
        uint256 gasBefore = gasleft();
        vault.totalAssets();
        uint256 totalAssetsGas = gasBefore - gasleft();
        console.log("  totalAssets():           ", totalAssetsGas);
    }

    function _benchmarkWithdrawals(ErnVaultV2 vault, MockProvider[] memory, uint256 providerCount) internal {
        // Proportional withdrawal (default)
        uint256 gasBefore = gasleft();
        vm.prank(alice);
        vault.withdraw(WITHDRAW_AMOUNT, alice, alice);
        uint256 gasProportional = gasBefore - gasleft();
        console.log("  withdraw (proportional): ", gasProportional);
        console.log("  withdraw per-provider:   ", gasProportional / providerCount);
        console.log("  withdraw %% block limit:  ", gasProportional * 100 / 30_000_000, "%");

        // Withdrawal with custom ratios (equal split)
        {
            vm.prank(owner);
            vault.setAllocationMargin(5000); // 50% margin to allow equal ratios

            uint256[] memory ratios = _buildEqualAllocations(providerCount);
            IErnVaultV2.Options memory opts;
            opts.providerRatios = ratios;

            gasBefore = gasleft();
            vm.prank(alice);
            vault.withdrawWithOpts(WITHDRAW_AMOUNT, opts);
            uint256 gasRatios = gasBefore - gasleft();
            console.log("  withdraw (custom ratios):", gasRatios);

            vm.prank(owner);
            vault.setAllocationMargin(0); // reset
        }
    }

    function _benchmarkHarvest(ErnVaultV2 vault, MockProvider[] memory providers, uint256 providerCount) internal {
        // Harvest all providers
        _injectYield(providers, 100e6);
        address[] memory allProviders = _providerAddrs(providers);

        uint256 gasBefore = gasleft();
        vm.prank(harvester);
        vault.harvest(allProviders, 1e18, address(swapRouter), "");
        uint256 gasAll = gasBefore - gasleft();
        console.log("  harvest (all providers): ", gasAll);
        console.log("  harvest per-provider:    ", gasAll / providerCount);
        console.log("  harvest %% block limit:   ", gasAll * 100 / 30_000_000, "%");

        // Harvest single provider
        _injectYield(providers, 100e6);
        address[] memory single = new address[](1);
        single[0] = address(providers[0]);

        gasBefore = gasleft();
        vm.prank(harvester);
        vault.harvest(single, 1e18, address(swapRouter), "");
        uint256 gasSingle = gasBefore - gasleft();
        console.log("  harvest (single):        ", gasSingle);

        // Clean up: harvest remaining yield from all providers so totalAssets == totalDeposited
        // (unharvested yield causes proportional pulls to fail in subsequent benchmarks)
        _harvestRemaining(vault, providers);
    }

    /// @dev Harvest any remaining yield from providers that still have it
    function _harvestRemaining(ErnVaultV2 vault, MockProvider[] memory providers) internal {
        for (uint256 i; i < providers.length; ++i) {
            uint256 total = providers[i].totalAssets();
            uint256 deposited = providers[i].totalDeposited();
            if (total > deposited) {
                address[] memory single = new address[](1);
                single[0] = address(providers[i]);
                vm.prank(harvester);
                vault.harvest(single, 1e18, address(swapRouter), "");
            }
        }
    }

    function _benchmarkRebalance(ErnVaultV2 vault, uint256 providerCount) internal {
        uint256[] memory newRatios = _buildShiftedAllocations(providerCount);

        uint256 gasBefore = gasleft();
        vm.prank(owner);
        vault.rebalance(newRatios);
        uint256 gas = gasBefore - gasleft();
        console.log("  rebalance:               ", gas);
        console.log("  rebalance per-provider:  ", gas / providerCount);
        console.log("  rebalance %% block limit: ", gas * 100 / 30_000_000, "%");
    }

    function _benchmarkRedeemAll(ErnVaultV2 vault) internal {
        uint256 allShares = vault.balanceOf(alice);
        uint256 gasBefore = gasleft();
        vm.prank(alice);
        vault.redeem(allShares, alice, alice);
        uint256 gas = gasBefore - gasleft();
        console.log("  redeem (all shares):     ", gas);
    }

    // ========== BLOCK GAS LIMIT TESTS ==========

    /// @notice Verify all core operations fit within Ethereum's 30M gas limit at 50 providers.
    ///         Note: operations measured sequentially within a single test benefit from EIP-2929
    ///         warm account access. The scaling tests (test_gasScaling_*) provide detailed
    ///         per-operation gas measurements for cold/warm analysis.
    function test_allOps_under_block_gas_limit_50_providers() public {
        uint256 providerCount = 50;
        uint256 blockGasLimit = 30_000_000;

        (ErnVaultV2 vault, MockProvider[] memory providers) = _deployVault(providerCount);

        usdc.mint(alice, DEPOSIT_AMOUNT * 10);
        vm.prank(alice);
        usdc.approve(address(vault), type(uint256).max);

        // Deposit
        uint256 gasBefore = gasleft();
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);
        assertLt(gasBefore - gasleft(), blockGasLimit, "deposit exceeds block gas limit");

        // Second deposit so there's enough for multiple withdrawals
        vm.prank(alice);
        vault.deposit(DEPOSIT_AMOUNT, alice);

        // Withdraw proportional
        gasBefore = gasleft();
        vm.prank(alice);
        vault.withdraw(WITHDRAW_AMOUNT, alice, alice);
        assertLt(gasBefore - gasleft(), blockGasLimit, "withdraw (proportional) exceeds block gas limit");

        // Withdraw with custom ratios
        {
            vm.prank(owner);
            vault.setAllocationMargin(5000);

            IErnVaultV2.Options memory opts;
            opts.providerRatios = _buildEqualAllocations(providerCount);
            gasBefore = gasleft();
            vm.prank(alice);
            vault.withdrawWithOpts(WITHDRAW_AMOUNT, opts);
            assertLt(gasBefore - gasleft(), blockGasLimit, "withdraw (ratios) exceeds block gas limit");

            vm.prank(owner);
            vault.setAllocationMargin(0);
        }

        // Harvest all
        _injectYield(providers, 100e6);

        gasBefore = gasleft();
        vm.prank(harvester);
        vault.harvest(_providerAddrs(providers), 1e18, address(swapRouter), "");
        assertLt(gasBefore - gasleft(), blockGasLimit, "harvest exceeds block gas limit");

        // Rebalance
        gasBefore = gasleft();
        vm.prank(owner);
        vault.rebalance(_buildShiftedAllocations(providerCount));
        assertLt(gasBefore - gasleft(), blockGasLimit, "rebalance exceeds block gas limit");

        // Redeem all remaining shares
        uint256 allShares = vault.balanceOf(alice);
        gasBefore = gasleft();
        vm.prank(alice);
        vault.redeem(allShares, alice, alice);
        assertLt(gasBefore - gasleft(), blockGasLimit, "redeem (all) exceeds block gas limit");
    }

    // ========== QUADRATIC SCALING DETECTION ==========

    /// @notice Checks that harvest duplicate-detection (O(n^2)) doesn't blow up at scale.
    ///         Asserts gas stays under 2M at n=50 to catch regressions.
    function test_harvest_duplicate_check_scaling() public {
        console.log("");
        console.log("=== Harvest duplicate-check gas (O(n^2) inner loop) ===");

        uint256[4] memory counts = [uint256(5), uint256(10), uint256(20), uint256(50)];
        uint256[4] memory gasUsed;

        for (uint256 c; c < counts.length; ++c) {
            uint256 n = counts[c];
            (ErnVaultV2 vault, MockProvider[] memory providers) = _deployVault(n);

            usdc.mint(alice, DEPOSIT_AMOUNT);
            vm.prank(alice);
            usdc.approve(address(vault), type(uint256).max);
            vm.prank(alice);
            vault.deposit(DEPOSIT_AMOUNT, alice);

            _injectYield(providers, 100e6);

            uint256 gasBefore = gasleft();
            vm.prank(harvester);
            vault.harvest(_providerAddrs(providers), 1e18, address(swapRouter), "");
            gasUsed[c] = gasBefore - gasleft();
            console.log("  n=%d  harvest gas:", n, gasUsed[c]);
        }

        assertLt(gasUsed[3], 2_000_000, "harvest gas regression at n=50");
    }

    // ========== HELPERS ==========

    /// @dev Deploy a vault with `n` MockProviders (+ HodlProvider) and equal allocation
    function _deployVault(uint256 n) internal returns (ErnVaultV2 vault, MockProvider[] memory providers) {
        providers = new MockProvider[](n);

        vm.startPrank(owner);

        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        for (uint256 i; i < n; ++i) {
            providers[i] = new MockProvider(address(vault), address(usdc));
        }

        // Build full provider list: n MockProviders + HodlProvider at end
        HodlProvider hodl = new HodlProvider(address(vault), address(usdc));
        address[] memory allProviders = new address[](n + 1);
        for (uint256 i; i < n; ++i) {
            allProviders[i] = address(providers[i]);
        }
        allProviders[n] = address(hodl);

        // Allocations only for the n MockProviders (HodlProvider implicitly 0%)
        uint256[] memory allocations = _buildEqualAllocations(n);
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        TimelockController timelock = new TimelockController(48 hours, proposers, executors, owner);

        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            allProviders,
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
    }

    /// @dev Build equal allocations that sum to 10_000 BPS.
    function _buildEqualAllocations(uint256 n) internal pure returns (uint256[] memory allocs) {
        allocs = new uint256[](n);
        uint256 base = 10_000 / n;
        uint256 sum;
        for (uint256 i; i < n - 1; ++i) {
            allocs[i] = base;
            sum += base;
        }
        allocs[n - 1] = 10_000 - sum;
    }

    /// @dev Build shifted allocations: move BPS from last provider to first.
    ///      Uses 500 BPS (5%) when possible, otherwise half of the last provider's allocation.
    function _buildShiftedAllocations(uint256 n) internal pure returns (uint256[] memory allocs) {
        allocs = _buildEqualAllocations(n);
        uint256 shift = 500;
        if (allocs[n - 1] <= shift) {
            shift = allocs[n - 1] / 2;
        }
        if (shift > 0) {
            allocs[0] += shift;
            allocs[n - 1] -= shift;
        }
    }

    /// @dev Convert MockProvider array to address array
    function _providerAddrs(MockProvider[] memory providers) internal pure returns (address[] memory addrs) {
        addrs = new address[](providers.length);
        for (uint256 i; i < providers.length; ++i) {
            addrs[i] = address(providers[i]);
        }
    }

    /// @dev Inject yield into all providers
    function _injectYield(MockProvider[] memory providers, uint256 yieldPerProvider) internal {
        for (uint256 i; i < providers.length; ++i) {
            usdc.mint(address(providers[i]), yieldPerProvider);
            providers[i].simulateYield(yieldPerProvider);
        }
    }
}
