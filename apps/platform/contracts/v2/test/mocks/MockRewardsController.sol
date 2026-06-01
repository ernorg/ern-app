// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IRewardsController} from "src/interfaces/IRewardsController.sol";

/// @notice Mock Aave V3 RewardsController for testing claimRewards flows.
contract MockRewardsController is IRewardsController {
    using SafeERC20 for IERC20;

    address[] private _rewardTokens;
    uint256[] private _rewardAmounts;
    bool public shouldRevert;

    function setShouldRevert(bool revert_) external {
        shouldRevert = revert_;
    }

    /// @notice Configure a reward that will be distributed on the next claimAllRewards call.
    /// @dev The contract must be funded with `amount` of `token` before claiming.
    function addReward(address token, uint256 amount) external {
        _rewardTokens.push(token);
        _rewardAmounts.push(amount);
    }

    /// @notice Remove all configured rewards.
    function clearRewards() external {
        delete _rewardTokens;
        delete _rewardAmounts;
    }

    /// @inheritdoc IRewardsController
    function claimAllRewards(address[] calldata, address to)
        external
        override
        returns (address[] memory rewardsList, uint256[] memory claimedAmounts)
    {
        require(!shouldRevert, "MockRewardsController: revert");
        uint256 n = _rewardTokens.length;
        rewardsList = new address[](n);
        claimedAmounts = new uint256[](n);

        for (uint256 i; i < n; ++i) {
            rewardsList[i] = _rewardTokens[i];
            claimedAmounts[i] = _rewardAmounts[i];
            if (_rewardAmounts[i] > 0) {
                IERC20(_rewardTokens[i]).safeTransfer(to, _rewardAmounts[i]);
            }
        }

        // Auto-clear after claim (single-use)
        delete _rewardTokens;
        delete _rewardAmounts;
    }
}
