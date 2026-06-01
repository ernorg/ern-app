// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {SparkProvider} from "src/providers/SparkProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";

/// @title DeployProduct
/// @notice Deploys a Vault V2 product (Vault proxy + N Providers) using pre-deployed
///         shared infrastructure (SwapRouter + TimelockController).
///
/// @dev Requires `swapRouter` and `timelock` addresses in the config, deployed via
///      DeployInfrastructure.s.sol. These are shared across multiple vault deployments.
///
///      SECURITY: The proxy is deployed uninitialized, then providers are deployed
///      referencing the proxy address, and finally initialize() is called. When broadcast,
///      this creates a window where the proxy could be front-run. For production deployments,
///      ALWAYS use a private mempool (e.g. Flashbots Protect) to prevent initialization
///      front-running. The post-deploy _verify step will catch a front-run (role checks fail),
///      but prevention is better than detection.
///
/// Usage:
///   # Dry-run on fork (no broadcast):
///   forge script DeployProduct --rpc-url <rpc> --sig "run(string)" config/1/usdc-wbtc.json
///
///   # Broadcast to network (use Flashbots for mainnet):
///   forge script DeployProduct --rpc-url <rpc> --broadcast --verify \
///     --sig "run(string)" config/1/usdc-wbtc.json
contract DeployProduct is Script {
    struct ProductConfig {
        address underlying;
        address rewardToken;
        address swapRouter;
        address timelock;
        uint256 rewardDuration;
        uint16 protocolFeeBps;
        address feeRecipient;
        address owner;
        address harvester;
        string[] providerTypes;
        address[] providerPools;
        uint256[] allocations;
        string name;
        string symbol;
    }

    struct DeployedContracts {
        address implementation;
        address proxy;
        address[] providers;
    }

    function run(string calldata configPath) public returns (DeployedContracts memory deployed) {
        string memory json = vm.readFile(configPath);
        ProductConfig memory config = _parseConfig(json);
        _validateConfig(config);

        vm.startBroadcast();
        address deployer = msg.sender;
        deployed = _deploy(config);
        vm.stopBroadcast();

        _verify(deployed, config, deployer);
        _logSummary(deployed, config);
    }

    // ========== CONFIG PARSING ==========

    function _parseConfig(string memory json) internal pure returns (ProductConfig memory config) {
        config.underlying = abi.decode(vm.parseJson(json, ".underlying"), (address));
        config.rewardToken = abi.decode(vm.parseJson(json, ".rewardToken"), (address));
        config.swapRouter = abi.decode(vm.parseJson(json, ".swapRouter"), (address));
        config.timelock = abi.decode(vm.parseJson(json, ".timelock"), (address));
        config.rewardDuration = abi.decode(vm.parseJson(json, ".rewardDuration"), (uint256));
        uint256 rawFeeBps = abi.decode(vm.parseJson(json, ".protocolFeeBps"), (uint256));
        require(rawFeeBps <= type(uint16).max, "config: protocolFeeBps overflows uint16");
        config.protocolFeeBps = uint16(rawFeeBps);
        config.feeRecipient = abi.decode(vm.parseJson(json, ".feeRecipient"), (address));
        config.owner = abi.decode(vm.parseJson(json, ".owner"), (address));
        config.harvester = abi.decode(vm.parseJson(json, ".harvester"), (address));
        config.providerTypes = abi.decode(vm.parseJson(json, ".providerTypes"), (string[]));
        config.providerPools = abi.decode(vm.parseJson(json, ".providerPools"), (address[]));
        config.allocations = abi.decode(vm.parseJson(json, ".allocations"), (uint256[]));
        config.name = abi.decode(vm.parseJson(json, ".name"), (string));
        config.symbol = abi.decode(vm.parseJson(json, ".symbol"), (string));
    }

    function _validateConfig(ProductConfig memory config) internal pure {
        require(config.underlying != address(0), "config: zero underlying");
        require(config.rewardToken != address(0), "config: zero rewardToken");
        require(config.swapRouter != address(0), "config: zero swapRouter");
        require(config.timelock != address(0), "config: zero timelock");
        require(config.owner != address(0), "config: zero owner");
        require(config.harvester != address(0), "config: zero harvester");
        require(config.feeRecipient != address(0), "config: zero feeRecipient");
        require(config.rewardDuration > 0, "config: zero rewardDuration");
        require(bytes(config.name).length > 0, "config: empty name");
        require(bytes(config.symbol).length > 0, "config: empty symbol");

        uint256 numProviders = config.providerTypes.length;
        require(numProviders > 0, "config: no providers");
        require(config.providerPools.length == numProviders, "config: pools length mismatch");
        require(config.allocations.length == numProviders, "config: allocations length mismatch");

        uint256 totalAlloc;
        for (uint256 i; i < numProviders; ++i) {
            totalAlloc += config.allocations[i];
        }
        require(totalAlloc == 10_000, "config: allocations must sum to 10000");
    }

    // ========== DEPLOYMENT ==========

    function _deploy(ProductConfig memory config) internal returns (DeployedContracts memory deployed) {
        // 1. Ensure swap router has approval for this asset
        UniswapV3SwapRouter(config.swapRouter).addApproval(config.underlying);

        // 2. Deploy Vault implementation + proxy (uninitialized)
        deployed.implementation = address(new ErnVaultV2());
        deployed.proxy = address(new ERC1967Proxy(deployed.implementation, bytes("")));

        // 3. Deploy Providers (they need the vault proxy address)
        deployed.providers = _deployProviders(config, deployed.proxy);

        // 4. Initialize Vault with deployer as temporary owner (so we can grant roles)
        ErnVaultV2 vault = ErnVaultV2(deployed.proxy);
        vault.initialize(
            config.underlying,
            config.rewardToken,
            config.swapRouter,
            deployed.providers,
            config.allocations,
            config.rewardDuration,
            config.protocolFeeBps,
            config.feeRecipient,
            msg.sender, // deployer as temporary admin
            config.timelock,
            config.name,
            config.symbol
        );

        // 5. Grant roles (deployer has DEFAULT_ADMIN_ROLE from step 4)
        bytes32 harvesterRole = vault.HARVESTER_ROLE();
        bytes32 adminRole = vault.DEFAULT_ADMIN_ROLE();

        vault.grantRole(harvesterRole, config.harvester);

        // 6. Transfer admin to the actual owner and renounce deployer's admin
        if (config.owner != msg.sender) {
            vault.grantRole(adminRole, config.owner);
            vault.renounceRole(adminRole, msg.sender);
        }
    }

    function _deployProviders(ProductConfig memory config, address vaultProxy)
        internal
        returns (address[] memory providers)
    {
        uint256 len = config.providerTypes.length;
        providers = new address[](len);

        for (uint256 i; i < len; ++i) {
            bytes32 typeHash = keccak256(bytes(config.providerTypes[i]));

            if (typeHash == keccak256("aave")) {
                providers[i] = address(new AaveV3Provider(vaultProxy, config.underlying, config.providerPools[i]));
            } else if (typeHash == keccak256("spark")) {
                providers[i] = address(new SparkProvider(vaultProxy, config.underlying, config.providerPools[i]));
            } else if (typeHash == keccak256("hodl")) {
                providers[i] = address(new HodlProvider(vaultProxy, config.underlying));
            } else {
                revert(string.concat("config: unknown provider type: ", config.providerTypes[i]));
            }
        }
    }

    // ========== POST-DEPLOY VERIFICATION ==========

    function _verify(DeployedContracts memory deployed, ProductConfig memory config, address deployer) internal view {
        ErnVaultV2 vault = ErnVaultV2(deployed.proxy);

        // Vault is initialized
        require(vault.asset() == config.underlying, "verify: asset mismatch");
        require(vault.rewardToken() == config.rewardToken, "verify: rewardToken mismatch");
        require(vault.rewardDuration() == config.rewardDuration, "verify: rewardDuration mismatch");
        require(vault.protocolFeeBps() == config.protocolFeeBps, "verify: protocolFeeBps mismatch");
        require(vault.feeRecipient() == config.feeRecipient, "verify: feeRecipient mismatch");
        require(vault.isApprovedRouter(config.swapRouter), "verify: router not approved");
        require(keccak256(bytes(vault.name())) == keccak256(bytes(config.name)), "verify: name mismatch");
        require(keccak256(bytes(vault.symbol())) == keccak256(bytes(config.symbol)), "verify: symbol mismatch");

        // Providers match
        address[] memory vaultProviders = vault.getProviders();
        require(vaultProviders.length == deployed.providers.length, "verify: provider count mismatch");
        uint256 totalAlloc;
        for (uint256 i; i < vaultProviders.length; ++i) {
            require(vaultProviders[i] == deployed.providers[i], "verify: provider address mismatch");
            require(IProvider(deployed.providers[i]).vault() == deployed.proxy, "verify: provider vault mismatch");
            require(IProvider(deployed.providers[i]).asset() == config.underlying, "verify: provider asset mismatch");
            uint256 alloc = vault.targetAllocation(vaultProviders[i]);
            require(alloc == config.allocations[i], "verify: allocation mismatch");
            totalAlloc += alloc;
        }
        require(totalAlloc == vault.BPS_BASE(), "verify: allocations don't sum to 10000");

        // Roles
        require(vault.hasRole(vault.DEFAULT_ADMIN_ROLE(), config.owner), "verify: owner missing admin role");
        require(vault.hasRole(vault.GOVERNANCE_ROLE(), config.timelock), "verify: timelock missing governance role");
        require(vault.hasRole(vault.HARVESTER_ROLE(), config.harvester), "verify: harvester missing role");

        // Deployer should not retain admin if different from owner
        if (deployer != config.owner) {
            require(!vault.hasRole(vault.DEFAULT_ADMIN_ROLE(), deployer), "verify: deployer still has admin role");
        }

        // Timelock
        require(TimelockController(payable(config.timelock)).getMinDelay() > 0, "verify: timelock delay is zero");

        console.log("All post-deploy verifications passed");
    }

    // ========== LOGGING ==========

    function _logSummary(DeployedContracts memory deployed, ProductConfig memory config) internal pure {
        console.log("=== DeployProduct Summary ===");
        console.log("  Implementation:", deployed.implementation);
        console.log("  Vault (proxy):", deployed.proxy);
        console.log("  Timelock (pre-deployed):", config.timelock);
        console.log("  SwapRouter (pre-deployed):", config.swapRouter);
        console.log("  Underlying:", config.underlying);
        console.log("  Reward Token:", config.rewardToken);
        console.log("  Owner:", config.owner);
        for (uint256 i; i < deployed.providers.length; ++i) {
            console.log("  Provider[%d]: %s (%s)", i, deployed.providers[i], config.providerTypes[i]);
        }
        console.log("=== End Summary ===");
    }
}
