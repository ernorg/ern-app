// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @notice Minimal vault mock that provides AccessControl
///         for testing Provider role checks (claimMerkl, claimRewards).
contract MockAccessControlVault is AccessControl {
    bytes32 public constant HARVESTER_ROLE = keccak256("HARVESTER_ROLE");

    constructor(address admin) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
    }

    function grantHarvester(address account) external {
        grantRole(HARVESTER_ROLE, account);
    }
}
