// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AaveV3ProviderForkBase} from "../AaveV3ProviderForkBase.t.sol";

/// @title AaveV3ProviderArbitrumForkTest
/// @notice Aave V3 provider fork tests against Arbitrum.
contract AaveV3ProviderArbitrumForkTest is AaveV3ProviderForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "ARBITRUM_RPC_URL";
    }

    function _pool() internal pure override returns (address) {
        return 0x794a61358D6845594F94dc1DB02A252b5b4814aD; // Aave V3 Pool (Arbitrum)
    }

    function _usdc() internal pure override returns (address) {
        return 0xaf88d065e77c8cC2239327C5EDb3A432268e5831; // Native USDC (Arbitrum)
    }

    function _weth() internal pure override returns (address) {
        return 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1; // WETH (Arbitrum)
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 310_000_000;
    }
}
