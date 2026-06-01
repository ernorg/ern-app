// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

function sharesFromAssetAmount(uint256 assets, uint8 assetDecimals) pure returns (uint256) {
    if (assetDecimals == 18) return assets;
    return assets * (10 ** uint256(18 - assetDecimals));
}
