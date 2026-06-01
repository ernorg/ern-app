// SPDX-License-Identifier: GPL-2.0-or-later
pragma solidity ^0.8.25;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {IUniswapV3Pool} from "../interfaces/IUniswapV3Pool.sol";

/// @title OracleLib
/// @notice Minimal library for Uniswap V3 TWAP oracle queries.
/// @dev Ported to Solidity 0.8+ from Uniswap V3's pre-0.8 libraries (which cannot
///      be imported directly due to the pragma ceiling). Only the functions needed
///      for TWAP-based minimum output computation are included.
///
///      Original sources (GPL-2.0-or-later):
///        - TickMath.getSqrtRatioAtTick:
///            https://github.com/Uniswap/v3-core/blob/main/contracts/libraries/TickMath.sol
///        - OracleLibrary.consult / getQuoteAtTick:
///            https://github.com/Uniswap/v3-periphery/blob/main/contracts/libraries/OracleLibrary.sol
///
///      Adaptation approach follows Euler's conservative 0.8+ port
///      (https://github.com/euler-xyz/euler-contracts/blob/master/contracts/vendor/TickMath.sol):
///        - Wrap arithmetic in `unchecked {}` to preserve the original overflow semantics
///        - Replace `require` strings with custom errors
///        - Use OpenZeppelin's Math.mulDiv instead of vendoring Uniswap's FullMath
///
///      For reference, Uniswap v4-core ships an official 0.8+ TickMath with heavier
///      assembly optimisations (renamed `getSqrtPriceAtTick`):
///        https://github.com/Uniswap/v4-core/blob/main/src/libraries/TickMath.sol
library OracleLib {
    /// @dev The minimum tick that may be passed to `getSqrtRatioAtTick`
    int24 internal constant MIN_TICK = -887272;
    /// @dev The maximum tick that may be passed to `getSqrtRatioAtTick`
    int24 internal constant MAX_TICK = 887272;

    error InvalidTick();
    error InvalidTwapWindow();

    /// @notice Consult the TWAP oracle for the arithmetic mean tick over `twapWindow` seconds.
    /// @dev Simplified from OracleLibrary.consult — returns only the mean tick (drops harmonicMeanLiquidity).
    /// @param pool The Uniswap V3 pool to query
    /// @param twapWindow The observation window in seconds
    /// @return arithmeticMeanTick The time-weighted average tick
    function consult(IUniswapV3Pool pool, uint32 twapWindow) internal view returns (int24 arithmeticMeanTick) {
        if (twapWindow == 0) revert InvalidTwapWindow();

        uint32[] memory secondsAgos = new uint32[](2);
        secondsAgos[0] = twapWindow;
        secondsAgos[1] = 0;

        (int56[] memory tickCumulatives,) = pool.observe(secondsAgos);

        // Wrap in unchecked to preserve the original Uniswap V3 wrapping semantics
        // for tick cumulative arithmetic (matching getSqrtRatioAtTick approach)
        unchecked {
            int56 tickCumulativesDelta = tickCumulatives[1] - tickCumulatives[0];
            int56 windowInt = int56(uint56(twapWindow));

            // Truncate toward negative infinity (Uniswap convention)
            arithmeticMeanTick = int24(tickCumulativesDelta / windowInt);
            if (tickCumulativesDelta < 0 && (tickCumulativesDelta % windowInt != 0)) {
                arithmeticMeanTick--;
            }
        }
    }

    /// @notice Given a tick and a token pair, compute the equivalent quote amount for `baseAmount`.
    /// @dev Identical to OracleLibrary.getQuoteAtTick, using OZ Math.mulDiv in place of FullMath.
    /// @param tick The tick to compute the quote at
    /// @param baseAmount Amount of base token
    /// @param baseToken Address of the base token (token being sold)
    /// @param quoteToken Address of the quote token (token being bought)
    /// @return quoteAmount The equivalent amount in quote token
    function getQuoteAtTick(int24 tick, uint128 baseAmount, address baseToken, address quoteToken)
        internal
        pure
        returns (uint256 quoteAmount)
    {
        uint160 sqrtRatioX96 = getSqrtRatioAtTick(tick);

        if (sqrtRatioX96 <= type(uint128).max) {
            uint256 ratioX192 = uint256(sqrtRatioX96) * sqrtRatioX96;
            quoteAmount = baseToken < quoteToken
                ? Math.mulDiv(ratioX192, baseAmount, 1 << 192)
                : Math.mulDiv(1 << 192, baseAmount, ratioX192);
        } else {
            uint256 ratioX128 = Math.mulDiv(sqrtRatioX96, sqrtRatioX96, 1 << 64);
            quoteAmount = baseToken < quoteToken
                ? Math.mulDiv(ratioX128, baseAmount, 1 << 128)
                : Math.mulDiv(1 << 128, baseAmount, ratioX128);
        }
    }

    /// @notice Computes the sqrt price at a given tick.
    /// @dev Identical to TickMath.getSqrtRatioAtTick with unchecked wrapping for 0.8+.
    ///      Magic-number binary decomposition of 1.0001^(tick/2) in Q128 form.
    // solhint-disable code-complexity
    // slither-disable-start divide-before-multiply
    // slither-disable-start too-many-digits
    function getSqrtRatioAtTick(int24 tick) internal pure returns (uint160 sqrtPriceX96) {
        unchecked {
            uint256 absTick = tick < 0 ? uint256(-int256(tick)) : uint256(int256(tick));
            if (absTick > uint256(int256(MAX_TICK))) revert InvalidTick();

            uint256 ratio =
                absTick & 0x1 != 0 ? 0xfffcb933bd6fad37aa2d162d1a594001 : 0x100000000000000000000000000000000;
            if (absTick & 0x2 != 0) ratio = (ratio * 0xfff97272373d413259a46990580e213a) >> 128;
            if (absTick & 0x4 != 0) ratio = (ratio * 0xfff2e50f5f656932ef12357cf3c7fdcc) >> 128;
            if (absTick & 0x8 != 0) ratio = (ratio * 0xffe5caca7e10e4e61c3624eaa0941cd0) >> 128;
            if (absTick & 0x10 != 0) ratio = (ratio * 0xffcb9843d60f6159c9db58835c926644) >> 128;
            if (absTick & 0x20 != 0) ratio = (ratio * 0xff973b41fa98c081472e6896dfb254c0) >> 128;
            if (absTick & 0x40 != 0) ratio = (ratio * 0xff2ea16466c96a3843ec78b326b52861) >> 128;
            if (absTick & 0x80 != 0) ratio = (ratio * 0xfe5dee046a99a2a811c461f1969c3053) >> 128;
            if (absTick & 0x100 != 0) ratio = (ratio * 0xfcbe86c7900a88aedcffc83b479aa3a4) >> 128;
            if (absTick & 0x200 != 0) ratio = (ratio * 0xf987a7253ac413176f2b074cf7815e54) >> 128;
            if (absTick & 0x400 != 0) ratio = (ratio * 0xf3392b0822b70005940c7a398e4b70f3) >> 128;
            if (absTick & 0x800 != 0) ratio = (ratio * 0xe7159475a2c29b7443b29c7fa6e889d9) >> 128;
            if (absTick & 0x1000 != 0) ratio = (ratio * 0xd097f3bdfd2022b8845ad8f792aa5825) >> 128;
            if (absTick & 0x2000 != 0) ratio = (ratio * 0xa9f746462d870fdf8a65dc1f90e061e5) >> 128;
            if (absTick & 0x4000 != 0) ratio = (ratio * 0x70d869a156d2a1b890bb3df62baf32f7) >> 128;
            if (absTick & 0x8000 != 0) ratio = (ratio * 0x31be135f97d08fd981231505542fcfa6) >> 128;
            if (absTick & 0x10000 != 0) ratio = (ratio * 0x9aa508b5b7a84e1c677de54f3e99bc9) >> 128;
            if (absTick & 0x20000 != 0) ratio = (ratio * 0x5d6af8dedb81196699c329225ee604) >> 128;
            if (absTick & 0x40000 != 0) ratio = (ratio * 0x2216e584f5fa1ea926041bedfe98) >> 128;
            if (absTick & 0x80000 != 0) ratio = (ratio * 0x48a170391f7dc42444e8fa2) >> 128;

            if (tick > 0) ratio = type(uint256).max / ratio;

            sqrtPriceX96 = uint160((ratio >> 32) + (ratio % (1 << 32) == 0 ? 0 : 1));
        }
    }
    // slither-disable-end too-many-digits
    // slither-disable-end divide-before-multiply
    // solhint-enable code-complexity
}
