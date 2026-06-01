// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {ISwapRouter} from "../interfaces/ISwapRouter.sol";
import {IUniswapV3} from "../interfaces/IUniswapV3.sol";
import {Rescuable} from "../Rescuable.sol";

/// @title UniswapV3BaseSwapRouter
/// @notice Shared base for all UniswapV3-based ISwapRouter adapters.
/// @dev Provides the Uniswap V3 router reference, token approval helper,
///      and common input-validation errors. Concrete routers inherit and
///      implement `swap()` and `name()`.
abstract contract UniswapV3BaseSwapRouter is ISwapRouter, Ownable, Rescuable {
    using SafeERC20 for IERC20;

    /// @notice The Uniswap V3 router used for swaps
    IUniswapV3 public immutable uniswapRouter;

    error ZeroAmountIn();
    error ZeroAddress();
    error InvalidSwapData();

    /// @param uniswapRouter_ Address of the Uniswap V3 SwapRouter contract
    /// @param owner_ Address that can rescue stuck tokens
    constructor(address uniswapRouter_, address owner_) Ownable(owner_) {
        if (uniswapRouter_ == address(0)) revert ZeroAddress();
        uniswapRouter = IUniswapV3(uniswapRouter_);
    }

    /// @dev No tokens are protected — routers are stateless and never hold balances intentionally.
    function _isProtectedToken(address) internal pure override returns (bool) {
        return false;
    }

    /// @dev Only the owner can rescue tokens.
    function _authorizeRescue() internal view override {
        _checkOwner();
    }

    /// @notice Approve a token for spending by the Uniswap V3 router.
    /// @dev Called by vaults to ensure their asset is approved before swaps.
    ///      Safe to call multiple times — `forceApprove` handles non-zero → non-zero.
    /// @param token Address of the token to approve
    function addApproval(address token) external {
        if (token == address(0)) revert ZeroAddress();
        IERC20(token).forceApprove(address(uniswapRouter), type(uint256).max);
    }
}
