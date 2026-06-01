# Quality Assurance Testing Guide — Phase 1

Mainnet testing guide for the Ern application.

> **Testing Start Date**: 3rd February 2026 (after lunch)
>
> **Phase 1 Scope**: Deposit, Withdraw, and Yield Claiming
>
> **Phase 2** (coming soon): Share & Earn

---

## Important Notes

- **Metrics do not update in real-time** — Refresh the page to see updated balances and earnings
- **Harvest runs every hour** — Yield is collected as Aave generates it
- **This is mainnet** — All transactions use real funds
- **Sessions are recorded** — All sessions are recorded and tied to your wallet address for better context handling

---

## Prerequisites

Before testing, ensure you have:

- [ ] A wallet (MetaMask, Rabby, etc.) installed in your browser
- [ ] Your wallet connected to **Ethereum Mainnet**
- [ ] Some USDC and/or USDT in your wallet
- [ ] A small amount of ETH for gas fees

---

## Test Scenarios

### Test 1: Wallet Connection

**Objective**: Verify wallet connects successfully

**Steps**:
1. Navigate to the app
2. Click **Connect Wallet**
3. Select your wallet and approve the connection

**Expected Results**:
- [ ] Wallet address appears in the header
- [ ] Balance cards show your deposited amounts (or 0 if first time)
- [ ] Deposit and Withdraw cards become active

---

### Test 2: Deposit USDC

**Objective**: Complete a USDC deposit

**Steps**:
1. In the Deposit card, select **USDC**
2. Enter an amount to deposit
3. If this is your first deposit, you'll need to **Approve** first
4. Click **Deposit USDC**
5. Confirm the transaction in your wallet

**Expected Results**:
- [ ] Approval transaction succeeds (if required)
- [ ] Deposit transaction succeeds
- [ ] Success toast appears
- [ ] Refresh the page — balance should increase by deposited amount

---

### Test 3: Deposit USDT

**Objective**: Complete a USDT deposit

**Steps**:
1. In the Deposit card, select **USDT**
2. Enter an amount to deposit
3. Complete the approval + deposit flow

**Expected Results**:
- [ ] Approval transaction succeeds (if required)
- [ ] Deposit transaction succeeds
- [ ] Success toast appears
- [ ] Refresh the page — USDT balance should increase

---

### Test 4: Max Button

**Objective**: Verify Max button fills wallet balance

**Steps**:
1. Note your current wallet balance for selected asset
2. Click **Max** in the Deposit card
3. Verify the input fills with your wallet balance

**Expected Results**:
- [ ] Input shows exact wallet balance
- [ ] Amount is formatted correctly

---

### Test 5: Insufficient Balance Error

**Objective**: Verify error handling for invalid amounts

**Steps**:
1. Enter an amount larger than your wallet balance
2. Observe the UI

**Expected Results**:
- [ ] Error message appears: "Insufficient balance"
- [ ] Deposit button is disabled

---

### Test 6: Withdraw (During Lock Period)

**Objective**: Verify early withdrawal shows fee warning

**Note**: After depositing, funds are locked for 48 hours

**Steps**:
1. After a recent deposit, go to the Withdraw card
2. Select an asset and enter an amount

**Expected Results**:
- [ ] Lock warning banner appears with countdown
- [ ] Shows early withdrawal fee (0.1%)
- [ ] Button indicates fee will apply

---

### Test 7: Withdraw (After Lock Period)

**Objective**: Complete a withdrawal after lock expires

**Steps**:
1. Wait until your funds are unlocked (48 hours after last deposit)
2. In the Withdraw card, select an asset
3. Enter amount or click **Max**
4. Click **Withdraw**
5. Confirm in your wallet

**Expected Results**:
- [ ] No lock warning displayed
- [ ] Transaction succeeds
- [ ] Success toast appears
- [ ] Refresh the page — balance should decrease

---

### Test 8: View Yield Earnings

**Objective**: Verify yield earnings are displayed

**Note**: Yield accumulates as Aave generates it. Harvest runs every hour.

**Steps**:
1. After having funds deposited for some time, refresh the page
2. Check the earnings display

**Expected Results**:
- [ ] Earnings amount is visible (may be small initially)
- [ ] Amount increases over time (refresh to see updates)

---

### Test 9: Claim wBTC Yield

**Objective**: Claim accumulated wBTC yield

**Prerequisites**: You need accumulated yield to claim

**Steps**:
1. Refresh the page to ensure latest earnings
2. In the Withdraw card, select **wBTC**
3. Click **Claim wBTC**
4. Confirm in your wallet

**Expected Results**:
- [ ] Claim transaction succeeds
- [ ] Success toast appears
- [ ] wBTC is sent to your wallet

---

### Test 10: Transaction Rejection

**Objective**: Verify handling when user rejects transaction

**Steps**:
1. Start a deposit flow
2. When your wallet prompts, click **Reject**

**Expected Results**:
- [ ] UI handles rejection gracefully
- [ ] Can retry the action
- [ ] No stuck or error state

---

### Test 11: Disconnect Wallet

**Objective**: Verify disconnect flow

**Steps**:
1. Click the connected wallet in the header
2. Click **Disconnect**

**Expected Results**:
- [ ] Wallet disconnects
- [ ] Cards show connect prompts
- [ ] Can reconnect successfully

---

## Key Information

| Item | Details |
|------|---------|
| Network | Ethereum Mainnet |
| Lock Period | 48 hours after deposit |
| Early Withdrawal Fee | 0.1% |
| Harvest Frequency | Every hour |
| Yield Source | Aave protocol |

---

## Troubleshooting

| Issue | Solution |
|-------|----------|
| Balances not updating | Refresh the page (metrics don't update real-time) |
| Transaction stuck | Check wallet for pending transactions, may need more gas |
| Can't connect wallet | Ensure you're on Ethereum Mainnet |
| Approval not working | Try refreshing and reconnecting wallet |

---

## Reporting Issues

When reporting issues, please include:

1. What you were trying to do
2. What happened instead
3. Your wallet address
4. Transaction hash (if applicable)
5. Screenshot of the error (if any)
