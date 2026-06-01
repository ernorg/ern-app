// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "../mocks/MockProvider.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {MockSwapRouter} from "../mocks/MockSwapRouter.sol";
import {VaultStressHandler} from "./VaultStressHandler.sol";

/// @title VaultStressInvariantTest
/// @notice Stress invariant test suite for ErnVaultV2 with both user and admin operations.
///         Extends happy-path invariants with allocation and provider-status checks.
contract VaultStressInvariantTest is Test {
    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public providerA;
    MockProvider public providerB;
    MockSwapRouter public swapRouter;
    TimelockController public timelock;
    VaultStressHandler public handler;

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");

    address[] public actors;

    uint256 constant REWARD_DURATION = 7 days;
    uint16 constant PROTOCOL_FEE_BPS = 500; // 5%

    function setUp() public {
        vm.warp(1_700_000_000);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();

        vm.startPrank(owner);
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);

        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        providerA = new MockProvider(address(vault), address(usdc));
        providerB = new MockProvider(address(vault), address(usdc));
        HodlProvider hodl = new HodlProvider(address(vault), address(usdc));

        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodl);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000;
        allocations[1] = 4000;

        vault.initialize(
            address(usdc),
            address(wbtc),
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

        // Grant ALL roles to owner
        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.HARVESTER_ROLE(), owner);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);

        // Set allocation margin to 20% to allow custom ratio operations
        vault.setAllocationMargin(2000);

        vm.stopPrank();

        // Create actors
        actors.push(makeAddr("actor0"));
        actors.push(makeAddr("actor1"));
        actors.push(makeAddr("actor2"));
        actors.push(makeAddr("actor3"));
        actors.push(makeAddr("actor4"));

        // Deploy handler
        handler = new VaultStressHandler(vault, usdc, wbtc, providerA, providerB, swapRouter, harvester, owner, actors);

        // Target only the handler (all invariant calls go through it)
        targetContract(address(handler));
    }

    // ========== INVARIANT 1: SOLVENCY ==========

    function invariant_solvency() public view {
        uint256 totalAssets = vault.totalAssets();
        uint256 totalSupply = vault.totalSupply();

        if (totalSupply == 0) return;

        uint256 totalRedeemable = vault.convertToAssets(totalSupply);
        assertLe(totalRedeemable, totalAssets + 1, "solvency: redeemable exceeds total assets");
    }

    // ========== INVARIANT 2: NO REWARD INFLATION ==========

    function invariant_noRewardInflation() public view {
        uint256 totalNotified = handler.ghost_totalNotifiedRewards();
        uint256 totalClaimed = handler.ghost_totalClaimed();
        uint256 totalEarned = handler.sumEarned();

        assertLe(totalEarned + totalClaimed, totalNotified, "reward inflation: earned + claimed > notified");
    }

    // ========== INVARIANT 3: rewardPerToken MONOTONICALLY NON-DECREASING ==========

    function invariant_rewardPerTokenMonotonic() public view {
        assertFalse(handler.ghost_rewardPerTokenDecreased(), "rewardPerToken decreased at some point");
    }

    // ========== INVARIANT 4: NO STRANDED FUNDS ==========

    function invariant_noStrandedFunds() public view {
        if (vault.totalSupply() != 0) return;

        address[] memory providers = vault.getProviders();
        uint256 totalStranded = vault.totalAssets();
        assertLe(
            totalStranded, providers.length, "stranded funds: providers hold significant deposits with zero supply"
        );
    }

    // ========== INVARIANT 5: NO VALUE CREATION ==========

    function invariant_noValueCreation() public view {
        uint256 totalDeposited = handler.ghost_totalDeposited();
        uint256 totalWithdrawn = handler.ghost_totalWithdrawn();
        uint256 totalYield = handler.ghost_totalYield();

        assertLe(totalWithdrawn, totalDeposited + totalYield, "value creation: withdrawn > deposited + yield");
    }

    // ========== INVARIANT 6: SHARE ACCOUNTING CONSISTENCY ==========

    function invariant_shareAccountingConsistency() public view {
        uint256 sumBalances = handler.sumShares();
        assertEq(sumBalances, vault.totalSupply(), "share accounting: sum(balances) != totalSupply");
    }

    // ========== INVARIANT 7: PROVIDER CAPITAL CONSERVATION ==========
    // For stress suite: check all non-exited providers (includes paused)

    function invariant_providerCapitalConservation() public view {
        address[] memory providers = vault.getProviders();
        for (uint256 i; i < providers.length; ++i) {
            if (vault.providerStatus(providers[i]) == IErnVaultV2.ProviderStatus.Exited) continue;

            uint256 totalDeposited = IProvider(providers[i]).totalDeposited();
            uint256 totalAssets = IProvider(providers[i]).totalAssets();

            assertGe(
                totalAssets,
                totalDeposited,
                "provider conservation: totalAssets < totalDeposited for non-exited provider"
            );
        }
    }

    // ========== INVARIANT 8: ERC4626 ROUNDTRIP ==========

    function invariant_erc4626RoundtripNoFreeShares() public view {
        uint256 totalSupply = vault.totalSupply();
        if (totalSupply == 0) return;

        uint256 testShares = totalSupply / 2;
        if (testShares == 0) return;

        uint256 assets = vault.convertToAssets(testShares);
        uint256 sharesBack = vault.convertToShares(assets);

        assertLe(sharesBack, testShares, "ERC4626 roundtrip: free shares created");
    }

    // ========== INVARIANT 9: VAULT REWARD TOKEN SOLVENCY ==========

    function invariant_rewardTokenSolvency() public view {
        uint256 vaultRewardBalance = wbtc.balanceOf(address(vault));
        uint256 totalEarned = handler.sumEarned();

        assertGe(vaultRewardBalance, totalEarned, "reward solvency: vault doesn't hold enough reward tokens");
    }

    // ========== INVARIANT 10: ALLOCATION SUM CONSISTENCY ==========
    // Sum of targetAllocation across all providers == BPS_BASE

    function invariant_allocationSumConsistency() public view {
        address[] memory providers = vault.getProviders();
        uint256 totalAllocation;
        for (uint256 i; i < providers.length; ++i) {
            totalAllocation += vault.targetAllocation(providers[i]);
        }
        assertEq(totalAllocation, 10000, "allocation sum: targetAllocations do not sum to BPS_BASE");
    }

    // ========== INVARIANT 11: EXITED PROVIDER HAS ZERO ALLOCATION ==========

    function invariant_exitedProviderHasZeroAllocation() public view {
        address[] memory providers = vault.getProviders();
        for (uint256 i; i < providers.length; ++i) {
            if (vault.providerStatus(providers[i]) == IErnVaultV2.ProviderStatus.Exited) {
                assertEq(vault.targetAllocation(providers[i]), 0, "exited provider has non-zero targetAllocation");
            }
        }
    }
}
