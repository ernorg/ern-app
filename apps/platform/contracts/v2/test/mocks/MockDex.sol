// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IUniswapV3} from "src/interfaces/IUniswapV3.sol";
import {MockERC20} from "./MockERC20.sol";

/// @notice Mock DEX for testing harvest swaps. Configurable exchange rates
///         between token pairs with decimal normalization.
contract MockDex is IUniswapV3 {
    using SafeERC20 for IERC20;

    error InsufficientOutput();
    error RateNotSet();

    /// @notice Exchange rate from tokenIn -> tokenOut, scaled by 1e18
    ///         e.g. 1 USDC -> 0.00001 WBTC: rate = 0.00001e18 = 1e13
    mapping(address => mapping(address => uint256)) public rates;

    function setRate(address tokenIn, address tokenOut, uint256 rate) external {
        rates[tokenIn][tokenOut] = rate;
    }

    function exactInput(ExactInputParams calldata params) external override returns (uint256 amountOut) {
        // Decode first token (tokenIn) and last token (tokenOut) from path
        // Path format: tokenIn (20 bytes) + fee (3 bytes) + ... + tokenOut (20 bytes)
        require(params.path.length >= 43, "path too short"); // 20 + 3 + 20 minimum

        address tokenIn = address(bytes20(params.path[:20]));
        address tokenOut = address(bytes20(params.path[params.path.length - 20:]));

        uint256 rate = rates[tokenIn][tokenOut];
        if (rate == 0) revert RateNotSet();

        uint256 inDecimals = MockERC20(tokenIn).decimals();
        uint256 outDecimals = MockERC20(tokenOut).decimals();

        uint256 normalized;
        if (inDecimals < 18) {
            normalized = params.amountIn * 10 ** (18 - inDecimals);
        } else if (inDecimals > 18) {
            normalized = params.amountIn / 10 ** (inDecimals - 18);
        } else {
            normalized = params.amountIn;
        }

        uint256 normalizedOut = (normalized * rate) / 1e18;

        if (outDecimals < 18) {
            amountOut = normalizedOut / 10 ** (18 - outDecimals);
        } else if (outDecimals > 18) {
            amountOut = normalizedOut * 10 ** (outDecimals - 18);
        } else {
            amountOut = normalizedOut;
        }

        if (amountOut < params.amountOutMinimum) revert InsufficientOutput();

        IERC20(tokenIn).safeTransferFrom(msg.sender, address(this), params.amountIn);
        MockERC20(tokenOut).mint(params.recipient, amountOut);
    }

    function exactInputSingle(ExactInputSingleParams calldata params) external override returns (uint256 amountOut) {
        uint256 rate = rates[params.tokenIn][params.tokenOut];
        if (rate == 0) revert RateNotSet();

        // Normalize to 18 decimals, apply rate, denormalize to output decimals
        uint256 inDecimals = MockERC20(params.tokenIn).decimals();
        uint256 outDecimals = MockERC20(params.tokenOut).decimals();

        uint256 normalized;
        if (inDecimals < 18) {
            normalized = params.amountIn * 10 ** (18 - inDecimals);
        } else if (inDecimals > 18) {
            normalized = params.amountIn / 10 ** (inDecimals - 18);
        } else {
            normalized = params.amountIn;
        }

        uint256 normalizedOut = (normalized * rate) / 1e18;

        if (outDecimals < 18) {
            amountOut = normalizedOut / 10 ** (18 - outDecimals);
        } else if (outDecimals > 18) {
            amountOut = normalizedOut * 10 ** (outDecimals - 18);
        } else {
            amountOut = normalizedOut;
        }

        if (amountOut < params.amountOutMinimum) revert InsufficientOutput();

        IERC20(params.tokenIn).safeTransferFrom(msg.sender, address(this), params.amountIn);
        MockERC20(params.tokenOut).mint(params.recipient, amountOut);
    }
}
