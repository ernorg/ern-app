// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {BaseTest} from "../Base.t.sol";

/// @title HalmosVault
/// @notice Symbolic verification of vault-level emergency features.
/// @dev Proves access control and allocation invariants for ALL possible callers/states.
contract HalmosVault is BaseTest {
    bytes32 internal adminRole;
    address internal hodl;

    function _defaultRatios() internal pure returns (uint256[] memory ratios) {
        ratios = new uint256[](2);
        ratios[0] = 6000;
        ratios[1] = 4000;
    }

    function setUp() public override {
        super.setUp();
        adminRole = vault.DEFAULT_ADMIN_ROLE();
        address[] memory providers = vault.getProviders();
        hodl = providers[providers.length - 1];
    }

    // ========== EMERGENCY ACCESS CONTROL ==========

    /// @notice No address without DEFAULT_ADMIN_ROLE can call pauseProvider.
    function check_onlyAdminCanPause(address caller) public {
        vm.assume(caller != owner);
        vm.assume(caller != address(timelock));

        vm.prank(caller);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, caller, adminRole)
        );
        vault.pauseProvider(address(providerA));
    }

    /// @notice No address without DEFAULT_ADMIN_ROLE can call unpauseProvider.
    function check_onlyAdminCanUnpause(address caller) public {
        // First pause providerA so unpause is valid
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.assume(caller != owner);
        vm.assume(caller != address(timelock));

        vm.prank(caller);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, caller, adminRole)
        );
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }

    /// @notice No address without DEFAULT_ADMIN_ROLE can call emergencyExitProvider.
    function check_onlyAdminCanEmergencyExit(address caller) public {
        vm.assume(caller != owner);
        vm.assume(caller != address(timelock));

        vm.prank(caller);
        vm.expectRevert(
            abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, caller, adminRole)
        );
        vault.emergencyExitProvider(address(providerA));
    }

    // ========== PAUSE ALLOCATION INVARIANTS ==========

    /// @notice Pausing a provider sets its target to 0 and conserves the total allocation sum.
    function check_pauseConservesAllocationSum() public {
        uint256 allocA = vault.targetAllocation(address(providerA));
        uint256 allocB = vault.targetAllocation(address(providerB));
        uint256 allocHodl = vault.targetAllocation(hodl);
        uint256 totalBefore = allocA + allocB + allocHodl;

        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        uint256 totalAfter = vault.targetAllocation(address(providerA)) + vault.targetAllocation(address(providerB))
            + vault.targetAllocation(hodl);

        assert(vault.targetAllocation(address(providerA)) == 0);
        assert(vault.targetAllocation(hodl) == allocHodl + allocA);
        assert(totalAfter == totalBefore);
    }

    /// @notice Cannot pause the HodlProvider.
    function check_cannotPauseHodlProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.CannotPauseHodlProvider.selector);
        vault.pauseProvider(hodl);
    }

    /// @notice Cannot emergency-exit the HodlProvider.
    function check_cannotExitHodlProvider() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.CannotExitHodlProvider.selector);
        vault.emergencyExitProvider(hodl);
    }

    /// @notice Unpausing restores Active status but does not restore the original allocation
    ///         (it remains on HodlProvider until manually rebalanced).
    function check_unpauseRestoresActiveStatus() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        uint256 allocBefore = vault.targetAllocation(address(providerA)) + vault.targetAllocation(address(providerB))
            + vault.targetAllocation(hodl);

        vm.prank(owner);
        vault.unpauseProvider(address(providerA), _defaultRatios());

        assert(vault.providerStatus(address(providerA)) == IErnVaultV2.ProviderStatus.Active);

        uint256 allocAfter = vault.targetAllocation(address(providerA)) + vault.targetAllocation(address(providerB))
            + vault.targetAllocation(hodl);
        assert(allocAfter == allocBefore);
    }

    /// @notice Cannot pause an already-paused provider.
    function check_cannotDoublePause() public {
        vm.prank(owner);
        vault.pauseProvider(address(providerA));

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ProviderAlreadyPaused.selector);
        vault.pauseProvider(address(providerA));
    }

    /// @notice Cannot unpause an active provider.
    function check_cannotUnpauseActive() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ProviderNotPaused.selector);
        vault.unpauseProvider(address(providerA), _defaultRatios());
    }
}
