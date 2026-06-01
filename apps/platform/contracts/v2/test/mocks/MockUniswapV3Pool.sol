// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IUniswapV3Pool} from "src/interfaces/IUniswapV3Pool.sol";

/// @notice Mock Uniswap V3 pool for TWAP oracle testing.
/// @dev Stores a configurable arithmetic mean tick. The observe() function
///      returns tick cumulatives that produce the configured mean tick over
///      the requested observation window.
contract MockUniswapV3Pool is IUniswapV3Pool {
    address public override token0;
    address public override token1;
    uint24 public override fee;

    /// @dev The tick to return as the arithmetic mean tick from observe()
    int24 public mockTick;

    constructor(address token0_, address token1_, uint24 fee_) {
        token0 = token0_;
        token1 = token1_;
        fee = fee_;
    }

    function setMockTick(int24 tick) external {
        mockTick = tick;
    }

    /// @dev Returns tick cumulatives that produce `mockTick` as the arithmetic mean.
    ///      tickCumulative[0] (older) = 0, tickCumulative[1] (newer) = mockTick * secondsAgos[0]
    function observe(uint32[] calldata secondsAgos)
        external
        view
        override
        returns (int56[] memory tickCumulatives, uint160[] memory secondsPerLiquidityCumulativeX128s)
    {
        require(secondsAgos.length == 2, "MockUniswapV3Pool: expected 2 observations");

        tickCumulatives = new int56[](2);
        secondsPerLiquidityCumulativeX128s = new uint160[](2);

        // older observation
        tickCumulatives[0] = 0;
        // newer observation: tick * elapsed seconds
        tickCumulatives[1] = int56(mockTick) * int56(uint56(secondsAgos[0]));
    }
}
