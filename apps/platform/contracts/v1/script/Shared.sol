// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {Ern} from "../src/Ern.sol";
import {RewardsDistributor} from "../src/RewardsDistributor.sol";
import {console} from "forge-std/console.sol";

contract Shared is Script {
    struct Contract {
        string name;
        address addr;
    }

    struct Contracts {
        Ern ernUSDC;
        Ern ernUSDT;
        RewardsDistributor rewardsDistributor;
        address usdc;
        address usdt;
        address wbtc;
        address oracleUSDC;
        address oracleUSDT;
        address oracleWBTC;
        address multicall;
    }

}
