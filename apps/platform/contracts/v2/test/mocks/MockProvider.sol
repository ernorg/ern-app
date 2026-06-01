// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {Provider} from "src/Provider.sol";

/// @notice Concrete Provider with a simple internal balance for testing.
///         No real lending protocol — just tracks assets in/out 1:1.
contract MockProvider is Provider {
    /// @notice Internal balance simulating a lending protocol
    uint256 private _balance;
    /// @notice When true, all external calls revert (simulates compromised protocol)
    bool private _broken;
    /// @notice When true, _withdraw returns 1 wei less (simulates Aave rounding)
    bool private _roundDown;

    constructor(address vault_, address asset_) Provider(vault_, asset_) {}

    function name() external pure override returns (string memory) {
        return "Ern Provider - Mock";
    }

    /// @notice Simulate yield accrual by inflating totalAssets without a deposit
    function simulateYield(uint256 amount) external {
        _balance += amount;
    }

    /// @notice Simulate a loss by reducing internal balance (e.g. protocol exploit)
    function simulateLoss(uint256 amount) external {
        _balance -= amount;
    }

    /// @notice Simulate deposited capital appearing without going through the vault
    ///         (e.g. rounding residue after a rebalance). Increments _totalDeposited directly.
    function simulateDeposit(uint256 amount) external {
        _totalDeposited += amount;
        _balance += amount;
    }

    /// @notice Toggle broken state — when broken, all operations revert
    function setBroken(bool broken_) external {
        _broken = broken_;
    }

    /// @notice Toggle rounding — when true, _withdraw transfers 1 wei less (simulates Aave)
    function setRoundDown(bool roundDown_) external {
        _roundDown = roundDown_;
    }

    // ========== RESCUABLE HOOKS ==========

    /// @dev MockProvider protects the underlying asset for testing the rescue mechanism
    function _isProtectedToken(address token) internal view override returns (bool) {
        return token == address(_asset);
    }

    // ========== HOOK IMPLEMENTATIONS ==========

    function _deposit(uint256 assets) internal override {
        require(!_broken, "MockProvider: broken");
        _balance += assets;
    }

    function _withdraw(uint256 assets) internal override {
        require(!_broken, "MockProvider: broken");
        _balance -= assets;
        // Simulate Aave-style rounding: burn 1 wei so the provider's real token
        // balance is 1 wei short. Provider.withdraw() still transfers the full
        // `assets`, so the provider must cover the gap from its yield surplus.
        if (_roundDown && assets > 0) {
            IERC20(_asset).transfer(address(0xdead), 1);
        }
    }

    function _withdrawAll() internal override returns (uint256 assets) {
        require(!_broken, "MockProvider: broken");
        assets = _balance;
        _balance = 0;
    }

    function _totalAssets() internal view override returns (uint256) {
        require(!_broken, "MockProvider: broken");
        return _balance;
    }
}
