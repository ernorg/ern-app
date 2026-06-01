// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";

/// @title DeployInfrastructure
/// @notice Deploys shared infrastructure (SwapRouter + TimelockController) that is reused
///         across multiple Vault V2 product deployments.
///
/// @dev After running this script, copy the deployed addresses into your product config files
///      (e.g. config/1/usdc-wbtc.json) as the `swapRouter` and `timelock` fields.
///
/// Usage:
///   # Dry-run on fork:
///   forge script DeployInfrastructure --rpc-url <rpc> --sig "run(string)" config/1/infrastructure.json
///
///   # Broadcast (use Flashbots for mainnet):
///   forge script DeployInfrastructure --rpc-url <rpc> --broadcast --verify \
///     --sig "run(string)" config/1/infrastructure.json
contract DeployInfrastructure is Script {
    struct InfraConfig {
        address uniswapV3Router;
        uint256 timelockDelay;
        address owner;
    }

    struct DeployedInfra {
        address swapRouter;
        address timelock;
    }

    function run(string calldata configPath) public returns (DeployedInfra memory deployed) {
        string memory json = vm.readFile(configPath);
        InfraConfig memory config = _parseConfig(json);
        _validateConfig(config);

        vm.startBroadcast();
        deployed = _deploy(config);
        vm.stopBroadcast();

        _verify(deployed, config);
        _logSummary(deployed, config);
    }

    // ========== CONFIG PARSING ==========

    function _parseConfig(string memory json) internal pure returns (InfraConfig memory config) {
        config.uniswapV3Router = abi.decode(vm.parseJson(json, ".uniswapV3Router"), (address));
        config.timelockDelay = abi.decode(vm.parseJson(json, ".timelockDelay"), (uint256));
        config.owner = abi.decode(vm.parseJson(json, ".owner"), (address));
    }

    function _validateConfig(InfraConfig memory config) internal pure {
        require(config.uniswapV3Router != address(0), "config: zero uniswapV3Router");
        require(config.timelockDelay > 0, "config: zero timelockDelay");
        require(config.owner != address(0), "config: zero owner");
    }

    // ========== DEPLOYMENT ==========

    function _deploy(InfraConfig memory config) internal returns (DeployedInfra memory deployed) {
        // 1. Deploy UniswapV3SwapRouter adapter
        deployed.swapRouter = address(new UniswapV3SwapRouter(config.uniswapV3Router, config.owner));

        // 2. Deploy TimelockController
        address[] memory proposers = new address[](1);
        proposers[0] = config.owner;
        address[] memory executors = new address[](1);
        executors[0] = config.owner;
        deployed.timelock = address(new TimelockController(config.timelockDelay, proposers, executors, config.owner));
    }

    // ========== POST-DEPLOY VERIFICATION ==========

    function _verify(DeployedInfra memory deployed, InfraConfig memory config) internal view {
        // SwapRouter
        UniswapV3SwapRouter router = UniswapV3SwapRouter(deployed.swapRouter);
        require(address(router.uniswapRouter()) == config.uniswapV3Router, "verify: uniswap router mismatch");

        // Timelock
        TimelockController timelock = TimelockController(payable(deployed.timelock));
        require(timelock.getMinDelay() == config.timelockDelay, "verify: timelock delay mismatch");
        require(timelock.hasRole(timelock.PROPOSER_ROLE(), config.owner), "verify: owner not proposer");
        require(timelock.hasRole(timelock.EXECUTOR_ROLE(), config.owner), "verify: owner not executor");

        console.log("All post-deploy verifications passed");
    }

    // ========== LOGGING ==========

    function _logSummary(DeployedInfra memory deployed, InfraConfig memory config) internal pure {
        console.log("=== DeployInfrastructure Summary ===");
        console.log("  SwapRouter:", deployed.swapRouter);
        console.log("  Timelock:", deployed.timelock);
        console.log("  Uniswap V3 Router:", config.uniswapV3Router);
        console.log("  Timelock Delay:", config.timelockDelay);
        console.log("  Owner:", config.owner);
        console.log("");
        console.log("  Copy these into your product config files:");
        console.log("    \"swapRouter\": \"%s\"", deployed.swapRouter);
        console.log("    \"timelock\": \"%s\"", deployed.timelock);
        console.log("=== End Summary ===");
    }
}
