// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {MockProvider} from "../mocks/MockProvider.sol";
import {MockERC20} from "../mocks/MockERC20.sol";
import {MockSwapRouter} from "../mocks/MockSwapRouter.sol";

/// @title VaultHappyPathHandler
/// @notice Foundry invariant-test handler for the happy-path suite (user operations only).
///         Exposes bounded vault operations and tracks ghost variables for invariant assertions.
/// @dev The fuzzer calls these functions with random arguments. Ghost variables allow
///      the invariant test contract to verify system-wide properties after each call.
contract VaultHappyPathHandler is Test {
    // ========== EXTERNAL CONTRACTS ==========

    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public providerA;
    MockProvider public providerB;
    MockSwapRouter public swapRouter;
    address public harvester;

    // ========== ACTORS ==========

    address[] public actors;
    address internal _currentActor;

    // ========== GHOST VARIABLES ==========

    /// @notice Total underlying assets deposited across all users
    uint256 public ghost_totalDeposited;
    /// @notice Total underlying assets withdrawn across all users
    uint256 public ghost_totalWithdrawn;
    /// @notice Total reward tokens claimed by all users
    uint256 public ghost_totalClaimed;
    /// @notice Total net rewards notified to streaming (after protocol fee)
    uint256 public ghost_totalNotifiedRewards;
    /// @notice Total yield generated (before swap/fee)
    uint256 public ghost_totalYield;
    /// @notice Previous rewardPerToken value (for monotonicity check)
    uint256 public ghost_prevRewardPerToken;
    /// @notice Whether rewardPerToken ever decreased
    bool public ghost_rewardPerTokenDecreased;
    /// @notice Per-user cumulative deposits
    mapping(address => uint256) public ghost_userDeposited;
    /// @notice Per-user cumulative withdrawals
    mapping(address => uint256) public ghost_userWithdrawn;
    /// @notice Per-user cumulative rewards claimed
    mapping(address => uint256) public ghost_userClaimed;
    /// @notice Tracks the time each user held shares weighted by balance (for anti-frontrunning)
    mapping(address => uint256) public ghost_userShareSeconds;
    /// @notice Last timestamp reward accounting was updated per user
    mapping(address => uint256) public ghost_userLastUpdateTime;
    /// @notice Last balance snapshot per user (for share-second tracking)
    mapping(address => uint256) public ghost_userLastBalance;

    // ========== CALL COUNTERS ==========

    uint256 public calls_deposit;
    uint256 public calls_withdraw;
    uint256 public calls_redeem;
    uint256 public calls_claimRewards;
    uint256 public calls_harvest;
    uint256 public calls_transfer;
    uint256 public calls_warp;

    // ========== CONSTRUCTOR ==========

    constructor(
        ErnVaultV2 vault_,
        MockERC20 usdc_,
        MockERC20 wbtc_,
        MockProvider providerA_,
        MockProvider providerB_,
        MockSwapRouter swapRouter_,
        address harvester_,
        address[] memory actors_
    ) {
        vault = vault_;
        usdc = usdc_;
        wbtc = wbtc_;
        providerA = providerA_;
        providerB = providerB_;
        swapRouter = swapRouter_;
        harvester = harvester_;
        actors = actors_;
    }

    // ========== MODIFIERS ==========

    modifier useActor(uint256 actorSeed) {
        _currentActor = actors[actorSeed % actors.length];
        _updateShareSeconds(_currentActor);
        _;
    }

    // ========== HANDLER ACTIONS ==========

    /// @notice Deposit a random amount of USDC into the vault
    function deposit(uint256 actorSeed, uint256 amount) external useActor(actorSeed) {
        amount = bound(amount, 1e6, 50_000e6); // 1 to 50k USDC

        usdc.mint(_currentActor, amount);
        vm.startPrank(_currentActor);
        usdc.approve(address(vault), amount);
        uint256 shares = vault.deposit(amount, _currentActor);
        vm.stopPrank();

        ghost_totalDeposited += amount;
        ghost_userDeposited[_currentActor] += amount;
        ghost_userLastBalance[_currentActor] = vault.balanceOf(_currentActor);
        calls_deposit++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Withdraw a random fraction of the user's assets
    function withdraw(uint256 actorSeed, uint256 fraction) external useActor(actorSeed) {
        uint256 maxAssets = vault.convertToAssets(vault.balanceOf(_currentActor));
        if (maxAssets == 0) return;

        fraction = bound(fraction, 1, 100);
        uint256 amount = maxAssets * fraction / 100;
        if (amount == 0) amount = 1;
        if (amount > maxAssets) amount = maxAssets;

        vm.prank(_currentActor);
        vault.withdraw(amount, _currentActor, _currentActor);

        ghost_totalWithdrawn += amount;
        ghost_userWithdrawn[_currentActor] += amount;
        ghost_userLastBalance[_currentActor] = vault.balanceOf(_currentActor);
        calls_withdraw++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Redeem a random fraction of the user's shares
    function redeem(uint256 actorSeed, uint256 fraction) external useActor(actorSeed) {
        uint256 shares = vault.balanceOf(_currentActor);
        if (shares == 0) return;

        fraction = bound(fraction, 1, 100);
        uint256 toRedeem = shares * fraction / 100;
        if (toRedeem == 0) toRedeem = 1;

        vm.prank(_currentActor);
        uint256 assets = vault.redeem(toRedeem, _currentActor, _currentActor);

        ghost_totalWithdrawn += assets;
        ghost_userWithdrawn[_currentActor] += assets;
        ghost_userLastBalance[_currentActor] = vault.balanceOf(_currentActor);
        calls_redeem++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Claim all accrued rewards for a random user
    function claimRewards(uint256 actorSeed) external useActor(actorSeed) {
        vm.prank(_currentActor);
        uint256 claimed = vault.claimRewards();

        ghost_totalClaimed += claimed;
        ghost_userClaimed[_currentActor] += claimed;
        calls_claimRewards++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Transfer a random fraction of shares between two random users
    function transfer(uint256 fromSeed, uint256 toSeed, uint256 fraction) external {
        address from = actors[fromSeed % actors.length];
        address to = actors[toSeed % actors.length];
        if (from == to) return;

        _updateShareSeconds(from);
        _updateShareSeconds(to);

        uint256 balance = vault.balanceOf(from);
        if (balance == 0) return;

        fraction = bound(fraction, 1, 100);
        uint256 amount = balance * fraction / 100;
        if (amount == 0) amount = 1;

        vm.prank(from);
        vault.transfer(to, amount);

        ghost_userLastBalance[from] = vault.balanceOf(from);
        ghost_userLastBalance[to] = vault.balanceOf(to);
        calls_transfer++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Simulate a harvest with random yield
    function harvest(uint256 yieldAmount) external {
        yieldAmount = bound(yieldAmount, 1e4, 1e12); // 0.01 to 1M USDC

        // Need depositors for harvest to make sense
        if (vault.totalSupply() == 0) return;

        // Inject yield into providerA
        usdc.mint(address(providerA), yieldAmount);
        providerA.simulateYield(yieldAmount);

        ghost_totalYield += yieldAmount;

        // Track reward balance before harvest to compute net rewards notified
        uint256 rewardBalBefore = wbtc.balanceOf(address(vault));

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");

        uint256 rewardBalAfter = wbtc.balanceOf(address(vault));
        if (rewardBalAfter > rewardBalBefore) {
            ghost_totalNotifiedRewards += (rewardBalAfter - rewardBalBefore);
        }

        calls_harvest++;

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Advance block.timestamp by a random duration
    function warp(uint256 duration) external {
        duration = bound(duration, 1, 3 days);
        vm.warp(block.timestamp + duration);
        calls_warp++;

        _checkRewardPerTokenMonotonicity();
    }

    // ========== VIEW HELPERS ==========

    /// @notice Sum of all actors' earned (unclaimed) rewards
    function sumEarned() external view returns (uint256 total) {
        for (uint256 i; i < actors.length; ++i) {
            total += vault.earned(actors[i]);
        }
    }

    /// @notice Sum of all actors' share balances
    function sumShares() external view returns (uint256 total) {
        for (uint256 i; i < actors.length; ++i) {
            total += vault.balanceOf(actors[i]);
        }
    }

    /// @notice Total share-seconds across all actors
    function totalShareSeconds() external view returns (uint256 total) {
        for (uint256 i; i < actors.length; ++i) {
            total += ghost_userShareSeconds[actors[i]] + vault.balanceOf(actors[i])
            * (block.timestamp - ghost_userLastUpdateTime[actors[i]]);
        }
    }

    /// @notice Share-seconds for a specific user (including pending)
    function userShareSeconds(address user) external view returns (uint256) {
        return ghost_userShareSeconds[user] + vault.balanceOf(user) * (block.timestamp - ghost_userLastUpdateTime[user]);
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }

    function actorAt(uint256 i) external view returns (address) {
        return actors[i];
    }

    // ========== INTERNAL ==========

    /// @dev Accumulates share-seconds for `user` up to current block.timestamp
    function _updateShareSeconds(address user) internal {
        if (ghost_userLastUpdateTime[user] > 0) {
            uint256 elapsed = block.timestamp - ghost_userLastUpdateTime[user];
            ghost_userShareSeconds[user] += ghost_userLastBalance[user] * elapsed;
        }
        ghost_userLastUpdateTime[user] = block.timestamp;
        ghost_userLastBalance[user] = vault.balanceOf(user);
    }

    /// @dev Check rewardPerToken monotonicity and record if it ever decreased
    function _checkRewardPerTokenMonotonicity() internal {
        uint256 current = vault.rewardPerToken();
        if (current < ghost_prevRewardPerToken) {
            ghost_rewardPerTokenDecreased = true;
        }
        ghost_prevRewardPerToken = current;
    }
}
