// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

contract VaultFeeSettersTest is BaseTest {
    // ========== setProtocolFeeBps ==========

    function test_setProtocolFeeBps_updatesValue() public {
        vm.prank(owner);
        vault.setProtocolFeeBps(1_000); // 10%
        assertEq(vault.protocolFeeBps(), 1_000);
    }

    function test_setProtocolFeeBps_emitsEvent() public {
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.ProtocolFeeUpdated(500, 1_000);
        vault.setProtocolFeeBps(1_000);
    }

    function test_setProtocolFeeBps_toZero() public {
        vm.prank(owner);
        vault.setProtocolFeeBps(0);
        assertEq(vault.protocolFeeBps(), 0);
    }

    function test_setProtocolFeeBps_toMax() public {
        vm.prank(owner);
        vault.setProtocolFeeBps(2_000); // MAX_PROTOCOL_FEE_BPS
        assertEq(vault.protocolFeeBps(), 2_000);
    }

    function test_setProtocolFeeBps_aboveMax_reverts() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.FeeTooHigh.selector);
        vault.setProtocolFeeBps(2_001);
    }

    function test_setProtocolFeeBps_onlyAdmin() public {
        vm.prank(alice);
        vm.expectRevert();
        vault.setProtocolFeeBps(1_000);
    }

    function test_setProtocolFeeBps_harvesterCannotSet() public {
        vm.prank(harvester);
        vm.expectRevert();
        vault.setProtocolFeeBps(1_000);
    }

    function test_setProtocolFeeBps_affectsNextHarvest() public {
        _deposit(alice, 10_000e6);

        // First harvest with 5% fee
        uint256 ownerWbtcBefore = wbtc.balanceOf(owner);
        _simulateHarvest(1e8);
        uint256 feeAt5Pct = wbtc.balanceOf(owner) - ownerWbtcBefore;
        assertEq(feeAt5Pct, 0.05e8, "5% fee on 1e8");

        // Change fee to 10%
        vm.prank(owner);
        vault.setProtocolFeeBps(1_000);

        // Second harvest should use 10% fee
        _skipTime(1 days);
        ownerWbtcBefore = wbtc.balanceOf(owner);
        _simulateHarvest(1e8);
        uint256 feeAt10Pct = wbtc.balanceOf(owner) - ownerWbtcBefore;
        assertEq(feeAt10Pct, 0.1e8, "10% fee on 1e8");
    }

    function test_setProtocolFeeBps_toZero_noFeeOnHarvest() public {
        _deposit(alice, 10_000e6);

        vm.prank(owner);
        vault.setProtocolFeeBps(0);

        uint256 ownerWbtcBefore = wbtc.balanceOf(owner);
        _simulateHarvest(1e8);
        assertEq(wbtc.balanceOf(owner) - ownerWbtcBefore, 0, "no fee when 0 bps");
    }

    // ========== setFeeRecipient ==========

    function test_setFeeRecipient_updatesValue() public {
        address newRecipient = makeAddr("newRecipient");
        vm.prank(owner);
        vault.setFeeRecipient(newRecipient);
        assertEq(vault.feeRecipient(), newRecipient);
    }

    function test_setFeeRecipient_emitsEvent() public {
        address newRecipient = makeAddr("newRecipient");
        vm.prank(owner);
        vm.expectEmit(true, true, true, true);
        emit IErnVaultV2.FeeRecipientUpdated(owner, newRecipient);
        vault.setFeeRecipient(newRecipient);
    }

    function test_setFeeRecipient_zeroAddress_reverts() public {
        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.ZeroAddress.selector);
        vault.setFeeRecipient(address(0));
    }

    function test_setFeeRecipient_onlyAdmin() public {
        vm.prank(alice);
        vm.expectRevert();
        vault.setFeeRecipient(makeAddr("newRecipient"));
    }

    function test_setFeeRecipient_harvesterCannotSet() public {
        vm.prank(harvester);
        vm.expectRevert();
        vault.setFeeRecipient(makeAddr("newRecipient"));
    }

    function test_setFeeRecipient_affectsNextHarvest() public {
        _deposit(alice, 10_000e6);

        address newRecipient = makeAddr("treasury");
        vm.prank(owner);
        vault.setFeeRecipient(newRecipient);

        _simulateHarvest(1e8);

        // Fee should go to new recipient, not old one
        assertEq(wbtc.balanceOf(newRecipient), 0.05e8, "fee goes to new recipient");
        assertEq(wbtc.balanceOf(owner), 0, "old recipient gets nothing");
    }

    // ========== Combined scenarios ==========

    function test_setFeeAndRecipient_bothChangeApplied() public {
        _deposit(alice, 10_000e6);

        address newRecipient = makeAddr("treasury");
        vm.startPrank(owner);
        vault.setProtocolFeeBps(1_000); // 10%
        vault.setFeeRecipient(newRecipient);
        vm.stopPrank();

        _simulateHarvest(1e8);

        assertEq(wbtc.balanceOf(newRecipient), 0.1e8, "10% fee to new recipient");
    }

    function test_feeSetters_doNotAffectRewardStreaming() public {
        _deposit(alice, 10_000e6);
        _simulateHarvest(1e8); // 5% fee → 0.95e8 streamed

        _skipTime(3.5 days);
        uint256 earnedMidway = vault.earned(alice);

        // Change fee and recipient mid-stream — should not affect current stream
        vm.startPrank(owner);
        vault.setProtocolFeeBps(1_000);
        vault.setFeeRecipient(makeAddr("treasury"));
        vm.stopPrank();

        // Earned should be unchanged (stream is based on already-notified rewards)
        assertEq(vault.earned(alice), earnedMidway, "mid-stream earnings unchanged");

        _skipTime(3.5 days);
        uint256 totalEarned = vault.earned(alice);
        assertApproxEqAbs(totalEarned, 0.95e8, 100, "full period earnings from original harvest");
    }

    // ========== Fuzz tests ==========

    function testFuzz_setProtocolFeeBps_validRange(uint16 feeBps) public {
        feeBps = uint16(bound(uint256(feeBps), 0, 2_000));

        vm.prank(owner);
        vault.setProtocolFeeBps(feeBps);
        assertEq(vault.protocolFeeBps(), feeBps);
    }

    function testFuzz_setProtocolFeeBps_invalidRange(uint16 feeBps) public {
        feeBps = uint16(bound(uint256(feeBps), 2_001, type(uint16).max));

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.FeeTooHigh.selector);
        vault.setProtocolFeeBps(feeBps);
    }
}
