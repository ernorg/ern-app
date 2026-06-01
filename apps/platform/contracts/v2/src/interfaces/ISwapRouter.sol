// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title ISwapRouter
/// @notice Minimal interface for swapping tokens during harvest.
/// @dev Implementations wrap a specific DEX or aggregator (Uniswap, 1inch, etc.).
///      Input tokens are transferred to the router before calling `swap` (push pattern).
///      Output tokens are sent to `msg.sender`. DEX-specific parameters
///      (fee tier, deadline, route path, etc.) are encoded in `swapData`
///      and decoded by each implementation.
///      Slippage protection is handled either by the router itself (e.g. TWAP oracle)
///      or by the caller (e.g. the Vault's `minRate` check). Routers that need a
///      minimum output can encode it in `swapData`.
interface ISwapRouter {
    /// @notice Human-readable name of the DEX this router wraps (e.g. "UniswapV3")
    function name() external pure returns (string memory);

    /// @notice Swap `amountIn` of `tokenIn` for `tokenOut`
    /// @param tokenIn  Address of the input token (e.g. USDC)
    /// @param tokenOut Address of the output token (e.g. WBTC)
    /// @param amountIn Amount of input tokens to swap
    /// @param swapData Implementation-specific parameters (e.g. fee tier, deadline, route, minAmountOut)
    /// @return amountOut Actual amount of output tokens received
    function swap(address tokenIn, address tokenOut, uint256 amountIn, bytes calldata swapData)
        external
        returns (uint256 amountOut);
}
