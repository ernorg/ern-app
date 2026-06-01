# Pashov AI Security Review — ErnVaultV2

**Commit:** `b73adecc` (origin/main)
**Date:** 2026-03-14
**Auditor:** Pashov AI Solidity Auditor (4-agent parallel vector scan)
**Result: 0 CRITICAL | 0 HIGH | 1 MEDIUM | 1 LOW | 1 BELOW THRESHOLD**

---

## Scope

|                                  |                                                        |
| -------------------------------- | ------------------------------------------------------ |
| **Mode**                         | ALL (`apps/platform/contracts/v2/src`)                 |
| **Files reviewed**               | `ErnVaultV2.sol` · `RewardStreaming.sol` · `Provider.sol`<br>`AaveV3Provider.sol` · `HodlProvider.sol` · `SparkProvider.sol`<br>`VaultEmergencyLib.sol` · `VaultRebalanceLib.sol` · `Rescuable.sol`<br>`UniswapV3SwapRouter.sol` · `UniswapV3TwapSwapRouter.sol` · `UniswapV3BaseSwapRouter.sol`<br>`OracleLib.sol` |
| **Confidence threshold (1-100)** | 75                                                     |

---

## Findings

[80] **1. Fee-on-Transfer Asset Causes Share Overcounting and Provider Deposit Failure**

`ErnVaultV2._depositInternal` · Confidence: 80

**Description**

`_depositInternal` mints shares calculated from the nominal `assets` amount then immediately attempts to distribute the same `assets` amount to providers via `safeTransferFrom`, but if the underlying asset charges a fee on transfer the vault receives less than `assets`, causing the subsequent provider `deposit()` calls (which attempt to pull the full `assets` from the vault) to revert or — if somehow completed — leave providers with an inflated `_totalDeposited` relative to actual token balances, corrupting share-price accounting for all depositors.

**Fix**

```diff
- _asset.safeTransferFrom(msg.sender, address(this), assets);
- _mint(receiver, shares);
+ uint256 balBefore = _asset.balanceOf(address(this));
+ _asset.safeTransferFrom(msg.sender, address(this), assets);
+ uint256 received = _asset.balanceOf(address(this)) - balBefore;
+ require(received == assets, FeeOnTransferNotSupported());
+ _mint(receiver, shares);
```

---

[75] **2. Zero-Amount Fee Transfer Can DoS All Harvests**

`ErnVaultV2.harvest` · Confidence: 75

**Description**

When `protocolFeeBps` is non-zero but the computed fee rounds to zero via integer division (e.g., a very small `totalRewardAmount` with a low fee BPS), `_rewardToken.safeTransfer(feeRecipient, 0)` is called unconditionally — tokens that revert on zero-amount transfers (e.g., certain USDT deployments, LEND) will cause every harvest to revert, permanently blocking reward streaming.

**Fix**

```diff
- fee = Math.mulDiv(totalRewardAmount, protocolFeeBps, BPS_BASE);
- _rewardToken.safeTransfer(feeRecipient, fee);
+ fee = Math.mulDiv(totalRewardAmount, protocolFeeBps, BPS_BASE);
+ if (fee > 0) _rewardToken.safeTransfer(feeRecipient, fee);
```

---

|   |   | **Below Confidence Threshold** |
|---|---|---|

---

[55] **3. Short TWAP Window Allows Cheap Oracle Manipulation**

`UniswapV3TwapSwapRouter.swap` · Confidence: 55

**Description**

`twapWindow` is an immutable set at construction with no minimum enforcement beyond `> 0`; a deployer can set a window of seconds rather than the recommended 30+ minutes, allowing a post-Merge validator controlling consecutive blocks to hold the pool's price at a manipulated level across the full window and push `_computeTwapFloor` to return an artificially low minimum, causing the vault's harvest swap to execute at a significantly worse rate than the true market price.

---

## Findings List

| # | Confidence | Title |
|---|---|---|
| 1 | [80] | Fee-on-Transfer Asset Causes Share Overcounting and Provider Deposit Failure |
| 2 | [75] | Zero-Amount Fee Transfer Can DoS All Harvests |
| | | **Below Confidence Threshold** |
| 3 | [55] | Short TWAP Window Allows Cheap Oracle Manipulation |

---

> ⚠️ This review was performed by an AI assistant. AI analysis can never verify the complete absence of vulnerabilities and no guarantee of security is given. Team security reviews, bug bounty programs, and on-chain monitoring are strongly recommended. For a consultation regarding your projects' security, visit [https://www.pashov.com](https://www.pashov.com)
