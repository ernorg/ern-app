# Sequence Diagrams

Detailed interaction flows for the Vault V2 system. See [README.md](./README.md) for the core spec.

---

## 1. Deposit

```mermaid
sequenceDiagram
    actor User
    participant V as Vault
    participant AP as Aave Provider
    participant SP as Spark Provider
    participant Aave as Aave V3
    participant Spark as Spark Protocol

    User->>V: depositWithOpts(1000 USDC, {claimRewards: true})
    V->>V: _claimRewards(user) — transfer accrued WBTC (if any)
    V->>V: transferFrom(user, vault, 1000 USDC)
    V->>V: mint shares to user

    Note over V: Allocation ratio: 60/40

    V->>AP: deposit(600 USDC)
    AP->>Aave: supply(600 USDC)

    V->>SP: deposit(400 USDC)
    SP->>Spark: supply(400 USDC)

    V-->>User: emit Deposit(caller, owner, 1000, shares)
```

---

## 2. Withdrawal (Default - Proportional)

```mermaid
sequenceDiagram
    actor User
    participant V as Vault
    participant AP as Aave Provider
    participant SP as Spark Provider

    User->>V: withdrawWithOpts(500 USDC, {claimRewards: true, providerOrder: []})
    V->>V: _claimRewards(user) — transfer accrued WBTC (if any)
    V->>V: burn shares

    Note over V: Pull proportionally from Providers

    V->>AP: withdraw(300 USDC)
    AP-->>V: 300 USDC
    V->>SP: withdraw(200 USDC)
    SP-->>V: 200 USDC

    V-->>User: transfer 500 USDC
    V-->>User: emit Withdraw(caller, receiver, owner, 500, shares)
```

---

## 3. Withdrawal (With Custom Ratios)

When the frontend provides custom provider ratios (e.g. to route entirely to a specific provider for gas savings):

```mermaid
sequenceDiagram
    actor User
    participant V as Vault
    participant AP as Aave Provider
    participant SP as Spark Provider

    User->>V: withdrawWithOpts(500 USDC, {claimRewards: true, providerRatios: [10000, 0]})
    V->>V: _claimRewards(user) — transfer accrued WBTC (if any)
    V->>V: burn shares

    Note over V: Custom ratios: 100% from Aave

    V->>AP: withdraw(500 USDC)
    AP-->>V: 500 USDC

    V->>V: check allocation within margin for all providers
    V-->>User: transfer 500 USDC
    V-->>User: emit Withdraw(caller, receiver, owner, 500, shares)
```

When `providerRatios` is provided, the Vault distributes the withdrawal according to those ratios (must sum to BPS_BASE). After the operation, it checks that every active provider's current allocation stays within `[target - allocationMargin, target + allocationMargin]`. If any provider drifts outside the margin, the transaction reverts (`AllocationOutsideMargin`). If `providerRatios` is empty, proportional withdrawal by deposit weights is used (no margin check).

---

## 4. Claim Rewards

```mermaid
sequenceDiagram
    actor User
    participant V as Vault

    User->>V: claimRewards()
    V->>V: _updateRewards(user)
    V->>V: amount = accruedRewards[user]
    V->>V: accruedRewards[user] = 0
    V-->>User: transfer amount WBTC
    V-->>User: emit RewardsClaimed(user, amount)
```

---

## 5. Harvest

```mermaid
sequenceDiagram
    actor Keeper as Harvester
    participant V as Vault
    participant P as Provider (e.g. Aave)
    participant Protocol as Lending Protocol
    participant Router as Swap Router

    Keeper->>V: harvest([provider], minRate, router, swapData)
    V->>V: check HARVESTER_ROLE or DEFAULT_ADMIN_ROLE, minRate > 0, router approved

    V->>P: harvest(router)
    P->>Protocol: calculate yield (balance - deposits)
    P->>Protocol: withdraw yield (50 USDC)
    P-->>Router: transfer 50 USDC directly to router

    V->>Router: swap(USDC, WBTC, 50, 0, swapData)
    Router-->>V: 0.0005 WBTC

    V->>V: check rewardOut >= 50 * minRate / 1e18
    V->>V: deduct protocol fee (protocolFeeBps)
    V->>V: transfer fee to feeRecipient
    V->>V: _notifyReward(netRewards)

    Note over V: Streaming update:<br/>leftover = rate * remaining_time<br/>newRate = (leftover + netRewards) / rewardDuration<br/>periodFinish = now + rewardDuration

    V-->>V: emit Harvest(totalYield, rewardAmount, protocolFee, streamDuration)
```

---

## 6a. Set Rebalance Targets (Soft Steering)

```mermaid
sequenceDiagram
    actor AM as Asset Manager (multisig)
    participant V as Vault

    Note over AM: Providers: [0] Aave, [1] Spark, [2] Hodl<br/>Aave is at capacity.<br/>Shift new deposits away from Aave.

    AM->>V: setRebalanceTargets([5000, 5000, 0])
    V->>V: validate ratios (sum, maxAlloc)
    V->>V: update targetAllocation storage
    V-->>V: emit TargetsUpdated([3333, 3333, 3334], [5000, 5000, 0])

    Note over V: No funds moved.<br/>[0] Aave: 50%, [1] Spark: 50%, [2] Hodl: 0%<br/>New deposits follow 50/50/0 split.<br/>Existing allocation converges over time.
```

---

## 6b. Move Funds (Surgical)

```mermaid
sequenceDiagram
    actor AM as Asset Manager (multisig)
    participant V as Vault
    participant AP as Aave Provider [0]
    participant SP as Spark Provider [1]
    participant HP as Hodl Provider [2]

    Note over AM: Providers: [0] Aave, [1] Spark, [2] Hodl<br/>Targets: [5000, 5000, 0]<br/>Current: [3333, 3333, 3334]<br/>Move funds from Hodl [2] to Spark [1].

    AM->>V: moveFunds([{from: 2, to: 1, amount: 3334}])
    V->>V: compute totalDrift before (sum of |actual - target|)

    V->>HP: withdraw(3334 USDC)
    HP-->>V: 3334 USDC
    V->>SP: deposit(3334 USDC)

    V->>V: compute totalDrift after
    V->>V: require totalDrift decreased
    V->>V: verify conservation
    V-->>V: emit FundsMoved(2, 1, 3334)
```

---

## 6c. Rebalance (Full — Convenience)

```mermaid
sequenceDiagram
    actor AM as Asset Manager (multisig)
    participant V as Vault
    participant AP as Aave Provider
    participant SP as Spark Provider

    Note over AM: Change ratio from 60/40 to 50/50<br/>Total TVL: 10,000 USDC

    AM->>V: rebalance([5000, 5000])
    V->>V: validate ratios (sum, maxAlloc)
    V->>V: update targetAllocation storage
    V->>V: emit TargetsUpdated([6000, 4000], [5000, 5000])
    V->>V: check cooldown elapsed
    V->>V: compute movements
    V->>V: check movement <= maxRebalanceAmount
    V->>V: update lastRebalanceTimestamp (CEI)

    Note over V: Aave has 6000, target 5000<br/>Spark has 4000, target 5000

    V->>AP: withdraw(1000 USDC)
    AP-->>V: 1000 USDC
    V->>SP: deposit(1000 USDC)

    V->>V: verify conservation (total before == total after)
    V-->>V: emit Rebalanced([6000, 4000], [5000, 5000])
```

---

## 7. Emergency Exit

```mermaid
sequenceDiagram
    actor Gov as Governance (DEFAULT_ADMIN_ROLE)
    participant V as Vault
    participant P as Compromised Provider
    participant HP as HodlProvider (last)

    Gov->>V: pauseProvider(provider)
    V->>V: mark provider as Paused
    V->>V: transfer provider's targetAllocation to HodlProvider
    V-->>V: emit ProviderPaused(provider)

    Note over V: Provider excluded from deposit/withdrawal routing<br/>but still counted in totalAssets() (no share price impact).<br/>Funds can be withdrawn from it via rebalance or moveFunds.

    Gov->>V: emergencyExitProvider(provider)
    V->>P: withdrawAll()
    Note over P: May recover partial funds<br/>depending on exploit severity
    P-->>V: recovered USDC (may be < deposited)

    V->>HP: deposit(recovered)
    V->>V: mark provider as Exited (permanent)
    V->>V: transfer remaining allocation to HodlProvider
    V-->>V: emit ProviderEmergencyExited(provider, recoveredAmount)

    Note over V: Pro-rata loss socialization:<br/>All users share the loss proportionally<br/>based on their share of total supply.<br/>Exited provider excluded from totalAssets().
```

---

## 8. Optimized Deposit (Custom Provider Ratios)

When the frontend determines that routing to a single provider is cheaper and within margin:

```mermaid
sequenceDiagram
    actor User
    participant FE as Frontend
    participant V as Vault
    participant SP as Spark Provider

    FE->>V: getProviders() + IProvider.totalDeposited() per provider
    V-->>FE: Aave: 62%, Spark: 38% (target 60/40, margin 5%)

    Note over FE: Spark is under-allocated.<br/>Routing 100% there keeps within bounds.

    FE->>V: depositWithOpts(100 USDC, {claimRewards: true, providerRatios: [0, 10000, 0]})
    V->>V: mint shares to user

    V->>SP: deposit(100 USDC)

    V->>V: check allocation within margin
    Note over V: New allocation:<br/>Aave: ~61.5%, Spark: ~38.5%<br/>Still within [55-65%] / [35-45%] bounds
```

---

## 9. Full Lifecycle

```text
Day 0, 09:00 - Alice deposits 5000 USDC (claimRewards=true, nothing to claim)
  totalSupply: 5000 shares
  Aave: 3000 USDC (60%), Spark: 2000 USDC (40%)
  rewardRate: 0

Day 0, 15:00 - Bob deposits 5000 USDC
  totalSupply: 10000 shares
  Aave: 6000, Spark: 4000

Day 1, 00:00 - Harvester calls harvest() on both Providers
  Total after fees: 0.00475 WBTC
  _notifyReward(0.00475) -> streamed over 7 days
  rewardRate: 0.00475 / 604800 ~ 7.85e-9 WBTC/sec
  periodFinish: Day 8

Day 2, 00:00 - Harvest #2: 0.00475 WBTC
  leftover: ~0.00407 WBTC
  rewardRate: (0.00407 + 0.00475) / 604800 ~ 1.458e-8
  periodFinish: Day 9

Day 2, 12:00 - Charlie deposits 10000 USDC (claimRewards=true, nothing to claim)
  _updateRewards(charlie) -> charlie.userRewardPerToken = current
  totalSupply: 20000 shares
  Charlie earns nothing for rewards before his deposit

Day 3, 12:00 - Alice calls withdraw(2500, alice, alice, true, [])
  _updateRewards(alice) -> accrue rewards for Days 0-3.5
  Transfer accrued WBTC to Alice
  Burn shares, withdraw proportionally from Providers
  Alice receives: 2500 USDC + accrued WBTC

Day 4 - Asset manager sets targets to 50/50 (soft steer)
  setRebalanceTargets([5000, 5000]) — no funds moved
  New deposits/withdrawals follow 50/50 split
  Reward stream unaffected

Day 5 - Asset manager moves funds surgically
  moveFunds(0, 1, 500) — move 500 USDC from Aave to Spark
  Global drift must decrease, otherwise reverts

Day 7 - Bob calls claimRewards()
  Bob receives all WBTC accrued proportional to his shares and time held

Day 10 - All remaining users claim
  Everyone received exactly what they earned for the time they held.
  No frontrunning, no penalties, no fees needed.
```

---

## 10. Frontrunning Attempt (Why It Fails)

```text
Day 0, 00:00 - Alice deposits 1000 USDC
  totalSupply: 1000 shares

... 24 hours of yield accrues in Aave/Spark ...

Day 1, 00:00 - Bob deposits 1000 USDC (right before harvest)
  totalSupply: 2000 shares

Day 1, 00:01 - Harvester calls harvest()
  Yield: 0.00475 WBTC (generated by Alice's capital over 24h)
  _notifyReward(0.00475) -> stream over 7 days
  rewardRate: ~7.85e-9 WBTC/sec

Day 1, 00:01 - Bob immediately withdraws
  elapsed: ~0 seconds since stream started
  rewardPerToken: ~0
  Bob earned: 0 WBTC
  Bob gets back: 1000 USDC
  FRONTRUN FAILED

Day 8 - Alice claims
  Alice receives full 0.00475 WBTC

Compare with V1: Bob would have received 50% of the harvest instantly.
```

---

## 11. Overlapping Harvests (Steady State)

```text
Day 0 - totalSupply: 10,000 shares

Day 1 - Harvest #1: 0.010 WBTC
  rewardRate: 0.010 / 604800 ~ 1.653e-8 WBTC/sec
  periodFinish: Day 8

Day 2 - Harvest #2: 0.010 WBTC
  leftover: ~0.00857 WBTC
  newRate: (0.00857 + 0.010) / 604800 ~ 3.07e-8
  periodFinish: Day 9

Day 3 - Harvest #3: 0.010 WBTC
  leftover: ~0.01591 WBTC
  newRate: (0.01591 + 0.010) / 604800 ~ 4.28e-8
  periodFinish: Day 10

... continues daily ...

Day 7 - Rate has converged
  Stream is near-continuous
  Each harvest adds ~0.010 WBTC, ~0.05-0.06 in pipeline
  Withdrawing at any point costs less than 1 day of marginal rewards
  Frontrunning advantage: near zero
```
