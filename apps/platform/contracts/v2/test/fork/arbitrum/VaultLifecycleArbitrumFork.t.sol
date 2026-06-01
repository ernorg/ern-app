// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {VaultLifecycleForkBase} from "../VaultLifecycleForkBase.t.sol";

/// @title VaultLifecycleArbitrumForkTest
/// @notice Full vault lifecycle fork test against Arbitrum (Aave V3 + Uniswap V3).
contract VaultLifecycleArbitrumForkTest is VaultLifecycleForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "ARBITRUM_RPC_URL";
    }

    function _aavePool() internal pure override returns (address) {
        return 0x794a61358D6845594F94dc1DB02A252b5b4814aD; // Aave V3 Pool (Arbitrum)
    }

    function _usdc() internal pure override returns (address) {
        return 0xaf88d065e77c8cC2239327C5EDb3A432268e5831; // Native USDC (Arbitrum)
    }

    function _weth() internal pure override returns (address) {
        return 0x82aF49447D8a07e3bd95BD0d56f35241523fBab1; // WETH (Arbitrum)
    }

    function _wbtc() internal pure override returns (address) {
        return 0x2f2a2543B76A4166549F7aaB2e75Bef0aefC5B0f; // WBTC (Arbitrum)
    }

    function _uniswapV3Router() internal pure override returns (address) {
        return 0xE592427A0AEce92De3Edee1F18E0157C05861564; // Uniswap V3 SwapRouter (Arbitrum)
    }

    function _uniswapFeeTier() internal pure override returns (uint24) {
        return 3000; // 0.30%
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 310_000_000;
    }
}
