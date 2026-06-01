# N E M E S I S — Full Audit Report

**Commit:** `713beae9` (origin/main)
**Date:** 2026-03-13
**Auditor:** Nemesis (Feynman + State Inconsistency iterative loop)
**Result: 0 CRITICAL | 0 HIGH | 0 MEDIUM | 4 LOW**

## Scope
- Language: Solidity 0.8.25
- Modules analyzed: ErnVaultV2, RewardStreaming, Provider, AaveV3Provider, SparkProvider, HodlProvider, VaultRebalanceLib, VaultEmergencyLib, UniswapV3SwapRouter, UniswapV3TwapSwapRouter, UniswapV3BaseSwapRouter, OracleLib, Rescuable
- Functions analyzed: 55
- Coupled state pairs mapped: 5
- Mutation paths traced: 18
- Nemesis loop iterations: 2 (converged after Pass 1 + Pass 2)

---

## Phase 0: Attacker Recon

```
LANGUAGE: Solidity 0.8.25 (auto-overflow checks)

ATTACK GOALS:
  1. Drain vault underlying assets (withdraw more than deposited)
  2. Steal/inflate reward tokens (claim more than entitled)
  3. Manipulate share price for profit (donation/inflation attacks)
  4. Extract yield via harvest MEV (sandwich, frontrun)
  5. Lock/grief user funds (prevent withdrawals)

NOVEL CODE (highest bug density):
  - RewardStreaming.sol — Custom Synthetix-style implementation
  - VaultRebalanceLib.sol — Custom drift invariant & movement logic
  - Options-based deposit/withdraw with custom provider ratios + margin check
  - Harvest flow: provider → router → swap → reward streaming
  - UniswapV3TwapSwapRouter — TWAP oracle integration for on-chain slippage

VALUE STORES:
  - Providers: hold underlying (aTokens/spTokens/raw balance)
  - Vault: holds reward tokens during streaming
  - Shares: ERC20 claim on underlying

INITIAL COUPLING HYPOTHESIS:
  PAIR 1: rewardPerTokenStored/lastUpdateTime ↔ totalSupply()
  PAIR 2: userRewardPerToken[u]/accruedRewards[u] ↔ balanceOf(u)
  PAIR 3: _totalDeposited (Provider) ↔ actual protocol balance
  PAIR 4: targetAllocation[provider] ↔ _providerStatus[provider]
  PAIR 5: sum(targetAllocation) ↔ BPS_BASE (10,000)
  PAIR 6: rewardRate/periodFinish ↔ actual reward token balance

PRIORITY ORDER:
  1. RewardStreaming — appears in goals 2 + 4, novel code
  2. ErnVaultV2 deposit/withdraw — appears in goals 1 + 3
  3. Harvest flow — appears in goals 2 + 4
  4. Rebalance/moveFunds — appears in goal 5
  5. TWAP swap router — appears in goal 4
```

---

## Phase 1: Dual Mapping + Cross-Reference

### 1A: Function-State Matrix

| Function | Reads | Writes | Guards | External Calls |
|---|---|---|---|---|
| `deposit/mint` | totalAssets, totalSupply | shares (mint), provider deposits | nonReentrant | Provider.deposit() |
| `withdraw/redeem` | totalAssets, totalSupply, balanceOf | shares (burn), provider withdrawals | nonReentrant | Provider.withdraw() |
| `_update` | rewardPerTokenStored, userRewardPerToken, accruedRewards, balanceOf | rewardPerTokenStored, lastUpdateTime, userRewardPerToken, accruedRewards, balances | internal | none |
| `harvest` | provider totalAssets/totalDeposited, rewardToken balance | rewardRate, periodFinish, lastUpdateTime, rewardPerTokenStored | nonReentrant, HARVESTER_ROLE | Provider.harvest(), SwapRouter.swap() |
| `claimRewards` | accruedRewards | accruedRewards=0 | nonReentrant | rewardToken.transfer() |
| `rebalance` | targetAllocation, providerStatus, totalDeposited | targetAllocation, lastRebalanceTimestamp, provider deposits | nonReentrant, ASSET_MANAGER | Provider.deposit/withdraw() |
| `moveFunds` | targetAllocation, totalDeposited | provider deposits | nonReentrant, ASSET_MANAGER | Provider.deposit/withdraw() |
| `pauseProvider` | providerStatus, targetAllocation | providerStatus, targetAllocation | DEFAULT_ADMIN | none |
| `emergencyExitProvider` | providerStatus, targetAllocation | providerStatus, targetAllocation, provider deposits | nonReentrant, DEFAULT_ADMIN | Provider.withdrawAll(), HodlProvider.deposit() |
| `Provider.deposit` | _totalDeposited | _totalDeposited, protocol balance | onlyVault | pool.supply() |
| `Provider.withdraw` | _totalDeposited | _totalDeposited, protocol balance | onlyVault | pool.withdraw() |
| `Provider.harvest` | _totalAssets, _totalDeposited | protocol balance | onlyVault | pool.withdraw() |
| `TwapRouter.swap` | twapPools, twapWindow, maxDeviationBps | none | none | pool.observe(), uniswapRouter.exactInputSingle() |
| `TwapRouter.setTwapPool` | none | twapPools | onlyOwner | pool.token0(), pool.token1() |

### 1B: Coupled State Dependency Map

| Pair | State A | State B | Invariant |
|------|---------|---------|-----------|
| 1 | `rewardPerTokenStored` / `lastUpdateTime` | `totalSupply()` | Must be updated before supply changes |
| 2 | `userRewardPerToken[u]` / `accruedRewards[u]` | `balanceOf(u)` | Must be updated before user balance changes |
| 3 | `_totalDeposited` (Provider) | Actual protocol balance | Tracks vault principal only (yield excluded) |
| 4 | `targetAllocation[p]` | `_providerStatus[p]` | Exited/Paused providers must have allocation=0 |
| 5 | `sum(targetAllocation)` | `BPS_BASE` (10,000) | Allocations must always sum to 10,000 |

### 1C: Cross-Reference — Sync Status

```
┌────────────────────────┬──────────┬──────────┬─────────────┬──────────────┐
│ Function               │ Updates  │ Updates  │ Pair        │ Sync Status  │
│                        │ State A  │ State B  │             │              │
├────────────────────────┼──────────┼──────────┼─────────────┼──────────────┤
│ _update (mint/burn/tx) │ balances │ rewards  │ PAIR 1 & 2  │ ✓ SYNCED     │
│ deposit/mint           │ supply   │ rewards  │ PAIR 1      │ ✓ SYNCED     │
│ withdraw/redeem/burn   │ supply   │ rewards  │ PAIR 1      │ ✓ SYNCED     │
│ transfer               │ balances │ rewards  │ PAIR 2      │ ✓ SYNCED     │
│ Provider.deposit()     │ deposited│ protocol │ PAIR 3      │ ✓ SYNCED     │
│ Provider.withdraw()    │ deposited│ protocol │ PAIR 3      │ ✓ SYNCED     │
│ Provider.harvest()     │ protocol │ deposited│ PAIR 3      │ ✓ (no-op)    │
│ pauseProvider()        │ status   │ alloc    │ PAIR 4 & 5  │ ✓ SYNCED     │
│ emergencyExitProvider()│ status   │ alloc    │ PAIR 4 & 5  │ ✓ SYNCED     │
│ unpauseProvider()      │ status   │ alloc    │ PAIR 4      │ ✓ BY DESIGN  │
│ setRebalanceTargets()  │ alloc    │ status   │ PAIR 4 & 5  │ ✓ VALIDATED  │
└────────────────────────┴──────────┴──────────┴─────────────┴──────────────┘
```

All 5 coupled state pairs are properly synchronized across all mutation paths.
No state gaps found in Phase 1.

---

## Phase 2: Feynman Interrogation (Pass 1)

### Category 1: Purpose — WHY does this code exist?

**`ErnVaultV2.sol:240-244` — `_update()` override**
```solidity
function _update(address from, address to, uint256 value) internal override {
    if (from != address(0)) _updateRewards(from);
    if (to != address(0)) _updateRewards(to);
    super._update(from, to, value);
}
```
- Q: "Why update rewards BEFORE balances?"
- A: Snapshots rewards earned at old balance. If done after, the new balance would retroactively earn/lose rewards for the entire period.
- **VERDICT: SOUND** — Correct Synthetix ordering.

**`RewardStreaming.sol:157` — leftover calculation**
```solidity
leftover = rewardRate * (periodFinish - block.timestamp) / REWARD_RATE_PRECISION;
```
- Q: "Why divide here? Isn't this divide-before-multiply?"
- A: `rewardRate` is scaled by 1e18. Division recovers unscaled reward amount. Truncation is at most 1e18-1 wei of rewardRate — negligible.
- **VERDICT: SOUND** — Standard Synthetix pattern, precision loss < 1 wei.

**`ErnVaultV2.sol:431-434` — Approval in harvest**
```solidity
_asset.forceApprove(router, totalYield);
ISwapRouter(router).swap(address(_asset), address(_rewardToken), totalYield, swapData);
_asset.forceApprove(router, 0);
```
- Q: "Why approve the router when providers already sent tokens directly to it?"
- A: Tokens ARE at the router (providers sent them via `Provider.harvest(router)`). Neither `UniswapV3SwapRouter` nor `UniswapV3TwapSwapRouter` call `transferFrom` on the vault. This approval is never consumed.
- **VERDICT: SUSPECT** — Dead code creating transient attack surface. → NM-001

**`UniswapV3TwapSwapRouter.sol:117-118` — TWAP floor computation**
```solidity
uint256 twapFloor = _computeTwapFloor(pool, tokenIn, tokenOut, amountIn);
if (twapFloor == 0) revert ZeroEffectiveMin();
```
- Q: "Why revert on zero floor?"
- A: A zero `amountOutMinimum` would provide no slippage protection, defeating the TWAP router's purpose. This correctly prevents degenerate cases (e.g., extreme tick values that compute to 0 quote).
- **VERDICT: SOUND**

### Category 2: Ordering — What if this moves?

**`ErnVaultV2.sol:703-723` — Withdraw flow**
```
shares = previewWithdraw(assets);   // L703: compute shares
_burn(owner_, shares);              // L711: burn (totalSupply ↓)
_pullFromProviders(assets, ...);    // L713-721: withdraw from providers
_asset.safeTransfer(receiver, ...); // L723: transfer
```
- Q: "Between burn and pull, share price is temporarily inflated. Exploitable?"
- A: `nonReentrant` prevents any operation in between. Transient state invisible to external actors.
- **VERDICT: SOUND**

**`RewardStreaming.sol:150-165` — _notifyReward ordering**
```
_updateRewards(address(0));  // L153: snapshot global state
// compute leftover and new rate
rewardRate = ...;            // L160: set new rate
periodFinish = ...;          // L161: extend period
lastUpdateTime = ...;        // L162: reset timer
```
- Q: "What if _updateRewards isn't called first?"
- A: Without the global update, `rewardPerTokenStored` would lag. When the next user interaction calls `_updateRewards(user)`, `_rewardPerToken()` would compute using the old `rewardRate` for the elapsed time AND the new rate for zero time, correctly capturing the transition. But calling it explicitly is safer — it prevents any scenario where the gap matters.
- **VERDICT: SOUND**

### Category 3: Consistency — Why does funcA have a guard funcB doesn't?

**`Provider.sol:117` — `harvest()` is `onlyVault` but `onlyHarvester` modifier exists**
```solidity
function harvest(address recipient) external onlyVault returns (uint256 yieldAmount) {
```
- Q: "Why is `onlyHarvester` defined but never used?"
- A: The modifier (lines 66-69) and `harvester` immutable are defined but never applied. Dead code from a previous design where harvester could call providers directly.
- **VERDICT: SUSPECT** — Dead code. → NM-002

**`UniswapV3SwapRouter` vs `UniswapV3TwapSwapRouter` — slippage handling**
- Q: "Why does the plain router set `amountOutMinimum: 0` but the TWAP router computes a floor?"
- A: By design. The plain router delegates slippage to the vault's `minRate` check. The TWAP router provides on-chain protection via oracle. Both are valid — defense in depth when using TWAP router (both TWAP floor AND vault minRate apply).
- **VERDICT: SOUND**

### Category 4: Assumptions — What is implicitly trusted?

**`RewardStreaming.sol:107-108` — Zero supply assumption**
```solidity
if (supply == 0) {
    return rewardPerTokenStored;
}
```
- Q: "What happens to rewards streamed when supply is 0?"
- A: Permanently lost. Code comment acknowledges this. Mitigated by: harvests require depositors; vault is UUPS upgradeable.
- **VERDICT: SUSPECT** — By-design limitation. → NM-003

**`ErnVaultV2.sol:433` — Router swap with no router-level min**
```solidity
ISwapRouter(router).swap(address(_asset), address(_rewardToken), totalYield, swapData);
```
- Q: "Is the vault relying entirely on `minRate` for slippage?"
- A: For `UniswapV3SwapRouter`, yes — `amountOutMinimum: 0` at the Uniswap level, vault's `minRate` check at line 439 provides protection. For `UniswapV3TwapSwapRouter`, both the TWAP floor AND vault `minRate` apply. The `minRate` check uses balance delta (not router return value), so it can't be spoofed.
- **VERDICT: SOUND** — Balance delta verification is robust.

**`UniswapV3TwapSwapRouter.sol:161-166` — TWAP oracle trust**
```solidity
int24 arithmeticMeanTick = OracleLib.consult(pool, twapWindow);
if (amountIn > type(uint128).max) revert AmountInOverflow();
uint256 twapQuote = OracleLib.getQuoteAtTick(arithmeticMeanTick, uint128(amountIn), tokenIn, tokenOut);
```
- Q: "Can the TWAP oracle be manipulated?"
- A: Manipulation cost scales with `twapWindow` (immutable). A 30-min TWAP window requires sustaining a price deviation across an entire 30-min period, which is prohibitively expensive for liquid pools. The `maxDeviationBps` (also immutable) provides additional tolerance. Owner controls pool mappings via `setTwapPool`, but the owner is separate from the vault governance.
- **VERDICT: SOUND** — Standard TWAP security model.

### Category 5: Boundaries — First/last/double call?

**`RewardStreaming.sol:150-165` — First `_notifyReward` call**
- Q: "What happens on the very first notification?"
- A: `periodFinish=0`, `lastUpdateTime=0`. `_updateRewards(0)` computes `elapsed = min(timestamp, 0) - 0 = 0`. No state change. Then `leftover=0` (timestamp > periodFinish=0). `rewardRate = amount * 1e18 / duration`. Stream starts correctly.
- **VERDICT: SOUND**

**ERC4626 first deposit:**
- Q: "Is the first depositor vulnerable to inflation attack?"
- A: `convertToShares` uses `10^DECIMALS_OFFSET` virtual shares (+1 virtual asset). With `DECIMALS_OFFSET=6`, inflation attack cost is multiplied by 10^6.
- **VERDICT: SOUND**

**`_checkAllocationDrift` with `beforeTotal=0` (first deposit with custom ratios):**
- Q: "What happens if `beforeTotal=0` when checking drift?"
- A: Line 913: `if (beforeTotal != 0)` — the before-drift comparison is skipped. Only `afterDrift <= margin` is checked. If margin is 0, custom ratios must perfectly match targets. If margin > 0, drift up to margin is allowed.
- **VERDICT: SOUND**

### Category 6: Return/Error — Silent failures?

**`AaveV3Provider.sol:66` — assert in withdraw**
```solidity
assert(withdrawn == assets);
```
- Q: "Why `assert` instead of `require`?"
- A: `assert` consumes all remaining gas and provides no error message. If Aave returns a different amount due to rounding, the user gets no diagnostic info and loses all gas.
- **VERDICT: SUSPECT** — Code quality issue. → NM-004

**`Provider.sol:119` — Zero-yield clamp in harvest**
```solidity
yieldAmount = total > _totalDeposited ? total - _totalDeposited : 0;
```
- Q: "When would `total < _totalDeposited`?"
- A: External protocol losses (e.g., Aave bad debt). The ternary correctly returns 0 rather than reverting. This is protective — the invariant `_totalAssets >= _totalDeposited` is violated by the external protocol, not internal state inconsistency.
- **VERDICT: SOUND** — Protective, not masking.

### Category 7: Multi-Tx & Call Reorder

**Harvest frontrunning:**
- Q: "Can an attacker deposit before harvest and exit after to capture yield?"
- A: Pre-harvest share price includes accrued yield. Post-harvest share price drops (yield extracted). Attacker deposits at high price → gets fewer shares. Post-harvest exits at lower price → net LOSS on underlying. Reward stream distributes over 7 days, so attacker gets negligible rewards by exiting immediately.
- **VERDICT: SOUND** — Attack unprofitable by design.

**Reward double-claim via `depositWithOpts`:**
```solidity
if (opts.claimRewards) _claimRewards(msg.sender);  // claim + zero out
shares = _depositInternal(assets, msg.sender, ...); // mint → _updateRewards(user)
```
- Q: "Can claiming then depositing cause double-counting?"
- A: `_claimRewards` snapshots rewards and zeroes `accruedRewards`. Then `_mint` triggers `_updateRewards(user)` — but `accruedRewards=0` and `userRewardPerToken` already at latest value, so `_earned=0`. No double-counting.
- **VERDICT: SOUND**

**Share transfer reward dilution:**
- Q: "Can transferring shares create or destroy rewards?"
- A: `_update()` calls `_updateRewards(from)` then `_updateRewards(to)` before `super._update()`. Alice's rewards are snapshotted at her old balance. Bob's rewards are snapshotted at his old (zero) balance, and `userRewardPerToken[Bob]` is set to current. No double-counting, no loss.
- **VERDICT: SOUND**

---

## Phase 3: State Cross-Check (Pass 2)

### 3A: Mutation Matrix

```
┌─────────────────────────┬─────────────────────────┬──────────────────────────┐
│ State Variable          │ Mutating Function       │ Updates Coupled State?   │
├─────────────────────────┼─────────────────────────┼──────────────────────────┤
│ totalSupply (mint)      │ deposit/mint            │ ✓ _update→_updateRewards │
│ totalSupply (burn)      │ withdraw/redeem         │ ✓ _update→_updateRewards │
│ balanceOf[u] (transfer) │ ERC20.transfer          │ ✓ _update→_updateRewards │
│ balanceOf[u] (transfer) │ ERC20.transferFrom      │ ✓ _update→_updateRewards │
│ _totalDeposited         │ Provider.deposit()      │ ✓ += assets              │
│ _totalDeposited         │ Provider.withdraw()     │ ✓ -= assets              │
│ _totalDeposited         │ Provider.withdrawAll()  │ ✓ = 0                    │
│ _totalDeposited         │ Provider.harvest()      │ ✓ no-op (yield only)     │
│ targetAllocation[p]     │ _registerProviders      │ ✓ sum validated          │
│ targetAllocation[p]     │ _setRebalanceTargets    │ ✓ sum validated          │
│ targetAllocation[p]     │ pauseProvider           │ ✓ moved to hodl          │
│ targetAllocation[p]     │ emergencyExitProvider   │ ✓ moved to hodl, set 0   │
│ _providerStatus[p]     │ pauseProvider           │ ✓ alloc zeroed           │
│ _providerStatus[p]     │ emergencyExitProvider   │ ✓ alloc zeroed           │
│ _providerStatus[p]     │ unpauseProvider         │ ✓ alloc stays 0 (design) │
│ rewardRate              │ _notifyReward           │ ✓ updates global first   │
│ periodFinish            │ _notifyReward           │ ✓ updates global first   │
│ rewardDuration          │ setRewardDuration       │ ✓ takes effect next notif│
└─────────────────────────┴─────────────────────────┴──────────────────────────┘
```

**No `???` entries.** All mutation paths update their coupled state.

### 3B: Parallel Path Comparison

**Deposit paths:**
```
┌──────────────────┬───────────────┬──────────────┬───────────────┬──────────────┐
│ Coupled State    │ deposit()     │ mint()       │ depositOpts() │ Sync?        │
├──────────────────┼───────────────┼──────────────┼───────────────┼──────────────┤
│ rewards update   │ ✓ via _mint   │ ✓ via _mint  │ ✓ via _mint   │ ✓ ALL MATCH  │
│ provider deposit │ ✓ target      │ ✓ target     │ ✓ custom or   │ ✓ ALL MATCH  │
│                  │ ratios        │ ratios       │ target ratios │              │
└──────────────────┴───────────────┴──────────────┴───────────────┴──────────────┘
```

**Withdrawal paths:**
```
┌──────────────────┬──────────────┬──────────────┬───────────────┬──────────────┐
│ Coupled State    │ withdraw()   │ redeem()     │ withdrawOpts()│ Sync?        │
├──────────────────┼──────────────┼──────────────┼───────────────┼──────────────┤
│ rewards update   │ ✓ via _burn  │ ✓ via _burn  │ ✓ via _burn   │ ✓ ALL MATCH  │
│ provider withdraw│ ✓ deposit    │ ✓ deposit    │ ✓ custom or   │ ✓ ALL MATCH  │
│                  │ weights      │ weights      │ deposit wts   │              │
└──────────────────┴──────────────┴──────────────┴───────────────┴──────────────┘
```

**Emergency paths:**
```
┌──────────────────┬──────────────┬──────────────────┬──────────────┐
│ Coupled State    │ pauseProvider│ emergencyExit    │ Sync?        │
├──────────────────┼──────────────┼──────────────────┼──────────────┤
│ status ↔ alloc   │ ✓ alloc→hodl │ ✓ alloc→hodl,=0  │ ✓ ALL MATCH  │
│ sum(alloc)=10000 │ ✓ preserved  │ ✓ preserved      │ ✓ ALL MATCH  │
└──────────────────┴──────────────┴──────────────────┴──────────────┘
```

**No parallel path mismatches found.**

### 3C: Operation Ordering Within Functions

**`harvest()` — ErnVaultV2.sol:407-454:**
```
Step 1: Provider.harvest(router)     → yield leaves providers, arrives at router
Step 2: router.swap()                → yield converted to reward tokens
Step 3: slippage check               → ensures minimum reward received
Step 4: protocol fee transfer        → fee to recipient
Step 5: _notifyReward(netRewards)    → starts/extends reward stream
```
At Step 5, `_notifyReward` calls `_updateRewards(address(0))` — snapshots global reward state. `totalSupply()` hasn't changed during harvest. **Ordering correct.**

**`_withdrawInternal()` — ErnVaultV2.sol:699-726:**
```
Step 1: previewWithdraw(assets)      → compute shares at current price
Step 2: _burn(owner_, shares)        → totalSupply decreases, rewards updated
Step 3: _pullFromProviders(assets)   → assets leave providers
Step 4: _asset.safeTransfer(receiver)→ assets sent to user
```
Between Step 2 and Step 3: share price temporarily inflated (supply down, assets unchanged). `nonReentrant` prevents exploitation. **Ordering acceptable.**

**`_notifyReward()` — RewardStreaming.sol:150-165:**
```
Step 1: _updateRewards(address(0))   → snapshot global state at current rate
Step 2: compute leftover             → remaining rewards from old stream
Step 3: set new rewardRate           → (leftover + amount) / duration
Step 4: update periodFinish          → extend stream window
Step 5: update lastUpdateTime        → reset timer to now
```
Step 1 must precede Step 3 — otherwise the old rate is lost before being snapshotted. **Ordering correct.**

### 3D: Masking Code Analysis

**`Provider.sol:119` — Zero-yield ternary**
```solidity
yieldAmount = total > _totalDeposited ? total - _totalDeposited : 0;
```
- Q: "When would `total < _totalDeposited`?" → External protocol losses (Aave bad debt).
- **Protective, not masking.** The invariant violation is external, not from internal state desync. SOUND.

**`ErnVaultV2.sol:787` — Amount capping in distribution**
```solidity
if (amount > remaining) amount = remaining;
```
- Q: "When would amount exceed remaining?" → Rounding in `mulDiv`. Last provider gets `remaining` via dust routing.
- **Protective, not masking.** SOUND.

**`ErnVaultV2.sol:901` — Paused provider drift check**
```solidity
if (afterCached[i] != 0 && afterCached[i] >= beforeCached[i]) {
    revert AllocationOutsideMargin(provider);
}
```
- Q: "Why allow decrease but not increase?" → Paused providers should be drained, not filled. Operations that reduce a paused provider's balance are productive.
- **Correct guard.** SOUND.

---

## Phase 4: Nemesis Feedback Loop

### Step A: State gaps → Feynman re-interrogation

No state gaps found in Phase 3. Nothing to re-interrogate.

### Step B: Feynman findings → State dependency expansion

Feynman suspects from Phase 2:
- **NM-001 (dead approval):** Not part of any coupled pair. No state desync. Standalone finding.
- **NM-002 (dead `onlyHarvester`):** Not a state coupling issue. Standalone finding.
- **NM-003 (zero-supply reward loss):** `rewardPerTokenStored ↔ totalSupply()` pair. When supply=0, stored value freezes. Rewards during zero-supply are never distributed. Coupled pair is technically broken, but acknowledged and mitigated by UUPS upgradeability. By-design limitation.

State Mapper confirms: No new coupled pairs discovered from Feynman suspects.

### Step C: Masking code → Joint interrogation

No masking code hiding state inconsistencies. All ternary clamps and caps are protective (guarding against external protocol behavior or arithmetic rounding), not concealing internal invariant violations.

### Step D: Convergence check

Did Steps A-C produce any new:
- Coupled pairs? **NO**
- Mutation paths? **NO**
- Suspects? **NO**
- Masking patterns? **NO**

**CONVERGED after 2 passes (Pass 1 Feynman + Pass 2 State).**

---

## Phase 5: Multi-Transaction Journey Tracing

### Journey 1: Deposit → Harvest → Withdraw → Claim
```
TX1: Alice deposits 1000 USDC → gets ~1e12 shares
     _updateRewards(Alice) before mint — Alice had 0 shares, accrued=0
TX2: Time passes, Aave accrues 10 USDC yield
TX3: Harvester calls harvest([aaveProvider], minRate, router, swapData)
     → Provider.harvest(router): 10 USDC yield sent to router
     → router.swap(): 10 USDC → X WBTC sent to vault
     → Protocol fee taken from WBTC
     → _notifyReward(netWBTC): stream starts
TX4: Alice withdraws 1000 USDC
     → _updateRewards(Alice): snapshots earned rewards at 1e12 balance
     → _burn: shares burned, totalSupply → 0
     → _pullFromProviders: 1000 USDC pulled from providers
     → Transfer to Alice
TX5: Alice calls claimRewards()
     → _updateRewards(Alice): balance=0, rewardDelta computed, but balance*delta=0
     → accruedRewards[Alice] = snapshotted value from TX4
     → reward transferred to Alice ✓
```
**Result:** Alice correctly receives partial rewards proportional to time held. Remaining stream rewards are stuck (NM-003). No state desync.

### Journey 2: Deposit → Partial Withdraw → Deposit → Claim
```
TX1: Alice deposits 1000 USDC → 1e12 shares
TX2: Harvest runs → reward stream starts at rate R
TX3: 3.5 days pass → Alice has earned ~50% of total rewards
TX4: Alice withdraws 500 USDC
     → _updateRewards(Alice): snapshots earned at 1e12 balance
     → burns ~5e11 shares → balance = ~5e11
TX5: 2 days pass → Alice earns at half-rate (half the shares)
TX6: Alice deposits 500 USDC → mints ~5e11 shares → balance = ~1e12
     → _updateRewards(Alice): snapshots at 5e11 balance before mint
TX7: Alice claimRewards()
     → total = (TX1-TX4 earnings at full balance) + (TX4-TX6 at half) + (TX6-TX7 at full)
```
**Result:** Each balance change correctly snapshots rewards. No double-counting, no loss.

### Journey 3: Rebalance → Pause → Emergency Exit → Withdraw
```
TX1: Admin rebalance([5000, 3000, 2000]) — 3 providers
     → Conservation verified: totalAfter == totalBefore ✓
TX2: Provider B becomes unresponsive — admin pauses it
     → status=Paused, allocation 3000 → HodlProvider
     → sum(alloc) still 10000 ✓
TX3: Admin emergency exits Provider A
     → withdrawAll() from Provider A, deposit into HodlProvider
     → status=Exited, allocation 5000 → HodlProvider
     → sum(alloc) still 10000 ✓
TX4: User withdraws — only HodlProvider is active
     → _depositWeights: only HodlProvider has weight > 0
     → all funds pulled from HodlProvider ✓
     → totalAssets() excludes exited Provider A, includes paused Provider B ✓
```
**Result:** Allocation sum invariant preserved through all operations. User withdrawal succeeds.

### Journey 4: TWAP Router — Oracle manipulation attempt
```
TX1: Attacker manipulates USDC/WBTC pool spot price
TX2: Harvester calls harvest() using TWAP router
     → TWAP oracle queries 30-min window → averages out manipulation
     → twapFloor computed from average price ± maxDeviationBps
     → If spot deviation > maxDeviationBps → Uniswap reverts (amountOutMinimum not met)
     → If spot close to TWAP → swap executes normally
TX3: Vault's minRate check provides second layer of protection
```
**Result:** Multi-layer protection. Attacker must sustain manipulation for entire TWAP window AND fool the harvester's minRate. Economically infeasible for liquid pools.

### Journey 5: Custom ratio deposit → margin exploitation attempt
```
TX1: Vault has targets [5000, 3000, 2000], margin=200bps
TX2: Attacker deposits with custom ratios [10000, 0, 0] (all to Provider A)
     → _validateRatioSum: sums to 10000 ✓
     → _snapshotDeposits: records pre-operation state
     → _distributeToProviders: all assets to Provider A
     → _checkAllocationDrift: Provider A drift = |actual_bps - 5000|
       If drift > 200bps AND drift >= before-drift → REVERT
TX3: If margin allows the deposit, the drift is bounded
     → Asset manager can rebalance afterward
```
**Result:** Drift is bounded by margin. No value extraction — attacker deposited their own funds. Rebalancing restores targets.

---

## Phase 6: Verification Gate

### NM-001: Unnecessary Approval to Swap Router in harvest()

**Method A: Code Trace**
1. `ErnVaultV2.sol:432` — `_asset.forceApprove(router, totalYield)`
2. `ErnVaultV2.sol:433` — `ISwapRouter(router).swap(...)` called
3. `UniswapV3SwapRouter.sol:42-53` — `swap()` calls `uniswapRouter.exactInputSingle()` on tokens already in its balance. **Never calls `transferFrom` on the vault.**
4. `UniswapV3TwapSwapRouter.sol:121-132` — Same pattern. No `transferFrom`.
5. `ErnVaultV2.sol:434` — `_asset.forceApprove(router, 0)` revokes
6. Window: only during the `swap()` external call
7. Exploitability: Requires governance-approved malicious router to call `transferFrom` during swap. Vault underlying balance is ~0 (all in providers).

**VERDICT: TRUE POSITIVE — LOW**

### NM-002: Dead `onlyHarvester` Modifier

**Method A: Code Trace**
1. `Provider.sol:66-69` — `onlyHarvester` modifier defined
2. `Provider.sol:117` — `harvest()` uses `onlyVault`, not `onlyHarvester`
3. Grep for `onlyHarvester` — only the definition, no usage
4. `Provider.sol:38` — `harvester` immutable set but never read in access control

**VERDICT: TRUE POSITIVE — LOW**

### NM-003: Reward Loss on Zero Supply

**Method A: Code Trace**
1. `RewardStreaming.sol:107-108` — `if (supply == 0) return rewardPerTokenStored`
2. During zero-supply, `rewardPerTokenStored` doesn't advance
3. Rewards for this window are never distributed
4. Code comment (L108-109) acknowledges this
5. Protected: harvest requires deposits to generate yield; UUPS allows recovery

**Can supply reach 0 during active stream?**
Yes: All users redeem after harvest but before stream ends. Remaining rewards stuck.

**VERDICT: TRUE POSITIVE — LOW**

### NM-004: `assert` vs `require` in AaveV3Provider

**Method A: Code Trace**
1. `AaveV3Provider.sol:66` — `assert(withdrawn == assets)`
2. `assert` consumes all gas, no error message
3. In practice, Aave V3 returns exact amount for standard assets
4. Edge case: exotic assets with rounding could trigger

**VERDICT: TRUE POSITIVE — LOW**

---

## Verified Findings

### Finding NM-001: Unnecessary Approval to Swap Router in harvest()
**Severity:** LOW
**Source:** Feynman Pass 1 (Category 1: Purpose)
**Verification:** Code trace

**Location:** `ErnVaultV2.sol:432-434`

**Description:**
During `harvest()`, the vault grants the swap router an approval to spend `totalYield` of the underlying asset:
```solidity
_asset.forceApprove(router, totalYield);
ISwapRouter(router).swap(address(_asset), address(_rewardToken), totalYield, swapData);
_asset.forceApprove(router, 0);
```

The underlying tokens are already at the swap router (providers sent them via `Provider.harvest(router)`). Neither `UniswapV3SwapRouter` nor `UniswapV3TwapSwapRouter` call `transferFrom` on the vault. This approval is dead code creating a transient attack surface.

**Risk:** During the `swap()` external call, a compromised router could pull `totalYield` from the vault. Mitigated by governance timelock, near-zero vault balance, and immediate revocation.

**Fix:** Remove the approval, or document its purpose if retained for future router flexibility.

---

### Finding NM-002: Dead `onlyHarvester` Modifier and `harvester` Immutable
**Severity:** LOW
**Source:** Feynman Pass 1 (Category 3: Consistency)
**Verification:** Code trace

**Location:** `Provider.sol:38,56,66-69`

**Description:**
The `Provider` contract defines `onlyHarvester` modifier and `harvester` immutable, but neither is used. `harvest()` uses `onlyVault`. Dead code from a previous design.

**Fix:** Remove `harvester`, `onlyHarvester`, and the constructor parameter.

---

### Finding NM-003: Reward Tokens Stuck When Supply Drops to Zero During Active Stream
**Severity:** LOW
**Source:** Feynman Pass 1 (Category 4: Assumptions)
**Verification:** Code trace

**Location:** `RewardStreaming.sol:107-108`

**Description:**
When `totalSupply() == 0`, `_rewardPerToken()` returns `rewardPerTokenStored` without advancing. Rewards emitted during zero-supply windows are permanently stuck.

**Trigger:** Users deposit → harvest runs → all users redeem → remaining stream is lost.

**Fix:** Known Synthetix limitation. UUPS upgradeability provides recovery path. Optionally add `sweepUnclaimableRewards()` for when `totalSupply == 0 && block.timestamp > periodFinish`.

---

### Finding NM-004: `assert` Instead of `require` in AaveV3Provider._withdraw()
**Severity:** LOW
**Source:** Feynman Pass 1 (Category 6: Return/Error)
**Verification:** Code trace

**Location:** `AaveV3Provider.sol:66`

**Description:**
```solidity
assert(withdrawn == assets);
```
Consumes all gas on failure with no error message. `require` with a custom error would be more informative and gas-efficient on failure.

**Fix:** `require(withdrawn == assets, WithdrawMismatch());`

---

## False Positives Eliminated

None — all 4 findings are true positives at LOW severity.

## Feedback Loop Discoveries

No cross-feed findings emerged. Both auditor perspectives converged independently — the coupled state is well-maintained across all mutation paths.

## Key Design Strengths

1. **`_update()` override** correctly hooks reward accounting before every balance change
2. **`nonReentrant`** on all state-mutating entry points prevents transient state exploitation
3. **Virtual shares** (DECIMALS_OFFSET=6) makes donation attacks economically infeasible
4. **Allocation sum invariant** (targetAllocation sums to BPS_BASE) preserved across all paths including pause/exit
5. **HodlProvider** cannot be paused or exited — always-active withdrawal path
6. **Balance delta** for swap output verification — doesn't trust router return values
7. **Drift-must-decrease** invariant for moveFunds prevents unproductive operations
8. **CEI pattern** in `_claimRewards` — state reset before external transfer
9. **TWAP oracle** provides on-chain slippage protection with defense-in-depth alongside vault `minRate`
10. **Immutable TWAP parameters** (`twapWindow`, `maxDeviationBps`) prevent runtime manipulation

## Summary
- Total functions analyzed: 55
- Coupled state pairs mapped: 5
- Nemesis loop iterations: 2
- Raw findings (pre-verification): 0 C | 0 H | 0 M | 4 L
- Feedback loop discoveries: 0 (both auditors converged independently)
- After verification: 4 TRUE POSITIVE | 0 FALSE POSITIVE | 0 DOWNGRADED
- Final: **0 CRITICAL | 0 HIGH | 0 MEDIUM | 4 LOW**
