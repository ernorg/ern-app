// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

import {IProvider} from "../interfaces/IProvider.sol";
import {IHodlProvider} from "../interfaces/IHodlProvider.sol";
import {Provider} from "../Provider.sol";
import {Rescuable} from "../Rescuable.sol";

/// @title HodlProvider
/// @notice A Provider that simply holds the underlying asset without deploying to any lending protocol.
/// @dev Useful for setting a target idle reserve in a Vault. For example, allocating 20% to the
///      HodlProvider gives an 80% utilization rate while keeping funds instantly available.
///      Since no external protocol is involved, deposits and withdrawals are no-ops — the
///      base `Provider` contract already handles the token transfers.
///      Under normal operation (excluding unsolicited transfers),
///      `totalAssets() == totalDeposited()` (no yield generation).
///      `harvest()` returns 0 when no yield is present so keepers can call it without
///      special-casing.
///      NOTE: this is a no-op for normal operation, but if unsolicited tokens are sent to this
///      contract (`totalAssets() > totalDeposited()`), `harvest()` sweeps that surplus back to
///      the Vault so funds are not stranded.
contract HodlProvider is Provider, IHodlProvider {
    constructor(address vault_, address asset_) Provider(vault_, asset_) {}

    /// @inheritdoc IProvider
    function name() external pure override returns (string memory) {
        return "Reserve Provider";
    }

    /// @dev No-op: tokens are already held by this contract after the base transfer.
    function _deposit(uint256) internal override {}

    /// @dev No-op: tokens are already in this contract, base will transfer them out.
    function _withdraw(uint256) internal override {}

    /// @dev Returns the full token balance held by this contract.
    function _withdrawAll() internal override returns (uint256 assets) {
        assets = _asset.balanceOf(address(this));
    }

    /// @dev Returns the actual token balance.
    function _totalAssets() internal view override returns (uint256) {
        return _asset.balanceOf(address(this));
    }

    /// @inheritdoc Rescuable
    /// @dev The underlying asset is protected because HodlProvider legitimately holds it.
    function _isProtectedToken(address token) internal view override returns (bool) {
        return token == address(_asset);
    }

    /// @inheritdoc IHodlProvider
    function isHodlProvider() external pure override returns (bool) {
        return true;
    }

    /// @inheritdoc IERC165
    function supportsInterface(bytes4 interfaceId) public view override(Provider, IERC165) returns (bool) {
        return interfaceId == type(IHodlProvider).interfaceId || super.supportsInterface(interfaceId);
    }
}
