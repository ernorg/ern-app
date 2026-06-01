// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {StdCheats} from "forge-std/StdCheats.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {console} from "forge-std/console.sol";

import {Shared} from "./Shared.sol";
import {Ern} from "../src/Ern.sol";
import {RewardsDistributor} from "../src/RewardsDistributor.sol";

import {MockDex} from "../test/mocks/MockDex.sol";
import {MockUSDC} from "../test/mocks/MockUSDC.sol";
import {MockUSDT} from "../test/mocks/MockUSDT.sol";
import {MockWBTC} from "../test/mocks/MockWBTC.sol";
import {MockAavePool, MockAToken} from "../test/mocks/MockAavePool.sol";
import {MockAaveAddressesProvider} from "../test/mocks/MockAaveAddressesProvider.sol";
import {Accounts} from "../test/utils/Accounts.sol";
import {MockChainlinkOracle} from "../test/mocks/MockChainlinkOracle.sol";
import {Multicall3} from "../test/Multicall3.sol";

contract Dev is Shared, StdCheats {
    // =========================================================================
    // Anvil Accounts
    // =========================================================================

    // Anvil account 0 - main dev wallet
    uint256 constant MAIN_DEV_WALLET_PK = 0xac0974bec39a17e36ba4a6b4d238ff944bacb478cbed5efcae784d7bf4f2ff80;
    address constant MAIN_DEV_WALLET = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;

    // Anvil account 9 - used as harvester
    uint256 constant HARVESTER_PK = 0x2a871d0798f97d79848a013d4936a73bf4cc922c825d33c1cf7073dff6d409c6;
    address constant HARVESTER = 0xa0Ee7A142d267C1f36714E4a8F75612F20a79720;

    // =========================================================================
    // Funding Amounts
    // =========================================================================

    uint256 constant INITIAL_BALANCE_PER_USER = 100_000e6; // 100k USDC/USDT per user
    uint256 constant MAIN_DEV_WALLET_TOKENS = 10_000_000e6; // 10M USDC/USDT
    uint256 constant MAIN_DEV_WALLET_ETH = 10_000 ether; // 10k ETH
    uint256 constant MAIN_DEV_WALLET_WBTC = 10e8; // 10 WBTC

    // =========================================================================
    // Liquidity Amounts
    // =========================================================================

    uint256 constant DEX_USDC_LIQUIDITY = 10_000_000e6; // 10M USDC
    uint256 constant DEX_USDT_LIQUIDITY = 10_000_000e6; // 10M USDT
    uint256 constant DEX_WBTC_LIQUIDITY = 250e8; // 250 WBTC

    uint256 constant AAVE_USDC_LIQUIDITY = 10_000_000e6; // 10M USDC
    uint256 constant AAVE_USDT_LIQUIDITY = 10_000_000e6; // 10M USDT

    // =========================================================================
    // Exchange Rates
    // =========================================================================

    // 1 USDC/USDT = 0.0000085 WBTC (~$120k BTC price)
    uint256 constant STABLECOIN_TO_WBTC_RATE = 8_500_000_000_000;

    // =========================================================================
    // Structs
    // =========================================================================

    struct Mocks {
        MockDex dex;
        MockAaveAddressesProvider aaveAddresses;
        MockAavePool aavePool;
        MockAToken aUSDC;
        MockAToken aUSDT;
    }

    // =========================================================================
    // Entry Point
    // =========================================================================

    function run() public {
        Accounts anvilAccounts = new Accounts();

        (Contracts memory contracts, Mocks memory mocks) = deploy();
        fundAccounts(anvilAccounts, contracts);
        simulateUsdcActivity(contracts, mocks, anvilAccounts);
        simulateUsdtActivity(contracts, mocks, anvilAccounts);
        setupClaimableWbtcForMainWallet(contracts, mocks);
        setupPendingYieldForHarvest(contracts, mocks);
        simulateRewardsDistribution(contracts, anvilAccounts);
        logSummary(contracts);
    }

    // =========================================================================
    // Deployment
    // =========================================================================

    function deploy() internal returns (Contracts memory contracts, Mocks memory mocks) {
        vm.startBroadcast();

        // Deploy mock tokens
        contracts.usdc = address(new MockUSDC());
        contracts.usdt = address(new MockUSDT());
        contracts.wbtc = address(new MockWBTC());

        // Deploy mock Aave
        mocks.aUSDC = new MockAToken("Aave USDC", "aUSDC");
        mocks.aUSDT = new MockAToken("Aave USDT", "aUSDT");
        mocks.aavePool = new MockAavePool();
        mocks.aaveAddresses = new MockAaveAddressesProvider();
        mocks.aaveAddresses.setPool(address(mocks.aavePool));
        mocks.aavePool.setAToken(contracts.usdc, address(mocks.aUSDC));
        mocks.aavePool.setAToken(contracts.usdt, address(mocks.aUSDT));

        // Deploy mock DEX with exchange rates
        mocks.dex = new MockDex();
        mocks.dex.setBidirectionalRate(contracts.usdc, contracts.wbtc, STABLECOIN_TO_WBTC_RATE);
        mocks.dex.setBidirectionalRate(contracts.usdt, contracts.wbtc, STABLECOIN_TO_WBTC_RATE);

        // Deploy oracles
        contracts.oracleUSDC = address(new MockChainlinkOracle(int256(1e8 - 1)));
        contracts.oracleUSDT = address(new MockChainlinkOracle(int256(1e8 - 2)));
        contracts.oracleWBTC = address(new MockChainlinkOracle(int256(112_754e8)));

        // Deploy multicall
        contracts.multicall = address(new Multicall3());

        // Seed DEX liquidity
        MockWBTC(contracts.wbtc).mint(address(mocks.dex), DEX_WBTC_LIQUIDITY);
        MockUSDC(contracts.usdc).mint(address(mocks.dex), DEX_USDC_LIQUIDITY);
        MockUSDT(contracts.usdt).mint(address(mocks.dex), DEX_USDT_LIQUIDITY);

        // Seed Aave liquidity
        MockUSDC(contracts.usdc).mint(address(mocks.aavePool), AAVE_USDC_LIQUIDITY);
        MockUSDT(contracts.usdt).mint(address(mocks.aavePool), AAVE_USDT_LIQUIDITY);

        // Deploy Ern vaults
        contracts.ernUSDC = new Ern(
            ERC20(contracts.usdc),
            ERC20(contracts.wbtc),
            mocks.aaveAddresses,
            mocks.dex
        );
        contracts.ernUSDT = new Ern(
            ERC20(contracts.usdt),
            ERC20(contracts.wbtc),
            mocks.aaveAddresses,
            mocks.dex
        );

        contracts.rewardsDistributor = new RewardsDistributor(MAIN_DEV_WALLET);

        // Configure vaults for dev environment
        contracts.ernUSDC.addHarvester(HARVESTER);
        contracts.ernUSDT.addHarvester(HARVESTER);
        contracts.ernUSDC.setHarvestTimePeriod(1 hours);
        contracts.ernUSDT.setHarvestTimePeriod(1 hours);

        vm.stopBroadcast();
    }

    // =========================================================================
    // Account Funding
    // =========================================================================

    function fundAccounts(Accounts accounts, Contracts memory contracts) internal {
        // Fund all anvil accounts
        vm.startBroadcast();
        for (uint256 i = 0; i < accounts.getAccountsCount(); i++) {
            address account = vm.addr(uint256(accounts.accountsPks(i)));
            MockUSDC(contracts.usdc).mint(account, INITIAL_BALANCE_PER_USER);
            MockUSDT(contracts.usdt).mint(account, INITIAL_BALANCE_PER_USER);
        }
        vm.stopBroadcast();

        // Fund main dev wallet with extra tokens
        vm.startBroadcast();
        MockUSDC(contracts.usdc).mint(MAIN_DEV_WALLET, MAIN_DEV_WALLET_TOKENS);
        MockUSDT(contracts.usdt).mint(MAIN_DEV_WALLET, MAIN_DEV_WALLET_TOKENS);
        MockWBTC(contracts.wbtc).mint(MAIN_DEV_WALLET, MAIN_DEV_WALLET_WBTC);
        vm.stopBroadcast();

        vm.deal(MAIN_DEV_WALLET, MAIN_DEV_WALLET_ETH);
    }

    // =========================================================================
    // USDC Vault Activity Simulation
    // =========================================================================

    function simulateUsdcActivity(
        Contracts memory contracts,
        Mocks memory mocks,
        Accounts accounts
    ) internal {
        // Initial deposits from multiple users
        _deposit(accounts.accountsPks(0), contracts.usdc, contracts.ernUSDC, 50_000e6);
        _deposit(accounts.accountsPks(1), contracts.usdc, contracts.ernUSDC, 30_000e6);
        _deposit(accounts.accountsPks(2), contracts.usdc, contracts.ernUSDC, 20_000e6);
        _deposit(accounts.accountsPks(3), contracts.usdc, contracts.ernUSDC, 25_000e6);

        // First harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDC, contracts.ernUSDC, 50_000e6);
        _claim(accounts.accountsPks(0), contracts.ernUSDC);
        _claim(accounts.accountsPks(1), contracts.ernUSDC);

        // Second harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDC, contracts.ernUSDC, 30_000e6);
        _claim(accounts.accountsPks(2), contracts.ernUSDC);
        _claim(accounts.accountsPks(3), contracts.ernUSDC);

        // Third harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDC, contracts.ernUSDC, 20_000e6);
        _claim(accounts.accountsPks(0), contracts.ernUSDC);
        _claim(accounts.accountsPks(1), contracts.ernUSDC);
    }

    // =========================================================================
    // USDT Vault Activity Simulation
    // =========================================================================

    function simulateUsdtActivity(
        Contracts memory contracts,
        Mocks memory mocks,
        Accounts accounts
    ) internal {
        // Initial deposits from multiple users
        _deposit(accounts.accountsPks(0), contracts.usdt, contracts.ernUSDT, 45_000e6);
        _deposit(accounts.accountsPks(1), contracts.usdt, contracts.ernUSDT, 35_000e6);
        _deposit(accounts.accountsPks(2), contracts.usdt, contracts.ernUSDT, 15_000e6);
        _deposit(accounts.accountsPks(3), contracts.usdt, contracts.ernUSDT, 20_000e6);

        // First harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDT, contracts.ernUSDT, 40_000e6);
        _claim(accounts.accountsPks(0), contracts.ernUSDT);
        _claim(accounts.accountsPks(1), contracts.ernUSDT);

        // Second harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDT, contracts.ernUSDT, 25_000e6);
        _claim(accounts.accountsPks(2), contracts.ernUSDT);
        _claim(accounts.accountsPks(3), contracts.ernUSDT);

        // Third harvest cycle
        _simulateYieldAndHarvest(mocks, mocks.aUSDT, contracts.ernUSDT, 15_000e6);
        _claim(accounts.accountsPks(0), contracts.ernUSDT);
        _claim(accounts.accountsPks(1), contracts.ernUSDT);
    }

    // =========================================================================
    // Main Dev Wallet Setup
    // =========================================================================

    function setupClaimableWbtcForMainWallet(Contracts memory contracts, Mocks memory mocks) internal {
        // Deposit large amounts from main dev wallet
        vm.startBroadcast(MAIN_DEV_WALLET_PK);
        MockUSDC(contracts.usdc).approve(address(contracts.ernUSDC), 1_000_000e6);
        contracts.ernUSDC.deposit(1_000_000e6);
        MockUSDT(contracts.usdt).approve(address(contracts.ernUSDT), 1_000_000e6);
        contracts.ernUSDT.deposit(1_000_000e6);
        vm.stopBroadcast();

        // Simulate large yield and harvest (don't claim so it remains claimable)
        _simulateYieldAndHarvest(mocks, mocks.aUSDC, contracts.ernUSDC, 500_000e6);
        _simulateYieldAndHarvest(mocks, mocks.aUSDT, contracts.ernUSDT, 500_000e6);
    }

    function setupPendingYieldForHarvest(Contracts memory contracts, Mocks memory mocks) internal {
        // Simulate pending yield for the harvest job to pick up
        // This runs AFTER all harvests so yield remains available
        vm.startBroadcast();
        mocks.aavePool.simulateYield(address(mocks.aUSDC), address(contracts.ernUSDC), 10_000e6);
        mocks.aavePool.simulateYield(address(mocks.aUSDT), address(contracts.ernUSDT), 8_000e6);
        vm.stopBroadcast();
    }

    function simulateRewardsDistribution(Contracts memory contracts, Accounts accounts) internal {
        address userA = vm.addr(uint256(accounts.accountsPks(0)));
        address userB = vm.addr(uint256(accounts.accountsPks(5)));
        address userC = vm.addr(uint256(accounts.accountsPks(6)));

        vm.startBroadcast(MAIN_DEV_WALLET_PK);
        contracts.rewardsDistributor.grantRole(
            contracts.rewardsDistributor.DISTRIBUTOR_ROLE(),
            MAIN_DEV_WALLET
        );
        ERC20(contracts.wbtc).approve(address(contracts.rewardsDistributor), 5e8);

        RewardsDistributor.Allocation[] memory firstBatch = new RewardsDistributor.Allocation[](3);
        firstBatch[0] = RewardsDistributor.Allocation({user: userA, amount: 1e8});
        firstBatch[1] = RewardsDistributor.Allocation({user: userB, amount: 2e8});
        firstBatch[2] = RewardsDistributor.Allocation({user: userC, amount: 5e7});
        contracts.rewardsDistributor.addAllocations(contracts.wbtc, firstBatch);

        RewardsDistributor.Allocation[] memory secondBatch = new RewardsDistributor.Allocation[](2);
        secondBatch[0] = RewardsDistributor.Allocation({user: userA, amount: 25e6});
        secondBatch[1] = RewardsDistributor.Allocation({user: userB, amount: 10e6});
        contracts.rewardsDistributor.addAllocations(contracts.wbtc, secondBatch);

        address[] memory claimForUsers = new address[](1);
        claimForUsers[0] = userC;
        contracts.rewardsDistributor.claimFor(contracts.wbtc, claimForUsers);
        vm.stopBroadcast();

        vm.startBroadcast(uint256(accounts.accountsPks(0)));
        contracts.rewardsDistributor.claim(contracts.wbtc);
        vm.stopBroadcast();

        vm.startBroadcast(uint256(accounts.accountsPks(5)));
        contracts.rewardsDistributor.claim(contracts.wbtc);
        vm.stopBroadcast();

        vm.startBroadcast(MAIN_DEV_WALLET_PK);
        RewardsDistributor.Allocation[] memory finalBatch = new RewardsDistributor.Allocation[](2);
        finalBatch[0] = RewardsDistributor.Allocation({user: userA, amount: 7e7});
        finalBatch[1] = RewardsDistributor.Allocation({user: userB, amount: 4e7});
        contracts.rewardsDistributor.addAllocations(contracts.wbtc, finalBatch);
        vm.stopBroadcast();
    }

    function logSummary(Contracts memory contracts) internal view {
        console.log("=== Dev Script Summary ===");
        console.log("Contracts:");
        console.log("  ernUSDC:", address(contracts.ernUSDC));
        console.log("  ernUSDT:", address(contracts.ernUSDT));
        console.log("  rewardsDistributor:", address(contracts.rewardsDistributor));
        console.log("  USDC:", contracts.usdc);
        console.log("  USDT:", contracts.usdt);
        console.log("  WBTC:", contracts.wbtc);
        console.log("  oracleUSDC:", contracts.oracleUSDC);
        console.log("  oracleUSDT:", contracts.oracleUSDT);
        console.log("  oracleWBTC:", contracts.oracleWBTC);
        console.log("  multicall:", contracts.multicall);
        console.log("Operations:");
        console.log("  - Deployed mocks, vaults, and rewards distributor");
        console.log("  - Funded accounts and main dev wallet");
        console.log("  - Simulated USDC/USDT deposits, yield, harvests, and claims");
        console.log("  - Prepared claimable WBTC for main wallet");
        console.log("  - Left pending yield for harvest job");
        console.log("  - Added reward allocations, processed claims, final allocations");
        console.log("=== End Summary ===");
    }

    // =========================================================================
    // Helper Functions
    // =========================================================================

    function _deposit(uint256 userPk, address token, Ern vault, uint256 amount) internal {
        vm.startBroadcast(userPk);
        ERC20(token).approve(address(vault), amount);
        vault.deposit(amount);
        vm.stopBroadcast();
    }

    function _withdraw(uint256 userPk, Ern vault, uint256 amount) internal {
        vm.startBroadcast(userPk);
        vault.withdraw(amount);
        vm.stopBroadcast();
    }

    function _claim(uint256 userPk, Ern vault) internal {
        vm.startBroadcast(userPk);
        vault.claimYield();
        vm.stopBroadcast();
    }

    function _simulateYieldAndHarvest(
        Mocks memory mocks,
        MockAToken aToken,
        Ern vault,
        uint256 yieldAmount
    ) internal {
        vm.startBroadcast();
        mocks.aavePool.simulateYield(address(aToken), address(vault), yieldAmount);
        vm.stopBroadcast();

        vm.startBroadcast(HARVESTER_PK);
        vault.harvest(0);
        vm.stopBroadcast();
    }
}
