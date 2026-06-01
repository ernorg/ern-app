// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC20Metadata} from "@openzeppelin/contracts/token/ERC20/extensions/IERC20Metadata.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";
import {ERC165Checker} from "@openzeppelin/contracts/utils/introspection/ERC165Checker.sol";
import {EnumerableSet} from "@openzeppelin/contracts/utils/structs/EnumerableSet.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {ERC20Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

import {IErnVaultV2} from "./interfaces/IErnVaultV2.sol";
import {IProvider} from "./interfaces/IProvider.sol";
import {IHodlProvider} from "./interfaces/IHodlProvider.sol";
import {ISwapRouter} from "./interfaces/ISwapRouter.sol";
import {RewardStreaming} from "./RewardStreaming.sol";
import {Rescuable} from "./Rescuable.sol";
import {VaultEmergencyLib} from "./libs/VaultEmergencyLib.sol";
import {VaultRebalanceLib} from "./libs/VaultRebalanceLib.sol";

/// @title ErnVaultV2
/// @notice Multi-provider yield aggregator with Synthetix-style reward streaming.
/// @dev Inherits ERC4626 for standard vault interface and IErnVaultV2 for Ern-specific
///      extensions (Options-based deposit/withdraw, reward streaming, harvest, rebalance).
///      ERC4626 accounting reflects only underlying assets; harvested yield is distributed as
///      a separate reward token via the RewardStreaming mixin and claimed via `claimRewards`.
///      Shares are fully transferable ERC20 tokens; reward accounting is updated on every
///      transfer via the _update override.
contract ErnVaultV2 is
    Initializable,
    ERC20Upgradeable,
    IErnVaultV2,
    ReentrancyGuardUpgradeable,
    AccessControlUpgradeable,
    UUPSUpgradeable,
    Rescuable,
    RewardStreaming
{
    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    using SafeERC20 for IERC20;
    using EnumerableSet for EnumerableSet.AddressSet;

    // ========== CONSTANTS ==========

    /// @notice Role identifier for addresses authorized to call `harvest`
    bytes32 public constant HARVESTER_ROLE = keccak256("HARVESTER_ROLE");
    /// @notice Role identifier for the asset manager (multisig) authorized to call `rebalance`
    bytes32 public constant ASSET_MANAGER_ROLE = keccak256("ASSET_MANAGER_ROLE");
    /// @notice Role identifier for governance timelock (upgrades and future timelocked operations)
    bytes32 public constant GOVERNANCE_ROLE = keccak256("GOVERNANCE_ROLE");
    /// @notice Role identifier for addresses authorized to update guardrail parameters
    bytes32 public constant GUARDRAILS_ROLE = keccak256("GUARDRAILS_ROLE");
    /// @notice Basis-point denominator (100% = 10_000)
    uint256 public constant BPS_BASE = 10_000;
    uint256 public constant MAX_PROTOCOL_FEE_BPS = 2_000; // 20% cap
    /// @notice Minimum allowed rebalance cooldown (24 hours)
    uint256 public constant MIN_REBALANCE_COOLDOWN = 24 hours;
    /// @notice Maximum allowed rebalance cooldown (30 days)
    uint256 public constant MAX_REBALANCE_COOLDOWN = 30 days;

    /// @notice Decimal offset for ERC4626 virtual shares — makes donation attacks economically infeasible.
    /// @dev Following OpenZeppelin's `_decimalsOffset()` pattern: share conversion uses
    ///      `10 ** DECIMALS_OFFSET` virtual shares instead of `+1`, raising the cost of inflation
    ///      attacks by a factor of 10^DECIMALS_OFFSET (1 million with offset = 6).
    uint8 public constant DECIMALS_OFFSET = 6;

    // ========== CORE STORAGE ==========

    IERC20 private _asset;
    uint8 private _underlyingDecimals;

    // ========== ROUTER WHITELIST ==========

    // ========== PROVIDERS ==========

    /// @dev Ordered list of registered Provider addresses (immutable after construction)
    address[] private _providers;
    /// @dev Fast-lookup mapping for registered providers
    mapping(address => bool) private _isProvider;
    /// @notice Target allocation per provider in basis points (must sum to BPS_BASE)
    mapping(address => uint256) public targetAllocation;

    // ========== ROLES & FEES ==========
    // Storage-packed: feeRecipient (20) + protocolFeeBps (2) + allocationMargin (2) = 24 bytes → 1 slot
    // Storage-packed: governanceTimelock (20) + maxAllocationPerProvider (2) = 22 bytes → 1 slot

    /// @notice Recipient address for the protocol fee
    address public feeRecipient;
    /// @notice Protocol fee in basis points, taken from harvested rewards before streaming
    uint16 public protocolFeeBps;
    /// @notice Tolerance band (bps) for single-provider routing. 0 = disabled.
    uint16 public allocationMargin;

    /// @notice Governance timelock responsible for scheduling/executing upgrades
    address public governanceTimelock;
    /// @notice Max allocation per provider in basis points (0 = disabled)
    uint16 public maxAllocationPerProvider;

    // ========== ASSET MANAGER GUARDRAILS ==========

    /// @notice Min seconds between consecutive rebalances (0 = disabled)
    uint256 public rebalanceCooldown;
    /// @notice Timestamp of the last successful rebalance
    uint256 public lastRebalanceTimestamp;

    // ========== ROUTER ENUMERATION ==========

    /// @dev Enumerable set of approved router addresses
    EnumerableSet.AddressSet private _approvedRouterSet;

    // ========== EMERGENCY STATE ==========

    /// @notice Per-provider operational status (Active / Paused / Exited)
    mapping(address => IErnVaultV2.ProviderStatus) private _providerStatus;

    // slither-disable-next-line unused-state
    uint256[50] private vaultStorageGap;

    // ========== INITIALIZER ==========

    /// @notice Initialize a new Vault proxy with a fixed set of Providers and initial allocation
    /// @param asset_ The underlying deposit token (e.g. USDC)
    /// @param rewardToken_ The reward token streamed to depositors (e.g. WBTC)
    /// @param swapRouter_ Initial swap router to approve (added to the whitelist)
    /// @param providers_ Ordered array of Provider contract addresses (immutable after deployment)
    /// @param allocations_ Initial target allocation per provider in basis points (must sum to 10_000)
    /// @param rewardDuration_ Duration of each reward stream in seconds (e.g. 604800 for 7 days)
    /// @param protocolFeeBps_ Protocol fee in basis points taken from harvested rewards
    /// @param feeRecipient_ Address receiving the protocol fee
    /// @param owner_ Address granted DEFAULT_ADMIN_ROLE (can manage roles, set reward duration)
    /// @param governanceTimelock_ Timelock contract granted GOVERNANCE_ROLE
    /// @param name_ ERC-20 name for the vault shares token (e.g. "Ern Vault V2 USDC WBTC")
    /// @param symbol_ ERC-20 symbol for the vault shares token (e.g. "ernV2-USDC-WBTC")
    function initialize(
        address asset_,
        address rewardToken_,
        address swapRouter_,
        address[] memory providers_,
        uint256[] memory allocations_,
        uint256 rewardDuration_,
        uint16 protocolFeeBps_,
        address feeRecipient_,
        address owner_,
        address governanceTimelock_,
        string memory name_,
        string memory symbol_
    ) external initializer {
        require(owner_ != address(0), ZeroAddress());
        require(asset_ != address(0), ZeroAddress());
        require(rewardToken_ != address(0), ZeroAddress());
        require(asset_ != rewardToken_, AssetEqualsRewardToken());
        require(swapRouter_ != address(0), ZeroAddress());
        require(governanceTimelock_ != address(0), ZeroAddress());
        require(providers_.length > 0 && allocations_.length <= providers_.length, InvalidProvider());
        require(protocolFeeBps_ <= MAX_PROTOCOL_FEE_BPS, FeeTooHigh());
        require(feeRecipient_ != address(0), ZeroAddress());

        require(bytes(name_).length > 0, EmptyString());
        require(bytes(symbol_).length > 0, EmptyString());

        __ERC20_init(name_, symbol_);
        __ReentrancyGuard_init();
        __AccessControl_init();
        __UUPSUpgradeable_init();
        _initRewardStreaming(rewardToken_, rewardDuration_);

        _grantRole(DEFAULT_ADMIN_ROLE, owner_);
        _setRoleAdmin(GOVERNANCE_ROLE, GOVERNANCE_ROLE);
        _grantRole(GOVERNANCE_ROLE, governanceTimelock_);

        _asset = IERC20(asset_);
        // aderyn-ignore-next-line(reentrancy-state-change)
        _underlyingDecimals = IERC20Metadata(asset_).decimals();
        protocolFeeBps = protocolFeeBps_;
        feeRecipient = feeRecipient_;
        governanceTimelock = governanceTimelock_;

        // Approve the initial swap router
        _approvedRouterSet.add(swapRouter_);
        emit RouterApproved(swapRouter_);

        _registerProviders(asset_, providers_, allocations_);
    }

    function _registerProviders(address asset_, address[] memory providers_, uint256[] memory allocations_) internal {
        uint256 len = providers_.length;
        uint256 totalAlloc;
        for (uint256 i; i < len; ++i) {
            require(providers_[i] != address(0), ZeroAddress());
            require(!_isProvider[providers_[i]], DuplicateProvider());
            require(ERC165Checker.supportsInterface(providers_[i], type(IProvider).interfaceId), InvalidProvider());
            _providers.push(providers_[i]);
            _isProvider[providers_[i]] = true;

            uint256 alloc = i < allocations_.length ? allocations_[i] : 0;
            targetAllocation[providers_[i]] = alloc;
            totalAlloc += alloc;

            // Approve each provider to pull assets via transferFrom
            IERC20(asset_).forceApprove(providers_[i], type(uint256).max);
        }
        require(totalAlloc == BPS_BASE, InvalidAllocations());

        // The last provider must be a HodlProvider (idle-funds safety net).
        // It serves as a no-fail destination for emergency exits and admin-directed fund movements.
        require(
            ERC165Checker.supportsInterface(providers_[len - 1], type(IHodlProvider).interfaceId), InvalidProvider()
        );
    }

    // ========== REWARD STREAMING HOOKS ==========

    /// @inheritdoc RewardStreaming
    function _streamingTotalSupply() internal view override returns (uint256) {
        return totalSupply();
    }

    /// @inheritdoc RewardStreaming
    function _streamingBalanceOf(address user) internal view override returns (uint256) {
        return balanceOf(user);
    }

    // ========== ERC20 OVERRIDES ==========

    /// @notice Share token decimals = underlying decimals + DECIMALS_OFFSET (virtual shares)
    /// @dev The extra decimals raise the cost of share-price inflation attacks (donation attack protection)
    function decimals() public view override(ERC20Upgradeable, IERC20Metadata) returns (uint8) {
        return _underlyingDecimals + DECIMALS_OFFSET;
    }

    /// @dev Update reward accounting for both sender and receiver on every mint/burn/transfer.
    ///      Blocks transfers to the vault itself — shares held by the vault accrue uncollectable
    ///      rewards via `_streamingBalanceOf`, permanently locking the reward tokens.
    function _update(address from, address to, uint256 value) internal override {
        if (to == address(this) && value > 0) revert TransferToVault();
        if (from != address(0)) _updateRewards(from);
        if (to != address(0) && to != from) _updateRewards(to);
        super._update(from, to, value);
    }

    // ========== IERC4626 VIEW FUNCTIONS ==========

    /// @inheritdoc IERC4626
    function asset() external view returns (address) {
        return address(_asset);
    }

    /// @inheritdoc IErnVaultV2
    function rewardToken() external view returns (address) {
        return address(_rewardToken);
    }

    /// @inheritdoc IErnVaultV2
    function isApprovedRouter(address router) external view returns (bool) {
        return _approvedRouterSet.contains(router);
    }

    /// @inheritdoc IErnVaultV2
    function getApprovedRouters() external view returns (address[] memory) {
        return _approvedRouterSet.values();
    }

    /// @inheritdoc IERC4626
    function totalAssets() public view returns (uint256 total) {
        address[] memory providers = _providers;
        uint256 len = providers.length;
        for (uint256 i; i < len;) {
            address provider = providers[i];
            if (_providerStatus[provider] != ProviderStatus.Exited) {
                uint256 deposited = IProvider(provider).totalDeposited();
                uint256 assets = IProvider(provider).totalAssets();
                total += Math.min(deposited, assets);
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @inheritdoc IERC4626
    function convertToShares(uint256 assets) public view returns (uint256) {
        return Math.mulDiv(assets, totalSupply() + 10 ** DECIMALS_OFFSET, totalAssets() + 1);
    }

    /// @inheritdoc IERC4626
    function convertToAssets(uint256 shares) public view returns (uint256) {
        return Math.mulDiv(shares, totalAssets() + 1, totalSupply() + 10 ** DECIMALS_OFFSET);
    }

    /// @inheritdoc IERC4626
    function maxDeposit(address) external view returns (uint256) {
        return type(uint256).max;
    }

    /// @inheritdoc IERC4626
    function maxMint(address) external view returns (uint256) {
        return type(uint256).max;
    }

    /// @inheritdoc IERC4626
    function maxWithdraw(address owner_) external view returns (uint256) {
        uint256 ownerAssets = convertToAssets(balanceOf(owner_));
        uint256 liquidity = _withdrawableLiquidity();
        return Math.min(ownerAssets, liquidity);
    }

    /// @inheritdoc IERC4626
    function maxRedeem(address owner_) external view returns (uint256) {
        uint256 shares = balanceOf(owner_);
        uint256 liquidity = _withdrawableLiquidity();
        uint256 maxShares = convertToShares(liquidity);
        uint256 redeemable = shares < maxShares ? shares : maxShares;
        return previewRedeem(redeemable) == 0 ? 0 : redeemable;
    }

    /// @inheritdoc IERC4626
    function previewDeposit(uint256 assets) public view returns (uint256) {
        return convertToShares(assets);
    }

    /// @inheritdoc IERC4626
    function previewMint(uint256 shares) public view returns (uint256) {
        return Math.mulDiv(shares, totalAssets() + 1, totalSupply() + 10 ** DECIMALS_OFFSET, Math.Rounding.Ceil);
    }

    /// @inheritdoc IERC4626
    function previewWithdraw(uint256 assets) public view returns (uint256) {
        return Math.mulDiv(assets, totalSupply() + 10 ** DECIMALS_OFFSET, totalAssets() + 1, Math.Rounding.Ceil);
    }

    /// @inheritdoc IERC4626
    function previewRedeem(uint256 shares) public view returns (uint256) {
        return convertToAssets(shares);
    }

    // ========== REWARD STREAMING VIEW WRAPPERS ==========

    /// @inheritdoc IErnVaultV2
    function rewardPerToken() external view returns (uint256) {
        return _rewardPerToken();
    }

    /// @inheritdoc IErnVaultV2
    function earned(address account) external view returns (uint256) {
        return _earned(account);
    }

    // ========== IErnVaultV2 CORE USER FUNCTIONS (Options-based) ==========

    /// @inheritdoc IErnVaultV2
    function depositWithOpts(uint256 assets, Options calldata opts) external nonReentrant returns (uint256 shares) {
        if (opts.claimRewards) _claimRewards(msg.sender);
        shares = _depositInternal(assets, msg.sender, opts.providerRatios);
    }

    /// @inheritdoc IErnVaultV2
    function withdrawWithOpts(uint256 assets, Options calldata opts) external nonReentrant returns (uint256 shares) {
        if (opts.claimRewards) _claimRewards(msg.sender);
        shares = _withdrawInternal(assets, msg.sender, msg.sender, opts.providerRatios);
    }

    /// @inheritdoc IErnVaultV2
    function redeemWithOpts(uint256 shares, Options calldata opts) external nonReentrant returns (uint256 assets) {
        if (opts.claimRewards) _claimRewards(msg.sender);
        assets = _redeemInternal(shares, msg.sender, msg.sender, opts.providerRatios);
    }

    /// @inheritdoc IErnVaultV2
    function claimRewards() external nonReentrant returns (uint256 rewardAmount) {
        rewardAmount = _claimRewards(msg.sender);
    }

    // ========== IERC4626 STANDARD ENTRY POINTS ==========

    /// @inheritdoc IERC4626
    function deposit(uint256 assets, address receiver) external nonReentrant returns (uint256 shares) {
        shares = _depositInternal(assets, receiver, new uint256[](0));
    }

    /// @inheritdoc IERC4626
    function mint(uint256 shares, address receiver) external nonReentrant returns (uint256 assets) {
        require(shares != 0, ZeroAmount());
        assets = previewMint(shares);
        require(assets != 0, ZeroAmount());
        _asset.safeTransferFrom(msg.sender, address(this), assets);
        _mint(receiver, shares);
        uint256[] memory ratios = _targetRatios();
        _distributeToProviders(assets, ratios, BPS_BASE);
        emit Deposit(msg.sender, receiver, assets, shares);
    }

    /// @inheritdoc IERC4626
    function withdraw(uint256 assets, address receiver, address owner_) external nonReentrant returns (uint256 shares) {
        shares = _withdrawInternal(assets, receiver, owner_, new uint256[](0));
    }

    /// @inheritdoc IERC4626
    function redeem(uint256 shares, address receiver, address owner_) external nonReentrant returns (uint256 assets) {
        assets = _redeemInternal(shares, receiver, owner_, new uint256[](0));
    }

    // ========== ADMIN FUNCTIONS ==========

    /// @inheritdoc IErnVaultV2
    /// @dev Harvests yield from selected providers (sending directly to the specified router),
    ///      swaps aggregated underlying to reward token, takes protocol fee, and streams
    ///      the net reward amount to depositors. The router must be in the approved whitelist.
    /// @dev Duplicate detection uses a nested loop (O(n²)) rather than transient storage
    ///      because the provider set is immutable and small (2–3 per vault by design).
    ///      At that scale the nested comparisons are cheaper than n TSTORE+TLOAD pairs.
    function harvest(address[] calldata providers, uint256 minRate, address router, bytes calldata swapData)
        external
        nonReentrant
    {
        require(hasRole(HARVESTER_ROLE, msg.sender) || hasRole(DEFAULT_ADMIN_ROLE, msg.sender), NotHarvester());
        require(minRate > 0, ZeroMinRate());
        require(_approvedRouterSet.contains(router), RouterNotApproved());

        // Harvest yield from providers directly to the swap router (avoids extra transfer)
        uint256 totalYield;
        uint256 provLen = providers.length;
        for (uint256 i; i < provLen;) {
            address provider = providers[i];
            require(_isProvider[provider], InvalidProvider());
            for (uint256 j; j < i;) {
                require(providers[j] != provider, DuplicateProvider());
                unchecked {
                    ++j;
                }
            }
            try IProvider(provider).harvest(router) returns (uint256 yield_) {
                totalYield += yield_;
            } catch {}
            unchecked {
                ++i;
            }
        }

        if (totalYield == 0) return;

        // Swap underlying yield (already at the router) to reward token.
        // Use balance delta (not router return value) to guard against inflated return data.
        // slither-disable-start reentrancy-balance
        uint256 rewardBalBefore = _rewardToken.balanceOf(address(this));
        ISwapRouter(router).swap(address(_asset), address(_rewardToken), totalYield, swapData);
        uint256 totalRewardAmount = _rewardToken.balanceOf(address(this)) - rewardBalBefore;
        // slither-disable-end reentrancy-balance

        // Slippage check: enforce minimum swap rate (reward per underlying, scaled by 1e18)
        require(totalRewardAmount >= Math.mulDiv(totalYield, minRate, 1e18), HarvestSlippage());

        // Protocol fee
        uint256 fee;
        if (protocolFeeBps > 0 && feeRecipient != address(0)) {
            fee = Math.mulDiv(totalRewardAmount, protocolFeeBps, BPS_BASE);
            if (fee > 0) _rewardToken.safeTransfer(feeRecipient, fee);
        }

        uint256 netRewards = totalRewardAmount - fee;
        if (netRewards == 0) return;

        _notifyReward(netRewards);

        emit Harvest(totalYield, totalRewardAmount, fee, rewardDuration);
    }

    /// @inheritdoc IErnVaultV2
    function setRewardDuration(uint256 newDuration) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newDuration > 0, InvalidRewardDuration());
        require(block.timestamp + newDuration <= type(uint48).max, InvalidRewardDuration());
        rewardDuration = newDuration;
    }

    /// @inheritdoc IErnVaultV2
    function setProtocolFeeBps(uint16 newFeeBps) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newFeeBps <= MAX_PROTOCOL_FEE_BPS, FeeTooHigh());
        uint16 oldFeeBps = protocolFeeBps;
        protocolFeeBps = newFeeBps;
        emit ProtocolFeeUpdated(oldFeeBps, newFeeBps);
    }

    /// @inheritdoc IErnVaultV2
    function setFeeRecipient(address newRecipient) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(newRecipient != address(0), ZeroAddress());
        address oldRecipient = feeRecipient;
        feeRecipient = newRecipient;
        emit FeeRecipientUpdated(oldRecipient, newRecipient);
    }

    /// @inheritdoc IErnVaultV2
    function setMaxAllocationPerProvider(uint16 maxAlloc) external onlyRole(GUARDRAILS_ROLE) {
        require(maxAlloc <= BPS_BASE, InvalidAllocations());
        maxAllocationPerProvider = maxAlloc;
        emit GuardrailsUpdated(maxAlloc, rebalanceCooldown);
    }

    /// @inheritdoc IErnVaultV2
    function setRebalanceCooldown(uint256 cooldown) external onlyRole(GUARDRAILS_ROLE) {
        require(cooldown >= MIN_REBALANCE_COOLDOWN, InvalidCooldown());
        require(cooldown <= MAX_REBALANCE_COOLDOWN, InvalidCooldown());
        rebalanceCooldown = cooldown;
        emit GuardrailsUpdated(maxAllocationPerProvider, cooldown);
    }

    /// @inheritdoc IErnVaultV2
    function approveRouter(address router) external onlyRole(GOVERNANCE_ROLE) {
        require(router != address(0), ZeroAddress());
        if (_approvedRouterSet.add(router)) {
            emit RouterApproved(router);
        }
    }

    /// @inheritdoc IErnVaultV2
    function revokeRouter(address router) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_approvedRouterSet.contains(router), RouterNotApproved());
        _approvedRouterSet.remove(router);
        emit RouterRevoked(router);
    }

    /// @inheritdoc IErnVaultV2
    function setRebalanceTargets(uint256[] calldata newRatios) external onlyRole(ASSET_MANAGER_ROLE) nonReentrant {
        _setRebalanceTargets(newRatios);
    }

    /// @inheritdoc IErnVaultV2
    function moveFunds(AssetManagerMovement[] calldata movements) external onlyRole(ASSET_MANAGER_ROLE) nonReentrant {
        address[] memory providers = _providers;
        // Read state for library
        uint256[] memory targets = _targetRatios();

        // 1. Validate movements and compute drift before (library reads deposited from providers)
        uint256 driftBefore = VaultRebalanceLib.validateAndComputeDriftBefore(movements, providers, targets);

        // 2. Execute each movement and emit events from vault
        uint256 movLen = movements.length;
        for (uint256 i; i < movLen;) {
            uint256 fromIdx = movements[i].fromIndex;
            uint256 toIdx = movements[i].toIndex;
            uint256 amount = movements[i].amount;
            require(_providerStatus[providers[fromIdx]] != ProviderStatus.Exited, InvalidProvider());
            require(_isActive(providers[toIdx]), InvalidProvider());
            IProvider(providers[fromIdx]).withdraw(amount);
            IProvider(providers[toIdx]).deposit(amount);
            emit FundsMoved(fromIdx, toIdx, amount);
            unchecked {
                ++i;
            }
        }

        // 3. Verify drift decreased (library reads fresh deposited from providers)
        VaultRebalanceLib.verifyDriftDecreased(providers, targets, driftBefore);
    }

    /// @inheritdoc IErnVaultV2
    function setAllocationMargin(uint16 marginBps) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(marginBps <= BPS_BASE, InvalidMargin());
        allocationMargin = marginBps;
        emit AllocationMarginUpdated(marginBps);
    }

    /// @inheritdoc IErnVaultV2
    function rebalance(uint256[] calldata newRatios) external onlyRole(ASSET_MANAGER_ROLE) nonReentrant {
        // 1. Set new targets (validates ratios, updates storage, emits TargetsUpdated)
        _setRebalanceTargets(newRatios);

        // 2. Build participation flags (paused providers participate so funds can be withdrawn)
        address[] memory providers = _providers;
        uint256 len = providers.length;
        bool[] memory canParticipate = new bool[](len);
        for (uint256 i; i < len;) {
            canParticipate[i] = _providerStatus[providers[i]] != ProviderStatus.Exited;
            unchecked {
                ++i;
            }
        }

        // 3. Compute movements, execute on providers, and verify conservation (single library call)
        (uint256[] memory currentAmounts, uint256[] memory newAllocations) =
            VaultRebalanceLib.executeRebalance(newRatios, providers, canParticipate);

        emit Rebalanced(currentAmounts, newAllocations);
    }

    /// @dev Internal implementation of setRebalanceTargets. Enforces cooldown, validates ratios,
    ///      updates storage and timestamp, and emits TargetsUpdated.
    ///      Shared by setRebalanceTargets() and rebalance().
    ///      Accepts shorter arrays — missing trailing entries are treated as 0.
    function _setRebalanceTargets(uint256[] calldata newRatios) internal {
        address[] memory providers = _providers;
        uint256 len = providers.length;

        // Read current targets and enforce zero allocation for inactive providers in a single pass.
        uint256[] memory currentTargets = new uint256[](len);
        for (uint256 i; i < len;) {
            address provider = providers[i];
            currentTargets[i] = targetAllocation[provider];

            if (!_isActive(provider)) {
                uint256 ratio = i < newRatios.length ? newRatios[i] : 0;
                require(ratio == 0, InvalidAllocations());
            }
            unchecked {
                ++i;
            }
        }

        // Single library call: cooldown + validation + ratio building
        (uint256[] memory oldRatios, uint256[] memory fullNewRatios) = VaultRebalanceLib.validateAndBuildTargets(
            newRatios, len, currentTargets, maxAllocationPerProvider, rebalanceCooldown, lastRebalanceTimestamp
        );

        // Write new targets to storage
        for (uint256 i; i < len;) {
            targetAllocation[providers[i]] = fullNewRatios[i];
            unchecked {
                ++i;
            }
        }

        lastRebalanceTimestamp = block.timestamp;
        emit TargetsUpdated(oldRatios, fullNewRatios);
    }

    // ========== IErnVaultV2 VIEW FUNCTIONS ==========

    /// @inheritdoc IErnVaultV2
    function getProviders() external view returns (address[] memory) {
        return _providers;
    }

    // ========== EMERGENCY FUNCTIONS ==========

    /// @inheritdoc IErnVaultV2
    function pauseProvider(address provider) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_isProvider[provider], InvalidProvider());
        require(_providerStatus[provider] == ProviderStatus.Active, ProviderAlreadyPaused());
        address[] memory providers = _providers;
        address hodlProvider = providers[providers.length - 1];
        require(provider != hodlProvider, CannotPauseHodlProvider());

        _providerStatus[provider] = ProviderStatus.Paused;
        targetAllocation[hodlProvider] += targetAllocation[provider];
        targetAllocation[provider] = 0;

        _asset.forceApprove(provider, 0);

        emit ProviderPaused(provider);
    }

    /// @inheritdoc IErnVaultV2
    function unpauseProvider(address provider, uint256[] calldata newRatios)
        external
        onlyRole(DEFAULT_ADMIN_ROLE)
        nonReentrant
    {
        require(_isProvider[provider], InvalidProvider());
        require(_providerStatus[provider] == ProviderStatus.Paused, ProviderNotPaused());
        _providerStatus[provider] = ProviderStatus.Active;

        _asset.forceApprove(provider, type(uint256).max);

        // Set new target allocations so the unpaused provider receives deposits immediately.
        // Subject to rebalanceCooldown — if a rebalance occurred recently, the caller must
        // wait for the cooldown to expire before unpausing.
        _setRebalanceTargets(newRatios);

        emit ProviderUnpaused(provider);
    }

    /// @inheritdoc IErnVaultV2
    function emergencyExitProvider(address provider) external onlyRole(DEFAULT_ADMIN_ROLE) nonReentrant {
        address hodlProvider = _providers[_providers.length - 1]; // single read, not worth caching full array
        // slither-disable-next-line reentrancy-no-eth
        (uint256 newHodlAlloc, uint256 recovered) = VaultEmergencyLib.exit(
            provider,
            _isProvider[provider],
            _providerStatus[provider],
            hodlProvider,
            targetAllocation[provider],
            targetAllocation[hodlProvider]
        );

        _providerStatus[provider] = ProviderStatus.Exited;
        targetAllocation[provider] = 0;
        _asset.forceApprove(provider, 0);
        targetAllocation[hodlProvider] = newHodlAlloc;

        emit ProviderEmergencyExited(provider, recovered);
    }

    /// @inheritdoc IErnVaultV2
    function providerStatus(address provider) external view returns (ProviderStatus) {
        require(_isProvider[provider], InvalidProvider());
        return _providerStatus[provider];
    }

    // ========== RESCUABLE HOOKS ==========

    /// @dev Underlying asset and reward token cannot be rescued from the Vault
    function _isProtectedToken(address token) internal view override returns (bool) {
        return token == address(_asset) || token == address(_rewardToken);
    }

    /// @dev Restrict rescue operations to default admin role
    function _authorizeRescue() internal view override {
        require(hasRole(DEFAULT_ADMIN_ROLE, msg.sender), UnauthorizedRescue());
    }

    // ========== UUPS ==========

    /// @dev Upgrade authorization is delegated to governance timelock via GOVERNANCE_ROLE.
    function _authorizeUpgrade(address) internal override onlyRole(GOVERNANCE_ROLE) {}

    // ========== INTERNAL: DEPOSIT / WITHDRAW ==========

    /// @dev Shared deposit logic: pull assets from caller, mint shares to `receiver`, distribute to providers.
    ///      When `providerRatios` is non-empty, distribute by those ratios and enforce margin afterwards.
    function _depositInternal(uint256 assets, address receiver, uint256[] memory providerRatios)
        internal
        returns (uint256 shares)
    {
        require(assets != 0, ZeroAmount());
        shares = previewDeposit(assets);
        require(shares != 0, ZeroAmount());

        _asset.safeTransferFrom(msg.sender, address(this), assets);
        _mint(receiver, shares);

        if (providerRatios.length > 0) {
            _validateRatioSum(providerRatios);
            (uint256[] memory snap, uint256 snapTotal) = _snapshotDeposits();
            _distributeToProviders(assets, providerRatios, BPS_BASE);
            _checkAllocationDrift(snap, snapTotal);
        } else {
            uint256[] memory ratios = _targetRatios();
            _distributeToProviders(assets, ratios, BPS_BASE);
        }

        emit Deposit(msg.sender, receiver, assets, shares);
    }

    /// @dev Shared withdraw logic: burn shares from `owner_`, pull assets from providers, transfer to `receiver`.
    ///      When `providerRatios` is non-empty, pull by those ratios and enforce margin afterwards.
    function _withdrawInternal(uint256 assets, address receiver, address owner_, uint256[] memory providerRatios)
        internal
        returns (uint256 shares)
    {
        require(assets != 0, ZeroAmount());
        shares = previewWithdraw(assets);
        require(balanceOf(owner_) >= shares, InsufficientBalance());

        _executeWithdrawal(assets, shares, receiver, owner_, providerRatios);
    }

    /// @dev Shared redeem logic: convert shares to assets, burn, pull from providers, transfer to `receiver`.
    ///      When `providerRatios` is non-empty, pull by those ratios and enforce margin afterwards.
    function _redeemInternal(uint256 shares, address receiver, address owner_, uint256[] memory providerRatios)
        internal
        returns (uint256 assets)
    {
        require(shares != 0, ZeroAmount());
        require(balanceOf(owner_) >= shares, InsufficientBalance());

        assets = previewRedeem(shares);
        require(assets != 0, ZeroAmount());

        _executeWithdrawal(assets, shares, receiver, owner_, providerRatios);
    }

    /// @dev Shared withdraw/redeem execution: spend allowance, burn shares, pull assets from
    ///      providers (weighted or custom ratios), transfer to receiver, and emit Withdraw.
    function _executeWithdrawal(
        uint256 assets,
        uint256 shares,
        address receiver,
        address owner_,
        uint256[] memory providerRatios
    ) internal {
        if (msg.sender != owner_) {
            _spendAllowance(owner_, msg.sender, shares);
        }

        _burn(owner_, shares);

        if (providerRatios.length > 0) {
            _validateRatioSum(providerRatios);
            (uint256[] memory snap, uint256 snapTotal) = _snapshotDeposits();
            _pullFromProviders(assets, providerRatios, BPS_BASE);
            _checkAllocationDrift(snap, snapTotal);
        } else {
            (uint256[] memory weights, uint256 total) = _withdrawWeights();
            _pullFromProviders(assets, weights, total);
        }

        _asset.safeTransfer(receiver, assets);

        emit Withdraw(msg.sender, receiver, owner_, assets, shares);
    }

    // ========== INTERNAL: PROVIDER DISTRIBUTION ==========

    /// @dev Split `assets` across active providers proportional to `weights` (summing to `denominator`).
    ///      Uses a running `totalWeight` accumulator: when it reaches `denominator` the current
    ///      provider is the last with a non-zero weight, so it receives `remaining` (absorbing dust).
    ///      `weights` may be shorter than `_providers.length`; missing entries are treated as 0.
    function _distributeToProviders(uint256 assets, uint256[] memory weights, uint256 denominator) internal {
        address[] memory providers = _providers;
        uint256 remaining = assets;
        uint256 weightsLen = weights.length;
        uint256 totalWeight;

        for (uint256 i; i < weightsLen;) {
            uint256 w = weights[i];
            if (w > 0) {
                totalWeight += w;

                // Last weighted provider: assign all remaining to absorb rounding dust.
                if (totalWeight == denominator) {
                    IProvider(providers[i]).deposit(remaining);
                    break;
                } else {
                    uint256 amount = Math.mulDiv(assets, w, denominator);
                    if (amount > 0) {
                        IProvider(providers[i]).deposit(amount);
                        unchecked {
                            remaining -= amount;
                        }
                    }
                }
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Withdraw `assets` from active providers proportional to `weights` (summing to `denominator`).
    ///      Uses a running `totalWeight` accumulator: when it reaches `denominator` the current
    ///      provider is the last with a non-zero weight, so it withdraws `remaining` (absorbing dust).
    function _pullFromProviders(uint256 assets, uint256[] memory weights, uint256 denominator) internal {
        address[] memory providers = _providers;
        uint256 remaining = assets;
        uint256 weightsLen = weights.length;
        uint256 totalWeight;

        for (uint256 i; i < weightsLen;) {
            uint256 w = weights[i];
            if (w > 0) {
                totalWeight += w;

                // Last weighted provider: withdraw all remaining to absorb rounding dust.
                if (totalWeight == denominator) {
                    IProvider(providers[i]).withdraw(remaining);
                    break;
                } else {
                    // Round up so intermediate providers absorb rounding dust, ensuring the
                    // last provider's `remaining` never exceeds its deposited cap (ERN-618).
                    uint256 amount = Math.mulDiv(assets, w, denominator, Math.Rounding.Ceil);
                    // Clamp to actual provider assets to prevent over-withdrawal.
                    uint256 toWithdraw = Math.min(amount, IProvider(providers[i]).totalAssets());
                    if (toWithdraw > 0) {
                        IProvider(providers[i]).withdraw(toWithdraw);
                        unchecked {
                            remaining -= toWithdraw;
                        }
                    }
                }
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Validates that a ratios array has at most _providers.length entries and sums to BPS_BASE.
    ///      Missing trailing entries are implicitly 0.
    function _validateRatioSum(uint256[] memory ratios) internal view {
        address[] memory providers = _providers;
        require(ratios.length <= providers.length, InvalidAllocations());
        uint256 sum;
        uint256 ratioLen = ratios.length;
        for (uint256 i; i < ratioLen;) {
            if (!_isActive(providers[i])) require(ratios[i] == 0, InvalidAllocations());
            sum += ratios[i];
            unchecked {
                ++i;
            }
        }
        require(sum == BPS_BASE, InvalidAllocations());
    }

    /// @dev Build BPS ratios from target allocations.
    function _targetRatios() internal view returns (uint256[] memory ratios) {
        address[] memory providers = _providers;
        uint256 len = providers.length;
        ratios = new uint256[](len);
        for (uint256 i; i < len;) {
            ratios[i] = targetAllocation[providers[i]];
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Fetch per-provider withdrawable liquidity and total (active providers only).
    ///      Each provider's weight is min(totalDeposited, totalAssets) — the actual amount the
    ///      vault can pull from that provider. When a provider has losses (totalAssets < totalDeposited),
    ///      totalAssets caps the weight so that withdrawal routing respects actual liquidity and
    ///      asymmetric losses are socialized across providers instead of reverting.
    ///      Returns total=0 when no active providers have withdrawable liquidity.
    function _withdrawWeights() internal view returns (uint256[] memory weights, uint256 total) {
        address[] memory providers = _providers;
        uint256 len = providers.length;
        weights = new uint256[](len);
        for (uint256 i; i < len;) {
            address provider = providers[i];
            if (_isActive(provider)) {
                uint256 deposited = IProvider(provider).totalDeposited();
                uint256 assets = IProvider(provider).totalAssets();
                weights[i] = Math.min(deposited, assets);
                total += weights[i];
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Snapshots each non-exited provider's deposited capital and the total.
    function _snapshotDeposits() internal view returns (uint256[] memory cached, uint256 total) {
        address[] memory providers = _providers;
        uint256 len = providers.length;
        cached = new uint256[](len);
        for (uint256 i; i < len;) {
            address provider = providers[i];
            if (_providerStatus[provider] != ProviderStatus.Exited) {
                cached[i] = IProvider(provider).totalDeposited();
                total += cached[i];
            }
            unchecked {
                ++i;
            }
        }
    }

    /// @dev Reverts unless every provider is either within the margin band or has strictly
    ///      improved its drift compared to the pre-operation snapshot.
    ///      For paused providers, deposited capital must not increase; non-zero balances are
    ///      allowed as long as they stay the same or decrease.
    function _checkAllocationDrift(uint256[] memory beforeCached, uint256 beforeTotal) internal view {
        uint256 margin = allocationMargin;
        address[] memory providers = _providers;
        uint256 len = providers.length;

        // Fetch current (post-operation) state
        uint256 afterTotal;
        uint256[] memory afterCached = new uint256[](len);
        for (uint256 i; i < len;) {
            address provider = providers[i];
            if (_providerStatus[provider] != ProviderStatus.Exited) {
                afterCached[i] = IProvider(provider).totalDeposited();
                afterTotal += afterCached[i];
            }
            unchecked {
                ++i;
            }
        }

        if (afterTotal == 0) return;

        for (uint256 i; i < len;) {
            address provider = providers[i];
            ProviderStatus status = _providerStatus[provider];
            if (status == ProviderStatus.Exited) {
                unchecked {
                    ++i;
                }
                continue;
            }

            if (status == ProviderStatus.Paused) {
                if (afterCached[i] > beforeCached[i]) {
                    revert AllocationOutsideMargin(provider);
                }
                unchecked {
                    ++i;
                }
                continue;
            }

            uint256 target = targetAllocation[provider];
            uint256 afterBps = Math.mulDiv(afterCached[i], BPS_BASE, afterTotal);
            uint256 afterDrift;
            unchecked {
                afterDrift = afterBps > target ? afterBps - target : target - afterBps;
            }

            if (afterDrift <= margin) {
                unchecked {
                    ++i;
                }
                continue;
            }

            if (beforeTotal != 0) {
                uint256 beforeBps = Math.mulDiv(beforeCached[i], BPS_BASE, beforeTotal);
                uint256 beforeDrift;
                unchecked {
                    beforeDrift = beforeBps > target ? beforeBps - target : target - beforeBps;
                }
                if (afterDrift < beforeDrift) {
                    unchecked {
                        ++i;
                    }
                    continue;
                }
            }

            revert AllocationOutsideMargin(provider);
        }
    }

    // ========== INTERNAL: EMERGENCY HELPERS ==========

    /// @dev Returns true if the provider is not paused
    function _isActive(address provider) internal view returns (bool) {
        return _providerStatus[provider] == ProviderStatus.Active;
    }

    /// @dev Sum of withdrawable liquidity across active providers.
    ///      Provider.withdraw() is capped by totalDeposited, and the underlying may have
    ///      suffered losses, so withdrawable = min(totalDeposited, totalAssets) per provider.
    function _withdrawableLiquidity() internal view returns (uint256 total) {
        address[] memory providers = _providers;
        uint256 len = providers.length;
        for (uint256 i; i < len;) {
            address provider = providers[i];
            if (_isActive(provider)) {
                uint256 deposited = IProvider(provider).totalDeposited();
                uint256 assets = IProvider(provider).totalAssets();
                total += Math.min(deposited, assets);
            }
            unchecked {
                ++i;
            }
        }
    }
}
