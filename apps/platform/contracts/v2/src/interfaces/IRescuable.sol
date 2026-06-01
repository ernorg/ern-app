// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title IRescuable
/// @notice Interface for recovering tokens accidentally sent to a contract.
/// @dev Inheritors configure which tokens are protected (cannot be rescued)
///      by overriding `_isProtectedToken` in the concrete implementation.
///      Native ETH is represented by the EIP-7528 sentinel address
///      (0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE).
interface IRescuable {
    // ========== ERRORS ==========

    /// @notice Thrown when attempting to rescue a token that the contract must retain (e.g. underlying asset)
    /// @param token The protected token address
    error ProtectedToken(address token);
    /// @notice Thrown when the native ETH transfer during rescue fails
    error RescueFailed();
    /// @notice Thrown when the rescue recipient is the zero address
    error RescueToZeroAddress();
    /// @notice Thrown when the caller is not authorized to perform rescue operations
    error UnauthorizedRescue();

    // ========== EVENTS ==========

    /// @notice Emitted when tokens (ERC20 or native ETH) are rescued
    /// @param token The token address (NATIVE_TOKEN for ETH)
    /// @param to The recipient address
    /// @param amount Amount rescued
    event TokenRescued(address indexed token, address indexed to, uint256 amount);

    // ========== CONSTANTS ==========

    // ========== FUNCTIONS ==========

    /// @notice Recover the full balance of an ERC20 token or native ETH accidentally sent to this contract
    /// @param token The token to rescue — use 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE for native ETH
    /// @param to The recipient address
    function rescue(address token, address to) external;
}
