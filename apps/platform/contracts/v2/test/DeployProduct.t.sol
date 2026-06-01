// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ERC1967Utils} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Utils.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";
import {ERC165Checker} from "@openzeppelin/contracts/utils/introspection/ERC165Checker.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {Provider} from "src/Provider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {SparkProvider} from "src/providers/SparkProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";
import {UniswapV3SwapRouter} from "src/swap/UniswapV3SwapRouter.sol";

/// @title DeployProductTest
/// @notice Tests the deployment flow for a full Vault V2 stack
contract DeployProductTest is Test {
    // ========== DEPLOYMENT PARAMS ==========

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");

    uint256 public constant REWARD_DURATION = 7 days;
    uint16 public constant PROTOCOL_FEE_BPS = 500;
    uint256 public constant TIMELOCK_DELAY = 48 hours;

    // Deployed contracts
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockSwapRouter public swapRouter;
    ErnVaultV2 public implementation;
    ErnVaultV2 public vault;
    TimelockController public timelock;
    address[] public providers;
    uint256[] public allocations;

    function setUp() public {
        vm.warp(1_700_000_000);

        // Deploy tokens and router
        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();

        // ===== Phase 1: Deploy shared infrastructure (DeployInfrastructure.s.sol) =====
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(TIMELOCK_DELAY, proposers, executors, owner);

        // ===== Phase 2: Deploy product (DeployProduct.s.sol) =====
        // 1. Deploy Vault implementation + proxy (uninitialized)
        implementation = new ErnVaultV2();
        vault = ErnVaultV2(address(new ERC1967Proxy(address(implementation), bytes(""))));

        // 2. Deploy Providers with proxy address as vault
        providers = new address[](3);
        providers[0] = address(new MockProvider(address(vault), address(usdc)));
        providers[1] = address(new MockProvider(address(vault), address(usdc)));
        providers[2] = address(new HodlProvider(address(vault), address(usdc)));

        allocations = new uint256[](2);
        allocations[0] = 6000;
        allocations[1] = 4000;

        // 3. Initialize Vault + grant roles
        vm.startPrank(owner);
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
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        // 4. Grant HARVESTER_ROLE
        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vm.stopPrank();
    }

    // ========== PROVIDER-VAULT CROSS-REFERENCES ==========

    function test_providerVaultMatchesProxy() public view {
        for (uint256 i; i < providers.length; ++i) {
            assertEq(
                IProvider(providers[i]).vault(),
                address(vault),
                string.concat("Provider[", vm.toString(i), "] vault mismatch")
            );
        }
    }

    function test_vaultProvidersMatchDeployed() public view {
        address[] memory vaultProviders = vault.getProviders();
        assertEq(vaultProviders.length, providers.length, "provider count mismatch");
        for (uint256 i; i < providers.length; ++i) {
            assertEq(vaultProviders[i], providers[i], string.concat("Provider[", vm.toString(i), "] address mismatch"));
        }
    }

    function test_providerAssetsMatchVaultAsset() public view {
        for (uint256 i; i < providers.length; ++i) {
            assertEq(
                IProvider(providers[i]).asset(),
                vault.asset(),
                string.concat("Provider[", vm.toString(i), "] asset mismatch")
            );
        }
    }

    function test_providersImplementIProvider() public view {
        for (uint256 i; i < providers.length; ++i) {
            assertTrue(
                ERC165Checker.supportsInterface(providers[i], type(IProvider).interfaceId),
                string.concat("Provider[", vm.toString(i), "] missing IProvider")
            );
        }
    }

    // ========== VAULT INITIALIZATION ==========

    function test_vaultAsset() public view {
        assertEq(vault.asset(), address(usdc));
    }

    function test_vaultRewardToken() public view {
        assertEq(vault.rewardToken(), address(wbtc));
    }

    function test_vaultRewardDuration() public view {
        assertEq(vault.rewardDuration(), REWARD_DURATION);
    }

    function test_vaultProtocolFeeBps() public view {
        assertEq(vault.protocolFeeBps(), PROTOCOL_FEE_BPS);
    }

    function test_vaultFeeRecipient() public view {
        assertEq(vault.feeRecipient(), owner);
    }

    function test_vaultSwapRouterApproved() public view {
        assertTrue(vault.isApprovedRouter(address(swapRouter)));
    }

    // ========== ALLOCATIONS ==========

    function test_allocationsSumToBpsBase() public view {
        address[] memory vaultProviders = vault.getProviders();
        uint256 total;
        for (uint256 i; i < vaultProviders.length; ++i) {
            total += vault.targetAllocation(vaultProviders[i]);
        }
        assertEq(total, vault.BPS_BASE());
    }

    function test_allocationsMatchConfig() public view {
        address[] memory vaultProviders = vault.getProviders();
        for (uint256 i; i < allocations.length; ++i) {
            assertEq(
                vault.targetAllocation(vaultProviders[i]),
                allocations[i],
                string.concat("Allocation[", vm.toString(i), "] mismatch")
            );
        }
        // Auto-appended HodlProvider has 0% allocation
        assertEq(vault.targetAllocation(vaultProviders[vaultProviders.length - 1]), 0, "HodlProvider should be 0%");
    }

    // ========== ROLES ==========

    function test_ownerHasAdminRole() public view {
        assertTrue(vault.hasRole(vault.DEFAULT_ADMIN_ROLE(), owner));
    }

    function test_timelockHasGovernanceRole() public view {
        assertTrue(vault.hasRole(vault.GOVERNANCE_ROLE(), address(timelock)));
    }

    function test_governanceRoleIsSelfAdministered() public view {
        assertEq(vault.getRoleAdmin(vault.GOVERNANCE_ROLE()), vault.GOVERNANCE_ROLE());
    }

    function test_harvesterHasHarvesterRole() public view {
        assertTrue(vault.hasRole(vault.HARVESTER_ROLE(), harvester));
    }

    function test_governanceTimelockStored() public view {
        assertEq(vault.governanceTimelock(), address(timelock));
    }

    // ========== TIMELOCK ==========

    function test_timelockDelay() public view {
        assertEq(timelock.getMinDelay(), TIMELOCK_DELAY);
    }

    function test_timelockProposerIsOwner() public view {
        assertTrue(timelock.hasRole(timelock.PROPOSER_ROLE(), owner));
    }

    function test_timelockExecutorIsOwner() public view {
        assertTrue(timelock.hasRole(timelock.EXECUTOR_ROLE(), owner));
    }

    // ========== UPGRADE AUTHORITY ==========

    function test_onlyGovernanceCanUpgrade() public {
        ErnVaultV2 newImpl = new ErnVaultV2();
        // Non-governance cannot upgrade
        vm.prank(owner);
        vm.expectRevert();
        vault.upgradeToAndCall(address(newImpl), bytes(""));
    }

    // ========== PROXY IMPLEMENTATION ==========

    function test_proxyImplementationSet() public view {
        bytes32 implSlot = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);
        bytes32 implAddr = vm.load(address(vault), implSlot);
        assertEq(address(uint160(uint256(implAddr))), address(implementation));
    }

    // ========== CANNOT REINITIALIZE ==========

    function test_cannotReinitialize() public {
        vm.expectRevert();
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
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    // ========== FUNCTIONAL SMOKE TEST ==========

    function test_depositAfterDeployment() public {
        address alice = makeAddr("alice");
        usdc.mint(alice, 10_000e6);

        vm.startPrank(alice);
        usdc.approve(address(vault), type(uint256).max);
        uint256 shares = vault.deposit(1_000e6, alice);
        vm.stopPrank();

        assertGt(shares, 0, "should receive shares");
        assertEq(vault.totalAssets(), 1_000e6, "total assets should match deposit");
    }

    function test_depositDistributionMatchesAllocation() public {
        address alice = makeAddr("alice");
        usdc.mint(alice, 10_000e6);

        vm.startPrank(alice);
        usdc.approve(address(vault), type(uint256).max);
        vault.deposit(10_000e6, alice);
        vm.stopPrank();

        // 60/40 split
        assertEq(IProvider(providers[0]).totalDeposited(), 6_000e6, "provider A should have 60%");
        assertEq(IProvider(providers[1]).totalDeposited(), 4_000e6, "provider B should have 40%");
    }

    // ========== DEPLOYER != OWNER (regression for DeployProduct.s.sol fix) ==========

    function test_deployerDifferentFromOwner() public {
        address deployer = makeAddr("deployer");
        address configOwner = makeAddr("configOwner");

        // Deployer deploys everything
        vm.startPrank(deployer);

        ErnVaultV2 impl2 = new ErnVaultV2();
        ErnVaultV2 vault2 = ErnVaultV2(address(new ERC1967Proxy(address(impl2), bytes(""))));

        address[] memory provs = new address[](3);
        provs[0] = address(new MockProvider(address(vault2), address(usdc)));
        provs[1] = address(new MockProvider(address(vault2), address(usdc)));
        provs[2] = address(new HodlProvider(address(vault2), address(usdc)));

        uint256[] memory allocs = new uint256[](2);
        allocs[0] = 6000;
        allocs[1] = 4000;

        // Initialize with deployer as temporary admin (matches DeployProduct.s.sol flow)
        vault2.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            provs,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            deployer, // feeRecipient
            deployer, // temporary admin (deployer)
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        // Deployer can grant roles because they have DEFAULT_ADMIN_ROLE
        vault2.grantRole(vault2.HARVESTER_ROLE(), harvester);

        // Transfer admin to actual owner and renounce
        vault2.grantRole(vault2.DEFAULT_ADMIN_ROLE(), configOwner);
        vault2.renounceRole(vault2.DEFAULT_ADMIN_ROLE(), deployer);
        vm.stopPrank();

        // Verify: configOwner has admin, deployer does not
        assertTrue(vault2.hasRole(vault2.DEFAULT_ADMIN_ROLE(), configOwner), "configOwner should have admin");
        assertFalse(vault2.hasRole(vault2.DEFAULT_ADMIN_ROLE(), deployer), "deployer should not have admin");
        assertTrue(vault2.hasRole(vault2.HARVESTER_ROLE(), harvester), "harvester should have role");
    }
}
