// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

/// @title IAavePool
/// @notice Minimal Aave V3 Pool interface for supply/withdraw operations.
///         Also compatible with Aave V3 forks (e.g. Spark Protocol).
interface IAavePool {
    /// @notice Aave V3 ReserveData struct (only the fields we need are named)
    struct ReserveData {
        uint256 configuration;
        uint128 liquidityIndex;
        uint128 currentLiquidityRate;
        uint128 variableBorrowIndex;
        uint128 currentVariableBorrowRate;
        uint128 currentStableBorrowRate;
        uint40 lastUpdateTimestamp;
        uint16 id;
        address aTokenAddress;
        address stableDebtTokenAddress;
        address variableDebtTokenAddress;
        address interestRateStrategyAddress;
        uint128 accruedToTreasury;
        uint128 unbacked;
        uint128 isolationModeTotalDebt;
    }

    function supply(address asset, uint256 amount, address onBehalfOf, uint16 referralCode) external;
    function withdraw(address asset, uint256 amount, address to) external returns (uint256);
    function getReserveData(address asset) external view returns (ReserveData memory);
}
