// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC4626} from "@openzeppelin/contracts/token/ERC20/extensions/ERC4626.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

/// @notice Minimal ERC4626 vault for testing ERC4626Provider.
///         Yield is simulated by minting underlying tokens directly to this contract's address
///         (inflates totalAssets() without changing share supply).
contract MockERC4626Vault is ERC4626 {
    constructor(address asset_) ERC4626(IERC20(asset_)) ERC20("Mock ERC4626 Vault", "mVault") {}
}
