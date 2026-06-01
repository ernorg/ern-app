// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AaveV3ProviderForkBase} from "../AaveV3ProviderForkBase.t.sol";

/// @title AaveV3ProviderBaseForkTest
/// @notice Aave V3 provider fork tests against Base.
contract AaveV3ProviderBaseForkTest is AaveV3ProviderForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "BASE_RPC_URL";
    }

    function _pool() internal pure override returns (address) {
        return 0xA238Dd80C259a72e81d7e4664a9801593F98d1c5; // Aave V3 Pool (Base)
    }

    function _usdc() internal pure override returns (address) {
        return 0x833589fCD6eDb6E08f4c7C32D4f71b54bdA02913; // Native USDC (Base)
    }

    function _weth() internal pure override returns (address) {
        return 0x4200000000000000000000000000000000000006; // WETH (Base)
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 28_000_000;
    }
}
