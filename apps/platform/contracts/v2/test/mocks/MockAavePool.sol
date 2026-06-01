// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

import {IAavePool} from "src/interfaces/IAavePool.sol";
import {MockERC20} from "./MockERC20.sol";

/// @notice Mock Aave V3 Pool for testing. Tracks deposits per user with a rebasing
///         aToken that increases in balance to simulate yield accrual.
contract MockAavePool is IAavePool {
    using SafeERC20 for IERC20;

    error ReserveNotFound(address asset);

    /// @notice Mock aToken for each underlying asset
    mapping(address => MockAToken) public aTokens;

    /// @notice Deploy a mock aToken for the given underlying asset
    function addReserve(address asset) external returns (MockAToken) {
        require(asset != address(0), "zero asset");
        require(address(aTokens[asset]) == address(0), "reserve exists");
        string memory name = string.concat("Aave ", MockERC20(asset).name());
        string memory symbol = string.concat("a", MockERC20(asset).symbol());
        uint8 decimals = MockERC20(asset).decimals();

        MockAToken aToken = new MockAToken(name, symbol, decimals, asset, address(this));
        aTokens[asset] = aToken;
        return aToken;
    }

    function getReserveData(address asset) external view override returns (ReserveData memory data) {
        data.aTokenAddress = address(aTokens[asset]);
    }

    function supply(address asset, uint256 amount, address onBehalfOf, uint16) external override {
        MockAToken aToken = _requireReserve(asset);
        IERC20(asset).safeTransferFrom(msg.sender, address(this), amount);
        aToken.mint(onBehalfOf, amount);
    }

    function withdraw(address asset, uint256 amount, address to) external override returns (uint256) {
        MockAToken aToken = _requireReserve(asset);
        uint256 actual = amount == type(uint256).max ? aToken.balanceOf(msg.sender) : amount;
        aToken.burn(msg.sender, actual);
        IERC20(asset).safeTransfer(to, actual);
        return actual;
    }

    /// @notice Simulate yield by increasing the pool's underlying balance and
    ///         the aToken balance for the given holder
    function simulateYield(address asset, address holder, uint256 yieldAmount) external {
        MockAToken aToken = _requireReserve(asset);
        MockERC20(asset).mint(address(this), yieldAmount);
        aToken.mint(holder, yieldAmount);
    }

    function _requireReserve(address asset) internal view returns (MockAToken aToken) {
        aToken = aTokens[asset];
        if (address(aToken) == address(0)) revert ReserveNotFound(asset);
    }
}

/// @notice Simplified mock aToken — just a mintable/burnable ERC20.
///         In real Aave, aToken balance grows via an index; here we simply
///         mint additional tokens to simulate yield.
contract MockAToken is MockERC20 {
    error OnlyPool();

    address public immutable underlying;
    address public immutable pool;

    constructor(string memory name_, string memory symbol_, uint8 decimals_, address underlying_, address pool_)
        MockERC20(name_, symbol_, decimals_)
    {
        underlying = underlying_;
        pool = pool_;
    }

    function mint(address to, uint256 amount) external override {
        if (msg.sender != pool) revert OnlyPool();
        _mint(to, amount);
    }

    function burn(address from, uint256 amount) external {
        if (msg.sender != pool) revert OnlyPool();
        _burn(from, amount);
    }
}
