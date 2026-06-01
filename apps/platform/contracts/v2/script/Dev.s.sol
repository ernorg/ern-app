// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {StdCheats} from "forge-std/StdCheats.sol";
import {console} from "forge-std/console.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {MockERC20} from "test/mocks/MockERC20.sol";
import {MockProvider} from "test/mocks/MockProvider.sol";
import {MockSwapRouter} from "test/mocks/MockSwapRouter.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";

contract Dev is Script, StdCheats {
    /// @dev `MockSwapRouter`: amountOut = amountIn * rate / 1e18. With 6-decimal stables and 8-decimal WBTC,
    ///      rate 1e15 maps ~$100k/BTC (e.g. 420e6 USDC yield → 420_000 sat = 0.0042 WBTC).
    uint256 internal constant MOCK_SWAP_STABLE_TO_WBTC_RATE = 1e15;
    /// @dev ~$420 on ~$175k TVL is ~0.24% over a week (~12.5% APY / 52) — plausible harvest size for local dev.
    uint256 internal constant SIMULATED_HARVEST_YIELD = 420e6;

    // Anvil account 0
    uint256 constant DEPLOYER_PK = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address constant DEPLOYER = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;

    // Anvil account 1
    uint256 constant USER_A_PK = 0x59c6995e998f97a5a0044966f0945389dc9e86dae88c7a8412f4603b6b78690d;
    address constant USER_A = 0x70997970C51812dc3A010C7d01b50e0d17dc79C8;

    // Anvil account 2
    uint256 constant USER_B_PK = 0x5de4111afa1a4b94908f83103eb1f1706367c2e68ca870fc3fb9a804cdab365a;
    address constant USER_B = 0x3C44CdDdB6a900fa2b585dd299e03d12FA4293BC;

    struct VaultBundle {
        address vault;
        address vaultImplementation;
        address asset;
        string assetSymbol;
        address[3] providers;
    }

    struct SharedContracts {
        address timelock;
        address wbtc;
        address router;
    }

    function run() public {
        // vm.warp only affects Forge's simulated EVM — Anvil's block.timestamp
        // is unchanged for broadcasted TXs.  To guarantee claimRewards() sees
        // meaningful accrued rewards we tell Anvil to space every block by 1 hour.
        // vm.rpc runs during simulation (before broadcasts), so all mined blocks
        // inherit the interval.  This gives claims a multi-hour gap from harvest.
        vm.rpc("anvil_setBlockTimestampInterval", "[3600]");

        (SharedContracts memory shared, VaultBundle memory usdc, VaultBundle memory usdt) = deploy();

        _simulateVault(usdc, shared);
        _simulateVault(usdt, shared);

        logSummary(shared, usdc, usdt);
    }

    // ========== DEPLOY ==========

    function deploy()
        internal
        returns (SharedContracts memory shared, VaultBundle memory usdc, VaultBundle memory usdt)
    {
        require(block.chainid == 31337 || block.chainid == 1337, "dev script: local chain only");

        vm.startBroadcast(DEPLOYER_PK);

        shared.wbtc = address(new MockERC20("Wrapped BTC", "WBTC", 8));
        shared.router = address(new MockSwapRouter());
        MockSwapRouter(shared.router).setRate(MOCK_SWAP_STABLE_TO_WBTC_RATE);
        shared.timelock = _deployTimelock(msg.sender);

        usdc = _deployVault("USD Coin", "USDC", 6, shared);
        usdt = _deployVault("Tether USD", "USDT", 6, shared);

        vm.stopBroadcast();
    }

    function _deployVault(string memory name, string memory symbol, uint8 decimals, SharedContracts memory shared)
        internal
        returns (VaultBundle memory bundle)
    {
        bundle.asset = address(new MockERC20(name, symbol, decimals));
        bundle.assetSymbol = symbol;

        ErnVaultV2 vault;
        (vault, bundle.vaultImplementation) = _deployProxy();
        bundle.vault = address(vault);

        bundle.providers =
            _initializeVault(vault, bundle.asset, shared.wbtc, shared.router, msg.sender, shared.timelock);
    }

    function _deployTimelock(address admin) internal returns (address) {
        address[] memory proposers = new address[](1);
        proposers[0] = admin;
        address[] memory executors = new address[](1);
        executors[0] = admin;
        return address(new TimelockController(48 hours, proposers, executors, admin));
    }

    function _deployProxy() internal returns (ErnVaultV2 vault, address implementation) {
        implementation = address(new ErnVaultV2());
        vault = ErnVaultV2(address(new ERC1967Proxy(implementation, bytes(""))));
    }

    function _initializeVault(
        ErnVaultV2 vault,
        address asset,
        address wbtc,
        address router,
        address owner,
        address timelockAddr
    ) internal returns (address[3] memory providers) {
        providers[0] = address(new MockProvider(address(vault), asset));
        providers[1] = address(new MockProvider(address(vault), asset));
        providers[2] = address(new HodlProvider(address(vault), asset));

        address[] memory providerList = new address[](3);
        providerList[0] = providers[0];
        providerList[1] = providers[1];
        providerList[2] = providers[2];

        uint256[] memory allocations = new uint256[](3);
        allocations[0] = 4000;
        allocations[1] = 2000;
        allocations[2] = 4000;

        vault.initialize(
            asset,
            wbtc,
            router,
            providerList,
            allocations,
            7 days,
            500,
            owner,
            owner,
            timelockAddr,
            "Ern Vault V2 USDC WBTC",
            "ernV2-USDC-WBTC"
        );
    }

    // ========== SIMULATION (per vault) ==========

    function _simulateVault(VaultBundle memory bundle, SharedContracts memory shared) internal {
        _simulateDeposits(bundle);
        _accrueMockYield(bundle);
        _harvestToRewardStream(bundle, shared);
        _simulateClaims(bundle);
        _simulateWithdraws(bundle);
    }

    function _simulateDeposits(VaultBundle memory bundle) internal {
        MockERC20 asset = MockERC20(bundle.asset);
        ErnVaultV2 vault = ErnVaultV2(bundle.vault);

        vm.startBroadcast();
        // Mint above deposit amounts so wallets keep spare asset for manual deposits.
        asset.mint(DEPLOYER, 200_000e6);
        asset.mint(USER_A, 100_000e6);
        asset.mint(USER_B, 50_000e6);
        vm.stopBroadcast();

        vm.startBroadcast(DEPLOYER_PK);
        asset.approve(address(vault), 100_000e6);
        vault.deposit(100_000e6, DEPLOYER);
        vm.stopBroadcast();

        vm.startBroadcast(USER_A_PK);
        asset.approve(address(vault), 50_000e6);
        vault.deposit(50_000e6, USER_A);
        vm.stopBroadcast();

        vm.startBroadcast(USER_B_PK);
        asset.approve(address(vault), 25_000e6);
        vault.deposit(25_000e6, USER_B);
        vm.stopBroadcast();
    }

    function _accrueMockYield(VaultBundle memory bundle) internal {
        ErnVaultV2 vault = ErnVaultV2(bundle.vault);
        address[] memory provs = vault.getProviders();
        vm.startBroadcast();
        MockProvider(provs[0]).simulateYield(SIMULATED_HARVEST_YIELD);
        vm.stopBroadcast();
    }

    function _harvestToRewardStream(VaultBundle memory bundle, SharedContracts memory shared) internal {
        ErnVaultV2 vault = ErnVaultV2(bundle.vault);
        address[] memory provs = vault.getProviders();
        address[] memory harvestTargets = new address[](1);
        harvestTargets[0] = provs[0];

        vm.startBroadcast(DEPLOYER_PK);
        // minRate must match mocked swap: rewardWei >= yield * minRate / 1e18 (1% headroom below configured rate).
        uint256 minRate = (MOCK_SWAP_STABLE_TO_WBTC_RATE * 99) / 100;
        vault.harvest(harvestTargets, minRate, shared.router, "");
        vm.stopBroadcast();
    }

    function _simulateClaims(VaultBundle memory bundle) internal {
        ErnVaultV2 vault = ErnVaultV2(bundle.vault);

        // Forge simulation sees earned()==0 (no vm.warp), so it estimates ~30k gas
        // for the no-op path. On-chain the anvil_setBlockTimestampInterval creates
        // real time gaps, so earned()>0 and safeTransfer runs (~132k gas).
        // Explicit {gas: 300_000} bypasses the bad estimate.

        vm.startBroadcast(USER_A_PK);
        vault.claimRewards{gas: 300_000}();
        vm.stopBroadcast();

        vm.startBroadcast(USER_B_PK);
        vault.claimRewards{gas: 300_000}();
        vm.stopBroadcast();

        vm.startBroadcast(DEPLOYER_PK);
        vault.claimRewards{gas: 300_000}();
        vm.stopBroadcast();
    }

    function _simulateWithdraws(VaultBundle memory bundle) internal {
        ErnVaultV2 vault = ErnVaultV2(bundle.vault);

        // Multi-provider _pullFromProviders can exceed Forge's gas estimate (~200k);
        // explicit limit avoids OOG on broadcast (same idea as claimRewards above).
        vm.startBroadcast(DEPLOYER_PK);
        vault.withdraw{gas: 500_000}(25_000e6, DEPLOYER, DEPLOYER);
        vm.stopBroadcast();

        vm.startBroadcast(USER_A_PK);
        vault.withdraw{gas: 500_000}(20_000e6, USER_A, USER_A);
        vm.stopBroadcast();

        vm.startBroadcast(USER_B_PK);
        vault.withdraw{gas: 500_000}(10_000e6, USER_B, USER_B);
        vm.stopBroadcast();
    }

    // ========== SUMMARY ==========

    function logSummary(SharedContracts memory shared, VaultBundle memory usdc, VaultBundle memory usdt) internal view {
        console.log("");
        console.log("============================================================");
        console.log(" V2 Dev.s.sol: deployed and simulated (local chain only)");
        console.log("============================================================");
        console.log("");
        console.log("--- Shared contracts ---");
        console.log("TimelockController:", shared.timelock);
        console.log("MockERC20 WBTC:", shared.wbtc);
        console.log("MockSwapRouter:", shared.router);
        console.log("");
        _logVault("USDC Vault", usdc);
        _logVault("USDT Vault", usdt);
        console.log("--- Simulation per vault ---");
        console.log("Deposits: deployer 100k, USER_A 50k, USER_B 25k");
        console.log("Mints 2x deposit each so wallets keep 100k/50k/25k asset after those deposits");
        console.log(
            "Mock yield ~420 USDC -> WBTC at ~$100k/BTC mock rate; harvest + time gap; claimRewards order: A, B, deployer"
        );
        console.log("Withdraws (assets): deployer 25k, USER_A 20k, USER_B 10k");
        console.log("");
        console.log("Chain id:", block.chainid);
        console.log("");
        console.log("NOTE: Block timestamp interval is set to 1 hour. Reset with:");
        console.log("  cast rpc anvil_removeBlockTimestampInterval --rpc-url http://localhost:8545");
        console.log("");
        console.log("--- Vite env (apps/platform/.env.local) ---");
        console.log("First deployed contract on Anvil is WBTC mock, not USDC - use these lines:");
        console.log("VITE_WBTC_ADDRESS=", shared.wbtc);
        console.log("VITE_USDC_ADDRESS=", usdc.asset);
        console.log("VITE_USDT_ADDRESS=", usdt.asset);
        console.log("VITE_ERN_USDC_ADDRESS=", usdc.vault);
        console.log("VITE_ERN_USDT_ADDRESS=", usdt.vault);
        console.log("============================================================");
    }

    function _logVault(string memory label, VaultBundle memory v) internal pure {
        console.log("---", label, "---");
        console.log("ErnVaultV2 proxy:", v.vault);
        console.log("ErnVaultV2 implementation:", v.vaultImplementation);
        console.log("Asset:", v.asset);
        console.log("MockProvider #0:", v.providers[0]);
        console.log("MockProvider #1 (paused):", v.providers[1]);
        console.log("HodlProvider #2:", v.providers[2]);
        console.log("");
    }
}
