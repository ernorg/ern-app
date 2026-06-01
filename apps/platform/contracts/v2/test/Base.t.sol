// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

abstract contract BaseTest is Test {
    ErnVaultV2 public vault;
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockProvider public providerA;
    MockProvider public providerB;
    HodlProvider public hodlProviderContract;
    MockSwapRouter public swapRouter;
    TimelockController public timelock;

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");
    address public alice = makeAddr("alice");
    address public bob = makeAddr("bob");
    address public charlie = makeAddr("charlie");

    uint256 public constant INITIAL_BALANCE = 100_000e6; // 100k USDC
    uint256 public constant REWARD_DURATION = 7 days;
    uint16 public constant PROTOCOL_FEE_BPS = 500; // 5%

    function setUp() public virtual {
        vm.warp(1_700_000_000);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();

        vm.startPrank(owner);

        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);

        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));

        providerA = new MockProvider(address(vault), address(usdc));
        providerB = new MockProvider(address(vault), address(usdc));
        hodlProviderContract = new HodlProvider(address(vault), address(usdc));

        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodlProviderContract);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000; // 60%
        allocations[1] = 4000; // 40%
        // HodlProvider allocation omitted — implicitly 0%

        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 USDC WBTC",
            "ernV2-USDC-WBTC"
        );

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vault.grantRole(vault.ASSET_MANAGER_ROLE(), owner);
        vm.stopPrank();

        // Fund users
        address[3] memory users = [alice, bob, charlie];
        for (uint256 i; i < users.length; ++i) {
            usdc.mint(users[i], INITIAL_BALANCE);
            vm.prank(users[i]);
            usdc.approve(address(vault), type(uint256).max);
        }
    }

    // ========== HELPERS ==========

    function _deposit(address user, uint256 amount) internal returns (uint256 shares) {
        vm.prank(user);
        shares = vault.deposit(amount, user);
    }

    function _depositWithOpts(address user, uint256 amount, bool claimRewards_) internal returns (uint256 shares) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = claimRewards_;
        vm.prank(user);
        shares = vault.depositWithOpts(amount, opts);
    }

    function _depositWithClaim(address user, uint256 amount) internal returns (uint256 shares) {
        shares = _depositWithOpts(user, amount, true);
    }

    function _withdraw(address user, uint256 amount) internal returns (uint256 shares) {
        vm.prank(user);
        shares = vault.withdraw(amount, user, user);
    }

    function _withdrawWithOpts(address user, uint256 amount, bool claimRewards_) internal returns (uint256 shares) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = claimRewards_;
        vm.prank(user);
        shares = vault.withdrawWithOpts(amount, opts);
    }

    function _withdrawWithRatios(address user, uint256 amount, uint256[] memory ratios)
        internal
        returns (uint256 shares)
    {
        IErnVaultV2.Options memory opts;
        opts.providerRatios = ratios;
        vm.prank(user);
        shares = vault.withdrawWithOpts(amount, opts);
    }

    function _redeem(address user, uint256 shares) internal returns (uint256 assets) {
        vm.prank(user);
        assets = vault.redeem(shares, user, user);
    }

    function _redeemWithOpts(address user, uint256 shares, bool claimRewards_) internal returns (uint256 assets) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = claimRewards_;
        vm.prank(user);
        assets = vault.redeemWithOpts(shares, opts);
    }

    /// @dev Simulate a harvest: inject yield into providerA and trigger harvest.
    ///      The MockSwapRouter converts USDC yield to WBTC at its configured rate (default 1:1).
    function _simulateHarvest(uint256 yieldAmount) internal {
        // Simulate yield accruing in providerA's lending protocol
        usdc.mint(address(providerA), yieldAmount);
        providerA.simulateYield(yieldAmount);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function _skipTime(uint256 seconds_) internal {
        vm.warp(block.timestamp + seconds_);
    }
}
