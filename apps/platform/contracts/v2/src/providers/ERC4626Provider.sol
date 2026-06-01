// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";

import {IProvider} from "../interfaces/IProvider.sol";
import {Provider} from "../Provider.sol";
import {Rescuable} from "../Rescuable.sol";

/// @title ERC4626Provider
/// @notice Abstract base provider for standard ERC4626-compliant vaults.
/// @dev Deposits the underlying asset into an ERC4626 vault, receives shares.
///      Yield is the delta between the value of held shares and total deposited.
///      Harvest withdraws only yield and transfers the underlying back to the Vault.
///      Concrete implementations (e.g. MorphoV2Provider) inherit this for specific vault types.
abstract contract ERC4626Provider is Provider {
    using SafeERC20 for IERC20;

    // ========== IMMUTABLES ==========

    /// @notice The ERC4626 vault this provider deposits into
    IERC4626 public immutable externalVault;

    // ========== STATE ==========

    /// @notice Human-readable name including the external vault's name (set once in constructor)
    string private _name;

    // ========== CONSTRUCTOR ==========

    /// @param vault_ The Ern Vault that owns this Provider
    /// @param asset_ The underlying asset (e.g. USDC)
    /// @param externalVault_ The ERC4626 vault to deposit into (e.g. MorphoV2 vault)
    constructor(address vault_, address asset_, address externalVault_) Provider(vault_, asset_) {
        require(externalVault_ != address(0), ZeroAddress());
        // aderyn-ignore-next-line(reentrancy-state-change)
        require(IERC4626(externalVault_).asset() == asset_, AssetMismatch());

        externalVault = IERC4626(externalVault_);

        // Try to fetch the external vault's name for a descriptive provider name
        // aderyn-ignore-next-line(reentrancy-state-change)
        try IERC4626(externalVault_).name() returns (string memory vaultName) {
            _name = string.concat("Ern Provider - ERC4626 - ", vaultName);
        } catch {
            _name = "Ern Provider - ERC4626";
        }

        // One-time max approval for the external vault
        IERC20(asset_).forceApprove(externalVault_, type(uint256).max);
    }

    // ========== VIEW FUNCTIONS ==========

    /// @inheritdoc IProvider
    function name() external view override returns (string memory) {
        return _name;
    }

    // ========== HOOK IMPLEMENTATIONS ==========

    /// @inheritdoc Provider
    /// @dev Reverts if the external vault mints 0 shares (e.g. dust deposit below share price),
    ///      which would silently donate assets with no redemption path.
    function _deposit(uint256 assets) internal override {
        uint256 shares = externalVault.deposit(assets, address(this));
        require(shares > 0, ZeroSharesMinted());
    }

    /// @inheritdoc Provider
    function _withdraw(uint256 assets) internal override {
        externalVault.withdraw(assets, address(this), address(this));
    }

    /// @inheritdoc Provider
    function _withdrawAll() internal override returns (uint256 assets) {
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(this));
        if (shares == 0) return 0;
        assets = externalVault.redeem(shares, address(this), address(this));
    }

    /// @inheritdoc Provider
    /// @dev Uses previewRedeem (not convertToAssets) to account for any withdrawal fees
    ///      the external vault may charge, giving an accurate redeemable value.
    function _totalAssets() internal view override returns (uint256) {
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(this));
        if (shares == 0) return 0;
        return externalVault.previewRedeem(shares);
    }

    /// @inheritdoc Rescuable
    /// @dev Protects the external vault shares from being rescued.
    ///      The underlying asset (e.g. USDC) is NOT protected — it should never sit idle in this contract,
    ///      and if accidentally sent here, an admin can rescue it.
    function _isProtectedToken(address token) internal view override returns (bool) {
        return token == address(externalVault);
    }
}
