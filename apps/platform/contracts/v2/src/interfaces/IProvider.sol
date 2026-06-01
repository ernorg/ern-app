// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

/// @title IProvider
/// @notice Interface for protocol-specific lending adapters (Aave, Spark, etc.)
/// @dev NOTE: This ABI is subject to changes as the contract design evolves.
///
///      Each Provider wraps a single lending protocol behind a minimal deposit/withdraw interface.
///      Since the Vault is the sole depositor, there is no need for ERC4626 compliance
///      (no share token, no allowances, no multi-user accounting).
///      Key constraints:
///        - Only the Vault may deposit/withdraw (enforced via `onlyVault` modifier).
///        - Provider set is immutable — Providers are deployed once and cannot be swapped.
///        - No reward streaming logic; all streaming happens at the Vault level.
///      Implements ERC-165 so the Vault can verify provider compliance at deployment.
interface IProvider is IERC165 {
    // ========== ERRORS ==========

    /// @notice Thrown when a vault-only function is called by a non-vault address
    error OnlyVault();
    /// @notice Thrown when a constructor address argument is the zero address
    error ZeroAddress();
    /// @notice Thrown when attempting to withdraw more than the Vault has deposited
    error WithdrawExceedsDeposited();
    /// @notice Thrown when the amount withdrawn from the lending protocol does not match the requested amount
    error WithdrawMismatch();
    /// @notice Thrown when the external vault's asset does not match the expected underlying
    error AssetMismatch();
    /// @notice Thrown when an ERC4626 deposit mints zero shares (dust amount below share price)
    error ZeroSharesMinted();
    // ========== EVENTS ==========

    /// @notice Emitted when yield is harvested and underlying is sent back to the Vault
    /// @param yieldAmount Amount of underlying tokens harvested
    event Harvested(uint256 yieldAmount);

    // ========== VIEW FUNCTIONS ==========

    /// @notice Human-readable name identifying the provider type (e.g. "Ern Provider - AaveV3", "Ern Provider - Spark")
    function name() external view returns (string memory);

    /// @notice The Vault that owns this Provider (immutable)
    function vault() external view returns (address);

    /// @notice The underlying asset this Provider accepts (same as Vault's asset)
    function asset() external view returns (address);

    /// @notice Total underlying assets held by this Provider in the lending protocol
    function totalAssets() external view returns (uint256);

    /// @notice Net underlying assets deposited by the Vault (excludes accrued yield)
    function totalDeposited() external view returns (uint256);

    // ========== VAULT-ONLY FUNCTIONS ==========

    /// @notice Deposit underlying assets into the lending protocol
    /// @param assets Amount of underlying tokens to deposit
    function deposit(uint256 assets) external;

    /// @notice Withdraw underlying assets from the lending protocol
    /// @param assets Amount of underlying tokens to withdraw
    function withdraw(uint256 assets) external;

    /// @notice Withdraw all underlying assets from the lending protocol
    /// @return assets Total underlying tokens withdrawn
    function withdrawAll() external returns (uint256 assets);

    // ========== VAULT-ONLY HARVEST ==========

    /// @notice Harvest accrued yield and transfer underlying to `recipient`
    /// @dev Only callable by the Vault, which controls the recipient (e.g. swap router).
    /// @param recipient Address to receive the harvested yield (e.g. swap router)
    /// @return yieldAmount Amount of underlying tokens harvested
    function harvest(address recipient) external returns (uint256 yieldAmount);
}
