// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.25;

import {Script} from "forge-std/Script.sol";
import {console} from "forge-std/console.sol";
import {ERC165Checker} from "@openzeppelin/contracts/utils/introspection/ERC165Checker.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";

/// @title VerifyContracts
/// @notice Post-deployment verification of an already-deployed Vault V2 stack.
///         Checks all invariants, roles, and cross-references between contracts.
///
/// Usage:
///   forge script VerifyContracts --rpc-url <rpc> \
///     --sig "run(address)" <vault-proxy-address>
contract VerifyContracts is Script {
    function run(address vaultProxy) public view {
        require(vaultProxy != address(0), "verify: zero vault proxy");
        require(vaultProxy.code.length > 0, "verify: vault proxy is not a contract");
        ErnVaultV2 vault = ErnVaultV2(vaultProxy);

        console.log("=== Verifying Vault V2 Stack ===");
        console.log("  Vault proxy:", vaultProxy);

        _verifyVaultBasics(vault);
        _verifyProviders(vault);
        _verifyRoles(vault);
        _verifyAllocations(vault);

        console.log("=== All verifications passed ===");
    }

    function _verifyVaultBasics(ErnVaultV2 vault) internal view {
        address underlying = vault.asset();
        address reward = vault.rewardToken();
        uint256 duration = vault.rewardDuration();
        uint256 fee = vault.protocolFeeBps();
        address feeRecip = vault.feeRecipient();

        require(underlying != address(0), "verify: zero asset");
        require(reward != address(0), "verify: zero rewardToken");
        require(duration > 0, "verify: zero rewardDuration");
        require(fee <= vault.MAX_PROTOCOL_FEE_BPS(), "verify: fee exceeds max");
        require(feeRecip != address(0), "verify: zero feeRecipient");

        console.log("  Asset:", underlying);
        console.log("  Reward Token:", reward);
        console.log("  Reward Duration:", duration);
        console.log("  Protocol Fee (bps):", fee);
        console.log("  Fee Recipient:", feeRecip);
    }

    function _verifyProviders(ErnVaultV2 vault) internal view {
        address[] memory providers = vault.getProviders();
        address vaultProxy = address(vault);

        require(providers.length > 0, "verify: no providers");
        console.log("  Provider count:", providers.length);

        for (uint256 i; i < providers.length; ++i) {
            IProvider provider = IProvider(providers[i]);

            // Provider points back to this vault
            require(provider.vault() == vaultProxy, "verify: provider vault mismatch");

            // Provider asset matches vault asset
            require(provider.asset() == vault.asset(), "verify: provider asset mismatch");

            // Provider implements IProvider interface (ERC-165)
            require(
                ERC165Checker.supportsInterface(providers[i], type(IProvider).interfaceId),
                "verify: provider missing IProvider interface"
            );

            console.log("  Provider[%d]: %s (%s)", i, providers[i], provider.name());
            console.log("    vault: %s (OK)", provider.vault());
            console.log("    totalDeposited:", provider.totalDeposited());
            console.log("    totalAssets:", provider.totalAssets());
        }
    }

    function _verifyRoles(ErnVaultV2 vault) internal view {
        bytes32 adminRole = vault.DEFAULT_ADMIN_ROLE();
        bytes32 govRole = vault.GOVERNANCE_ROLE();

        // Governance timelock should have GOVERNANCE_ROLE
        address timelock = vault.governanceTimelock();
        require(timelock != address(0), "verify: zero governanceTimelock");
        require(vault.hasRole(govRole, timelock), "verify: timelock missing GOVERNANCE_ROLE");

        // Timelock delay should be non-zero
        uint256 delay = TimelockController(payable(timelock)).getMinDelay();
        require(delay > 0, "verify: timelock delay is zero");
        console.log("  Timelock delay:", delay);

        // GOVERNANCE_ROLE should be self-administered (not managed by DEFAULT_ADMIN_ROLE)
        require(vault.getRoleAdmin(govRole) == govRole, "verify: GOVERNANCE_ROLE admin should be itself");

        console.log("  Governance Timelock:", timelock);
        console.log("  GOVERNANCE_ROLE admin is self-referential: OK");

        // Log role holders we can check
        console.log("  DEFAULT_ADMIN_ROLE admin:");
        console.logBytes32(vault.getRoleAdmin(adminRole));
    }

    function _verifyAllocations(ErnVaultV2 vault) internal view {
        address[] memory providers = vault.getProviders();
        uint256 totalAlloc;
        for (uint256 i; i < providers.length; ++i) {
            uint256 alloc = vault.targetAllocation(providers[i]);
            totalAlloc += alloc;
            console.log("  Target allocation[%d]: %d bps", i, alloc);
        }
        require(totalAlloc == vault.BPS_BASE(), "verify: allocations don't sum to 10000");
        console.log("  Total allocation: %d bps (OK)", totalAlloc);
    }
}
