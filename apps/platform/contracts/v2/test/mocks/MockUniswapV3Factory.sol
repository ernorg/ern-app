// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IUniswapV3Factory} from "src/interfaces/IUniswapV3Factory.sol";

/// @notice Mock Uniswap V3 factory for testing pool validation.
/// @dev Stores configurable pool addresses for token pair + fee lookups.
///      Mirrors the real factory's bidirectional storage so getPool(A, B, fee)
///      and getPool(B, A, fee) both return the same pool address.
contract MockUniswapV3Factory is IUniswapV3Factory {
    mapping(address => mapping(address => mapping(uint24 => address))) private pools;

    function getPool(address tokenA, address tokenB, uint24 fee) external view override returns (address) {
        return pools[tokenA][tokenB][fee];
    }

    function setPool(address tokenA, address tokenB, uint24 fee, address pool) external {
        // Store bidirectionally like the real factory
        pools[tokenA][tokenB][fee] = pool;
        pools[tokenB][tokenA][fee] = pool;
    }
}
