// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {Rescuable} from "src/Rescuable.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";

/// @notice Minimal AccessControl mock to simulate a Vault with an admin
contract MockVault is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

contract ProviderRescueTest is Test {
    MockProvider public provider;
    MockVault public vault;
    MockERC20 public usdc;
    MockERC20 public strayToken;

    address public owner;
    address public alice;
    address public treasury;

    address constant NATIVE_TOKEN = 0xEeeeeEeeeEeEeeEeEeEeeEEEeeeeEeeeeeeeEEeE;

    function setUp() public {
        owner = makeAddr("owner");
        alice = makeAddr("alice");
        treasury = makeAddr("treasury");

        vault = new MockVault(owner);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        strayToken = new MockERC20("Stray Token", "STRAY", 18);
        provider = new MockProvider(address(vault), address(usdc));

        // Give the vault some USDC and approve the provider
        usdc.mint(address(vault), 1_000_000e6);
        vm.prank(address(vault));
        usdc.approve(address(provider), type(uint256).max);
    }

    // ========== rescue (ERC20) ==========

    function test_rescue_transfersFullBalance() public {
        strayToken.mint(address(provider), 500e18);

        vm.prank(owner);
        provider.rescue(address(strayToken), treasury);

        assertEq(strayToken.balanceOf(address(provider)), 0);
        assertEq(strayToken.balanceOf(treasury), 500e18);
    }

    function test_rescue_emitsEvent() public {
        strayToken.mint(address(provider), 500e18);

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit IRescuable.TokenRescued(address(strayToken), treasury, 500e18);
        provider.rescue(address(strayToken), treasury);
    }

    function test_rescue_noOpWhenZeroBalance() public {
        vm.prank(owner);
        provider.rescue(address(strayToken), treasury);

        assertEq(strayToken.balanceOf(treasury), 0);
    }

    function test_rescue_revertsIfNotOwner() public {
        strayToken.mint(address(provider), 500e18);

        vm.prank(alice);
        vm.expectRevert(IRescuable.UnauthorizedRescue.selector);
        provider.rescue(address(strayToken), treasury);
    }

    function test_rescue_revertsForProtectedToken() public {
        usdc.mint(address(provider), 100e6);

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, address(usdc)));
        provider.rescue(address(usdc), treasury);
    }

    function test_rescue_revertsForZeroAddress() public {
        strayToken.mint(address(provider), 500e18);

        vm.prank(owner);
        vm.expectRevert(IRescuable.RescueToZeroAddress.selector);
        provider.rescue(address(strayToken), address(0));
    }

    // ========== rescue (native ETH) ==========

    function test_rescueETH_transfersFullBalance() public {
        vm.deal(address(provider), 1 ether);

        vm.prank(owner);
        provider.rescue(NATIVE_TOKEN, treasury);

        assertEq(address(provider).balance, 0);
        assertEq(treasury.balance, 1 ether);
    }

    function test_rescueETH_emitsEvent() public {
        vm.deal(address(provider), 1 ether);

        vm.prank(owner);
        vm.expectEmit(true, true, false, true);
        emit IRescuable.TokenRescued(NATIVE_TOKEN, treasury, 1 ether);
        provider.rescue(NATIVE_TOKEN, treasury);
    }

    function test_rescueETH_noOpWhenZeroBalance() public {
        vm.prank(owner);
        provider.rescue(NATIVE_TOKEN, treasury);

        assertEq(treasury.balance, 0);
    }

    function test_rescueETH_noOpWhenZeroBalance_withRejecter() public {
        ETHRejecter rejecter = new ETHRejecter();

        // Must not revert — balance is 0 so the low-level call should not be attempted
        vm.prank(owner);
        provider.rescue(NATIVE_TOKEN, address(rejecter));

        assertEq(address(rejecter).balance, 0);
    }

    function test_rescueETH_revertsIfNotOwner() public {
        vm.deal(address(provider), 1 ether);

        vm.prank(alice);
        vm.expectRevert(IRescuable.UnauthorizedRescue.selector);
        provider.rescue(NATIVE_TOKEN, treasury);
    }

    function test_rescueETH_revertsIfTransferFails() public {
        vm.deal(address(provider), 1 ether);

        ETHRejecter rejecter = new ETHRejecter();

        vm.prank(owner);
        vm.expectRevert(IRescuable.RescueFailed.selector);
        provider.rescue(NATIVE_TOKEN, address(rejecter));
    }

    function test_rescueETH_revertsForZeroAddress() public {
        vm.deal(address(provider), 1 ether);

        vm.prank(owner);
        vm.expectRevert(IRescuable.RescueToZeroAddress.selector);
        provider.rescue(NATIVE_TOKEN, address(0));
    }

    // ========== authorization delegation ==========

    function test_rescue_vaultItselfCannotRescue() public {
        strayToken.mint(address(provider), 500e18);

        vm.prank(address(vault));
        vm.expectRevert(IRescuable.UnauthorizedRescue.selector);
        provider.rescue(address(strayToken), treasury);
    }

    // ========== non-AccessControl vault ==========

    function test_rescue_revertsWhenVaultLacksAccessControl() public {
        // Provider with a non-AccessControl contract as vault — raw revert from failed hasRole call
        NonAccessControlVault badVault = new NonAccessControlVault();
        MockProvider badProvider = new MockProvider(address(badVault), address(usdc));

        strayToken.mint(address(badProvider), 100e18);

        vm.prank(address(badVault));
        vm.expectRevert();
        badProvider.rescue(address(strayToken), treasury);
    }

    // ========== fuzz ==========

    function testFuzz_rescue_arbitraryAmounts(uint256 amount) public {
        amount = bound(amount, 1, type(uint128).max);
        strayToken.mint(address(provider), amount);

        vm.prank(owner);
        provider.rescue(address(strayToken), treasury);

        assertEq(strayToken.balanceOf(address(provider)), 0);
        assertEq(strayToken.balanceOf(treasury), amount);
    }

    function testFuzz_rescueETH_arbitraryAmounts(uint256 amount) public {
        amount = bound(amount, 1, 100 ether);
        vm.deal(address(provider), amount);

        vm.prank(owner);
        provider.rescue(NATIVE_TOKEN, treasury);

        assertEq(address(provider).balance, 0);
        assertEq(treasury.balance, amount);
    }
}

/// @notice Contract that does not implement IAccessControl
contract NonAccessControlVault {}

/// @notice Helper contract that rejects ETH transfers
contract ETHRejecter {
    receive() external payable {
        revert("no ETH");
    }
}
