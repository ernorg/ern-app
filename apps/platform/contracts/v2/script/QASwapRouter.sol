// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {ISwapRouter} from "../src/interfaces/ISwapRouter.sol";

/// @notice Swap router for QA on mainnet forks. Transfers real tokens instead of minting.
/// @dev Must be pre-funded with enough `tokenOut` (e.g. WBTC) before harvest calls.
contract QASwapRouter is ISwapRouter {
    using SafeERC20 for IERC20;

    function name() external pure returns (string memory) {
        return "QASwap";
    }

    uint256 public constant RATE_PRECISION = 1e18;

    uint256 public rate;

    constructor() {
        rate = RATE_PRECISION;
    }

    function setRate(uint256 newRate) external {
        rate = newRate;
    }

    function swap(address, address tokenOut, uint256 amountIn, bytes calldata) external returns (uint256 amountOut) {
        amountOut = amountIn * rate / RATE_PRECISION;
        IERC20(tokenOut).safeTransfer(msg.sender, amountOut);
    }
}
