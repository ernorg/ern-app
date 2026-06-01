// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title IUniswapV3Factory
/// @notice Minimal Uniswap V3 factory interface for pool validation
interface IUniswapV3Factory {
    /// @notice Returns the pool address for a given pair of tokens and fee tier
    /// @dev Returns address(0) if the pool does not exist
    /// @param tokenA One of the two tokens in the pair (order independent)
    /// @param tokenB The other token in the pair (order independent)
    /// @param fee The fee tier of the pool (e.g. 3000 for 0.3%)
    /// @return pool The pool address, or address(0) if none exists
    function getPool(address tokenA, address tokenB, uint24 fee) external view returns (address pool);
}
