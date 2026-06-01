// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AaveV3Provider} from "./AaveV3Provider.sol";

/// @title SparkProvider
/// @notice Provider adapter for Spark Protocol (Aave V3 fork)
/// @dev Inherits all behaviour from AaveV3Provider. Exists as a distinct type
///      so deployments are clearly identifiable.
contract SparkProvider is AaveV3Provider {
    constructor(address vault_, address asset_, address pool_) AaveV3Provider(vault_, asset_, pool_) {}

    /// @inheritdoc AaveV3Provider
    function name() external pure override returns (string memory) {
        return "Ern Provider - Spark";
    }
}
