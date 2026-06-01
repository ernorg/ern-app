// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

import {Ern} from "../src/Ern.sol";
import {RewardsDistributor} from "../src/RewardsDistributor.sol";
import {MockUSDC} from "../test/mocks/MockUSDC.sol";
import {MockUSDT} from "../test/mocks/MockUSDT.sol";
import {MockWBTC} from "../test/mocks/MockWBTC.sol";
import {MockAavePool, MockAToken} from "../test/mocks/MockAavePool.sol";
import {MockAaveAddressesProvider} from "../test/mocks/MockAaveAddressesProvider.sol";
import {MockDex} from "../test/mocks/MockDex.sol";
import {MockChainlinkOracle} from "../test/mocks/MockChainlinkOracle.sol";
import {Multicall3} from "../test/Multicall3.sol";

/// @title Minimal deploy for harvest integration tests.
/// @dev Mirrors the Dev.s.sol deploy order so CREATE addresses match
///      CONTRACT_ADDRESSES in AnvilHelper (nonce-dependent).
contract HarvestTestDeploy is Script {
    address constant DEPLOYER = 0xf39Fd6e51aad88F6F4ce6aB8827279cffFb92266;
    address constant HARVESTER = 0xa0Ee7A142d267C1f36714E4a8F75612F20a79720;

    uint256 constant STABLECOIN_TO_WBTC_RATE = 8_500_000_000_000;
    uint256 constant DEX_WBTC_LIQUIDITY = 250e8;
    uint256 constant DEX_USDC_LIQUIDITY = 10_000_000e6;
    uint256 constant DEX_USDT_LIQUIDITY = 10_000_000e6;
    uint256 constant AAVE_USDC_LIQUIDITY = 10_000_000e6;
    uint256 constant AAVE_USDT_LIQUIDITY = 10_000_000e6;
    uint256 constant DEPLOYER_WBTC = 100e8;

    function run() public {
        vm.startBroadcast();

        // Nonces 0-2: tokens
        MockUSDC usdc = new MockUSDC();
        MockUSDT usdt = new MockUSDT();
        MockWBTC wbtc = new MockWBTC();

        // Nonces 3-6: Aave mocks
        MockAToken aUSDC = new MockAToken("Aave USDC", "aUSDC");
        MockAToken aUSDT = new MockAToken("Aave USDT", "aUSDT");
        MockAavePool aavePool = new MockAavePool();
        MockAaveAddressesProvider aaveAddresses = new MockAaveAddressesProvider();

        // Nonces 7-9: Aave config
        aaveAddresses.setPool(address(aavePool));
        aavePool.setAToken(address(usdc), address(aUSDC));
        aavePool.setAToken(address(usdt), address(aUSDT));

        // Nonce 10: DEX
        MockDex dex = new MockDex();

        // Nonces 11-12: DEX config
        dex.setBidirectionalRate(address(usdc), address(wbtc), STABLECOIN_TO_WBTC_RATE);
        dex.setBidirectionalRate(address(usdt), address(wbtc), STABLECOIN_TO_WBTC_RATE);

        // Nonces 13-16: oracles + multicall (match Dev.s.sol nonce sequence)
        new MockChainlinkOracle(int256(1e8 - 1));
        new MockChainlinkOracle(int256(1e8 - 2));
        new MockChainlinkOracle(int256(112_754e8));
        new Multicall3();

        // Nonces 17-21: liquidity seeding
        wbtc.mint(address(dex), DEX_WBTC_LIQUIDITY);
        usdc.mint(address(dex), DEX_USDC_LIQUIDITY);
        usdt.mint(address(dex), DEX_USDT_LIQUIDITY);
        usdc.mint(address(aavePool), AAVE_USDC_LIQUIDITY);
        usdt.mint(address(aavePool), AAVE_USDT_LIQUIDITY);

        // Nonces 22-23: Ern vaults (addresses must match CONTRACT_ADDRESSES)
        Ern ernUSDC = new Ern(ERC20(address(usdc)), ERC20(address(wbtc)), aaveAddresses, dex);
        Ern ernUSDT = new Ern(ERC20(address(usdt)), ERC20(address(wbtc)), aaveAddresses, dex);

        // Nonce 24: RewardsDistributor (must match Dev.s.sol deploy order)
        RewardsDistributor rewardsDistributor = new RewardsDistributor(DEPLOYER);

        ernUSDC.addHarvester(HARVESTER);
        ernUSDT.addHarvester(HARVESTER);
        ernUSDC.setHarvestTimePeriod(1 hours);
        ernUSDT.setHarvestTimePeriod(1 hours);

        // Fund deployer with WBTC and approve RewardsDistributor for allocations
        wbtc.mint(DEPLOYER, DEPLOYER_WBTC);
        ERC20(address(wbtc)).approve(address(rewardsDistributor), type(uint256).max);

        vm.stopBroadcast();
    }
}
