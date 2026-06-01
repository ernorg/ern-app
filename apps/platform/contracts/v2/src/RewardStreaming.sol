// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

/// @title RewardStreaming
/// @notice Synthetix-style reward streaming mixin — abstract base that the Vault inherits.
/// @dev Distributes reward tokens to holders proportionally over a configurable window
///      (default 7 days). Under daily harvests, converges to near-continuous flow.
///
///      Precision:
///        - `rewardRate` is stored scaled by REWARD_RATE_PRECISION (1e18) to avoid
///          truncation when streaming small per-second amounts (e.g. 0.001 BTC / 7 days).
///        - `rewardPerTokenStored` is scaled by ACC_REWARD_PRECISION (1e36) to handle
///          the worst-case ratio of small-decimal rewards ÷ large-decimal total supply.
///
///      The inheriting contract must implement `_streamingTotalSupply()` and
///      `_streamingBalanceOf(address)` to provide the share accounting.
abstract contract RewardStreaming is Initializable {
    using SafeERC20 for IERC20;

    // ========== CONSTANTS ==========

    /// @notice Scaling factor for rewardRate (reward tokens per second)
    uint256 public constant REWARD_RATE_PRECISION = 1e18;

    /// @notice Scaling factor for accumulated reward per token
    uint256 public constant ACC_REWARD_PRECISION = 1e36;

    // ========== ERRORS ==========

    /// @notice Thrown when `_notifyReward` is called with a zero amount
    error ZeroRewardAmount();
    /// @notice Thrown when reward streaming initialization params are invalid
    error InvalidInitializerArg();

    // ========== EVENTS ==========

    /// @notice Emitted when a new reward stream is started or extended
    /// @param amount Amount of reward tokens added to the stream
    /// @param newRewardRate Updated reward rate (scaled by REWARD_RATE_PRECISION)
    /// @param periodFinish Timestamp when the current stream ends
    event RewardNotified(uint256 amount, uint256 newRewardRate, uint256 periodFinish);

    /// @notice Emitted when a user claims accrued rewards
    /// @param user Address of the claimant
    /// @param amount Amount of reward tokens claimed
    event RewardsClaimed(address indexed user, uint256 amount);

    // ========== STATE ==========
    // Storage-packed: _rewardToken (20) + periodFinish (6) + lastUpdateTime (6) = 32 bytes → 1 slot

    /// @notice The reward token distributed via streaming (e.g. WBTC)
    IERC20 internal _rewardToken;
    /// @notice Timestamp when the current reward stream ends
    uint48 public periodFinish;
    /// @notice Last time rewards were updated
    uint48 public lastUpdateTime;

    /// @notice Reward tokens distributed per second, scaled by REWARD_RATE_PRECISION
    uint256 public rewardRate;

    /// @notice Cumulative rewards per share, scaled by ACC_REWARD_PRECISION
    uint256 public rewardPerTokenStored;

    /// @notice Duration of each reward stream (default 7 days)
    uint256 public rewardDuration;

    /// @notice Per-user snapshot of rewardPerToken at last interaction
    mapping(address => uint256) public userRewardPerToken;

    /// @notice Per-user pending rewards (accrued but not yet claimed)
    mapping(address => uint256) public accruedRewards;

    // slither-disable-next-line unused-state
    uint256[50] private rewardStreamingStorageGap;

    // ========== INITIALIZER ==========

    /// @param rewardToken_ The ERC20 token distributed as rewards (e.g. WBTC)
    /// @param rewardDuration_ Duration of each reward stream in seconds (e.g. 604800 for 7 days)
    function _initRewardStreaming(address rewardToken_, uint256 rewardDuration_) internal onlyInitializing {
        if (rewardToken_ == address(0)) revert InvalidInitializerArg();
        if (rewardDuration_ == 0) revert InvalidInitializerArg();
        // Guard against uint48 overflow in periodFinish = uint48(block.timestamp + rewardDuration)
        if (block.timestamp + rewardDuration_ > type(uint48).max) revert InvalidInitializerArg();
        _rewardToken = IERC20(rewardToken_);
        rewardDuration = rewardDuration_;
    }

    // ========== ABSTRACT HOOKS ==========

    /// @notice Total supply of shares for streaming calculation
    function _streamingTotalSupply() internal view virtual returns (uint256);

    /// @notice Balance of shares for a specific user
    /// @param user Address to query
    function _streamingBalanceOf(address user) internal view virtual returns (uint256);

    // ========== CORE STREAMING LOGIC ==========

    /// @notice Computes the current accumulated reward per token
    /// @return Current rewardPerToken value (scaled by ACC_REWARD_PRECISION)
    function _rewardPerToken() internal view returns (uint256) {
        uint256 supply = _streamingTotalSupply();
        if (supply == 0) {
            // Rewards streaming during zero supply become unclaimable (stuck in contract).
            // The Vault prevents this by only notifying rewards after a harvest (which requires depositors).
            return rewardPerTokenStored;
        }
        uint256 elapsed = _lastTimeRewardApplicable() - lastUpdateTime;
        if (elapsed == 0) return rewardPerTokenStored;
        // Use mulDiv to prevent intermediate overflow when rewardRate * elapsed * ACC_REWARD_PRECISION
        // exceeds uint256 (possible with high-value 18-decimal reward tokens). mulDiv computes the
        // full 512-bit product before dividing, preserving full-precision multiplication before the
        // final division (still returns floor(x*y/denom) and may revert in extreme cases).
        return
            rewardPerTokenStored
                + Math.mulDiv(rewardRate * elapsed, ACC_REWARD_PRECISION, supply * REWARD_RATE_PRECISION);
    }

    /// @notice Returns the lesser of block.timestamp and periodFinish
    function _lastTimeRewardApplicable() internal view returns (uint48) {
        uint48 ts = uint48(block.timestamp);
        return ts < periodFinish ? ts : periodFinish;
    }

    /// @notice Computes pending (unclaimed) rewards for a user
    /// @param user Address to query
    /// @return Pending reward token amount (unscaled, in reward token decimals)
    function _earned(address user) internal view returns (uint256) {
        return _earnedAt(user, _rewardPerToken());
    }

    /// @dev Computes pending rewards for a user given an already-computed rewardPerToken value.
    function _earnedAt(address user, uint256 rpt) internal view returns (uint256) {
        uint256 balance = _streamingBalanceOf(user);
        uint256 rewardDelta = rpt - userRewardPerToken[user];
        return accruedRewards[user] + (balance * rewardDelta) / ACC_REWARD_PRECISION;
    }

    /// @dev Updates global and per-user reward accounting. Must be called before
    ///      any operation that changes a user's share balance or the total share supply.
    /// @param user Address to update (address(0) for global-only update)
    function _updateRewards(address user) internal returns (uint256 userAccrued) {
        uint256 rpt = _rewardPerToken();
        rewardPerTokenStored = rpt;
        lastUpdateTime = _lastTimeRewardApplicable();

        if (user != address(0)) {
            userAccrued = _earnedAt(user, rpt);
            accruedRewards[user] = userAccrued;
            userRewardPerToken[user] = rpt;
        }
    }

    /// @notice Start or extend the reward stream with new reward tokens.
    ///         Called by the Vault after a harvest deposits reward tokens.
    /// @dev Slither's divide-before-multiply is suppressed here. The Synthetix streaming pattern
    ///      computes `leftover = rate * time / PRECISION` then `newRate = (leftover + amount) * PRECISION / duration`.
    ///      The 1e18 REWARD_RATE_PRECISION scaling prevents meaningful truncation.
    /// @param amount Amount of reward tokens to stream (must already be in this contract)
    // slither-disable-next-line divide-before-multiply
    function _notifyReward(uint256 amount) internal {
        if (amount == 0) revert ZeroRewardAmount();

        _updateRewards(address(0));

        uint256 leftover;
        if (block.timestamp < periodFinish) {
            leftover = rewardRate * (periodFinish - block.timestamp) / REWARD_RATE_PRECISION;
        }

        rewardRate = (leftover + amount) * REWARD_RATE_PRECISION / rewardDuration;
        periodFinish = uint48(block.timestamp + rewardDuration);
        lastUpdateTime = uint48(block.timestamp);

        emit RewardNotified(amount, rewardRate, periodFinish);
    }

    /// @notice Claim all accrued rewards for a user. Follows CEI pattern.
    /// @param user Address to claim for
    /// @return amount Amount of reward tokens transferred
    function _claimRewards(address user) internal returns (uint256 amount) {
        amount = _updateRewards(user);
        if (amount == 0) return 0;

        // CEI: reset before external call
        accruedRewards[user] = 0;
        _rewardToken.safeTransfer(user, amount);

        emit RewardsClaimed(user, amount);
    }
}
