// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {ERC165} from "@openzeppelin/contracts/utils/introspection/ERC165.sol";
import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

import {IAccessControl} from "@openzeppelin/contracts/access/IAccessControl.sol";

import {IProvider} from "./interfaces/IProvider.sol";
import {IRescuable} from "./interfaces/IRescuable.sol";
import {Rescuable} from "./Rescuable.sol";
import {IMerklDistributor} from "./interfaces/IMerklDistributor.sol";

/// @title Provider
/// @notice Abstract base for protocol-specific lending adapters (Aave, Spark, etc.)
/// @dev Concrete implementations override the `_deposit`, `_withdraw`, `_withdrawAll`,
///      and `_totalAssets` hooks to interact with the underlying lending protocol.
///      The Vault is the sole depositor — enforced by the `onlyVault` modifier.
///      Harvest withdraws accrued yield and returns the underlying to the Vault.
///      The Provider does NOT swap to reward token — the Vault handles that.
abstract contract Provider is IProvider, Rescuable, ERC165 {
    using SafeERC20 for IERC20;

    // ========== CONSTANTS ==========

    /// @dev OZ AccessControl.DEFAULT_ADMIN_ROLE — duplicated to avoid importing the full contract
    bytes32 internal constant DEFAULT_ADMIN_ROLE = 0x00;

    bytes32 private constant HARVESTER_ROLE = keccak256("HARVESTER_ROLE");

    // ========== ERRORS ==========

    error NotHarvester();
    error ArrayLengthMismatch();

    // ========== EVENTS ==========

    event MerklRewardsClaimed(address indexed distributor);

    // ========== IMMUTABLES ==========

    /// @inheritdoc IProvider
    address public immutable vault;

    /// @notice The underlying asset (e.g. USDC)
    IERC20 internal immutable _asset;

    // ========== STATE ==========

    /// @notice Net underlying assets deposited by the Vault (for yield calculation)
    uint256 internal _totalDeposited;

    // ========== CONSTRUCTOR ==========

    /// @param vault_ The Vault contract that owns this Provider (sole authorized depositor)
    /// @param asset_ The underlying asset token (e.g. USDC)
    constructor(address vault_, address asset_) {
        require(vault_ != address(0), ZeroAddress());
        require(asset_ != address(0), ZeroAddress());

        vault = vault_;
        _asset = IERC20(asset_);
    }

    // ========== MODIFIERS ==========

    modifier onlyVault() {
        require(msg.sender == vault, OnlyVault());
        _;
    }

    modifier onlyHarvester() {
        require(
            IAccessControl(vault).hasRole(HARVESTER_ROLE, msg.sender)
                || IAccessControl(vault).hasRole(DEFAULT_ADMIN_ROLE, msg.sender),
            NotHarvester()
        );
        _;
    }

    // ========== VIEW FUNCTIONS ==========

    /// @inheritdoc IProvider
    function asset() external view returns (address) {
        return address(_asset);
    }

    /// @inheritdoc IProvider
    function totalAssets() external view returns (uint256) {
        return _totalAssets();
    }

    /// @inheritdoc IProvider
    function totalDeposited() external view returns (uint256) {
        return _totalDeposited;
    }

    // ========== VAULT-ONLY FUNCTIONS ==========

    /// @inheritdoc IProvider
    function deposit(uint256 assets) external onlyVault {
        _totalDeposited += assets;
        _asset.safeTransferFrom(vault, address(this), assets);
        _deposit(assets);
    }

    /// @inheritdoc IProvider
    /// @dev `assets` must not exceed `_totalDeposited`; to withdraw yield use `withdrawAll`.
    function withdraw(uint256 assets) external onlyVault {
        require(assets <= _totalDeposited, WithdrawExceedsDeposited());
        _totalDeposited -= assets;
        _withdraw(assets);
        _asset.safeTransfer(vault, assets);
    }

    /// @inheritdoc IProvider
    function withdrawAll() external onlyVault returns (uint256 assets) {
        _totalDeposited = 0;
        assets = _withdrawAll();
        if (assets == 0) return 0;
        _asset.safeTransfer(vault, assets);
    }

    // ========== HARVESTER FUNCTIONS ==========

    /// @inheritdoc IProvider
    function harvest(address recipient) external onlyVault returns (uint256 yieldAmount) {
        uint256 total = _totalAssets();
        yieldAmount = total > _totalDeposited ? total - _totalDeposited : 0;
        if (yieldAmount == 0) return 0;

        // Withdraw yield from the lending protocol (does not affect _totalDeposited)
        _withdraw(yieldAmount);

        // Transfer underlying to recipient (e.g. swap router)
        _asset.safeTransfer(recipient, yieldAmount);

        emit Harvested(yieldAmount);
    }

    // ========== MERKL REWARDS ==========

    /// @notice Claim Merkl rewards. Claimed tokens stay in this contract for off-chain rescue.
    /// @dev Callable by the vault's HARVESTER_ROLE or DEFAULT_ADMIN_ROLE.
    ///      Reward tokens are recovered via `rescue()`, swapped off-chain, and fed back
    ///      as extra yield to the vault.
    /// @param distributor Address of the Merkl Distributor contract
    /// @param tokens      Reward token addresses to claim
    /// @param amounts     Cumulative claimable amounts (Merkl tracks deltas internally)
    /// @param proofs      Merkle proofs for each (user, token, amount) tuple
    function claimMerkl(
        address distributor,
        address[] calldata tokens,
        uint256[] calldata amounts,
        bytes32[][] calldata proofs
    ) external onlyHarvester {
        require(distributor != address(0), ZeroAddress());

        uint256 n = tokens.length;
        require(n == amounts.length && n == proofs.length, ArrayLengthMismatch());

        address[] memory users = new address[](n);
        for (uint256 i; i < n; ++i) {
            users[i] = address(this);
        }
        IMerklDistributor(distributor).claim(users, tokens, amounts, proofs);

        emit MerklRewardsClaimed(distributor);
    }

    // ========== RESCUABLE HOOKS ==========

    /// @dev Delegates rescue authorization to the Vault's default admin
    function _authorizeRescue() internal view override {
        require(IAccessControl(vault).hasRole(DEFAULT_ADMIN_ROLE, msg.sender), UnauthorizedRescue());
    }

    // ========== ERC-165 ==========

    /// @inheritdoc ERC165
    function supportsInterface(bytes4 interfaceId) public view virtual override(ERC165, IERC165) returns (bool) {
        return interfaceId == type(IProvider).interfaceId || interfaceId == type(IRescuable).interfaceId
            || super.supportsInterface(interfaceId);
    }

    // ========== ABSTRACT HOOKS ==========

    /// @notice Deposit assets into the underlying lending protocol
    /// @param assets Amount of underlying tokens to supply
    function _deposit(uint256 assets) internal virtual;

    /// @notice Withdraw assets from the underlying lending protocol
    /// @param assets Amount of underlying tokens to withdraw
    function _withdraw(uint256 assets) internal virtual;

    /// @notice Withdraw all assets from the underlying lending protocol
    /// @return assets Total underlying tokens actually withdrawn
    function _withdrawAll() internal virtual returns (uint256 assets);

    /// @notice Total underlying assets held in the lending protocol (including accrued interest)
    /// @return Total assets as reported by the protocol
    function _totalAssets() internal view virtual returns (uint256);
}
