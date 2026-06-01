// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IErnVaultV2} from "../interfaces/IErnVaultV2.sol";
import {IProvider} from "../interfaces/IProvider.sol";

/// @title VaultEmergencyLib
/// @notice External library for ErnVaultV2 emergency provider management.
/// @dev Deployed as a separate contract and linked via DELEGATECALL-free external calls.
///      All state reads/writes happen in the vault; the library only validates and
///      performs external calls to providers.
library VaultEmergencyLib {
    /// @notice Execute emergency-exit logic.
    /// @dev Calls withdrawAll() on the provider and deposit() on the HodlProvider.
    /// @param provider The provider address to exit
    /// @param isProvider Whether the address is a registered provider
    /// @param status Current status of the provider
    /// @param hodlProvider The HodlProvider address (last provider)
    /// @param exitedAlloc Current target allocation of the provider being exited
    /// @param hodlAlloc Current target allocation of the HodlProvider
    /// @return newHodlAlloc Updated HodlProvider allocation
    /// @return recovered Amount of assets recovered from the exited provider
    function exit(
        address provider,
        bool isProvider,
        IErnVaultV2.ProviderStatus status,
        address hodlProvider,
        uint256 exitedAlloc,
        uint256 hodlAlloc
    ) external returns (uint256 newHodlAlloc, uint256 recovered) {
        if (!isProvider) revert IErnVaultV2.InvalidProvider();
        if (status == IErnVaultV2.ProviderStatus.Exited) revert IErnVaultV2.ProviderAlreadyExited();
        if (provider == hodlProvider) revert IErnVaultV2.CannotExitHodlProvider();

        // Withdraw all assets - reverts if the provider is unresponsive
        recovered = IProvider(provider).withdrawAll();

        // Compute new hodl allocation
        newHodlAlloc = hodlAlloc + exitedAlloc;

        // Deposit recovered assets into HodlProvider
        if (recovered > 0) {
            IProvider(hodlProvider).deposit(recovered);
        }
    }
}
