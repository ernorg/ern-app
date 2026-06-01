// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IRescuable} from "./interfaces/IRescuable.sol";

/// @title Rescuable
/// @notice Abstract base for recovering tokens accidentally sent to a contract.
/// @dev Inheritors must:
///      1. Override `_isProtectedToken` to define which tokens cannot be rescued.
///      2. Gate `rescue` behind their own access control
///         (e.g. `onlyVault`, `onlyOwner`) by overriding `_authorizeRescue`.
///      Native ETH is identified by the EIP-7528 sentinel address.
abstract contract Rescuable is IRescuable {
    using SafeERC20 for IERC20;

    /// @notice EIP-7528 sentinel address representing native ETH
    address public constant NATIVE_TOKEN = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;

    /// @inheritdoc IRescuable
    // slither-disable-next-line arbitrary-send-eth
    function rescue(address token, address to) external {
        _authorizeRescue();
        require(to != address(0), RescueToZeroAddress());
        require(!_isProtectedToken(token), ProtectedToken(token));

        uint256 amount;
        if (token == NATIVE_TOKEN) {
            amount = address(this).balance;
            if (amount == 0) return;
            // slither-disable-next-line low-level-calls
            (bool success,) = to.call{value: amount}("");
            require(success, RescueFailed());
        } else {
            amount = IERC20(token).balanceOf(address(this));
            if (amount == 0) return;
            IERC20(token).safeTransfer(to, amount);
        }

        emit TokenRescued(token, to, amount);
    }

    /// @notice Check whether `token` is protected and cannot be rescued
    /// @dev Override to define protected tokens (e.g. underlying asset, reward token)
    function _isProtectedToken(address token) internal view virtual returns (bool);

    /// @notice Access control hook — revert if caller is not authorized
    /// @dev Override to apply the appropriate modifier (onlyVault, onlyOwner, etc.)
    function _authorizeRescue() internal view virtual;
}
