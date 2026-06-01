// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";
import {ErnVaultV2} from "src/ErnVaultV2.sol";

contract VaultUpgradeTest is BaseTest {
    bytes32 private constant IMPLEMENTATION_SLOT = bytes32(uint256(keccak256("eip1967.proxy.implementation")) - 1);

    function _implementationAddress(ErnVaultV2 v) internal view returns (address) {
        return address(uint160(uint256(vm.load(address(v), IMPLEMENTATION_SLOT))));
    }

    function _scheduleAndExecuteUpgrade(ErnVaultV2 newImpl, bytes32 salt) internal {
        bytes memory upgradeData =
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImpl), bytes(""));
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, upgradeData, bytes32(0), salt, minDelay);

        vm.warp(block.timestamp + minDelay);

        vm.prank(owner);
        timelock.execute(address(vault), 0, upgradeData, bytes32(0), salt);
    }

    // ========== TIMELOCK LIFECYCLE ==========

    function test_upgrade_revertsBeforeTimelock() public {
        ErnVaultV2 newImplementation = new ErnVaultV2();
        bytes memory upgradeData =
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImplementation), bytes(""));
        bytes32 salt = keccak256("upgrade-reverts-before-timelock");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, upgradeData, bytes32(0), salt, minDelay);

        vm.warp(block.timestamp + minDelay - 1);

        vm.prank(owner);
        vm.expectRevert();
        timelock.execute(address(vault), 0, upgradeData, bytes32(0), salt);
    }

    function test_upgrade_succeedsAfterTimelock() public {
        address previousImplementation = _implementationAddress(vault);
        ErnVaultV2 newImplementation = new ErnVaultV2();

        _scheduleAndExecuteUpgrade(newImplementation, keccak256("upgrade-succeeds-after-timelock"));

        assertEq(_implementationAddress(vault), address(newImplementation));
        assertNotEq(_implementationAddress(vault), previousImplementation);
    }

    function test_upgrade_cancelPreventsUpgrade() public {
        ErnVaultV2 newImplementation = new ErnVaultV2();
        bytes memory upgradeData =
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImplementation), bytes(""));
        bytes32 salt = keccak256("upgrade-cancel-prevents");
        bytes32 operationId = timelock.hashOperation(address(vault), 0, upgradeData, bytes32(0), salt);
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, upgradeData, bytes32(0), salt, minDelay);

        vm.prank(owner);
        timelock.cancel(operationId);

        vm.warp(block.timestamp + minDelay);

        vm.prank(owner);
        vm.expectRevert();
        timelock.execute(address(vault), 0, upgradeData, bytes32(0), salt);
    }

    // ========== ACCESS CONTROL ==========

    function test_upgrade_directCall_revertsForOwner() public {
        ErnVaultV2 newImplementation = new ErnVaultV2();
        bytes32 role = vault.GOVERNANCE_ROLE();

        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, owner, role));
        vault.upgradeToAndCall(address(newImplementation), bytes(""));
    }

    function test_upgrade_directCall_revertsForRandom() public {
        ErnVaultV2 newImplementation = new ErnVaultV2();
        bytes32 role = vault.GOVERNANCE_ROLE();

        vm.prank(alice);
        vm.expectRevert(abi.encodeWithSelector(IAccessControl.AccessControlUnauthorizedAccount.selector, alice, role));
        vault.upgradeToAndCall(address(newImplementation), bytes(""));
    }

    // ========== STATE PRESERVATION ==========

    function test_upgrade_preservesBalancesAndTotalAssets() public {
        _deposit(alice, 10_000e6);
        _deposit(bob, 20_000e6);

        uint256 aliceSharesBefore = vault.balanceOf(alice);
        uint256 bobSharesBefore = vault.balanceOf(bob);
        uint256 totalSupplyBefore = vault.totalSupply();
        uint256 totalAssetsBefore = vault.totalAssets();

        _scheduleAndExecuteUpgrade(new ErnVaultV2(), keccak256("preserves-balances"));

        assertEq(vault.balanceOf(alice), aliceSharesBefore);
        assertEq(vault.balanceOf(bob), bobSharesBefore);
        assertEq(vault.totalSupply(), totalSupplyBefore);
        assertEq(vault.totalAssets(), totalAssetsBefore);
    }

    function test_upgrade_preservesRewardState() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 3 days);

        // Schedule the upgrade (does not warp yet)
        ErnVaultV2 newImplementation = new ErnVaultV2();
        bytes memory upgradeData =
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImplementation), bytes(""));
        bytes32 salt = keccak256("preserves-rewards");
        uint256 minDelay = timelock.getMinDelay();

        vm.prank(owner);
        timelock.schedule(address(vault), 0, upgradeData, bytes32(0), salt, minDelay);
        vm.warp(block.timestamp + minDelay);

        // Snapshot state right before executing the upgrade
        uint256 earnedBefore = vault.earned(alice);
        uint256 rewardRateBefore = vault.rewardRate();
        uint256 periodFinishBefore = vault.periodFinish();
        assertGt(earnedBefore, 0, "should have accrued rewards");

        vm.prank(owner);
        timelock.execute(address(vault), 0, upgradeData, bytes32(0), salt);

        assertEq(vault.earned(alice), earnedBefore);
        assertEq(vault.rewardRate(), rewardRateBefore);
        assertEq(vault.periodFinish(), periodFinishBefore);
    }

    function test_upgrade_depositAndWithdrawWorkAfter() public {
        _deposit(alice, 10_000e6);

        _scheduleAndExecuteUpgrade(new ErnVaultV2(), keccak256("ops-after-upgrade"));

        // Deposit works
        uint256 shares = _deposit(bob, 5_000e6);
        assertGt(shares, 0);
        assertEq(vault.totalAssets(), 15_000e6);

        // Withdraw works
        _withdraw(alice, 5_000e6);
        assertEq(usdc.balanceOf(alice), INITIAL_BALANCE - 5_000e6);
    }

    function test_upgrade_claimRewardsWorksAfter() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8);
        vm.warp(block.timestamp + 7 days);

        uint256 earnedBefore = vault.earned(alice);

        _scheduleAndExecuteUpgrade(new ErnVaultV2(), keccak256("claim-after-upgrade"));

        uint256 wbtcBefore = wbtc.balanceOf(alice);
        vm.prank(alice);
        vault.claimRewards();

        assertEq(wbtc.balanceOf(alice) - wbtcBefore, earnedBefore);
        assertEq(vault.earned(alice), 0);
    }

    // ========== INITIALIZATION SAFETY ==========

    function test_upgrade_reinitialize_reverts() public {
        _scheduleAndExecuteUpgrade(new ErnVaultV2(), keccak256("reinit-reverts"));

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        vault.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }

    function test_implementation_cannotBeInitialized() public {
        ErnVaultV2 implementation = new ErnVaultV2();

        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(Initializable.InvalidInitialization.selector);
        implementation.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );
    }
}
