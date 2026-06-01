# Contract Integration Dashboard Plan

> Integrate Ern smart contracts with the React dashboard, replacing mock data with real blockchain reads/writes, implementing a proper deposit/withdrawal flow with approval steps, transaction state feedback, and UX for both connected and disconnected wallet states.

## Tasks

- [x] Update wagmi.config.ts with environment-aware chain configuration (Anvil for dev, mainnet for prod)
- [x] Create onchain/addresses.ts with chain-aware contract address resolution
- [x] Create onchain/hooks/use-ern-vault.ts combining balance, claimableYield, isLocked, and write functions
- [x] Create onchain/hooks/use-token-balance.ts for wallet balances and allowances
- [x] Create onchain/hooks/use-transaction-flow.ts with state machine for approve->execute pattern
- [x] Create onchain/errors.ts with user-friendly error message mapping
- [x] Integrate deposit card with approval flow, transaction states, and feedback
- [x] Integrate withdraw card with lock period check, fee display, and claim yield
- [x] Replace mock data in MetricsCards with contract reads and loading states
- [x] Handle unconnected wallet state - APY visible, other cards show connect prompt
- [x] Add success animations (confetti, counter), error feedback (shake, toast)
- [x] Prepare LifetimeEarningsCard props interface for backend integration

---

## Current State

- Dashboard uses mock data from `lib/mock-data.ts`
- Wagmi hooks are generated and ready in `wagmi.generated.ts`
- Contract addresses available per chain in `contracts/lib/wagmi/31337.ts`
- UI components exist but have no contract integration
- Wagmi config only includes mainnet/sepolia - missing local Anvil chain

## Architecture Overview

```mermaid
flowchart TB
    subgraph Frontend
        Dashboard[Dashboard Page]
        DepositWithdraw[DepositWithdraw Component]
        MetricsCards[MetricsCards Component]
    end
    
    subgraph OnchainLayer[app/frontend/onchain/]
        Addresses[addresses.ts]
        Errors[errors.ts]
        Types[types.ts]
        subgraph Hooks[hooks/]
            useErnVault[use-ern-vault.ts]
            useTokenBalance[use-token-balance.ts]
            useTransactionFlow[use-transaction-flow.ts]
        end
    end
    
    subgraph WagmiLayer[Wagmi Generated]
        ReadHooks[Read Hooks]
        WriteHooks[Write Hooks]
        SimulateHooks[Simulate Hooks]
    end
    
    Dashboard --> DepositWithdraw
    Dashboard --> MetricsCards
    DepositWithdraw --> useErnVault
    DepositWithdraw --> useTransactionFlow
    MetricsCards --> useErnVault
    MetricsCards --> useTokenBalance
    useErnVault --> Addresses
    useErnVault --> ReadHooks
    useErnVault --> WriteHooks
    useTransactionFlow --> SimulateHooks
    useTransactionFlow --> WriteHooks
    useTransactionFlow --> Errors
```

## File Structure

```
app/frontend/
├── onchain/                    # All blockchain interaction code
│   ├── addresses.ts            # Chain-aware contract address resolution
│   ├── errors.ts               # Contract error to user message mapping
│   ├── types.ts                # Transaction state types, vault types
│   └── hooks/
│       ├── use-ern-vault.ts    # Vault read/write operations
│       ├── use-token-balance.ts # Wallet balances and allowances
│       └── use-transaction-flow.ts # Multi-step transaction state machine
├── lib/
│   └── wagmi/
│       └── wagmi.config.ts     # Environment-aware chain config (updated)
└── wagmi.generated.ts          # Auto-generated hooks (unchanged)
```

---

## Phase 0: Environment-Aware Chain Configuration

### 0.1 Update Wagmi Config

Modify `app/frontend/lib/wagmi/wagmi.config.ts` to support local development:

```typescript
import { getDefaultConfig } from '@rainbow-me/rainbowkit'
import { mainnet, sepolia } from 'wagmi/chains'
import { defineChain } from 'viem'

// Define local Anvil chain for development
const anvil = defineChain({
  id: 31337,
  name: 'Anvil Local',
  nativeCurrency: { name: 'Ether', symbol: 'ETH', decimals: 18 },
  rpcUrls: {
    default: { http: ['http://127.0.0.1:8545'] },
  },
})

// Environment-aware chain selection
const isDev = import.meta.env.DEV

const chains = isDev 
  ? [anvil, sepolia] as const      // Development: local + testnet
  : [mainnet] as const              // Production: mainnet only

export const config = getDefaultConfig({
  appName: 'Ern App',
  projectId,
  chains,
  ssr: false,
})
```

### 0.2 Environment Variables

Add to `.env.example` for future production deployment:

```bash
# Contract addresses (production only - dev uses contracts/lib/wagmi/31337.ts)
VITE_ERN_USDC_ADDRESS=
VITE_ERN_USDT_ADDRESS=
```

---

## Phase 1: Foundation Layer (onchain/)

### 1.1 Create Address Resolution Utility

Create `app/frontend/onchain/addresses.ts`:

```typescript
import { useChainId } from 'wagmi'
import localAddresses from '@contracts/lib/wagmi/31337'

const addressesByChain = {
  31337: localAddresses,  // Local Anvil
  // 1: mainnetAddresses, // Add after mainnet deployment
} as const

export function useAddresses() {
  const chainId = useChainId()
  const addresses = addressesByChain[chainId as keyof typeof addressesByChain]
  
  if (!addresses) {
    throw new Error(`Unsupported chain: ${chainId}`)
  }
  
  return addresses
}

// Re-export address type for consumers
export type ContractAddresses = typeof localAddresses
```

### 1.2 Create `useErnVault` Custom Hook

Create `app/frontend/onchain/hooks/use-ern-vault.ts`:

- Read: `balanceOf`, `claimableYield`, `isLocked`, `unlockTime`, `totalAssets`
- Write: `deposit`, `withdraw`, `claimYield`
- Combine with `useWaitForTransactionReceipt` for confirmation tracking

### 1.3 Create `useTokenBalance` Hook

Create `app/frontend/onchain/hooks/use-token-balance.ts`:

- Fetch wallet balance of USDC/USDT/wBTC
- Fetch allowance for vault contracts
- Handle decimals (USDC/USDT = 6, wBTC = 8)

---

## Phase 2: Transaction Flow Architecture

### 2.1 Transaction State Machine

Implement a state machine for multi-step transactions:

```mermaid
stateDiagram-v2
    [*] --> Idle
    Idle --> CheckingAllowance: User clicks deposit
    CheckingAllowance --> NeedsApproval: Allowance insufficient
    CheckingAllowance --> Ready: Allowance sufficient
    NeedsApproval --> WaitingApprovalSign: Prompt wallet
    WaitingApprovalSign --> WaitingApprovalConfirm: User signed
    WaitingApprovalSign --> Failed: User rejected
    WaitingApprovalConfirm --> Ready: Confirmed
    WaitingApprovalConfirm --> Failed: TX failed
    Ready --> WaitingSign: Prompt wallet
    WaitingSign --> WaitingConfirm: User signed
    WaitingSign --> Failed: User rejected
    WaitingConfirm --> Success: Confirmed
    WaitingConfirm --> Failed: TX failed
    Success --> [*]
    Failed --> Idle: Retry
```

### 2.2 Create `useTransactionFlow` Hook

Create `app/frontend/onchain/hooks/use-transaction-flow.ts`:

- Simulate transaction before execution
- Handle approval step for ERC20 tokens
- Track transaction hash and wait for receipt
- Invalidate React Query cache on success
- Map contract errors to user-friendly messages (using `onchain/errors.ts`)

---

## Phase 3: Deposit Card Integration

### 3.1 Multi-Step Deposit Flow

Modify `deposit-withdraw.tsx` to handle:

1. **Idle State**: Show "Deposit {asset}" button
2. **Checking Allowance**: Brief loading state
3. **Needs Approval**: Show "Approve {asset}" button with explanation
4. **Waiting for Signature**: "Confirm in wallet..." with wallet icon animation
5. **Waiting for Confirmation**: "Processing..." with spinner
6. **Success**: Confetti/checkmark animation, toast notification
7. **Failed**: Error message, retry option

### 3.2 Button State Mapping

| State              | Button Text         | Button Style   | Icon            |
| ------------------ | ------------------- | -------------- | --------------- |
| Idle               | "Deposit USDC"      | Primary        | ArrowDownToLine |
| Checking           | "Checking..."       | Disabled       | Spinner         |
| Needs Approval     | "Approve USDC"      | Primary        | Shield          |
| Awaiting Signature | "Confirm in wallet" | Disabled/Pulse | Wallet          |
| Confirming         | "Processing..."     | Disabled       | Spinner         |
| Success            | "Deposited!"        | Success        | Check           |
| Error              | "Try Again"         | Destructive    | AlertCircle     |

---

## Phase 4: Withdraw Card Integration

### 4.1 Withdrawal Considerations

- Check `isLocked` status (48h lock after deposit)
- Show `unlockTime` countdown if locked
- Display applicable fee if withdrawing during lock period via `applicableFee()`
- wBTC withdrawal = `claimYield()` (different from USDC/USDT)

### 4.2 Lock Period UX

When user is locked:

- Show countdown timer to unlock
- Display fee that would apply (0.1% during lock)
- Option to proceed with fee or wait
- Clear messaging: "Your funds unlock in X hours"

---

## Phase 5: Balances Card Integration

### 5.1 Replace Mock Data with Contract Reads

Modify `metrics-cards.tsx`:

- **USDC Balance**: `useReadErnBalanceOf` on ernUSDC vault
- **USDT Balance**: `useReadErnBalanceOf` on ernUSDT vault  
- **wBTC Claimable**: `useReadErnClaimableYield` on both vaults
- Show skeleton loaders during fetch

### 5.2 Current Earnings Card

- Combine `claimableYield` from both vaults (USDC + USDT)
- Add "Claim" button when claimable > 0
- Show USD equivalent using price feed

---

## Phase 6: Disconnected Wallet State

### 6.1 Dashboard Disconnected State

When wallet not connected:

- APY card: Still fetches and displays (public data)
- Balances card: Show "Connect wallet to view"
- Deposit/Withdraw cards: Show connect prompt or disabled state
- Clear CTA to connect wallet

### 6.2 Connection Flow

- Use existing `ConnectButton` component
- After connection, `WalletSync` handles backend registration
- Refresh contract data after connection

---

## Phase 7: Error Handling (Rainy Day Scenarios)

### 7.1 Contract Error Mapping

Create `app/frontend/onchain/errors.ts`:

| Contract Error             | User Message                                       |
| -------------------------- | -------------------------------------------------- |
| `TokensAreLocked`          | "Your funds are locked for 48 hours after deposit" |
| `AmountCannotBeZero`       | "Please enter an amount"                           |
| `InsufficientAllowance`    | "Approval required"                                |
| `ERC20InsufficientBalance` | "Insufficient balance in wallet"                   |
| `NoYieldToClaim`           | "No rewards available to claim"                    |
| User rejected              | "Transaction cancelled"                            |
| Network error              | "Network error. Please try again"                  |

### 7.2 Error UI Patterns

- Inline errors below input fields for validation
- Toast notifications for transaction failures
- Modal for critical errors (network switch needed)
- Retry buttons with backoff

### 7.3 Network Handling

- Detect wrong network via wagmi's `useChainId`
- Show "Switch Network" prompt
- Handle network switching failures gracefully

---

## Phase 8: Microinteractions

### 8.1 Positive Feedback (Success States)

- **Deposit Success**: 
  - Confetti burst animation (use `canvas-confetti` or CSS)
  - Balance counter animates up
  - Toast: "Deposited X USDC successfully"
  - Card briefly highlights green
- **Withdrawal Success**:
  - Balance counter animates down
  - Toast with transaction link
  - Subtle checkmark animation
- **Claim Yield Success**:
  - wBTC amount animates to new value
  - Particle effect on the wBTC icon
  - Toast: "Claimed X wBTC"

### 8.2 Negative Feedback (Error States)

- **Transaction Rejected**:
  - Button shake animation
  - Brief red flash on card border
  - Toast: "Transaction cancelled"
- **Insufficient Balance**:
  - Input field border turns red
  - Inline error message appears
  - Max button pulses to suggest fix
- **Network Error**:
  - Loading spinner transitions to error icon
  - Retry button appears
  - Connection status indicator updates

### 8.3 Loading States

- Skeleton loaders for balance fetches
- Button spinner for pending transactions
- Pulsing wallet icon during "waiting for signature"
- Progress indication for multi-step flows

---

## Phase 9: Lifetime Earnings Preparation

### 9.1 Props Interface for Backend Integration

Prepare `LifetimeEarningsCard` to receive props from Rails:

```typescript
interface LifetimeEarningsProps {
  totalWbtcEarned: number  // From backend calculation
  usdValue: number         // Backend computes historical USD value
  lastUpdated: string      // ISO timestamp
}
```

Keep component structure but mark as "coming from backend" in comments.

---

## Key Files to Modify

### New Files (onchain/ namespace)

| File                                                 | Purpose                                 |
| ---------------------------------------------------- | --------------------------------------- |
| `app/frontend/onchain/addresses.ts`                  | Chain-aware contract address resolution |
| `app/frontend/onchain/errors.ts`                     | Contract error to user message mapping  |
| `app/frontend/onchain/types.ts`                      | Transaction states, vault types         |
| `app/frontend/onchain/hooks/use-ern-vault.ts`        | Vault read/write operations             |
| `app/frontend/onchain/hooks/use-token-balance.ts`    | Wallet balances and allowances          |
| `app/frontend/onchain/hooks/use-transaction-flow.ts` | Multi-step transaction state machine    |

### Modified Files

| File                                           | Changes                                         |
| ---------------------------------------------- | ----------------------------------------------- |
| `app/frontend/lib/wagmi/wagmi.config.ts`       | Add Anvil chain, environment-aware chain config |
| `app/frontend/components/deposit-withdraw.tsx` | Major: Contract integration with onchain hooks  |
| `app/frontend/components/metrics-cards.tsx`    | Major: Replace mock data with contract reads    |
| `app/frontend/pages/dashboard.tsx`             | Moderate: Remove mock imports                   |
| `.env.example`                                 | Add production contract address placeholders    |

---

## Import Pattern

Components import from the `onchain` namespace to clearly indicate blockchain interactions:

```typescript
// In deposit-withdraw.tsx
import { useAddresses } from '@/onchain/addresses'
import { useErnVault } from '@/onchain/hooks/use-ern-vault'
import { useTransactionFlow } from '@/onchain/hooks/use-transaction-flow'
import { getErrorMessage } from '@/onchain/errors'
import type { TransactionState } from '@/onchain/types'

function DepositCard() {
  const addresses = useAddresses()
  const vault = useErnVault(addresses.ernUSDC)
  const { execute, state } = useTransactionFlow()
  
  // ...
}
```

This makes it immediately clear which parts of the codebase interact with the blockchain.

---

## Testing Checklist

**Local Development:**

1. Start anvil: `anvil`
2. Deploy contracts: `cd contracts/script && ./anvil-deploy.sh`
3. Start app: `bin/dev`
4. Connect MetaMask to localhost:8545

**Test Scenarios:**

- [ ] Deposit USDC (with approval flow)
- [ ] Deposit USDT
- [ ] Withdraw during lock period (see fee)
- [ ] Withdraw after lock period (no fee)
- [ ] Claim wBTC yield
- [ ] Reject transaction in wallet
- [ ] Insufficient balance error
- [ ] Network disconnect during TX
- [ ] Time travel past lock period: `cast rpc evm_increaseTime 172800`
