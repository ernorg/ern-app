import { newMockEvent } from "matchstick-as"
import { ethereum, Address, BigInt } from "@graphprotocol/graph-ts"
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
} from "../generated/Ern/Ern"

export function createApprovalEvent(
  owner: Address,
  spender: Address,
  value: BigInt
): Approval {
  let approvalEvent = changetype<Approval>(newMockEvent())

  approvalEvent.parameters = new Array()

  approvalEvent.parameters.push(
    new ethereum.EventParam("owner", ethereum.Value.fromAddress(owner))
  )
  approvalEvent.parameters.push(
    new ethereum.EventParam("spender", ethereum.Value.fromAddress(spender))
  )
  approvalEvent.parameters.push(
    new ethereum.EventParam("value", ethereum.Value.fromUnsignedBigInt(value))
  )

  return approvalEvent
}

export function createDepositEvent(user: Address, amount: BigInt): Deposit {
  let depositEvent = changetype<Deposit>(newMockEvent())

  depositEvent.parameters = new Array()

  depositEvent.parameters.push(
    new ethereum.EventParam("user", ethereum.Value.fromAddress(user))
  )
  depositEvent.parameters.push(
    new ethereum.EventParam("amount", ethereum.Value.fromUnsignedBigInt(amount))
  )

  return depositEvent
}

export function createFeeUpdatedEvent(newHarvestFee: BigInt): FeeUpdated {
  let feeUpdatedEvent = changetype<FeeUpdated>(newMockEvent())

  feeUpdatedEvent.parameters = new Array()

  feeUpdatedEvent.parameters.push(
    new ethereum.EventParam(
      "newHarvestFee",
      ethereum.Value.fromUnsignedBigInt(newHarvestFee)
    )
  )

  return feeUpdatedEvent
}

export function createHarvestEvent(
  underlyingYield: BigInt,
  rewardBought: BigInt,
  feeTaken: BigInt,
  cumulativeRewardPerShare: BigInt
): Harvest {
  let harvestEvent = changetype<Harvest>(newMockEvent())

  harvestEvent.parameters = new Array()

  harvestEvent.parameters.push(
    new ethereum.EventParam(
      "underlyingYield",
      ethereum.Value.fromUnsignedBigInt(underlyingYield)
    )
  )
  harvestEvent.parameters.push(
    new ethereum.EventParam(
      "rewardBought",
      ethereum.Value.fromUnsignedBigInt(rewardBought)
    )
  )
  harvestEvent.parameters.push(
    new ethereum.EventParam(
      "feeTaken",
      ethereum.Value.fromUnsignedBigInt(feeTaken)
    )
  )
  harvestEvent.parameters.push(
    new ethereum.EventParam(
      "cumulativeRewardPerShare",
      ethereum.Value.fromUnsignedBigInt(cumulativeRewardPerShare)
    )
  )

  return harvestEvent
}

export function createHarvestTimePeriodUpdatedEvent(
  newHarvestTimePeriod: BigInt
): HarvestTimePeriodUpdated {
  let harvestTimePeriodUpdatedEvent =
    changetype<HarvestTimePeriodUpdated>(newMockEvent())

  harvestTimePeriodUpdatedEvent.parameters = new Array()

  harvestTimePeriodUpdatedEvent.parameters.push(
    new ethereum.EventParam(
      "newHarvestTimePeriod",
      ethereum.Value.fromUnsignedBigInt(newHarvestTimePeriod)
    )
  )

  return harvestTimePeriodUpdatedEvent
}

export function createHarvesterUpdatedEvent(
  newHarvester: Address,
  isAuthorized: boolean
): HarvesterUpdated {
  let harvesterUpdatedEvent = changetype<HarvesterUpdated>(newMockEvent())

  harvesterUpdatedEvent.parameters = new Array()

  harvesterUpdatedEvent.parameters.push(
    new ethereum.EventParam(
      "newHarvester",
      ethereum.Value.fromAddress(newHarvester)
    )
  )
  harvesterUpdatedEvent.parameters.push(
    new ethereum.EventParam(
      "isAuthorized",
      ethereum.Value.fromBoolean(isAuthorized)
    )
  )

  return harvesterUpdatedEvent
}

export function createMinYieldAmountUpdatedEvent(
  newMinYieldAmount: BigInt
): MinYieldAmountUpdated {
  let minYieldAmountUpdatedEvent =
    changetype<MinYieldAmountUpdated>(newMockEvent())

  minYieldAmountUpdatedEvent.parameters = new Array()

  minYieldAmountUpdatedEvent.parameters.push(
    new ethereum.EventParam(
      "newMinYieldAmount",
      ethereum.Value.fromUnsignedBigInt(newMinYieldAmount)
    )
  )

  return minYieldAmountUpdatedEvent
}

export function createOwnershipTransferredEvent(
  previousOwner: Address,
  newOwner: Address
): OwnershipTransferred {
  let ownershipTransferredEvent =
    changetype<OwnershipTransferred>(newMockEvent())

  ownershipTransferredEvent.parameters = new Array()

  ownershipTransferredEvent.parameters.push(
    new ethereum.EventParam(
      "previousOwner",
      ethereum.Value.fromAddress(previousOwner)
    )
  )
  ownershipTransferredEvent.parameters.push(
    new ethereum.EventParam("newOwner", ethereum.Value.fromAddress(newOwner))
  )

  return ownershipTransferredEvent
}

export function createTransferEvent(
  from: Address,
  to: Address,
  value: BigInt
): Transfer {
  let transferEvent = changetype<Transfer>(newMockEvent())

  transferEvent.parameters = new Array()

  transferEvent.parameters.push(
    new ethereum.EventParam("from", ethereum.Value.fromAddress(from))
  )
  transferEvent.parameters.push(
    new ethereum.EventParam("to", ethereum.Value.fromAddress(to))
  )
  transferEvent.parameters.push(
    new ethereum.EventParam("value", ethereum.Value.fromUnsignedBigInt(value))
  )

  return transferEvent
}

export function createWithdrawEvent(
  user: Address,
  amount: BigInt,
  fee: BigInt
): Withdraw {
  let withdrawEvent = changetype<Withdraw>(newMockEvent())

  withdrawEvent.parameters = new Array()

  withdrawEvent.parameters.push(
    new ethereum.EventParam("user", ethereum.Value.fromAddress(user))
  )
  withdrawEvent.parameters.push(
    new ethereum.EventParam("amount", ethereum.Value.fromUnsignedBigInt(amount))
  )
  withdrawEvent.parameters.push(
    new ethereum.EventParam("fee", ethereum.Value.fromUnsignedBigInt(fee))
  )

  return withdrawEvent
}

export function createYieldClaimedEvent(
  user: Address,
  amount: BigInt
): YieldClaimed {
  let yieldClaimedEvent = changetype<YieldClaimed>(newMockEvent())

  yieldClaimedEvent.parameters = new Array()

  yieldClaimedEvent.parameters.push(
    new ethereum.EventParam("user", ethereum.Value.fromAddress(user))
  )
  yieldClaimedEvent.parameters.push(
    new ethereum.EventParam("amount", ethereum.Value.fromUnsignedBigInt(amount))
  )

  return yieldClaimedEvent
}
