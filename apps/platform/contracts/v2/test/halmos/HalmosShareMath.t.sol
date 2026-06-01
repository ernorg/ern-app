// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

/// @title HalmosShareMath
/// @notice Symbolic verification of ERC4626 share conversion properties.
/// @dev These tests mirror the exact formulas in ErnVaultV2.convertToShares / convertToAssets.
///      Halmos proves these hold for ALL possible inputs within the assumed bounds,
///      not just random samples like fuzz testing.
contract HalmosShareMath is Test {
    uint256 constant DECIMALS_OFFSET_VALUE = 1e6; // 10 ** DECIMALS_OFFSET where DECIMALS_OFFSET = 6

    /// @dev Mirrors ErnVaultV2.convertToShares (rounds down)
    function _convertToShares(uint256 assets, uint256 supply, uint256 totalAssets_) internal pure returns (uint256) {
        return Math.mulDiv(assets, supply + DECIMALS_OFFSET_VALUE, totalAssets_ + 1);
    }

    /// @dev Mirrors ErnVaultV2.convertToAssets (rounds down)
    function _convertToAssets(uint256 shares, uint256 supply, uint256 totalAssets_) internal pure returns (uint256) {
        return Math.mulDiv(shares, totalAssets_ + 1, supply + DECIMALS_OFFSET_VALUE);
    }

    /// @dev Mirrors ErnVaultV2.previewWithdraw (rounds up)
    function _previewWithdraw(uint256 assets, uint256 supply, uint256 totalAssets_) internal pure returns (uint256) {
        return Math.mulDiv(assets, supply + DECIMALS_OFFSET_VALUE, totalAssets_ + 1, Math.Rounding.Ceil);
    }

    /// @dev Mirrors ErnVaultV2.previewMint (rounds up)
    function _previewMint(uint256 shares, uint256 supply, uint256 totalAssets_) internal pure returns (uint256) {
        return Math.mulDiv(shares, totalAssets_ + 1, supply + DECIMALS_OFFSET_VALUE, Math.Rounding.Ceil);
    }

    // ========== ROUND-TRIP SAFETY ==========

    /// @notice Depositing assets and redeeming the resulting shares never returns more than deposited.
    ///         This prevents value extraction via deposit/redeem cycles.
    function check_depositRedeemRoundTrip(uint256 assets, uint256 supply, uint256 totalAssets_) public pure {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(assets > 0 && assets <= type(uint128).max);

        uint256 shares = _convertToShares(assets, supply, totalAssets_);
        uint256 assetsBack = _convertToAssets(shares, supply, totalAssets_);

        assert(assetsBack <= assets);
    }

    /// @notice Depositing the asset cost of minting N shares always yields at least N shares.
    function check_mintRedeemRoundTrip(uint256 shares, uint256 supply, uint256 totalAssets_) public pure {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(shares > 0 && shares <= type(uint128).max);

        uint256 assetsCost = _previewMint(shares, supply, totalAssets_);
        uint256 sharesBack = _convertToShares(assetsCost, supply, totalAssets_);

        assert(sharesBack >= shares);
    }

    // ========== MONOTONICITY ==========

    /// @notice convertToShares is monotonically non-decreasing: more assets => more or equal shares.
    function check_convertToSharesMonotonic(uint256 assets1, uint256 assets2, uint256 supply, uint256 totalAssets_)
        public
        pure
    {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(assets1 <= assets2);
        vm.assume(assets2 <= type(uint128).max);

        uint256 shares1 = _convertToShares(assets1, supply, totalAssets_);
        uint256 shares2 = _convertToShares(assets2, supply, totalAssets_);

        assert(shares1 <= shares2);
    }

    /// @notice convertToAssets is monotonically non-decreasing: more shares => more or equal assets.
    function check_convertToAssetsMonotonic(uint256 shares1, uint256 shares2, uint256 supply, uint256 totalAssets_)
        public
        pure
    {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(shares1 <= shares2);
        vm.assume(shares2 <= type(uint128).max);

        uint256 assets1 = _convertToAssets(shares1, supply, totalAssets_);
        uint256 assets2 = _convertToAssets(shares2, supply, totalAssets_);

        assert(assets1 <= assets2);
    }

    // ========== ROUNDING DIRECTION ==========

    /// @notice Withdrawing X assets always costs >= shares than depositing X assets yields.
    ///         This ensures the protocol never loses value through deposit/withdraw asymmetry.
    function check_withdrawCostsAtLeastAsMuchAsDeposit(uint256 assets, uint256 supply, uint256 totalAssets_)
        public
        pure
    {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(assets > 0 && assets <= type(uint128).max);

        uint256 sharesFromDeposit = _convertToShares(assets, supply, totalAssets_);
        uint256 sharesForWithdraw = _previewWithdraw(assets, supply, totalAssets_);

        assert(sharesForWithdraw >= sharesFromDeposit);
    }

    /// @notice Minting X shares costs >= assets than redeeming X shares returns.
    ///         Ensures no value extraction via mint/redeem asymmetry.
    function check_mintCostsAtLeastAsMuchAsRedeem(uint256 shares, uint256 supply, uint256 totalAssets_) public pure {
        vm.assume(totalAssets_ > 0 && totalAssets_ <= type(uint128).max);
        vm.assume(supply > 0 && supply <= type(uint128).max);
        vm.assume(shares > 0 && shares <= type(uint128).max);

        uint256 assetsCost = _previewMint(shares, supply, totalAssets_);
        uint256 assetsReturned = _convertToAssets(shares, supply, totalAssets_);

        assert(assetsCost >= assetsReturned);
    }

    // ========== VIRTUAL SHARES PROTECTION ==========

    /// @notice With DECIMALS_OFFSET = 6, the first depositor gets at least 1e6 shares per asset unit.
    ///         This makes donation attacks require donating ~1e6x the attacker's deposit to inflate
    ///         the share price by 1 unit, making them economically infeasible.
    function check_firstDepositorGetsVirtualShares(uint256 assets) public pure {
        vm.assume(assets > 0 && assets <= type(uint128).max);

        // First deposit: supply = 0, totalAssets = 0
        uint256 shares = Math.mulDiv(assets, 0 + DECIMALS_OFFSET_VALUE, 0 + 1);

        assert(shares >= assets * DECIMALS_OFFSET_VALUE);
    }
}
