# Quick guide for auditors

**Scope**: apps/platform/contracts/v2 (Foundry repo)

**Other relevant folders**:
- docs/contracts: LLM-driven spec and design decisions while designing v2. It's a live document, was updated during development. More to guide development, not necessarily to fix behavior upfront.
- apps/platform/contracts/v2/audits: reports from pashov/skills, trailofbits/skills, and other automated tools
- apps/platform/contracts/v1: previous version, not in scope
- https://github.com/ernorg/audits: audits for v1

## Quick contract explanantion

Both v1 and v2 implement the same high-level behavior: Users deposit USDC/USDT, which gets routed to yield-generating providers. Yield is harvested periodically, converted to wBTC, and distributed back to holders

## v1 specifics

v1 was an MVP, it's currently live with two deployments (USDC -> Aavev3, and USDT -> Aavev3). It had some design issues that were addressed in suboptimal ways, and is also not very flexible. v2 aims to solve that

- yield distribution was disproportionate since it's based on shares at harvest time. users who deposit right before an harvest get the same weight as users that deposited 24h before. This was partially mitigated with an early-exit fee, performing daily harvests and by the fact that stablecoin yields are expected to be small, so there's little chance to actually profit from this timing attack
- swaps are restrictive, hardcoded to uniswap v3, and requiring off-chain `minOut` calculation
- some of the math relies on the assumption that USDC/USDT and wBTC are the currencies involved (would break with different decimals)

## v2

- while we still aim for USDC/USDT and wBTC, the contracts are expected to be fully generic. e.g. they should support a future deployment where other combinations of tokens are used.

- vaults are multi-provider, with dynamic ratios defined by the protocol admins (e.g.: 50% aave + 50% spark. admin can change to 60/40 based on market conditions)

- provider ratios are flexible, and with a set margin of error allowed (currently 5%). meaning at a 50/50 split, we still allow drifting up to 55/45. This can make user ops more gas-efficient, since small deposits/withdrawals can be routed to a single provider (handled by the frontend)

- admin still holds the power to force a rebalance, or to move funds between providers in a way that improves drift (i.e.g: reduces the diff between current allocation and target ratios)

- harvests still happen daily, but rewards are streamed using a Synthetix-like system over a 7-day window (mitigating the timing attack from v1).

- swaps are pluggable (currently supporting Uniswap v3, and Uniswap v3 TWAP. we aim to add support for off-chain routers such as portals.fi later)

- in the case of losses by a provider, these should be socialized to each depositor

- admins can emergency pause or permanently exit a provider. Most likely, this will result in deprecating the vault entirely (since providers are static, and emergency exits are permanent)

- there are two known (accepted) trust assumptions for the admin roles:
    - vaults are upgradeable (with a 48h timelock). other contracts are static
    - harvest functions hold some power, particularly in manipulating the swap. this should be restricted only to the yield generated since the previous harvest
Other than these two assumptions, the protocol should be as permissionless as possible (i.e. admins should never have access to user funds, ability to block them, etc).

- fees and other configurable parameters should all have reasonable range requirements (e.g.: a fee of 100% should not be possible)

## out of scope

- Fee-on-transfer, rebasing, or other exotic tokens (we don't intend to support these)
- governance / multisig policy
