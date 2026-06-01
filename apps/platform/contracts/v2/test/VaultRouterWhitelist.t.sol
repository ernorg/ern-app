// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

/// @title VaultRouterWhitelistTest
/// @notice Tests for the approved router whitelist feature (ERN-432) with timelock (ERN-442).
///         approveRouter requires GOVERNANCE_ROLE (48h timelock).
///         revokeRouter requires DEFAULT_ADMIN_ROLE (instant, for emergency response).
contract VaultRouterWhitelistTest is BaseTest {
    MockSwapRouter public routerB;
    uint256 private _approveRouterSaltNonce;

    function setUp() public override {
        super.setUp();

        // Deploy a second swap router
        routerB = new MockSwapRouter();

        // Seed the vault so harvest tests have depositors
        _deposit(alice, 10_000e6);
    }

    // ========== HELPERS ==========

    /// @dev Schedule + wait + execute approveRouter through the timelock
    function _timelockApproveRouter(address router) internal {
        bytes memory data = abi.encodeWithSelector(vault.approveRouter.selector, router);
        bytes32 salt = keccak256(abi.encodePacked("approveRouter", router, _approveRouterSaltNonce++));
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, data, bytes32(0), salt, minDelay);

        vm.warp(block.timestamp + minDelay);

        vm.prank(owner);
        timelock.execute(address(vault), 0, data, bytes32(0), salt);
    }

    // ========== INVARIANT: 48h delay ==========

    function test_timelockDelay_is48Hours() public view {
        assertEq(timelock.getMinDelay(), 48 hours, "approveRouter timelock must be 48h");
    }

    // ========== CONSTRUCTOR ==========

    function test_constructor_approvesInitialRouter() public view {
        assertTrue(vault.isApprovedRouter(address(swapRouter)), "initial router should be approved");
    }

    function test_constructor_noStandingAllowance() public view {
        uint256 allowance = usdc.allowance(address(vault), address(swapRouter));
        assertEq(allowance, 0, "no standing allowance - approve per harvest only");
    }

    // ========== approveRouter (timelocked via GOVERNANCE_ROLE) ==========

    function test_approveRouter_succeedsViaTimelock() public {
        _timelockApproveRouter(address(routerB));

        assertTrue(vault.isApprovedRouter(address(routerB)), "routerB should be approved");
    }

    function test_approveRouter_noStandingAllowance() public {
        _timelockApproveRouter(address(routerB));

        uint256 allowance = usdc.allowance(address(vault), address(routerB));
        assertEq(allowance, 0, "no standing allowance - approve per harvest only");
    }

    function test_approveRouter_emitsEvent() public {
        bytes memory data = abi.encodeWithSelector(vault.approveRouter.selector, address(routerB));
        bytes32 salt = keccak256("approveRouter-emits-event");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, data, bytes32(0), salt, minDelay);
        vm.warp(block.timestamp + minDelay);

        vm.expectEmit(true, false, false, false, address(vault));
        emit IErnVaultV2.RouterApproved(address(routerB));

        vm.prank(owner);
        timelock.execute(address(vault), 0, data, bytes32(0), salt);
    }

    function test_approveRouter_idempotent() public {
        _timelockApproveRouter(address(routerB));
        // Second timelocked approval should not revert
        _timelockApproveRouter(address(routerB));

        assertTrue(vault.isApprovedRouter(address(routerB)));
    }

    function test_approveRouter_revertsOnZeroAddress() public {
        bytes memory data = abi.encodeWithSelector(vault.approveRouter.selector, address(0));
        bytes32 salt = keccak256("approveRouter-zero-address");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, data, bytes32(0), salt, minDelay);
        vm.warp(block.timestamp + minDelay);

        vm.prank(owner);
        vm.expectRevert(); // TimelockController wraps the inner revert
        timelock.execute(address(vault), 0, data, bytes32(0), salt);
    }

    function test_approveRouter_revertsForDirectCallByOwner() public {
        bytes32 govRole = vault.GOVERNANCE_ROLE();
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, owner, govRole)
        );
        vm.prank(owner);
        vault.approveRouter(address(routerB));
    }

    function test_approveRouter_revertsForDirectCallByAlice() public {
        bytes32 govRole = vault.GOVERNANCE_ROLE();
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, govRole)
        );
        vm.prank(alice);
        vault.approveRouter(address(routerB));
    }

    function test_approveRouter_harvesterCannotApprove() public {
        bytes32 govRole = vault.GOVERNANCE_ROLE();
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, harvester, govRole)
        );
        vm.prank(harvester);
        vault.approveRouter(address(routerB));
    }

    function test_approveRouter_revertsBeforeTimelockExpires() public {
        bytes memory data = abi.encodeWithSelector(vault.approveRouter.selector, address(routerB));
        bytes32 salt = keccak256("approveRouter-before-timelock");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, data, bytes32(0), salt, minDelay);

        // Try to execute 1 second before timelock expires
        vm.warp(block.timestamp + minDelay - 1);

        vm.prank(owner);
        vm.expectRevert();
        timelock.execute(address(vault), 0, data, bytes32(0), salt);

        // Router should NOT be approved yet
        assertFalse(vault.isApprovedRouter(address(routerB)), "router must not be approved before timelock");
    }

    function test_approveRouter_cancelPreventsApproval() public {
        bytes memory data = abi.encodeWithSelector(vault.approveRouter.selector, address(routerB));
        bytes32 salt = keccak256("approveRouter-cancel-prevents");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, data, bytes32(0), salt, minDelay);

        bytes32 operationId = timelock.hashOperation(address(vault), 0, data, bytes32(0), salt);
        vm.prank(owner);
        timelock.cancel(operationId);

        vm.warp(block.timestamp + minDelay);

        vm.prank(owner);
        vm.expectRevert();
        timelock.execute(address(vault), 0, data, bytes32(0), salt);

        assertFalse(vault.isApprovedRouter(address(routerB)), "cancelled approval must not take effect");
    }

    // ========== revokeRouter (instant, DEFAULT_ADMIN_ROLE) ==========

    function test_revokeRouter_succeeds() public {
        _timelockApproveRouter(address(routerB));

        vm.prank(owner);
        vault.revokeRouter(address(routerB));

        assertFalse(vault.isApprovedRouter(address(routerB)), "routerB should no longer be approved");
    }

    function test_revokeRouter_noAllowanceRemains() public {
        _timelockApproveRouter(address(routerB));

        vm.prank(owner);
        vault.revokeRouter(address(routerB));

        uint256 allowance = usdc.allowance(address(vault), address(routerB));
        assertEq(allowance, 0, "no allowance after revocation");
    }

    function test_revokeRouter_emitsEvent() public {
        _timelockApproveRouter(address(routerB));

        vm.expectEmit(true, false, false, false, address(vault));
        emit IErnVaultV2.RouterRevoked(address(routerB));

        vm.prank(owner);
        vault.revokeRouter(address(routerB));
    }

    function test_revokeRouter_instantNoTimelockRequired() public {
        _timelockApproveRouter(address(routerB));

        // Owner can revoke immediately — no timelock scheduling needed
        vm.prank(owner);
        vault.revokeRouter(address(routerB));

        assertFalse(vault.isApprovedRouter(address(routerB)));
    }

    function test_revokeRouter_revertsOnNonApprovedRouter() public {
        vm.expectRevert(IErnVaultV2.RouterNotApproved.selector);
        vm.prank(owner);
        vault.revokeRouter(address(routerB));
    }

    function test_revokeRouter_revertsForNonAdmin() public {
        bytes32 adminRole = vault.DEFAULT_ADMIN_ROLE();
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, adminRole)
        );
        vm.prank(alice);
        vault.revokeRouter(address(swapRouter));
    }

    function test_revokeRouter_canRevokeInitialRouter() public {
        vm.prank(owner);
        vault.revokeRouter(address(swapRouter));

        assertFalse(vault.isApprovedRouter(address(swapRouter)), "initial router should be revokable");
    }

    function test_revokeRouter_canReApproveAfterRevoke() public {
        vm.prank(owner);
        vault.revokeRouter(address(swapRouter));

        _timelockApproveRouter(address(swapRouter));

        assertTrue(vault.isApprovedRouter(address(swapRouter)), "re-approved router should work");
    }

    function test_revokeRouter_canInstantlyRevokeTimelockApprovedRouter() public {
        // Approve routerB via timelock, then immediately revoke it
        _timelockApproveRouter(address(routerB));
        assertTrue(vault.isApprovedRouter(address(routerB)));

        // Instant revocation by admin — no timelock needed
        vm.prank(owner);
        vault.revokeRouter(address(routerB));
        assertFalse(vault.isApprovedRouter(address(routerB)));
    }

    // ========== isApprovedRouter ==========

    function test_isApprovedRouter_falseForArbitraryAddress() public {
        assertFalse(vault.isApprovedRouter(makeAddr("random")));
    }

    function test_isApprovedRouter_falseForZeroAddress() public view {
        assertFalse(vault.isApprovedRouter(address(0)));
    }

    // ========== harvest with router selection ==========

    function test_harvest_withApprovedRouter() public {
        _simulateHarvest(100e6);
        // If it doesn't revert, the approved router was accepted
    }

    function test_harvest_withSecondApprovedRouter() public {
        _timelockApproveRouter(address(routerB));

        // Inject yield and harvest using routerB
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        uint256 rewardBefore = wbtc.balanceOf(address(vault));
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(routerB), "");
        uint256 rewardAfter = wbtc.balanceOf(address(vault));

        // Reward tokens arrived - proves routerB actually executed the swap
        assertGt(rewardAfter, rewardBefore, "routerB should produce reward tokens");
    }

    function test_harvest_allowanceResetAfterSwap() public {
        _simulateHarvest(100e6);

        // After harvest, the router should have zero standing allowance
        uint256 allowance = usdc.allowance(address(vault), address(swapRouter));
        assertEq(allowance, 0, "allowance must be zero after harvest");
    }

    function test_harvest_revertsWithUnapprovedRouter() public {
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.expectRevert(IErnVaultV2.RouterNotApproved.selector);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(routerB), "");
    }

    function test_harvest_revertsWithRevokedRouter() public {
        // Approve via timelock then instantly revoke
        _timelockApproveRouter(address(routerB));

        vm.prank(owner);
        vault.revokeRouter(address(routerB));

        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.expectRevert(IErnVaultV2.RouterNotApproved.selector);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(routerB), "");
    }

    function test_harvest_revertsWithZeroAddressRouter() public {
        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.expectRevert(IErnVaultV2.RouterNotApproved.selector);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(0), "");
    }

    // ========== Fuzz ==========

    function testFuzz_approveRouter_anyAddress(address router) public {
        vm.assume(router != address(0));
        // Exclude addresses that already have standing allowances (providers get max approval for deposits)
        vm.assume(router != address(providerA) && router != address(providerB));

        _timelockApproveRouter(router);

        assertTrue(vault.isApprovedRouter(router));
        assertEq(usdc.allowance(address(vault), router), 0, "no standing allowance");
    }

    function testFuzz_revokeRouter_clearsState(address router) public {
        vm.assume(router != address(0));

        _timelockApproveRouter(router);

        vm.prank(owner);
        vault.revokeRouter(router);

        assertFalse(vault.isApprovedRouter(router));
    }

    function testFuzz_harvest_revertsWithUnapprovedRouter(address router) public {
        vm.assume(router != address(swapRouter));
        vm.assume(!vault.isApprovedRouter(router));

        usdc.mint(address(providerA), 100e6);
        providerA.simulateYield(100e6);

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);

        vm.expectRevert(IErnVaultV2.RouterNotApproved.selector);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, router, "");
    }

    // ========== Asymmetry: approve is slow, revoke is fast ==========

    function test_asymmetry_approveRequiresTimelock_revokeIsInstant() public {
        // approveRouter direct call fails (requires GOVERNANCE_ROLE)
        bytes32 govRole = vault.GOVERNANCE_ROLE();
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, owner, govRole)
        );
        vm.prank(owner);
        vault.approveRouter(address(routerB));

        // Approve via timelock succeeds
        _timelockApproveRouter(address(routerB));
        assertTrue(vault.isApprovedRouter(address(routerB)));

        // Revoke is instant (DEFAULT_ADMIN_ROLE)
        vm.prank(owner);
        vault.revokeRouter(address(routerB));
        assertFalse(vault.isApprovedRouter(address(routerB)));
    }

    // ========== getApprovedRouters (ERN-451) ==========

    function test_getApprovedRouters_returnsInitialRouter() public view {
        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 1);
        assertEq(routers[0], address(swapRouter));
    }

    function test_getApprovedRouters_includesNewlyApproved() public {
        _timelockApproveRouter(address(routerB));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 2);
        assertEq(routers[0], address(swapRouter));
        assertEq(routers[1], address(routerB));
    }

    function test_getApprovedRouters_removesRevoked() public {
        _timelockApproveRouter(address(routerB));

        vm.prank(owner);
        vault.revokeRouter(address(swapRouter));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 1);
        // swap-and-pop: routerB moved to index 0
        assertEq(routers[0], address(routerB));
    }

    function test_getApprovedRouters_emptyAfterAllRevoked() public {
        vm.prank(owner);
        vault.revokeRouter(address(swapRouter));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 0);
    }

    function test_getApprovedRouters_reApproveAfterRevoke() public {
        vm.prank(owner);
        vault.revokeRouter(address(swapRouter));

        _timelockApproveRouter(address(swapRouter));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 1);
        assertEq(routers[0], address(swapRouter));
    }

    function test_getApprovedRouters_idempotentApproveDoesNotDuplicate() public {
        _timelockApproveRouter(address(swapRouter)); // already approved

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 1, "idempotent approve must not add duplicate");
    }

    function test_getApprovedRouters_multipleRouters() public {
        MockSwapRouter routerC = new MockSwapRouter();
        MockSwapRouter routerD = new MockSwapRouter();

        _timelockApproveRouter(address(routerB));
        _timelockApproveRouter(address(routerC));
        _timelockApproveRouter(address(routerD));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 4);
    }

    function test_getApprovedRouters_revokeMiddlePreservesOthers() public {
        MockSwapRouter routerC = new MockSwapRouter();
        _timelockApproveRouter(address(routerB));
        _timelockApproveRouter(address(routerC));

        // Revoke the middle one (routerB)
        vm.prank(owner);
        vault.revokeRouter(address(routerB));

        address[] memory routers = vault.getApprovedRouters();
        assertEq(routers.length, 2);
        // swap-and-pop: routerC moved to routerB's old slot
        assertEq(routers[0], address(swapRouter));
        assertEq(routers[1], address(routerC));
    }

    function testFuzz_getApprovedRouters_consistentWithMapping(address router) public {
        vm.assume(router != address(0));

        _timelockApproveRouter(router);

        address[] memory routers = vault.getApprovedRouters();
        bool foundInList;
        for (uint256 i; i < routers.length; i++) {
            if (routers[i] == router) {
                foundInList = true;
                break;
            }
        }
        assertTrue(foundInList, "approved router must appear in getApprovedRouters");
        assertTrue(vault.isApprovedRouter(router), "mapping must agree");
    }

    function testFuzz_getApprovedRouters_revokedNotInList(address router) public {
        vm.assume(router != address(0));

        _timelockApproveRouter(router);
        vm.prank(owner);
        vault.revokeRouter(router);

        address[] memory routers = vault.getApprovedRouters();
        for (uint256 i; i < routers.length; i++) {
            assertTrue(routers[i] != router, "revoked router must not appear in list");
        }
        assertFalse(vault.isApprovedRouter(router), "mapping must agree");
    }
}
