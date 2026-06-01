// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IUniswapV3} from "../interfaces/IUniswapV3.sol";
import {UniswapV3BaseSwapRouter} from "./UniswapV3BaseSwapRouter.sol";

/// @title UniswapV3SwapRouter
/// @notice ISwapRouter adapter that bridges to Uniswap V3's `exactInputSingle`.
/// @dev Input tokens must be transferred to this contract before calling `swap`.
///      Stateless and reusable across vaults — each vault calls `addApproval`
///      for its asset token so the router can forward it to Uniswap.
///      DEX-specific parameters (fee tier and deadline) are passed via
///      `swapData = abi.encode(uint24 feeTier, uint256 deadline)`.
///      Slippage protection is handled by the Vault's `minRate` check, not
///      by this router — `amountOutMinimum` is set to 0.
contract UniswapV3SwapRouter is UniswapV3BaseSwapRouter {
    /// @notice Human-readable name of the DEX this router wraps.
    function name() external pure returns (string memory) {
        return "Ern SwapRouter - UniswapV3";
    }

    /// @param uniswapRouter_ Address of the Uniswap V3 SwapRouter contract
    /// @param owner_ Address that can rescue stuck tokens
    constructor(address uniswapRouter_, address owner_) UniswapV3BaseSwapRouter(uniswapRouter_, owner_) {}

    /// @notice Swap `amountIn` of `tokenIn` for `tokenOut`.
    /// @dev `swapData` must be `abi.encode(uint24 feeTier, uint256 deadline)`.
    ///      Fee tiers: 500 (0.05%), 3000 (0.30%), 10000 (1.00%).
    ///      Deadline: absolute timestamp after which the swap reverts.
    ///      Tokens must already be in this contract's balance before calling.
    function swap(address tokenIn, address tokenOut, uint256 amountIn, bytes calldata swapData)
        external
        returns (uint256 amountOut)
    {
        if (tokenIn == address(0) || tokenOut == address(0)) revert ZeroAddress();
        if (amountIn == 0) revert ZeroAmountIn();
        if (swapData.length != 64) revert InvalidSwapData();

        (uint24 feeTier, uint256 deadline) = abi.decode(swapData, (uint24, uint256));

        // Execute the swap — output goes to caller (Vault)
        // Slippage protection is handled at the Vault level via minRate
        amountOut = uniswapRouter.exactInputSingle(
            IUniswapV3.ExactInputSingleParams({
                tokenIn: tokenIn,
                tokenOut: tokenOut,
                fee: feeTier,
                recipient: msg.sender,
                deadline: deadline,
                amountIn: amountIn,
                amountOutMinimum: 0,
                sqrtPriceLimitX96: 0
            })
        );
    }
}
