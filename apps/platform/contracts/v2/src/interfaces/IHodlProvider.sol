// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IProvider} from "./IProvider.sol";

/// @title IHodlProvider
/// @notice Marker interface for the idle-funds HodlProvider.
/// @dev Every vault requires its last provider to implement this interface.
///      Used for ERC-165 detection during vault initialization.
///      Declares `isHodlProvider()` so that `type(IHodlProvider).interfaceId`
///      computes to a non-zero value (XOR of its own function selectors, per EIP-165).
///      Without at least one declared function the interfaceId would be `bytes4(0)`,
///      which is generally treated as "no interface" and is undesirable for ERC-165 checks.
interface IHodlProvider is IProvider {
    /// @notice Marker function that gives this interface a unique ERC-165 interfaceId.
    /// @return Always true — indicates this provider is a HodlProvider.
    function isHodlProvider() external pure returns (bool);
}
