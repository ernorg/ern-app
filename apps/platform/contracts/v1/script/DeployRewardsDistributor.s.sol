// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {RewardsDistributor} from "../src/RewardsDistributor.sol";

contract DeployRewardsDistributor is Script {
    address public allocator = 0x69EE98A2406Fb750F370E41a45fA241D2767bD1A; // TODO: Set admin address

    function run() external {
        require(allocator != address(0), "Admin address must be set");

        vm.startBroadcast();
        RewardsDistributor rewardsDistributor = new RewardsDistributor(msg.sender);
        rewardsDistributor.grantRole(rewardsDistributor.ALLOCATOR_ROLE(), allocator);
        vm.stopBroadcast();

        console.log("RewardsDistributor deployed at:", address(rewardsDistributor));
        console.log("Allocator address:", allocator);
    }
}
