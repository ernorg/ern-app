import {
  Approval as ApprovalEvent,
  Deposit as DepositEvent,
  FeeUpdated as FeeUpdatedEvent,
  Harvest as HarvestEvent,
  HarvestTimePeriodUpdated as HarvestTimePeriodUpdatedEvent,
  HarvesterUpdated as HarvesterUpdatedEvent,
  MinYieldAmountUpdated as MinYieldAmountUpdatedEvent,
  OwnershipTransferred as OwnershipTransferredEvent,
  Transfer as TransferEvent,
  Withdraw as WithdrawEvent,
  YieldClaimed as YieldClaimedEvent
} from "../generated/Ern/Ern"
import {
  Approval,
  Deposit,
  FeeUpdated,
  Harvest,
  HarvestTimePeriodUpdated,
  HarvesterUpdated,
  MinYieldAmountUpdated,
  OwnershipTransferred,
  Transfer,
  Withdraw,
  YieldClaimed
} from "../generated/schema"

export function handleApproval(event: ApprovalEvent): void {
  let entity = new Approval(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.owner = event.params.owner
  entity.spender = event.params.spender
  entity.value = event.params.value

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleDeposit(event: DepositEvent): void {
  let entity = new Deposit(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.user = event.params.user
  entity.amount = event.params.amount

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleFeeUpdated(event: FeeUpdatedEvent): void {
  let entity = new FeeUpdated(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.newHarvestFee = event.params.newHarvestFee

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleHarvest(event: HarvestEvent): void {
  let entity = new Harvest(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.underlyingYield = event.params.underlyingYield
  entity.rewardBought = event.params.rewardBought
  entity.feeTaken = event.params.feeTaken
  entity.cumulativeRewardPerShare = event.params.cumulativeRewardPerShare

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleHarvestTimePeriodUpdated(
  event: HarvestTimePeriodUpdatedEvent
): void {
  let entity = new HarvestTimePeriodUpdated(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.newHarvestTimePeriod = event.params.newHarvestTimePeriod

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleHarvesterUpdated(event: HarvesterUpdatedEvent): void {
  let entity = new HarvesterUpdated(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.newHarvester = event.params.newHarvester
  entity.isAuthorized = event.params.isAuthorized

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleMinYieldAmountUpdated(
  event: MinYieldAmountUpdatedEvent
): void {
  let entity = new MinYieldAmountUpdated(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.newMinYieldAmount = event.params.newMinYieldAmount

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleOwnershipTransferred(
  event: OwnershipTransferredEvent
): void {
  let entity = new OwnershipTransferred(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.previousOwner = event.params.previousOwner
  entity.newOwner = event.params.newOwner

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleTransfer(event: TransferEvent): void {
  let entity = new Transfer(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.from = event.params.from
  entity.to = event.params.to
  entity.value = event.params.value

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleWithdraw(event: WithdrawEvent): void {
  let entity = new Withdraw(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.user = event.params.user
  entity.amount = event.params.amount
  entity.fee = event.params.fee

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}

export function handleYieldClaimed(event: YieldClaimedEvent): void {
  let entity = new YieldClaimed(
    event.transaction.hash.concatI32(event.logIndex.toI32())
  )
  entity.user = event.params.user
  entity.amount = event.params.amount

  entity.blockNumber = event.block.number
  entity.blockTimestamp = event.block.timestamp
  entity.transactionHash = event.transaction.hash

  entity.save()
}
