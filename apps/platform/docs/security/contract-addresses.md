# Smart Contract Address Security

This document defines the expected smart contract addresses for the Ern Protocol and verification procedures.

## Overview

Ern Protocol interacts with smart contracts for:
- **Vault Contracts** (ernUSDC, ernUSDT) — User deposits and yield generation
- **Rewards Distributor** — Referral reward distribution
- **Oracle Contracts** — Price feeds (Chainlink)
- **Token Contracts** — USDC, USDT, wBTC
- **Multicall** — Batched RPC calls

## Production Contract Addresses

### Ern Protocol Contracts

| Contract | Address | Verified | Etherscan |
|----------|---------|----------|-----------|
| ernUSDC Vault | `0x4ed7c70f96b99c776995fb64377f0d4ab3b0e1c1` | ⏳ | [Link]() |
| ernUSDT Vault | `0x322813fd9a801c5507c9de605d63cea4f2ce6c44` | ⏳ | [Link]() |
| Rewards Distributor | `0xa85233C63b9Ee964Add6F2cffe00Fd84eb32338f` | ⏳ | [Link]() |

### External Dependencies (Mainnet)

| Contract | Address | Source |
|----------|---------|--------|
| USDC | `0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48` | [Circle](https://www.circle.com/en/usdc) |
| USDT | `0xdAC17F958D2ee523a2206206994597C13D831ec7` | [Tether](https://tether.to/) |
| wBTC | `0x2260FAC5E5542a773Aa44fBCfeDf7C193bc2C599` | [BitGo](https://wbtc.network/) |
| Chainlink USDC/USD | `0x8fFfFfd4AfB6115b954Bd326cbe7B4BA576818f6` | [Chainlink](https://data.chain.link/) |
| Chainlink USDT/USD | `0x3E7d1eAB13ad0104d2750B8863b489D65364e32D` | [Chainlink](https://data.chain.link/) |
| Chainlink BTC/USD | `0xF4030086522a5bEEa4988F8cA5B36dbC97BeE88c` | [Chainlink](https://data.chain.link/) |
| Multicall3 | `0xcA11bde05977b3631167028862bE2a173976CA11` | [Multicall3](https://www.multicall3.com/) |

## Address Configuration

### Backend (Rails)

Ern vault contracts are stored in the `contracts` database table and managed via the admin interface at `/admin/contracts`. Changes are audited via PaperTrail.

### Frontend (React/Vite)

Contract addresses are configured in `app/frontend/onchain/addresses.ts`.
Development uses local Anvil addresses from `contracts/lib/wagmi/31337.ts`.
Production addresses are hardcoded or loaded via environment variables where applicable (e.g. `VITE_REWARDS_DISTRIBUTOR_ADDRESS`).

## Verification Procedures

### Before Deployment

1. **Verify contract source code** on Etherscan/Sourcify
2. **Compare bytecode** against audited deployment artifacts
3. **Check contract ownership** and admin keys
4. **Review proxy implementation** addresses (if upgradeable)

### Ongoing Monitoring

1. **Monitor admin transactions** for unexpected changes
2. **Alert on contract upgrades** (if proxy pattern used)
3. **Verify oracle prices** against multiple sources
4. **Audit database contract entries** periodically

### Incident Response

If a contract address is suspected compromised:

1. **Pause affected functionality** via admin config
2. **Investigate** the suspicious activity
3. **Update contract addresses** in database/environment if necessary
4. **Notify users** if funds may be affected

## User Protection

Users are protected by:

1. **Wallet confirmation dialogs** — All transactions show contract addresses before signing
2. **Transaction simulation** — Wallets simulate transactions before execution
3. **Database audit trail** — Contract address changes are logged via PaperTrail
4. **Admin authentication** — Only verified admin wallets can modify contracts

## Development vs Production

| Environment | Address Source |
|-------------|----------------|
| Development (Anvil) | `contracts/lib/wagmi/31337.ts` |
| Production (Mainnet) | Database + Environment Variables |

## References

- [EIP-55: Mixed-case checksum address encoding](https://eips.ethereum.org/EIPS/eip-55)
- [Chainlink Price Feeds](https://docs.chain.link/data-feeds/price-feeds/addresses)
- [Multicall3 Deployments](https://www.multicall3.com/deployments)
