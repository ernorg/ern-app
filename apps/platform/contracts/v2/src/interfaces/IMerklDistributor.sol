// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title IMerklDistributor
/// @notice Interface for the Merkl reward distributor (formerly URD, migrated per MIP-111).
/// @dev Mainnet proxy: 0x3Ef3D8bA38EBe18DB133cEc108f4D14CE00Dd9Ae
interface IMerklDistributor {
    /// @notice Claim reward tokens for one or more users.
    /// @param users   Addresses receiving the rewards (one per token)
    /// @param tokens  Reward token addresses
    /// @param amounts Cumulative claimable amounts (Merkl tracks deltas internally)
    /// @param proofs  Merkle proofs for each (user, token, amount) tuple
    function claim(
        address[] calldata users,
        address[] calldata tokens,
        uint256[] calldata amounts,
        bytes32[][] calldata proofs
    ) external;
}
