// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IMerklDistributor} from "src/interfaces/IMerklDistributor.sol";

/// @notice Mock Merkl Distributor for testing. Tracks cumulative claims like the real
///         distributor — `amounts[i]` is the total entitlement, not the delta.
///         Only the difference between `amounts[i]` and the previously claimed amount is transferred.
contract MockMerklDistributor is IMerklDistributor {
    using SafeERC20 for IERC20;

    bool public shouldRevert;

    /// @notice Cumulative amount already claimed per (user, token).
    mapping(address => mapping(address => uint256)) public claimed;

    function setShouldRevert(bool revert_) external {
        shouldRevert = revert_;
    }

    function claim(
        address[] calldata users,
        address[] calldata tokens,
        uint256[] calldata amounts,
        bytes32[][] calldata /* proofs */
    ) external override {
        require(!shouldRevert, "MockMerklDistributor: revert");
        for (uint256 i; i < users.length; ++i) {
            uint256 alreadyClaimed = claimed[users[i]][tokens[i]];
            if (amounts[i] > alreadyClaimed) {
                uint256 delta = amounts[i] - alreadyClaimed;
                claimed[users[i]][tokens[i]] = amounts[i];
                IERC20(tokens[i]).safeTransfer(users[i], delta);
            }
        }
    }
}
