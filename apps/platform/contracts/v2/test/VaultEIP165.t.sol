// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {IHodlProvider} from "src/interfaces/IHodlProvider.sol";
import {Provider} from "src/Provider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

/// @notice A contract that does NOT implement EIP-165 at all
contract NonCompliantProvider {
    function deposit(uint256) external {}
    function withdraw(uint256) external {}
}

/// @notice A contract that implements EIP-165 but returns false for IProvider
contract WrongInterfaceProvider {
    function supportsInterface(bytes4 interfaceId) external pure returns (bool) {
        // Only supports ERC165 itself, not IProvider
        return interfaceId == type(IERC165).interfaceId;
    }
}

contract VaultEIP165Test is Test {
    MockERC20 public usdc;
    MockERC20 public wbtc;
    MockSwapRouter public swapRouter;

    address public owner = makeAddr("owner");

    function setUp() public {
        usdc = new MockERC20("USD Coin", "USDC", 6);
        wbtc = new MockERC20("Wrapped BTC", "WBTC", 8);
        swapRouter = new MockSwapRouter();
    }

    function _deployUninitializedVault() internal returns (ErnVaultV2 vault) {
        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));
    }

    function _deployTimelock() internal returns (TimelockController timelock) {
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);
    }

    function test_initialize_succeedsWithCompliantProviders() public {
        vm.startPrank(owner);

        ErnVaultV2 vault = _deployUninitializedVault();

        MockProvider providerA = new MockProvider(address(vault), address(usdc));
        MockProvider providerB = new MockProvider(address(vault), address(usdc));
        HodlProvider hodl = new HodlProvider(address(vault), address(usdc));

        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodl);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000;
        allocations[1] = 4000;
        TimelockController timelock = _deployTimelock();

        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        assertEq(vault.getProviders().length, 3);
        vm.stopPrank();
    }

    function test_initialize_revertsForNonCompliantProvider() public {
        NonCompliantProvider badProvider = new NonCompliantProvider();

        vm.startPrank(owner);

        ErnVaultV2 vault = _deployUninitializedVault();

        address[] memory providers = new address[](1);
        providers[0] = address(badProvider);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000;
        TimelockController timelock = _deployTimelock();

        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vm.stopPrank();
    }

    function test_initialize_revertsForWrongInterfaceProvider() public {
        WrongInterfaceProvider wrongProvider = new WrongInterfaceProvider();

        vm.startPrank(owner);

        ErnVaultV2 vault = _deployUninitializedVault();

        address[] memory providers = new address[](1);
        providers[0] = address(wrongProvider);

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000;
        TimelockController timelock = _deployTimelock();

        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vm.stopPrank();
    }

    function test_initialize_revertsWhenOneOfManyProvidersNonCompliant() public {
        vm.startPrank(owner);

        ErnVaultV2 vault = _deployUninitializedVault();

        MockProvider goodProvider = new MockProvider(address(vault), address(usdc));
        WrongInterfaceProvider badProvider = new WrongInterfaceProvider();

        address[] memory providers = new address[](2);
        providers[0] = address(goodProvider);
        providers[1] = address(badProvider);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000;
        allocations[1] = 4000;
        TimelockController timelock = _deployTimelock();

        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vm.stopPrank();
    }

    function test_initialize_revertsForEOAProvider() public {
        address eoa = makeAddr("eoa");

        vm.startPrank(owner);

        ErnVaultV2 vault = _deployUninitializedVault();

        address[] memory providers = new address[](1);
        providers[0] = eoa;

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000;
        TimelockController timelock = _deployTimelock();

        // ERC165Checker returns false for EOAs (no code), so InvalidProvider() is thrown
        vm.expectRevert(IErnVaultV2.InvalidProvider.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vm.stopPrank();
    }

    function test_provider_supportsIProviderInterface() public {
        MockProvider provider = new MockProvider(address(this), address(usdc));
        assertTrue(provider.supportsInterface(type(IProvider).interfaceId));
    }

    function test_provider_supportsERC165Interface() public {
        MockProvider provider = new MockProvider(address(this), address(usdc));
        assertTrue(provider.supportsInterface(type(IERC165).interfaceId));
    }

    function test_provider_supportsIRescuableInterface() public {
        MockProvider provider = new MockProvider(address(this), address(usdc));
        assertTrue(provider.supportsInterface(type(IRescuable).interfaceId));
    }

    function test_provider_doesNotSupportRandomInterface() public {
        MockProvider provider = new MockProvider(address(this), address(usdc));
        assertFalse(provider.supportsInterface(bytes4(0xdeadbeef)));
    }
}
