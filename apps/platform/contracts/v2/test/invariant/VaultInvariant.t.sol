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
import {VaultHappyPathHandler} from "./VaultHandler.sol";

/// @title VaultInvariantHappyPathTest
/// @notice Happy-path invariant test suite for ErnVaultV2 financial logic (user operations only).
///         A VaultHappyPathHandler performs random sequences of deposits, withdrawals, claims,
///         harvests, transfers, and time warps. After each call the fuzzer asserts
///         the system-wide invariants required by ERN-362.
contract VaultInvariantHappyPathTest is Test {
    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public providerA;
    MockProvider public providerB;
    MockSwapRouter public swapRouter;
    TimelockController public timelock;
    VaultHappyPathHandler public handler;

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

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vm.stopPrank();

        // Create actors
        actors.push(makeAddr("actor0"));
        actors.push(makeAddr("actor1"));
        actors.push(makeAddr("actor2"));
        actors.push(makeAddr("actor3"));
        actors.push(makeAddr("actor4"));

        // Deploy handler
        handler = new VaultHappyPathHandler(vault, usdc, wbtc, providerA, providerB, swapRouter, harvester, actors);

        // Target only the handler (all invariant calls go through it)
        targetContract(address(handler));
    }

    // ========== INVARIANT 1: SOLVENCY ==========
    // sum(provider.totalAssets()) >= vault.totalSupply() * minSharePrice
    // Simplified: totalAssets >= totalSupply (since share price starts at 1:1 for USDC-denominated vault)
    // More precisely: Vault should never be underwater — total assets backing shares should cover redemptions.

    function invariant_solvency() public view {
        uint256 totalAssets = vault.totalAssets();
        uint256 totalSupply = vault.totalSupply();

        if (totalSupply == 0) return;

        // With virtual shares offset=6: convertToAssets(totalSupply) should not exceed totalAssets
        // The vault's ERC4626 math uses: assets = shares * (totalAssets + 1) / (totalSupply + 10^6)
        // This means total redeemable assets <= totalAssets (by rounding down)
        uint256 totalRedeemable = vault.convertToAssets(totalSupply);
        assertLe(totalRedeemable, totalAssets + 1, "solvency: redeemable exceeds total assets");
    }

    // ========== INVARIANT 2: NO REWARD INFLATION ==========
    // sum(accruedRewards) + sum(claimed) <= sum(notifiedRewards)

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
    // totalSupply == 0 implies all providers have near-zero deposited assets
    // (rounding dust of up to 1 wei per provider is acceptable from proportional withdrawal math)

    function invariant_noStrandedFunds() public view {
        if (vault.totalSupply() != 0) return;

        // When no shares exist, providers should hold at most rounding dust
        address[] memory providers = vault.getProviders();
        uint256 totalStranded;
        for (uint256 i; i < providers.length; ++i) {
            totalStranded += IProvider(providers[i]).totalAssets();
        }
        assertLe(
            totalStranded,
            providers.length, // 1 wei per provider max dust
            "stranded funds: providers hold significant deposits with zero supply"
        );
    }

    // ========== INVARIANT 5: NO VALUE CREATION ==========
    // Users collectively never withdraw more underlying than was deposited + yield

    function invariant_noValueCreation() public view {
        uint256 totalDeposited = handler.ghost_totalDeposited();
        uint256 totalWithdrawn = handler.ghost_totalWithdrawn();
        uint256 totalYield = handler.ghost_totalYield();

        // Users cannot extract more value than what entered the system
        // (deposits + yield = total available, minus what's still in providers and protocol fees)
        assertLe(totalWithdrawn, totalDeposited + totalYield, "value creation: withdrawn > deposited + yield");
    }

    // ========== INVARIANT 6: SHARE ACCOUNTING CONSISTENCY ==========
    // Sum of individual balances == totalSupply

    function invariant_shareAccountingConsistency() public view {
        uint256 sumBalances = handler.sumShares();
        assertEq(sumBalances, vault.totalSupply(), "share accounting: sum(balances) != totalSupply");
    }

    // ========== INVARIANT 7: PROVIDER CAPITAL CONSERVATION ==========
    // Sum of provider.totalDeposited() == sum of all net deposits routed to providers

    function invariant_providerCapitalConservation() public view {
        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 totalAssets = providerA.totalAssets() + providerB.totalAssets();

        // totalAssets >= totalDeposited always (yield can only increase assets)
        assertGe(totalAssets, totalDeposited, "provider conservation: totalAssets < totalDeposited");
    }

    // ========== INVARIANT 8: ERC4626 ROUNDTRIP ==========
    // convertToShares(convertToAssets(shares)) <= shares (no free shares)

    function invariant_erc4626RoundtripNoFreeShares() public view {
        uint256 totalSupply = vault.totalSupply();
        if (totalSupply == 0) return;

        // Test with a representative share amount
        uint256 testShares = totalSupply / 2;
        if (testShares == 0) return;

        uint256 assets = vault.convertToAssets(testShares);
        uint256 sharesBack = vault.convertToShares(assets);

        assertLe(sharesBack, testShares, "ERC4626 roundtrip: free shares created");
    }

    // ========== INVARIANT 9: VAULT REWARD TOKEN SOLVENCY ==========
    // Vault's reward token balance >= sum of all unclaimed rewards

    function invariant_rewardTokenSolvency() public view {
        uint256 vaultRewardBalance = wbtc.balanceOf(address(vault));
        uint256 totalEarned = handler.sumEarned();

        assertGe(vaultRewardBalance, totalEarned, "reward solvency: vault doesn't hold enough reward tokens");
    }
}
