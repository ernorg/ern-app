// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {ISwapRouter} from "../../src/interfaces/ISwapRouter.sol";
import {MockERC20} from "./MockERC20.sol";

/// @notice Mock swap router for testing. Mints output tokens at a configurable rate.
/// @dev Uses `rate` as a simple multiplier: amountOut = amountIn * rate / RATE_PRECISION.
///      Default rate is 1:1 (RATE_PRECISION). Input tokens must be pre-sent to the router
///      (push pattern). Output tokens are minted to the caller (via MockERC20.mint).
contract MockSwapRouter is ISwapRouter {
    using SafeERC20 for IERC20;

    function name() external pure returns (string memory) {
        return "Mock";
    }

    uint256 public constant RATE_PRECISION = 1e18;

    uint256 public rate; // amountOut = amountIn * rate / RATE_PRECISION

    constructor() {
        rate = RATE_PRECISION; // 1:1 by default
    }

    function setRate(uint256 newRate) external {
        rate = newRate;
    }

    function swap(address, address tokenOut, uint256 amountIn, bytes calldata) external returns (uint256 amountOut) {
        // Input tokens already at this contract (push pattern)

        // Calculate output
        amountOut = amountIn * rate / RATE_PRECISION;

        // Mint output tokens to caller (test helper)
        MockERC20(tokenOut).mint(msg.sender, amountOut);
    }
}
