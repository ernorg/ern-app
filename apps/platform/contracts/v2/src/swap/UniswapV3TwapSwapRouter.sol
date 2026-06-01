// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

import {IUniswapV3} from "../interfaces/IUniswapV3.sol";
import {IUniswapV3Factory} from "../interfaces/IUniswapV3Factory.sol";
import {IUniswapV3Pool} from "../interfaces/IUniswapV3Pool.sol";
import {OracleLib} from "../libs/OracleLib.sol";
import {UniswapV3BaseSwapRouter} from "./UniswapV3BaseSwapRouter.sol";

/// @title UniswapV3TwapSwapRouter
/// @notice ISwapRouter adapter that uses a Uniswap V3 TWAP oracle to compute
///         on-chain slippage protection, removing the need for the caller to
///         supply an off-chain `minAmountOut`.
/// @dev The TWAP observation window and maximum price deviation are set at
///      construction time. Supports multiple token pairs — each pair is mapped
///      to a Uniswap V3 pool used for TWAP oracle queries.
///
///      On each swap the router:
///      1. Looks up the TWAP oracle pool for the token pair
///      2. Queries the TWAP oracle for the arithmetic mean tick over `twapWindow`
///      3. Computes the expected output at the TWAP price
///      4. Applies `maxDeviationBps` as a tolerance band
///      5. Executes the swap via Uniswap V3's `exactInputSingle`
///
///      Input tokens must be transferred to this contract before calling `swap`.
///      Stateless and reusable across vaults — each vault calls `addApproval`
///      for its asset token so the router can forward it to Uniswap.
///      DEX-specific parameters (fee tier and deadline) are passed via
///      `swapData = abi.encode(uint24 feeTier, uint256 deadline)`.
contract UniswapV3TwapSwapRouter is UniswapV3BaseSwapRouter {
    /// @notice Human-readable name of the DEX this router wraps.
    function name() external pure returns (string memory) {
        return "Ern SwapRouter - UniswapV3 TWAP";
    }

    /// @notice The canonical Uniswap V3 factory used to validate pool deployments
    IUniswapV3Factory public immutable uniswapFactory;

    /// @notice TWAP observation window in seconds (e.g. 1800 for 30 minutes)
    uint32 public twapWindow;

    /// @notice Maximum allowed deviation from TWAP price in basis points (e.g. 100 = 1%)
    uint16 public maxDeviationBps;

    uint256 internal constant BPS_BASE = 10_000;

    /// @notice Minimum allowed TWAP window (30 minutes) to prevent oracle manipulation
    uint32 public constant MIN_TWAP_WINDOW = 1800;

    /// @notice Maps a canonical token pair key to its TWAP oracle pool.
    /// @dev Key is `keccak256(abi.encodePacked(min(tokenA, tokenB), max(tokenA, tokenB)))`.
    mapping(bytes32 => IUniswapV3Pool) public twapPools;

    error InvalidTwapWindow();
    error InvalidMaxDeviation();
    error AmountInOverflow();
    error PoolNotSet();
    error ZeroEffectiveMin();
    error OracleExecutionPoolMismatch();
    error PoolNotFromFactory();

    event TwapPoolSet(address indexed tokenA, address indexed tokenB, address pool);
    event TwapWindowUpdated(uint32 oldWindow, uint32 newWindow);
    event MaxDeviationBpsUpdated(uint16 oldDeviation, uint16 newDeviation);

    /// @param uniswapRouter_ Address of the Uniswap V3 SwapRouter contract
    /// @param uniswapFactory_ Address of the canonical Uniswap V3 Factory contract
    /// @param twapWindow_ TWAP observation window in seconds
    /// @param maxDeviationBps_ Maximum deviation from TWAP price in basis points
    /// @param owner_ Address that can register TWAP oracle pools
    constructor(
        address uniswapRouter_,
        address uniswapFactory_,
        uint32 twapWindow_,
        uint16 maxDeviationBps_,
        address owner_
    ) UniswapV3BaseSwapRouter(uniswapRouter_, owner_) {
        if (uniswapFactory_ == address(0)) revert ZeroAddress();
        if (twapWindow_ < MIN_TWAP_WINDOW) revert InvalidTwapWindow();
        if (maxDeviationBps_ == 0 || maxDeviationBps_ >= BPS_BASE) revert InvalidMaxDeviation();

        uniswapFactory = IUniswapV3Factory(uniswapFactory_);
        twapWindow = twapWindow_;
        maxDeviationBps = maxDeviationBps_;
    }

    /// @notice Register a Uniswap V3 pool as the TWAP oracle for a token pair.
    /// @dev The pool's token0/token1 must match the provided tokens (in any order).
    ///      The pool must have been deployed by the canonical Uniswap V3 factory.
    ///      Can be called again to update the pool for a pair.
    /// @param tokenA One token of the pair
    /// @param tokenB The other token of the pair
    /// @param pool The Uniswap V3 pool to use for TWAP queries
    function setTwapPool(address tokenA, address tokenB, address pool) external onlyOwner {
        if (tokenA == address(0) || tokenB == address(0) || pool == address(0)) revert ZeroAddress();

        _validatePoolTokens(tokenA, tokenB, pool);
        _validatePoolFactory(tokenA, tokenB, pool);

        bytes32 key = _pairKey(tokenA, tokenB);
        twapPools[key] = IUniswapV3Pool(pool);

        emit TwapPoolSet(tokenA, tokenB, pool);
    }

    /// @notice Update the TWAP observation window.
    /// @param newWindow New window in seconds (must be >= MIN_TWAP_WINDOW)
    function setTwapWindow(uint32 newWindow) external onlyOwner {
        if (newWindow < MIN_TWAP_WINDOW) revert InvalidTwapWindow();
        uint32 oldWindow = twapWindow;
        twapWindow = newWindow;
        emit TwapWindowUpdated(oldWindow, newWindow);
    }

    /// @notice Update the maximum allowed deviation from TWAP price.
    /// @param newMaxDeviationBps New deviation in basis points (must be > 0 and < BPS_BASE)
    function setMaxDeviationBps(uint16 newMaxDeviationBps) external onlyOwner {
        if (newMaxDeviationBps == 0 || newMaxDeviationBps >= BPS_BASE) revert InvalidMaxDeviation();
        uint16 oldDeviation = maxDeviationBps;
        maxDeviationBps = newMaxDeviationBps;
        emit MaxDeviationBpsUpdated(oldDeviation, newMaxDeviationBps);
    }

    /// @notice Get the TWAP oracle pool for a token pair.
    /// @param tokenA One token of the pair
    /// @param tokenB The other token of the pair
    /// @return pool The Uniswap V3 pool used for TWAP queries
    function getTwapPool(address tokenA, address tokenB) external view returns (IUniswapV3Pool pool) {
        pool = twapPools[_pairKey(tokenA, tokenB)];
    }

    /// @notice Swap `amountIn` of `tokenIn` for `tokenOut`.
    /// @dev `swapData` must be `abi.encode(uint24 feeTier, uint256 deadline)`.
    ///      The execution pool (resolved via the factory from `feeTier`) must match the
    ///      registered TWAP oracle pool; otherwise the call reverts with
    ///      `OracleExecutionPoolMismatch`.
    ///      The TWAP oracle computes the minimum acceptable output on-chain.
    ///      Tokens must already be in this contract's balance before calling.
    function swap(address tokenIn, address tokenOut, uint256 amountIn, bytes calldata swapData)
        external
        returns (uint256 amountOut)
    {
        if (tokenIn == address(0) || tokenOut == address(0)) revert ZeroAddress();
        if (amountIn == 0) revert ZeroAmountIn();
        if (swapData.length != 64) revert InvalidSwapData();

        // Look up the TWAP oracle pool for this token pair
        IUniswapV3Pool pool = twapPools[_pairKey(tokenIn, tokenOut)];
        if (address(pool) == address(0)) revert PoolNotSet();

        (uint24 feeTier, uint256 deadline) = abi.decode(swapData, (uint24, uint256));

        // Verify execution pool matches oracle pool
        address executionPool = uniswapFactory.getPool(tokenIn, tokenOut, feeTier);
        if (executionPool != address(pool)) revert OracleExecutionPoolMismatch();

        // Compute TWAP-based minimum output
        uint256 twapFloor = _computeTwapFloor(pool, tokenIn, tokenOut, amountIn);
        if (twapFloor == 0) revert ZeroEffectiveMin();

        // Execute the swap
        amountOut = uniswapRouter.exactInputSingle(
            IUniswapV3.ExactInputSingleParams({
                tokenIn: tokenIn,
                tokenOut: tokenOut,
                fee: feeTier,
                recipient: msg.sender,
                deadline: deadline,
                amountIn: amountIn,
                amountOutMinimum: twapFloor,
                sqrtPriceLimitX96: 0
            })
        );
    }

    /// @dev Verify the pool's token0/token1 match the provided pair.
    function _validatePoolTokens(address tokenA, address tokenB, address pool) private view {
        address poolToken0 = IUniswapV3Pool(pool).token0();
        address poolToken1 = IUniswapV3Pool(pool).token1();
        bool tokensMatch =
            (tokenA == poolToken0 && tokenB == poolToken1) || (tokenA == poolToken1 && tokenB == poolToken0);
        if (!tokensMatch) revert PoolNotSet();
    }

    /// @dev Verify the pool was deployed by the canonical Uniswap V3 factory.
    ///      Reads the pool's own fee() to look it up in the factory, then compares
    ///      the factory-returned address to the provided pool address.
    function _validatePoolFactory(address tokenA, address tokenB, address pool) private view {
        uint24 fee = IUniswapV3Pool(pool).fee();
        address factoryPool = uniswapFactory.getPool(tokenA, tokenB, fee);
        if (factoryPool != pool) revert PoolNotFromFactory();
    }

    /// @dev Compute a canonical key for a token pair (order-independent).
    function _pairKey(address tokenA, address tokenB) internal pure returns (bytes32) {
        (address t0, address t1) = tokenA < tokenB ? (tokenA, tokenB) : (tokenB, tokenA);
        return keccak256(abi.encodePacked(t0, t1));
    }

    /// @dev Query the TWAP oracle and compute the minimum acceptable output.
    /// @param pool The Uniswap V3 pool to query for TWAP
    /// @param tokenIn The input token address
    /// @param tokenOut The output token address
    /// @param amountIn The input amount
    /// @return floor The TWAP-derived minimum output after applying maxDeviationBps
    function _computeTwapFloor(IUniswapV3Pool pool, address tokenIn, address tokenOut, uint256 amountIn)
        internal
        view
        returns (uint256 floor)
    {
        int24 arithmeticMeanTick = OracleLib.consult(pool, twapWindow);

        // Prevent silent truncation on uint256 → uint128 cast
        if (amountIn > type(uint128).max) revert AmountInOverflow();

        uint256 twapQuote = OracleLib.getQuoteAtTick(arithmeticMeanTick, uint128(amountIn), tokenIn, tokenOut);

        // Apply deviation tolerance using mulDiv to avoid intermediate overflow
        floor = Math.mulDiv(twapQuote, BPS_BASE - maxDeviationBps, BPS_BASE);
    }
}
