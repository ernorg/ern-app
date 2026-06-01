// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AaveV3ProviderForkBase} from "../AaveV3ProviderForkBase.t.sol";

/// @title AaveV3ProviderOptimismForkTest
/// @notice Aave V3 provider fork tests against Optimism.
contract AaveV3ProviderOptimismForkTest is AaveV3ProviderForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "OPTIMISM_RPC_URL";
    }

    function _pool() internal pure override returns (address) {
        return 0x794a61358D6845594F94dc1DB02A252b5b4814aD; // Aave V3 Pool (Optimism)
    }

    function _usdc() internal pure override returns (address) {
        return 0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85; // Native USDC (Optimism)
    }

    function _weth() internal pure override returns (address) {
        return 0x4200000000000000000000000000000000000006; // WETH (Optimism)
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 133_000_000;
    }
}
