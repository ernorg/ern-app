// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {VaultLifecycleForkBase} from "../VaultLifecycleForkBase.t.sol";

/// @title VaultLifecycleOptimismForkTest
/// @notice Full vault lifecycle fork test against Optimism (Aave V3 + Uniswap V3).
contract VaultLifecycleOptimismForkTest is VaultLifecycleForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "OPTIMISM_RPC_URL";
    }

    function _aavePool() internal pure override returns (address) {
        return 0x794a61358D6845594F94dc1DB02A252b5b4814aD; // Aave V3 Pool (Optimism)
    }

    function _usdc() internal pure override returns (address) {
        return 0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85; // Native USDC (Optimism)
    }

    function _weth() internal pure override returns (address) {
        return 0x4200000000000000000000000000000000000006; // WETH (Optimism)
    }

    function _wbtc() internal pure override returns (address) {
        return 0x68f180fcCe6836688e9084f035309E29Bf0A2095; // WBTC (Optimism)
    }

    function _uniswapV3Router() internal pure override returns (address) {
        return 0xE592427A0AEce92De3Edee1F18E0157C05861564; // Uniswap V3 SwapRouter (Optimism)
    }

    function _uniswapFeeTier() internal pure override returns (uint24) {
        return 3000; // 0.30%
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 133_000_000;
    }
}
