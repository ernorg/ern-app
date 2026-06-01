// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";
import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "test/mocks/MockProvider.sol";
import {QASwapRouter} from "./QASwapRouter.sol";

import {Ern} from "@v1/Ern.sol";
import {IDex} from "@v1/interfaces/IDex.sol";
import {IAaveAddressesProvider} from "@v1/interfaces/IAaveAddressesProvider.sol";

/// @title QADeploy
/// @notice Deploys V1 and V2 vaults (USDC + USDT each) on an Anvil mainnet fork.
///         V1 uses real mainnet Aave + Uniswap V3 router.
///         V2 uses mock providers (MockProvider x2, Hodl) and a mock swap router.
contract QADeploy is Script {
    address constant USDC = 0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48;
    address constant USDT = 0xdAC17F958D2ee523a2206206994597C13D831ec7;
    address constant WBTC = 0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599;

    IAaveAddressesProvider constant AAVE_ADDRESSES = IAaveAddressesProvider(0x2f39d218133AFaB8F2B819B1066c7E434Ad94E9e);
    address constant AAVE_POOL = 0x87870Bca3F3fD6335C3F4ce8392D69350B4fA4E2;
    IDex constant UNISWAP_ROUTER = IDex(0xE592427A0AEce92De3Edee1F18E0157C05861564);

    uint256 internal constant MOCK_SWAP_STABLE_TO_WBTC_RATE = 1e15;
    uint256 internal constant WBTC_BALANCE_SLOT = 0; // BasicToken balances mapping
    uint256 internal constant SWAP_ROUTER_WBTC_BALANCE = 100_000_000_000; // 1000 WBTC (8 decimals)

    uint256 constant DEPLOYER_PK = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address constant DEPLOYER = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;

    uint256 constant TIMELOCK_DELAY = 48 hours;
    uint256 constant REWARD_DURATION = 7 days;
    uint16 constant PROTOCOL_FEE_BPS = 500;

    struct V1Vaults {
        address ernUSDC;
        address ernUSDT;
    }

    struct V2VaultBundle {
        address vault;
        address vaultImplementation;
        address asset;
        string assetSymbol;
        address[3] providers;
    }

    struct SharedContracts {
        address timelock;
        address swapRouter;
    }

    /// @notice Main entrypoint. Deploys all V1 + V2 vaults in a single broadcast,
    ///         then prints a summary with all addresses and VITE env vars.
    function run() public {
        _requireMainnetFork();

        vm.startBroadcast(DEPLOYER_PK);

        // --- V1: deploy two Ern vaults backed by real mainnet Aave + Uniswap V3 ---
        V1Vaults memory v1;
        v1.ernUSDC = address(new Ern(ERC20(USDC), ERC20(WBTC), AAVE_ADDRESSES, UNISWAP_ROUTER));
        v1.ernUSDT = address(new Ern(ERC20(USDT), ERC20(WBTC), AAVE_ADDRESSES, UNISWAP_ROUTER));
        Ern(v1.ernUSDC).addHarvester(DEPLOYER);
        Ern(v1.ernUSDT).addHarvester(DEPLOYER);

        // --- V2: deploy shared infra (timelock + mock swap router), then two ErnVaultV2 vaults ---
        SharedContracts memory shared;
        shared.timelock = _deployTimelock(DEPLOYER);
        shared.swapRouter = address(new QASwapRouter());
        QASwapRouter(shared.swapRouter).setRate(MOCK_SWAP_STABLE_TO_WBTC_RATE);

        V2VaultBundle memory usdc = _deployV2Vault(USDC, "USDC", shared);
        V2VaultBundle memory usdt = _deployV2Vault(USDT, "USDT", shared);

        vm.stopBroadcast();

        _fundSwapRouter(shared.swapRouter);

        _logSummary(v1, shared, usdc, usdt);
        _writeDeployments(v1, shared, usdc, usdt);
    }

    /// @notice Reverts if any hard-coded mainnet dependency has no deployed bytecode,
    ///         which means we're on a plain Anvil or the fork block is too early.
    ///         Also verifies the Aave provider resolves to the canonical pool so a
    ///         stale snapshot pointing at the wrong pool fails early.
    function _requireMainnetFork() internal view {
        _requireBytecode(USDC, "USDC");
        _requireBytecode(USDT, "USDT");
        _requireBytecode(WBTC, "WBTC");
        _requireBytecode(address(AAVE_ADDRESSES), "Aave PoolAddressesProvider");
        _requireBytecode(address(UNISWAP_ROUTER), "Uniswap V3 SwapRouter");

        address resolvedPool = address(AAVE_ADDRESSES.getPool());
        require(resolvedPool == AAVE_POOL, "QADeploy: Aave provider resolved to unexpected pool");
        _requireBytecode(resolvedPool, "Aave Pool (resolved)");
    }

    function _requireBytecode(address target, string memory label) internal view {
        require(target.code.length > 0, string.concat("QADeploy: no bytecode at ", label, " - is this a mainnet fork?"));
    }

    /// @notice Deploys an OZ TimelockController where `admin` is the sole proposer,
    ///         executor, and admin. Used as the governance timelock for V2 vaults.
    function _deployTimelock(address admin) internal returns (address) {
        address[] memory proposers = new address[](1);
        proposers[0] = admin;
        address[] memory executors = new address[](1);
        executors[0] = admin;
        return address(new TimelockController(TIMELOCK_DELAY, proposers, executors, admin));
    }

    /// @notice Deploys a single V2 vault for the given `asset`:
    ///         1. Deploys the ErnVaultV2 implementation
    ///         2. Predicts the proxy address via CREATE nonce, deploys providers against it
    ///         3. Deploys the ERC1967Proxy with initialization calldata so the proxy
    ///            is initialized atomically in the constructor
    function _deployV2Vault(address asset, string memory symbol, SharedContracts memory shared)
        internal
        returns (V2VaultBundle memory bundle)
    {
        bundle.asset = asset;
        bundle.assetSymbol = symbol;

        uint64 nonce = vm.getNonce(DEPLOYER);

        ErnVaultV2 implementation = new ErnVaultV2();
        bundle.vaultImplementation = address(implementation);

        // Proxy will be deployed after the 3 provider creates (nonce + 4)
        address predictedProxy = vm.computeCreateAddress(DEPLOYER, nonce + 4);

        bundle.providers[0] = address(new MockProvider(predictedProxy, asset));
        bundle.providers[1] = address(new MockProvider(predictedProxy, asset));
        bundle.providers[2] = address(new HodlProvider(predictedProxy, asset));

        address[] memory providerList = new address[](3);
        providerList[0] = bundle.providers[0];
        providerList[1] = bundle.providers[1];
        providerList[2] = bundle.providers[2];

        uint256[] memory allocations = new uint256[](3);
        allocations[0] = 4000;
        allocations[1] = 4000;
        allocations[2] = 2000;

        bytes memory initData = abi.encodeCall(
            ErnVaultV2.initialize,
            (
                asset,
                WBTC,
                shared.swapRouter,
                providerList,
                allocations,
                REWARD_DURATION,
                PROTOCOL_FEE_BPS,
                DEPLOYER,
                DEPLOYER,
                shared.timelock,
                string.concat("Ern Vault V2 ", symbol, " WBTC"),
                string.concat("ernV2-", symbol, "-WBTC")
            )
        );

        ErnVaultV2 vault = ErnVaultV2(address(new ERC1967Proxy(address(implementation), initData)));
        bundle.vault = address(vault);

        assert(bundle.vault == predictedProxy);

        vault.grantRole(vault.HARVESTER_ROLE(), DEPLOYER);
    }

    /// @notice Fund the QASwapRouter with WBTC via direct storage write so harvests
    ///         can swap underlying yield to WBTC without external setup steps.
    function _fundSwapRouter(address router) internal {
        bytes32 slot = keccak256(abi.encode(router, WBTC_BALANCE_SLOT));
        vm.store(WBTC, slot, bytes32(SWAP_ROUTER_WBTC_BALANCE));
    }

    /// @notice Prints all deployed addresses (V1 + V2) and ready-to-paste VITE env vars.
    function _logSummary(
        V1Vaults memory v1,
        SharedContracts memory shared,
        V2VaultBundle memory usdc,
        V2VaultBundle memory usdt
    ) internal view {
        console.log("");
        console.log("============================================================");
        console.log(" QADeploy: V1 + V2 deployed on mainnet fork");
        console.log("============================================================");
        console.log("");

        console.log("--- V1 Vaults (Aave + Uniswap V3) ---");
        console.log("Ern V1 USDC:", v1.ernUSDC);
        console.log("Ern V1 USDT:", v1.ernUSDT);
        console.log("");

        console.log("--- V2 Shared ---");
        console.log("TimelockController:", shared.timelock);
        console.log("QASwapRouter:", shared.swapRouter);
        console.log("");

        console.log("USDC:", USDC);
        console.log("USDT:", USDT);
        console.log("WBTC:", WBTC);
        console.log("");
        _logV2Vault("V2 USDC Vault", usdc);
        _logV2Vault("V2 USDT Vault", usdt);

        console.log("--- Vite env ---");
        console.log("VITE_USDC_ADDRESS=", USDC);
        console.log("VITE_USDT_ADDRESS=", USDT);
        console.log("VITE_WBTC_ADDRESS=", WBTC);
        console.log("VITE_V1_ERN_USDC_ADDRESS=", v1.ernUSDC);
        console.log("VITE_V1_ERN_USDT_ADDRESS=", v1.ernUSDT);
        console.log("VITE_ERN_USDC_ADDRESS=", usdc.vault);
        console.log("VITE_ERN_USDT_ADDRESS=", usdt.vault);
        console.log("============================================================");
    }

    /// @notice Writes all deployed addresses to deployments.json so consumers
    ///         (start.sh, frontend config, etc.) can read them without parsing logs.
    function _writeDeployments(
        V1Vaults memory v1,
        SharedContracts memory shared,
        V2VaultBundle memory usdc,
        V2VaultBundle memory usdt
    ) internal {
        string memory obj = "d";
        vm.serializeAddress(obj, "usdc", USDC);
        vm.serializeAddress(obj, "usdt", USDT);
        vm.serializeAddress(obj, "wbtc", WBTC);
        vm.serializeAddress(obj, "v1ErnUSDC", v1.ernUSDC);
        vm.serializeAddress(obj, "v1ErnUSDT", v1.ernUSDT);
        vm.serializeAddress(obj, "timelock", shared.timelock);
        vm.serializeAddress(obj, "qaSwapRouter", shared.swapRouter);
        vm.serializeAddress(obj, "v2ErnUSDCProxy", usdc.vault);
        vm.serializeAddress(obj, "v2ErnUSDCImpl", usdc.vaultImplementation);
        vm.serializeAddress(obj, "v2USDCMockProvider0", usdc.providers[0]);
        vm.serializeAddress(obj, "v2USDCMockProvider1", usdc.providers[1]);
        vm.serializeAddress(obj, "v2USDCHodlProvider", usdc.providers[2]);
        vm.serializeAddress(obj, "v2ErnUSDTProxy", usdt.vault);
        vm.serializeAddress(obj, "v2ErnUSDTImpl", usdt.vaultImplementation);
        vm.serializeAddress(obj, "v2USDTMockProvider0", usdt.providers[0]);
        vm.serializeAddress(obj, "v2USDTMockProvider1", usdt.providers[1]);
        string memory json = vm.serializeAddress(obj, "v2USDTHodlProvider", usdt.providers[2]);
        vm.writeJson(json, "deployments.json");
    }

    /// @notice Prints provider-level detail for a single V2 vault bundle.
    function _logV2Vault(string memory label, V2VaultBundle memory v) internal pure {
        console.log("---", label, "---");
        console.log("ErnVaultV2 proxy:", v.vault);
        console.log("ErnVaultV2 implementation:", v.vaultImplementation);
        console.log("MockProvider #0:", v.providers[0]);
        console.log("MockProvider #1:", v.providers[1]);
        console.log("HodlProvider:", v.providers[2]);
        console.log("");
    }
}
