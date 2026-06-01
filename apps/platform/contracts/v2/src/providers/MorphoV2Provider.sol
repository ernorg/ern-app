// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC4626Provider} from "./ERC4626Provider.sol";

/// @title MorphoV2Provider
/// @notice Concrete ERC4626Provider for MetaMorpho (Morpho V2) vaults.
/// @dev MetaMorpho vaults are fully ERC4626-compliant, so no overrides are needed.
///      Merkl reward claiming is inherited from Provider.
contract MorphoV2Provider is ERC4626Provider {
    constructor(address vault_, address asset_, address externalVault_)
        ERC4626Provider(vault_, asset_, externalVault_)
    {}
}
