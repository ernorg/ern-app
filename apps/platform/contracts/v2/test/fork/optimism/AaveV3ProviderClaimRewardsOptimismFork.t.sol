// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AaveV3ProviderClaimRewardsForkBase} from "../AaveV3ProviderClaimRewardsForkBase.t.sol";

/// @title AaveV3ProviderClaimRewardsOptimismForkTest
/// @notice claimRewards fork tests against Optimism (OP rewards for Aave V3 USDC).
contract AaveV3ProviderClaimRewardsOptimismForkTest is AaveV3ProviderClaimRewardsForkBase {
    function _rpcEnvVar() internal pure override returns (string memory) {
        return "OPTIMISM_RPC_URL";
    }

    function _pool() internal pure override returns (address) {
        return 0x794a61358D6845594F94dc1DB02A252b5b4814aD;
    }

    function _usdc() internal pure override returns (address) {
        return 0x0b2C639c533813f4Aa9D7837CAf62653d097Ff85;
    }

    function _forkBlock() internal pure override returns (uint256) {
        return 120_066_000;
    }

    function _rewardsController() internal pure override returns (address) {
        return 0x929EC64c34a17401F460460D4B9390518E5B473e;
    }
}
