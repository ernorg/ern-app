# Gas Optimization Log

## Baseline (ErnVaultV2 size: 24,009 bytes / 24,240 init)

| Benchmark | Gas |
|-----------|-----|
| test_gas_claimRewards | 115,991 |
| test_gas_deposit_simple | 214,233 |
| test_gas_deposit_withClaimRewards | 217,825 |
| test_gas_earned | 30,444 |
| test_gas_harvest_allProviders | 327,606 |
| test_gas_harvest_singleProvider | 235,892 |
| test_gas_rebalance | 178,645 |
| test_gas_redeem_simple | 225,179 |
| test_gas_withdraw_simple | 211,339 |
| test_gas_withdraw_withClaimRewards | 212,650 |
| test_gas_withdraw_withRatios | 288,992 |

---

## Batch 1: Phase 1 (Storage caching) + Phase 2 (Unchecked arithmetic) + Phase 3.1/3.2 (Control flow)

**Changes:**
- Cache `_providers` as memory array + `_providers.length` in all loop functions
- Cache `_providers[i]` as local `provider` variable in all loop bodies
- `unchecked { ++i }` on all for-loop counters across ErnVaultV2, VaultRebalanceLib
- `unchecked` on safe arithmetic: `remaining -= amount`, abs-diff in drift checks
- Early return in `_rewardPerToken()` when `elapsed == 0`
- Skip duplicate `_updateRewards(to)` when `to == from` in `_update()`

**ErnVaultV2 size:** 24,009 → 23,735 (-274 bytes, headroom 841)

| Benchmark | Before | After | Delta |
|-----------|--------|-------|-------|
| claimRewards | 115,991 | 115,633 | -358 |
| deposit_simple | 214,233 | 213,294 | -939 |
| deposit_withClaimRewards | 217,825 | 216,132 | -1,693 |
| earned | 30,444 | 30,463 | +19 |
| harvest_allProviders | 327,606 | 327,625 | +19 |
| harvest_singleProvider | 235,892 | 235,911 | +19 |
| rebalance | 178,645 | 176,853 | -1,792 |
| redeem_simple | 225,179 | 223,081 | -2,098 |
| withdraw_simple | 211,339 | 209,241 | -2,098 |
| withdraw_withClaimRewards | 212,650 | 209,797 | -2,853 |
| withdraw_withRatios | 288,992 | 285,564 | -3,428 |

**Decision:** KEEP — significant gas savings across all hot paths, size decreased.

---

## Batch 2: Phase 6 — Storage Packing

**Changes:**
- Pack `feeRecipient` (address) + `protocolFeeBps` (uint16) + `allocationMargin` (uint16) into 1 slot
- Pack `governanceTimelock` (address) + `maxAllocationPerProvider` (uint16) into 1 slot
- Update interface `allocationMargin()` return type to uint16

**ErnVaultV2 size:** 23,735 → 23,951 (+216 bytes, headroom 625)

| Benchmark | Before | After | Delta |
|-----------|--------|-------|-------|
| claimRewards | 115,633 | 115,633 | 0 |
| deposit_simple | 213,294 | 213,267 | -27 |
| deposit_withClaimRewards | 216,132 | 216,105 | -27 |
| earned | 30,463 | 30,463 | 0 |
| harvest_allProviders | 327,625 | 325,439 | -2,186 |
| harvest_singleProvider | 235,911 | 233,725 | -2,186 |
| rebalance | 176,853 | 176,862 | +9 |
| redeem_simple | 223,081 | 223,054 | -27 |
| withdraw_simple | 209,241 | 209,214 | -27 |
| withdraw_withClaimRewards | 209,797 | 209,770 | -27 |
| withdraw_withRatios | 285,564 | 268,497 | -17,067 |

**Decision:** KEEP — harvest saves 2,186 gas, withdraw_withRatios saves 17,067 gas from cold SLOAD elimination.

---

