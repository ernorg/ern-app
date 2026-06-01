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

/// @title VaultStressHandler
/// @notice Foundry invariant-test handler for the stress suite (user + admin operations).
///         Extends the happy-path handler with pause/unpause/exit, rebalance, moveFunds,
///         deposit/withdrawWithOpts, and fee/margin configuration.
contract VaultStressHandler is Test {
    // ========== EXTERNAL CONTRACTS ==========

    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public providerA;
    MockProvider public providerB;
    MockSwapRouter public swapRouter;
    address public harvester;
    address public owner;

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
    uint256 public calls_pauseProvider;
    uint256 public calls_unpauseProvider;
    uint256 public calls_emergencyExitProvider;
    uint256 public calls_rebalance;
    uint256 public calls_setRebalanceTargets;
    uint256 public calls_moveFunds;
    uint256 public calls_depositWithOpts;
    uint256 public calls_withdrawWithOpts;
    uint256 public calls_setProtocolFeeBps;
    uint256 public calls_setAllocationMargin;

    // ========== CONSTRUCTOR ==========

    constructor(
        ErnVaultV2 vault_,
        MockERC20 usdc_,
        MockERC20 wbtc_,
        MockProvider providerA_,
        MockProvider providerB_,
        MockSwapRouter swapRouter_,
        address harvester_,
        address owner_,
        address[] memory actors_
    ) {
        require(actors_.length > 0, "VaultStressHandler: no actors");
        vault = vault_;
        usdc = usdc_;
        wbtc = wbtc_;
        providerA = providerA_;
        providerB = providerB_;
        swapRouter = swapRouter_;
        harvester = harvester_;
        owner = owner_;
        actors = actors_;
    }

    // ========== MODIFIERS ==========

    modifier useActor(uint256 actorSeed) {
        _currentActor = actors[actorSeed % actors.length];
        _updateShareSeconds(_currentActor);
        _;
    }

    // ========== USER OPERATIONS ==========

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
        uint256 maxAssets = vault.maxWithdraw(_currentActor);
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
        uint256 shares = vault.maxRedeem(_currentActor);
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

        // Pick a live (non-exited) provider to inject yield into
        MockProvider target = providerA;
        if (vault.providerStatus(address(target)) == IErnVaultV2.ProviderStatus.Exited) {
            target = providerB;
        }
        if (vault.providerStatus(address(target)) == IErnVaultV2.ProviderStatus.Exited) return;

        usdc.mint(address(target), yieldAmount);
        target.simulateYield(yieldAmount);

        ghost_totalYield += yieldAmount;

        // Track reward balance before harvest to compute net rewards notified
        uint256 rewardBalBefore = wbtc.balanceOf(address(vault));

        address[] memory providers = new address[](1);
        providers[0] = address(target);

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

    // ========== ADMIN OPERATIONS ==========

    /// @notice Pause a random active non-hodl provider
    function pauseProvider(uint256 providerSeed) external {
        address[] memory providers = vault.getProviders();
        uint256 len = providers.length;

        // Collect active non-hodl providers
        address[] memory candidates = new address[](len);
        uint256 count;
        for (uint256 i; i < len - 1; ++i) {
            // last provider is hodl, skip it
            if (vault.providerStatus(providers[i]) == IErnVaultV2.ProviderStatus.Active) {
                candidates[count++] = providers[i];
            }
        }
        if (count == 0) return;

        address target = candidates[providerSeed % count];

        vm.prank(owner);
        try vault.pauseProvider(target) {
            calls_pauseProvider++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Unpause a random paused provider
    function unpauseProvider(uint256 providerSeed) external {
        address[] memory providers = vault.getProviders();
        uint256 len = providers.length;

        // Collect paused providers
        address[] memory candidates = new address[](len);
        uint256 count;
        for (uint256 i; i < len; ++i) {
            if (vault.providerStatus(providers[i]) == IErnVaultV2.ProviderStatus.Paused) {
                candidates[count++] = providers[i];
            }
        }
        if (count == 0) return;

        address target = candidates[providerSeed % count];

        // Build current ratios to pass to unpauseProvider (restores original 60/40 split)
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;

        vm.prank(owner);
        try vault.unpauseProvider(target, ratios) {
            calls_unpauseProvider++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Emergency exit a random active/paused non-hodl provider
    function emergencyExitProvider(uint256 providerSeed) external {
        address[] memory providers = vault.getProviders();
        uint256 len = providers.length;

        // Collect active or paused non-hodl providers
        address[] memory candidates = new address[](len);
        uint256 count;
        for (uint256 i; i < len - 1; ++i) {
            IErnVaultV2.ProviderStatus status = vault.providerStatus(providers[i]);
            if (status == IErnVaultV2.ProviderStatus.Active || status == IErnVaultV2.ProviderStatus.Paused) {
                candidates[count++] = providers[i];
            }
        }
        if (count == 0) return;

        address target = candidates[providerSeed % count];

        vm.prank(owner);
        try vault.emergencyExitProvider(target) {
            calls_emergencyExitProvider++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Rebalance to random valid ratios
    function rebalance(uint256 ratioA) external {
        if (vault.totalAssets() == 0) return;

        uint256[] memory ratios = _buildRatios(ratioA);
        if (ratios.length == 0) return;

        vm.prank(owner);
        try vault.rebalance(ratios) {
            calls_rebalance++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Set rebalance targets without moving funds
    function setRebalanceTargets(uint256 ratioA) external {
        uint256[] memory ratios = _buildRatios(ratioA);
        if (ratios.length == 0) return;

        vm.prank(owner);
        try vault.setRebalanceTargets(ratios) {
            calls_setRebalanceTargets++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Move funds between two providers
    function moveFunds(uint256 fromIndex, uint256 toIndex, uint256 fraction) external {
        address[] memory providers = vault.getProviders();
        uint256 len = providers.length;

        fromIndex = bound(fromIndex, 0, len - 1);
        toIndex = bound(toIndex, 0, len - 1);
        if (fromIndex == toIndex) return;

        // fromIndex can be paused (not exited), toIndex must be active
        IErnVaultV2.ProviderStatus fromStatus = vault.providerStatus(providers[fromIndex]);
        if (fromStatus == IErnVaultV2.ProviderStatus.Exited) return;

        IErnVaultV2.ProviderStatus toStatus = vault.providerStatus(providers[toIndex]);
        if (toStatus != IErnVaultV2.ProviderStatus.Active) return;

        uint256 sourceDeposited = IProvider(providers[fromIndex]).totalDeposited();
        if (sourceDeposited == 0) return;

        fraction = bound(fraction, 1, 100);
        uint256 amount = sourceDeposited * fraction / 100;
        if (amount == 0) amount = 1;

        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: fromIndex, toIndex: toIndex, amount: amount});

        vm.prank(owner);
        try vault.moveFunds(movements) {
            calls_moveFunds++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Deposit with custom provider ratios
    function depositWithOpts(uint256 actorSeed, uint256 amount, uint256 ratioA) external useActor(actorSeed) {
        if (vault.allocationMargin() == 0) return;

        amount = bound(amount, 1e6, 50_000e6);

        uint256[] memory ratios = _buildRatios(ratioA);
        if (ratios.length == 0) return;

        usdc.mint(_currentActor, amount);
        vm.startPrank(_currentActor);
        usdc.approve(address(vault), amount);
        try vault.depositWithOpts(amount, IErnVaultV2.Options({claimRewards: false, providerRatios: ratios})) {
            ghost_totalDeposited += amount;
            ghost_userDeposited[_currentActor] += amount;
            ghost_userLastBalance[_currentActor] = vault.balanceOf(_currentActor);
            calls_depositWithOpts++;
        } catch {}
        vm.stopPrank();

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Withdraw with custom provider ratios
    function withdrawWithOpts(uint256 actorSeed, uint256 amount, uint256 ratioA) external useActor(actorSeed) {
        if (vault.allocationMargin() == 0) return;

        uint256 maxAssets = vault.maxWithdraw(_currentActor);
        if (maxAssets == 0) return;

        amount = bound(amount, 1, maxAssets);

        uint256[] memory ratios = _buildRatios(ratioA);
        if (ratios.length == 0) return;

        vm.startPrank(_currentActor);
        try vault.withdrawWithOpts(amount, IErnVaultV2.Options({claimRewards: false, providerRatios: ratios})) {
            ghost_totalWithdrawn += amount;
            ghost_userWithdrawn[_currentActor] += amount;
            ghost_userLastBalance[_currentActor] = vault.balanceOf(_currentActor);
            calls_withdrawWithOpts++;
        } catch {}
        vm.stopPrank();

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Set protocol fee to a random value in [0, 2000]
    function setProtocolFeeBps(uint16 newFeeBps) external {
        newFeeBps = uint16(bound(uint256(newFeeBps), 0, 2000));

        vm.prank(owner);
        try vault.setProtocolFeeBps(newFeeBps) {
            calls_setProtocolFeeBps++;
        } catch {}

        _checkRewardPerTokenMonotonicity();
    }

    /// @notice Set allocation margin to a random value in [0, 10000]
    function setAllocationMargin(uint16 marginBps) external {
        marginBps = uint16(bound(uint256(marginBps), 0, 10000));

        vm.prank(owner);
        try vault.setAllocationMargin(marginBps) {
            calls_setAllocationMargin++;
        } catch {}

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

    /// @dev Build a valid ratio array for 3 providers based on current provider statuses.
    ///      Exited providers get 0, paused providers get 0, active providers sum to BPS_BASE.
    ///      Returns empty array if no valid configuration is possible.
    function _buildRatios(uint256 ratioA) internal view returns (uint256[] memory) {
        address[] memory providers = vault.getProviders();
        uint256 len = providers.length;

        // providers[0] = providerA, providers[1] = providerB, providers[len-1] = hodl
        IErnVaultV2.ProviderStatus statusA = vault.providerStatus(providers[0]);
        IErnVaultV2.ProviderStatus statusB = vault.providerStatus(providers[1]);
        // hodl is always active

        bool aActive = statusA == IErnVaultV2.ProviderStatus.Active;
        bool bActive = statusB == IErnVaultV2.ProviderStatus.Active;

        uint256[] memory ratios = new uint256[](len);

        if (aActive && bActive) {
            // Both active: split between A, B, and hodl
            ratioA = bound(ratioA, 0, 10000);
            ratios[0] = ratioA;
            if (ratioA > 5000) {
                uint256 remainder = 10000 - ratioA;
                ratios[1] = remainder / 2;
                ratios[len - 1] = remainder - ratios[1];
            } else {
                ratios[1] = 10000 - ratioA;
                ratios[len - 1] = 0;
            }
        } else if (aActive && !bActive) {
            // Only A and hodl active
            ratioA = bound(ratioA, 0, 10000);
            ratios[0] = ratioA;
            ratios[1] = 0;
            ratios[len - 1] = 10000 - ratioA;
        } else if (!aActive && bActive) {
            // Only B and hodl active
            ratioA = bound(ratioA, 0, 10000);
            ratios[0] = 0;
            ratios[1] = ratioA;
            ratios[len - 1] = 10000 - ratioA;
        } else {
            // Neither A nor B active, only hodl
            ratios[0] = 0;
            ratios[1] = 0;
            ratios[len - 1] = 10000;
        }

        return ratios;
    }
}
