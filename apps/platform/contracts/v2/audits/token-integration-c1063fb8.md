# Token Integration Analysis — ErnVaultV2

**Commit:** `c1063fb8` (origin/main)
**Date:** 2026-03-14
**Auditor:** Trail of Bits Token Integration Analyzer (`/building-secure-contracts:token-integration-analyzer`)
**Result:** 0 CRITICAL | 1 HIGH | 4 MEDIUM | 5 LOW/INFO

---

## Scope

|                          |                                                        |
| ------------------------ | ------------------------------------------------------ |
| **Mode**                 | Token Integration Analysis                             |
| **Analysis type**        | Token integration (protocol integrating external tokens) + Token implementation (ERC20/ERC4626 vault share token) |
| **Files reviewed**       | All 21 files in `src/` — 13 implementation files (`ErnVaultV2.sol` · `RewardStreaming.sol` · `Provider.sol` · `AaveV3Provider.sol` · `HodlProvider.sol` · `SparkProvider.sol` · `VaultEmergencyLib.sol` · `VaultRebalanceLib.sol` · `Rescuable.sol` · `UniswapV3SwapRouter.sol` · `UniswapV3TwapSwapRouter.sol` · `UniswapV3BaseSwapRouter.sol` · `OracleLib.sol`) + 8 interface files (`IErnVaultV2.sol` · `IProvider.sol` · `ISwapRouter.sol` · `IHodlProvider.sol` · `IRescuable.sol` · `IAavePool.sol` · `IUniswapV3.sol` · `IUniswapV3Pool.sol`) |
| **Spec docs reviewed**   | `docs/contracts/README.md` · `docs/contracts/security.md` |
| **Framework**            | Building Secure Contracts — Token Integration Checklist + Weird ERC20 Database |

---

## Executive Summary

**Token Types Analyzed:**
- Vault share token (ERC20/ERC4626 implementation)
- Underlying asset integration (e.g. USDC — 6 decimals)
- Reward token integration (e.g. WBTC — 8 decimals)
- Receipt tokens (aTokens from Aave/Spark)
- Uniswap V3 router interactions

**Overall Risk Level: LOW-MEDIUM**

The codebase demonstrates strong token integration practices for its intended use case (standard ERC20 tokens like USDC and WBTC). Consistent use of OpenZeppelin SafeERC20, balance-delta verification for swaps, CEI pattern + ReentrancyGuard, and virtual shares offset for donation attack protection. The primary risk vector is deploying with non-standard tokens (fee-on-transfer, rebasing), which should be mitigated through deployment procedures.

---

## Findings

### [H-01] Permissionless `addApproval()` on Swap Routers

`UniswapV3BaseSwapRouter.sol:35-38` · Severity: HIGH

**Description**

Anyone can call `addApproval(token)` to approve any token for the Uniswap router on behalf of the swap router contract. While the swap router only holds tokens transiently during swaps (atomic within `harvest()`), this creates risk: if tokens are accidentally sent to the router, they could be swapped away by anyone constructing the right Uniswap transaction.

```solidity
function addApproval(address token) external {
    if (token == address(0)) revert ZeroAddress();
    IERC20(token).forceApprove(address(uniswapRouter), type(uint256).max);
}
```

**Impact:** LOW in practice (router holds tokens only transiently), but the pattern is unsafe by design.

**Recommendation:** Add access control (e.g., `onlyOwner` or a vault-only check), or approve exact amounts per-swap rather than max approvals.

---

### [M-01] No Validation of Token Properties at Initialization

`ErnVaultV2.sol:150-182` · Severity: MEDIUM

**Description**

The vault does not validate that the underlying asset and reward token are not the same token, are not fee-on-transfer tokens, are not rebasing tokens, or support standard ERC20 semantics. While on-chain detection of all weird patterns is impractical, a basic `require(asset_ != rewardToken_)` check is missing.

**Recommendation:** Add `require(asset_ != rewardToken_)` at minimum. Document token requirements in a deployment checklist.

---

### [M-02] Fee-on-Transfer Tokens Not Handled

`ErnVaultV2.sol:678`, `Provider.sol:83`, `Provider.sol:93` · Severity: MEDIUM

**Description**

Multiple locations assume `amount transferred == amount received`:

1. `_depositInternal`: mints shares based on `assets` parameter, not actual received amount
2. `Provider.deposit`: calls `_deposit(assets)` with the nominal amount after `safeTransferFrom`
3. `Provider.withdraw`: sends `assets` via `safeTransfer`, assumes provider holds exactly that amount

If the underlying asset charges a transfer fee, deposits would credit more shares than actual assets received, `_totalDeposited` would overcount actual holdings, and withdrawals would revert.

**Impact:** The vault is intended for standard tokens (USDC, WBTC) which do not charge fees. This is a deployment constraint, not a runtime bug with the intended tokens.

**Recommendation:** Document explicitly in deployment checklist. Consider a balance-delta pattern for deposits if future tokens may charge fees.

---

### [M-03] Rebasing Tokens Not Handled

`Provider.sol:40-41` · Severity: MEDIUM

**Description**

The protocol uses internal accounting (`_totalDeposited` in Provider) which would diverge from actual balances if either the underlying or reward token rebases. `HodlProvider._totalAssets()` correctly uses `balanceOf`, but `_totalDeposited` would not adjust — yield calculation (`totalAssets - totalDeposited`) would produce incorrect results.

**Recommendation:** Document that rebasing tokens are not supported.

---

### [M-04] Aave Withdrawal Rounding May Cause Sporadic Reverts

`AaveV3Provider.sol:62-63` · Severity: MEDIUM

**Description**

```solidity
uint256 withdrawn = pool.withdraw(address(_asset), assets, address(this));
require(withdrawn == assets, WithdrawMismatch());
```

Aave V3 withdrawals can return slightly less than requested due to rounding in interest accrual (off-by-1 wei). The strict equality check could cause sporadic reverts on withdrawals.

**Recommendation:** Consider `require(withdrawn >= assets - 1, WithdrawMismatch())` or document why strict equality is safe based on testing against live Aave.

---

### [M-05] Reward Token Not Protected in Swap Routers

`UniswapV3SwapRouter.sol`, `UniswapV3TwapSwapRouter.sol` · Severity: MEDIUM

**Description**

The swap router contracts don't extend `Rescuable` and have no mechanism to recover stuck tokens. If a swap partially fails or tokens are sent to the router, they could be stranded. Combined with H-01 (permissionless `addApproval`), stuck tokens could be drained by anyone.

**Recommendation:** Add `Rescuable` to the base swap router, or add a permissioned `rescueToken` function.

---

### [L-01] `maxDeposit` / `maxMint` Return `type(uint256).max`

`ErnVaultV2.sol:287-293` · Severity: LOW

Per ERC4626, these should reflect actual constraints. The vault has no deposit cap, but provider-level constraints (e.g., Aave supply caps) could prevent arbitrarily large deposits.

---

### [L-02] OracleLib Tick Range — Validated Internally

`OracleLib.sol:58,101` · Severity: LOW

The `arithmeticMeanTick` from `consult()` is not explicitly checked before being passed to `getSqrtRatioAtTick()`. However, `getSqrtRatioAtTick()` already enforces `absTick <= MAX_TICK` and reverts with `InvalidTick()` if out of range (line 101), so out-of-range ticks would revert safely. This is informational only — no missing validation.

---

### [L-03] Rescue Function Sends Full Balance Only

`Rescuable.sol:30-39` · Severity: LOW

`rescue()` always sends the full balance of the token. No partial rescue is possible.

---

### [L-04] Non-string Metadata Tokens Incompatible

`ErnVaultV2.sol:185-186` · Severity: LOW

`_initializeTokenMetadata` calls `IERC20Metadata(asset_).symbol()`. Tokens returning `bytes32` instead of `string` (like MKR) would cause initialization to revert. This is a deployment-time issue only.

---

### [L-05] Blocklisted Vault Address Would Freeze All Funds

Severity: LOW (inherent risk)

If the vault address is blocklisted by USDC/USDT, all operations halt with no recovery path. Emergency exit would also fail. This is an inherent risk of using blocklistable tokens, mitigated only by monitoring.

---

## Weird ERC20 Pattern Coverage

| Pattern | Status | Notes |
|---------|--------|-------|
| Reentrant calls (ERC777) | PASS | `nonReentrant` + CEI pattern |
| Missing return values | PASS | SafeERC20 throughout |
| Fee on transfer | FAIL | Not handled (see M-02) |
| Balance modifications (rebasing) | FAIL | Not handled (see M-03) |
| Upgradable tokens (USDC) | ACCEPTABLE | Standard DeFi risk |
| Flash mintable | PASS | Virtual shares offset protects |
| Blocklists (USDC, USDT) | KNOWN RISK | No practical mitigation |
| Pausable tokens | ACCEPTABLE | Low probability with USDC |
| Approval race (USDT) | PASS | `forceApprove` used |
| Revert on zero transfer | INFO | Zero checks on user entry points, but `harvest()` can call `safeTransfer(feeRecipient, fee)` when `fee` rounds to 0 (if `protocolFeeBps > 0` and yield is tiny). Tokens reverting on zero-value transfers would break harvests. |
| Low decimals (USDC: 6) | PASS | Excellent precision handling |
| High decimals | PASS | Math handles up to 24+ decimals |
| Non-string metadata (MKR) | INFO | Would fail at deployment (see L-04) |
| No revert on failure (ZRX) | PASS | SafeERC20 checks return values |
| Large approvals (UNI, COMP) | ACCEPTABLE | USDC handles max approvals |

---

## ERC4626 Conformity

| Check | Status |
|-------|--------|
| `deposit` returns shares | PASS |
| `withdraw` returns shares | PASS |
| `redeem` returns assets | PASS |
| `mint` returns assets | PASS |
| `convertToShares` / `convertToAssets` | PASS |
| `maxDeposit` / `maxMint` | INFO (returns max uint) |
| `maxWithdraw` / `maxRedeem` | PASS |
| `previewDeposit` / `previewMint` | PASS (correct rounding) |
| `previewWithdraw` / `previewRedeem` | PASS (correct rounding) |
| `totalAssets` | PASS |
| Share transfers update accounting | PASS |
| Donation attack protection | PASS (DECIMALS_OFFSET=6) |

---

## Owner Privileges Assessment

| Privilege | Role | Timelock | Risk |
|-----------|------|----------|------|
| Upgrade vault logic | GOVERNANCE_ROLE | 48h | MEDIUM |
| Approve new router | GOVERNANCE_ROLE | 48h | LOW |
| Revoke router | DEFAULT_ADMIN_ROLE | Instant | LOW (emergency) |
| Change fee (up to 20%) | DEFAULT_ADMIN_ROLE | Instant | LOW (capped) |
| Pause/exit providers | DEFAULT_ADMIN_ROLE | Instant | MEDIUM |
| Change allocation targets | ASSET_MANAGER_ROLE | 24h cooldown | LOW |
| No arbitrary mint | — | — | PASS |

---

## Integration Safety Summary

| Category | Status |
|----------|--------|
| SafeERC20 for all transfers | PASS |
| ForceApprove for approvals | PASS |
| Balance-delta for swap verification | PASS |
| CEI pattern for reward claims | PASS |
| Reentrancy guard on all entry points | PASS |
| Virtual shares for donation protection | PASS |
| Rounding direction correct (ERC4626) | PASS |
| Fee-on-transfer handling | FAIL (not supported — deployment constraint) |
| Rebasing token handling | FAIL (not supported — deployment constraint) |
