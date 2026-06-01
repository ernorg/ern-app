// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IProvider} from "../interfaces/IProvider.sol";
import {Provider} from "../Provider.sol";
import {Rescuable} from "../Rescuable.sol";
import {IAavePool} from "../interfaces/IAavePool.sol";
import {IRewardsController} from "../interfaces/IRewardsController.sol";

/// @title AaveV3Provider
/// @notice Provider adapter for Aave V3 and compatible forks (e.g. Spark Protocol)
/// @dev Deposits underlying asset into an Aave V3 Pool, receives receipt tokens (aTokens/spTokens).
///      Yield is the delta between receipt token balance and total deposited.
///      Harvest withdraws only yield and transfers the underlying back to the Vault.
///      Adds `claimRewards` to claim Aave incentive rewards (e.g. AAVE, OP, ARB),
///      swap them to the underlying asset, and redeposit — creating harvestable yield.
contract AaveV3Provider is Provider {
    using SafeERC20 for IERC20;

    // ========== EVENTS ==========

    event AaveRewardsClaimed(address indexed rewardsController);

    // ========== IMMUTABLES ==========

    /// @notice Aave V3 (or fork) lending pool
    IAavePool public immutable pool;

    /// @notice Receipt token (aToken / spToken) for the underlying asset
    IERC20 public immutable receiptToken;

    // ========== CONSTRUCTOR ==========

    /// @param vault_ The Vault that owns this Provider
    /// @param asset_ The underlying asset (e.g. USDC)
    /// @param pool_ The lending pool address
    constructor(address vault_, address asset_, address pool_) Provider(vault_, asset_) {
        require(pool_ != address(0), ZeroAddress());

        pool = IAavePool(pool_);

        // aderyn-ignore-next-line(reentrancy-state-change)
        address receiptToken_ = IAavePool(pool_).getReserveData(asset_).aTokenAddress;
        require(receiptToken_ != address(0), ZeroAddress());
        receiptToken = IERC20(receiptToken_);

        // One-time max approval for the lending pool
        IERC20(asset_).forceApprove(pool_, type(uint256).max);
    }

    // ========== VIEW FUNCTIONS ==========

    /// @inheritdoc IProvider
    function name() external pure virtual override returns (string memory) {
        return "Ern Provider - AaveV3";
    }

    // ========== CLAIM REWARDS ==========

    /// @notice Claim Aave incentive rewards. Claimed tokens stay in this contract for off-chain rescue.
    /// @dev Callable by the vault's HARVESTER_ROLE or DEFAULT_ADMIN_ROLE.
    ///      Reward tokens are recovered via `rescue()`, swapped off-chain, and fed back
    ///      as extra yield to the vault.
    /// @param rewardsController Address of the Aave RewardsController contract
    function claimRewards(address rewardsController) external onlyHarvester {
        require(rewardsController != address(0), ZeroAddress());

        address[] memory assets = new address[](1);
        assets[0] = address(receiptToken);

        IRewardsController(rewardsController).claimAllRewards(assets, address(this));

        emit AaveRewardsClaimed(rewardsController);
    }

    // ========== HOOK IMPLEMENTATIONS ==========

    /// @inheritdoc Provider
    function _deposit(uint256 assets) internal override {
        pool.supply(address(_asset), assets, address(this), 0);
    }

    /// @inheritdoc Provider
    function _withdraw(uint256 assets) internal override {
        uint256 withdrawn = pool.withdraw(address(_asset), assets, address(this));
        require(withdrawn == assets, WithdrawMismatch());
    }

    /// @inheritdoc Provider
    function _withdrawAll() internal override returns (uint256 assets) {
        uint256 balance = receiptToken.balanceOf(address(this));
        if (balance == 0) return 0;
        assets = pool.withdraw(address(_asset), type(uint256).max, address(this));
    }

    /// @inheritdoc Provider
    /// @dev Receipt token balance automatically reflects accrued interest
    function _totalAssets() internal view override returns (uint256) {
        return receiptToken.balanceOf(address(this));
    }

    /// @inheritdoc Rescuable
    /// @dev Protects the receipt token (aToken) from being rescued, as it represents the lending position.
    ///      The underlying asset (e.g. USDC) is NOT protected — it should never sit idle in this contract,
    ///      and if accidentally sent here, an admin can rescue it.
    function _isProtectedToken(address token) internal view override returns (bool) {
        return token == address(receiptToken);
    }
}
