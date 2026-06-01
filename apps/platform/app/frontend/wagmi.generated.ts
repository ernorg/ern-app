import {
  createUseReadContract,
  createUseWriteContract,
  createUseSimulateContract,
  createUseWatchContractEvent,
} from 'wagmi/codegen'

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// AaveV3Provider
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const aaveV3ProviderAbi = [
  {
    type: 'constructor',
    inputs: [
      { name: 'vault_', internalType: 'address', type: 'address' },
      { name: 'asset_', internalType: 'address', type: 'address' },
      { name: 'pool_', internalType: 'address', type: 'address' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'NATIVE_TOKEN',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'asset',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'distributor', internalType: 'address', type: 'address' },
      { name: 'tokens', internalType: 'address[]', type: 'address[]' },
      { name: 'amounts', internalType: 'uint256[]', type: 'uint256[]' },
      { name: 'proofs', internalType: 'bytes32[][]', type: 'bytes32[][]' },
    ],
    name: 'claimMerkl',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'rewardsController', internalType: 'address', type: 'address' },
    ],
    name: 'claimRewards',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'deposit',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'recipient', internalType: 'address', type: 'address' }],
    name: 'harvest',
    outputs: [
      { name: 'yieldAmount', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'pure',
  },
  {
    type: 'function',
    inputs: [],
    name: 'pool',
    outputs: [
      { name: '', internalType: 'contract IAavePool', type: 'address' },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'receiptToken',
    outputs: [{ name: '', internalType: 'contract IERC20', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
    ],
    name: 'rescue',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'interfaceId', internalType: 'bytes4', type: 'bytes4' }],
    name: 'supportsInterface',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalAssets',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalDeposited',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'vault',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'withdraw',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'withdrawAll',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'rewardsController',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'AaveRewardsClaimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'yieldAmount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Harvested',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'distributor',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'MerklRewardsClaimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'TokenRescued',
  },
  { type: 'error', inputs: [], name: 'ArrayLengthMismatch' },
  { type: 'error', inputs: [], name: 'AssetMismatch' },
  { type: 'error', inputs: [], name: 'NotHarvester' },
  { type: 'error', inputs: [], name: 'OnlyVault' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'ProtectedToken',
  },
  { type: 'error', inputs: [], name: 'RescueFailed' },
  { type: 'error', inputs: [], name: 'RescueToZeroAddress' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
  { type: 'error', inputs: [], name: 'UnauthorizedRescue' },
  { type: 'error', inputs: [], name: 'WithdrawExceedsDeposited' },
  { type: 'error', inputs: [], name: 'WithdrawMismatch' },
  { type: 'error', inputs: [], name: 'ZeroAddress' },
  { type: 'error', inputs: [], name: 'ZeroSharesMinted' },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// ERC20
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const erc20Abi = [
  {
    type: 'function',
    inputs: [
      { name: 'owner', internalType: 'address', type: 'address' },
      { name: 'spender', internalType: 'address', type: 'address' },
    ],
    name: 'allowance',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'approve',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'balanceOf',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'decimals',
    outputs: [{ name: '', internalType: 'uint8', type: 'uint8' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'symbol',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalSupply',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transfer',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'from', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transferFrom',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'owner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'spender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Approval',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'from', internalType: 'address', type: 'address', indexed: true },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Transfer',
  },
  {
    type: 'error',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'allowance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientAllowance',
  },
  {
    type: 'error',
    inputs: [
      { name: 'sender', internalType: 'address', type: 'address' },
      { name: 'balance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientBalance',
  },
  {
    type: 'error',
    inputs: [{ name: 'approver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidApprover',
  },
  {
    type: 'error',
    inputs: [{ name: 'receiver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidReceiver',
  },
  {
    type: 'error',
    inputs: [{ name: 'sender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSender',
  },
  {
    type: 'error',
    inputs: [{ name: 'spender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSpender',
  },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// Ern
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const ernAbi = [
  {
    type: 'constructor',
    inputs: [
      { name: '_underlying', internalType: 'contract ERC20', type: 'address' },
      { name: '_rewardToken', internalType: 'contract ERC20', type: 'address' },
      {
        name: '_aaveAddresses',
        internalType: 'contract IAaveAddressesProvider',
        type: 'address',
      },
      { name: '_dex', internalType: 'contract IDex', type: 'address' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'AAVE_ADDRESSES',
    outputs: [
      {
        name: '',
        internalType: 'contract IAaveAddressesProvider',
        type: 'address',
      },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'DEX',
    outputs: [{ name: '', internalType: 'contract IDex', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'MAX_HARVEST_FEE_BPS',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'MAX_WITHDRAW_FEE_BPS',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'REWARD_TOKEN',
    outputs: [{ name: '', internalType: 'contract IERC20', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'UNDERLYING',
    outputs: [{ name: '', internalType: 'contract IERC20', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newHarvester', internalType: 'address', type: 'address' },
    ],
    name: 'addHarvester',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'owner', internalType: 'address', type: 'address' },
      { name: 'spender', internalType: 'address', type: 'address' },
    ],
    name: 'allowance',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'user', internalType: 'address', type: 'address' },
      { name: 'amount', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'applicableFee',
    outputs: [
      { name: 'amountAfterFee', internalType: 'uint256', type: 'uint256' },
      { name: 'feeAmount', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'approve',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'balanceOf',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'canHarvest',
    outputs: [
      { name: '', internalType: 'bool', type: 'bool' },
      { name: '', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'claimYield',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'user', internalType: 'address', type: 'address' }],
    name: 'claimYieldOnBehalf',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'user', internalType: 'address', type: 'address' }],
    name: 'claimableYield',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'cumulativeRewardPerShare',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'decimals',
    outputs: [{ name: '', internalType: 'uint8', type: 'uint8' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'amount', internalType: 'uint256', type: 'uint256' }],
    name: 'deposit',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'ensureApprovals',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'getAavePool',
    outputs: [
      { name: '', internalType: 'contract IAavePool', type: 'address' },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'getAaveUnderlying',
    outputs: [{ name: '', internalType: 'contract IERC20', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'hardLockPeriod',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'minOut', internalType: 'uint256', type: 'uint256' }],
    name: 'harvest',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'harvestCooldown',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'harvestFee',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'harvestTimePeriod',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'user', internalType: 'address', type: 'address' }],
    name: 'isHardLocked',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'isHarvester',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'user', internalType: 'address', type: 'address' }],
    name: 'isLocked',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'lastHarvest',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'lockPeriod',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'minYieldAmount',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'owner',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'oldHarvester', internalType: 'address', type: 'address' },
    ],
    name: 'removeHarvester',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'renounceOwnership',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newHarvestFee', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'setHarvestFee',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      {
        name: 'newHarvestTimePeriod',
        internalType: 'uint256',
        type: 'uint256',
      },
    ],
    name: 'setHarvestTimePeriod',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newMinYieldAmount', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'setMinYieldAmount',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newWithdrawFee', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'setWithdrawFee',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'symbol',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalAssets',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalSupply',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transfer',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'from', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transferFrom',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'newOwner', internalType: 'address', type: 'address' }],
    name: 'transferOwnership',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'user', internalType: 'address', type: 'address' }],
    name: 'unlockTime',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'users',
    outputs: [
      {
        name: 'lastCumulativeRewardPerShare',
        internalType: 'uint256',
        type: 'uint256',
      },
      { name: 'rewardClaimed', internalType: 'uint256', type: 'uint256' },
      { name: 'depositTimestamp', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'amount', internalType: 'uint256', type: 'uint256' }],
    name: 'withdraw',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'withdrawFee',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'owner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'spender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Approval',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Deposit',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'newHarvestFee',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'FeeUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'underlyingYield',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'rewardBought',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'feeTaken',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'cumulativeRewardPerShare',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Harvest',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'newHarvestTimePeriod',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'HarvestTimePeriodUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'newHarvester',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'isAuthorized',
        internalType: 'bool',
        type: 'bool',
        indexed: false,
      },
    ],
    name: 'HarvesterUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'newMinYieldAmount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'MinYieldAmountUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'previousOwner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'newOwner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'OwnershipTransferred',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'from', internalType: 'address', type: 'address', indexed: true },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Transfer',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      { name: 'fee', internalType: 'uint256', type: 'uint256', indexed: false },
    ],
    name: 'Withdraw',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'YieldClaimed',
  },
  { type: 'error', inputs: [], name: 'AddressCannotBeZero' },
  { type: 'error', inputs: [], name: 'AmountCannotBeZero' },
  {
    type: 'error',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'allowance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientAllowance',
  },
  {
    type: 'error',
    inputs: [
      { name: 'sender', internalType: 'address', type: 'address' },
      { name: 'balance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientBalance',
  },
  {
    type: 'error',
    inputs: [{ name: 'approver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidApprover',
  },
  {
    type: 'error',
    inputs: [{ name: 'receiver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidReceiver',
  },
  {
    type: 'error',
    inputs: [{ name: 'sender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSender',
  },
  {
    type: 'error',
    inputs: [{ name: 'spender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSpender',
  },
  { type: 'error', inputs: [], name: 'FeeTooHigh' },
  { type: 'error', inputs: [], name: 'HarvestConditionsNotMet' },
  { type: 'error', inputs: [], name: 'HarvestCooldownNotMet' },
  { type: 'error', inputs: [], name: 'HarvestTimePeriodTooLong' },
  { type: 'error', inputs: [], name: 'HarvestTimePeriodTooShort' },
  { type: 'error', inputs: [], name: 'HarvestingNotAllowed' },
  { type: 'error', inputs: [], name: 'InsufficientAllowance' },
  { type: 'error', inputs: [], name: 'MinYieldAmountTooHigh' },
  { type: 'error', inputs: [], name: 'MinYieldAmountTooLow' },
  { type: 'error', inputs: [], name: 'NoYieldToClaim' },
  {
    type: 'error',
    inputs: [{ name: 'owner', internalType: 'address', type: 'address' }],
    name: 'OwnableInvalidOwner',
  },
  {
    type: 'error',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'OwnableUnauthorizedAccount',
  },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
  { type: 'error', inputs: [], name: 'TokensAreLocked' },
  { type: 'error', inputs: [], name: 'TransferLocked' },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// ErnVaultV2
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const ernVaultV2Abi = [
  { type: 'constructor', inputs: [], stateMutability: 'nonpayable' },
  {
    type: 'function',
    inputs: [],
    name: 'ACC_REWARD_PRECISION',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'ASSET_MANAGER_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'BPS_BASE',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'DECIMALS_OFFSET',
    outputs: [{ name: '', internalType: 'uint8', type: 'uint8' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'DEFAULT_ADMIN_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'GOVERNANCE_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'GUARDRAILS_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'HARVESTER_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'MAX_PROTOCOL_FEE_BPS',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'MAX_REBALANCE_COOLDOWN',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'MIN_REBALANCE_COOLDOWN',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'NATIVE_TOKEN',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'REWARD_RATE_PRECISION',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'UPGRADE_INTERFACE_VERSION',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'accruedRewards',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'allocationMargin',
    outputs: [{ name: '', internalType: 'uint16', type: 'uint16' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'owner', internalType: 'address', type: 'address' },
      { name: 'spender', internalType: 'address', type: 'address' },
    ],
    name: 'allowance',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'approve',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'router', internalType: 'address', type: 'address' }],
    name: 'approveRouter',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'asset',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'balanceOf',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'claimRewards',
    outputs: [
      { name: 'rewardAmount', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    name: 'convertToAssets',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'convertToShares',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'decimals',
    outputs: [{ name: '', internalType: 'uint8', type: 'uint8' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'assets', internalType: 'uint256', type: 'uint256' },
      { name: 'receiver', internalType: 'address', type: 'address' },
    ],
    name: 'deposit',
    outputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'assets', internalType: 'uint256', type: 'uint256' },
      {
        name: 'opts',
        internalType: 'struct IErnVaultV2.Options',
        type: 'tuple',
        components: [
          { name: 'claimRewards', internalType: 'bool', type: 'bool' },
          {
            name: 'providerRatios',
            internalType: 'uint256[]',
            type: 'uint256[]',
          },
        ],
      },
    ],
    name: 'depositWithOpts',
    outputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'account', internalType: 'address', type: 'address' }],
    name: 'earned',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'provider', internalType: 'address', type: 'address' }],
    name: 'emergencyExitProvider',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'feeRecipient',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'getApprovedRouters',
    outputs: [{ name: '', internalType: 'address[]', type: 'address[]' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'getProviders',
    outputs: [{ name: '', internalType: 'address[]', type: 'address[]' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'role', internalType: 'bytes32', type: 'bytes32' }],
    name: 'getRoleAdmin',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'governanceTimelock',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'grantRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'providers', internalType: 'address[]', type: 'address[]' },
      { name: 'minRate', internalType: 'uint256', type: 'uint256' },
      { name: 'router', internalType: 'address', type: 'address' },
      { name: 'swapData', internalType: 'bytes', type: 'bytes' },
    ],
    name: 'harvest',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'hasRole',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'asset_', internalType: 'address', type: 'address' },
      { name: 'rewardToken_', internalType: 'address', type: 'address' },
      { name: 'swapRouter_', internalType: 'address', type: 'address' },
      { name: 'providers_', internalType: 'address[]', type: 'address[]' },
      { name: 'allocations_', internalType: 'uint256[]', type: 'uint256[]' },
      { name: 'rewardDuration_', internalType: 'uint256', type: 'uint256' },
      { name: 'protocolFeeBps_', internalType: 'uint16', type: 'uint16' },
      { name: 'feeRecipient_', internalType: 'address', type: 'address' },
      { name: 'owner_', internalType: 'address', type: 'address' },
      { name: 'governanceTimelock_', internalType: 'address', type: 'address' },
      { name: 'name_', internalType: 'string', type: 'string' },
      { name: 'symbol_', internalType: 'string', type: 'string' },
    ],
    name: 'initialize',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'router', internalType: 'address', type: 'address' }],
    name: 'isApprovedRouter',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'lastRebalanceTimestamp',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'lastUpdateTime',
    outputs: [{ name: '', internalType: 'uint48', type: 'uint48' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'maxAllocationPerProvider',
    outputs: [{ name: '', internalType: 'uint16', type: 'uint16' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'maxDeposit',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'maxMint',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'owner_', internalType: 'address', type: 'address' }],
    name: 'maxRedeem',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'owner_', internalType: 'address', type: 'address' }],
    name: 'maxWithdraw',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'shares', internalType: 'uint256', type: 'uint256' },
      { name: 'receiver', internalType: 'address', type: 'address' },
    ],
    name: 'mint',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      {
        name: 'movements',
        internalType: 'struct IErnVaultV2.AssetManagerMovement[]',
        type: 'tuple[]',
        components: [
          { name: 'fromIndex', internalType: 'uint256', type: 'uint256' },
          { name: 'toIndex', internalType: 'uint256', type: 'uint256' },
          { name: 'amount', internalType: 'uint256', type: 'uint256' },
        ],
      },
    ],
    name: 'moveFunds',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'provider', internalType: 'address', type: 'address' }],
    name: 'pauseProvider',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'periodFinish',
    outputs: [{ name: '', internalType: 'uint48', type: 'uint48' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'previewDeposit',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    name: 'previewMint',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    name: 'previewRedeem',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'previewWithdraw',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'protocolFeeBps',
    outputs: [{ name: '', internalType: 'uint16', type: 'uint16' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'provider', internalType: 'address', type: 'address' }],
    name: 'providerStatus',
    outputs: [
      {
        name: '',
        internalType: 'enum IErnVaultV2.ProviderStatus',
        type: 'uint8',
      },
    ],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'proxiableUUID',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newRatios', internalType: 'uint256[]', type: 'uint256[]' },
    ],
    name: 'rebalance',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rebalanceCooldown',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'shares', internalType: 'uint256', type: 'uint256' },
      { name: 'receiver', internalType: 'address', type: 'address' },
      { name: 'owner_', internalType: 'address', type: 'address' },
    ],
    name: 'redeem',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'shares', internalType: 'uint256', type: 'uint256' },
      {
        name: 'opts',
        internalType: 'struct IErnVaultV2.Options',
        type: 'tuple',
        components: [
          { name: 'claimRewards', internalType: 'bool', type: 'bool' },
          {
            name: 'providerRatios',
            internalType: 'uint256[]',
            type: 'uint256[]',
          },
        ],
      },
    ],
    name: 'redeemWithOpts',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'callerConfirmation', internalType: 'address', type: 'address' },
    ],
    name: 'renounceRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
    ],
    name: 'rescue',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'revokeRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'router', internalType: 'address', type: 'address' }],
    name: 'revokeRouter',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rewardDuration',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rewardPerToken',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rewardPerTokenStored',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rewardRate',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'rewardToken',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'marginBps', internalType: 'uint16', type: 'uint16' }],
    name: 'setAllocationMargin',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newRecipient', internalType: 'address', type: 'address' },
    ],
    name: 'setFeeRecipient',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'maxAlloc', internalType: 'uint16', type: 'uint16' }],
    name: 'setMaxAllocationPerProvider',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'newFeeBps', internalType: 'uint16', type: 'uint16' }],
    name: 'setProtocolFeeBps',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'cooldown', internalType: 'uint256', type: 'uint256' }],
    name: 'setRebalanceCooldown',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newRatios', internalType: 'uint256[]', type: 'uint256[]' },
    ],
    name: 'setRebalanceTargets',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'newDuration', internalType: 'uint256', type: 'uint256' }],
    name: 'setRewardDuration',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'interfaceId', internalType: 'bytes4', type: 'bytes4' }],
    name: 'supportsInterface',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'symbol',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'targetAllocation',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalAssets',
    outputs: [{ name: 'total', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalSupply',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transfer',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'from', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
      { name: 'value', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'transferFrom',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'provider', internalType: 'address', type: 'address' },
      { name: 'newRatios', internalType: 'uint256[]', type: 'uint256[]' },
    ],
    name: 'unpauseProvider',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'newImplementation', internalType: 'address', type: 'address' },
      { name: 'data', internalType: 'bytes', type: 'bytes' },
    ],
    name: 'upgradeToAndCall',
    outputs: [],
    stateMutability: 'payable',
  },
  {
    type: 'function',
    inputs: [{ name: '', internalType: 'address', type: 'address' }],
    name: 'userRewardPerToken',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'assets', internalType: 'uint256', type: 'uint256' },
      { name: 'receiver', internalType: 'address', type: 'address' },
      { name: 'owner_', internalType: 'address', type: 'address' },
    ],
    name: 'withdraw',
    outputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'assets', internalType: 'uint256', type: 'uint256' },
      {
        name: 'opts',
        internalType: 'struct IErnVaultV2.Options',
        type: 'tuple',
        components: [
          { name: 'claimRewards', internalType: 'bool', type: 'bool' },
          {
            name: 'providerRatios',
            internalType: 'uint256[]',
            type: 'uint256[]',
          },
        ],
      },
    ],
    name: 'withdrawWithOpts',
    outputs: [{ name: 'shares', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'newMarginBps',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'AllocationMarginUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'owner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'spender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Approval',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'owner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'assets',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'shares',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Deposit',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'oldRecipient',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'newRecipient',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'FeeRecipientUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'fromIndex',
        internalType: 'uint256',
        type: 'uint256',
        indexed: true,
      },
      {
        name: 'toIndex',
        internalType: 'uint256',
        type: 'uint256',
        indexed: true,
      },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'FundsMoved',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'maxAllocationPerProvider',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'rebalanceCooldown',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'GuardrailsUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'totalYield',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'rewardAmount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'protocolFee',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'streamDuration',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Harvest',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'version',
        internalType: 'uint64',
        type: 'uint64',
        indexed: false,
      },
    ],
    name: 'Initialized',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'oldFeeBps',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'newFeeBps',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'ProtocolFeeUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'provider',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'amountRecovered',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'ProviderEmergencyExited',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'provider',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'ProviderPaused',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'provider',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'ProviderUnpaused',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'oldAllocations',
        internalType: 'uint256[]',
        type: 'uint256[]',
        indexed: false,
      },
      {
        name: 'newAllocations',
        internalType: 'uint256[]',
        type: 'uint256[]',
        indexed: false,
      },
    ],
    name: 'Rebalanced',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'newRewardRate',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'periodFinish',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'RewardNotified',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'RewardsClaimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'previousAdminRole',
        internalType: 'bytes32',
        type: 'bytes32',
        indexed: true,
      },
      {
        name: 'newAdminRole',
        internalType: 'bytes32',
        type: 'bytes32',
        indexed: true,
      },
    ],
    name: 'RoleAdminChanged',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RoleGranted',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RoleRevoked',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'router',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RouterApproved',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'router',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RouterRevoked',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'oldRatios',
        internalType: 'uint256[]',
        type: 'uint256[]',
        indexed: false,
      },
      {
        name: 'newRatios',
        internalType: 'uint256[]',
        type: 'uint256[]',
        indexed: false,
      },
    ],
    name: 'TargetsUpdated',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'TokenRescued',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'from', internalType: 'address', type: 'address', indexed: true },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'value',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Transfer',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'implementation',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'Upgraded',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'receiver',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'owner',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'assets',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
      {
        name: 'shares',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Withdraw',
  },
  { type: 'error', inputs: [], name: 'AccessControlBadConfirmation' },
  {
    type: 'error',
    inputs: [
      { name: 'account', internalType: 'address', type: 'address' },
      { name: 'neededRole', internalType: 'bytes32', type: 'bytes32' },
    ],
    name: 'AccessControlUnauthorizedAccount',
  },
  {
    type: 'error',
    inputs: [{ name: 'target', internalType: 'address', type: 'address' }],
    name: 'AddressEmptyCode',
  },
  { type: 'error', inputs: [], name: 'AllocationExceedsMax' },
  {
    type: 'error',
    inputs: [{ name: 'provider', internalType: 'address', type: 'address' }],
    name: 'AllocationOutsideMargin',
  },
  { type: 'error', inputs: [], name: 'AssetEqualsRewardToken' },
  { type: 'error', inputs: [], name: 'CannotExitHodlProvider' },
  { type: 'error', inputs: [], name: 'CannotPauseHodlProvider' },
  { type: 'error', inputs: [], name: 'ConservationFailed' },
  { type: 'error', inputs: [], name: 'DriftNotReduced' },
  { type: 'error', inputs: [], name: 'DuplicateProvider' },
  {
    type: 'error',
    inputs: [
      { name: 'implementation', internalType: 'address', type: 'address' },
    ],
    name: 'ERC1967InvalidImplementation',
  },
  { type: 'error', inputs: [], name: 'ERC1967NonPayable' },
  {
    type: 'error',
    inputs: [
      { name: 'spender', internalType: 'address', type: 'address' },
      { name: 'allowance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientAllowance',
  },
  {
    type: 'error',
    inputs: [
      { name: 'sender', internalType: 'address', type: 'address' },
      { name: 'balance', internalType: 'uint256', type: 'uint256' },
      { name: 'needed', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'ERC20InsufficientBalance',
  },
  {
    type: 'error',
    inputs: [{ name: 'approver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidApprover',
  },
  {
    type: 'error',
    inputs: [{ name: 'receiver', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidReceiver',
  },
  {
    type: 'error',
    inputs: [{ name: 'sender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSender',
  },
  {
    type: 'error',
    inputs: [{ name: 'spender', internalType: 'address', type: 'address' }],
    name: 'ERC20InvalidSpender',
  },
  { type: 'error', inputs: [], name: 'EmptyString' },
  { type: 'error', inputs: [], name: 'FailedCall' },
  { type: 'error', inputs: [], name: 'FeeTooHigh' },
  { type: 'error', inputs: [], name: 'HarvestSlippage' },
  { type: 'error', inputs: [], name: 'IndexOutOfBounds' },
  { type: 'error', inputs: [], name: 'InsufficientBalance' },
  { type: 'error', inputs: [], name: 'InvalidAllocations' },
  { type: 'error', inputs: [], name: 'InvalidCooldown' },
  { type: 'error', inputs: [], name: 'InvalidInitialization' },
  { type: 'error', inputs: [], name: 'InvalidInitializerArg' },
  { type: 'error', inputs: [], name: 'InvalidMargin' },
  { type: 'error', inputs: [], name: 'InvalidProvider' },
  { type: 'error', inputs: [], name: 'InvalidRewardDuration' },
  { type: 'error', inputs: [], name: 'NotHarvester' },
  { type: 'error', inputs: [], name: 'NotInitializing' },
  { type: 'error', inputs: [], name: 'NothingToRebalance' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'ProtectedToken',
  },
  { type: 'error', inputs: [], name: 'ProviderAlreadyExited' },
  { type: 'error', inputs: [], name: 'ProviderAlreadyPaused' },
  { type: 'error', inputs: [], name: 'ProviderNotPaused' },
  { type: 'error', inputs: [], name: 'RebalanceCooldown' },
  { type: 'error', inputs: [], name: 'ReentrancyGuardReentrantCall' },
  { type: 'error', inputs: [], name: 'RescueFailed' },
  { type: 'error', inputs: [], name: 'RescueToZeroAddress' },
  { type: 'error', inputs: [], name: 'RouterNotApproved' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
  { type: 'error', inputs: [], name: 'SameProvider' },
  { type: 'error', inputs: [], name: 'TransferToVault' },
  { type: 'error', inputs: [], name: 'UUPSUnauthorizedCallContext' },
  {
    type: 'error',
    inputs: [{ name: 'slot', internalType: 'bytes32', type: 'bytes32' }],
    name: 'UUPSUnsupportedProxiableUUID',
  },
  { type: 'error', inputs: [], name: 'UnauthorizedRescue' },
  { type: 'error', inputs: [], name: 'ZeroAddress' },
  { type: 'error', inputs: [], name: 'ZeroAmount' },
  { type: 'error', inputs: [], name: 'ZeroMinRate' },
  { type: 'error', inputs: [], name: 'ZeroRewardAmount' },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// HodlProvider
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const hodlProviderAbi = [
  {
    type: 'constructor',
    inputs: [
      { name: 'vault_', internalType: 'address', type: 'address' },
      { name: 'asset_', internalType: 'address', type: 'address' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'NATIVE_TOKEN',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'asset',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'distributor', internalType: 'address', type: 'address' },
      { name: 'tokens', internalType: 'address[]', type: 'address[]' },
      { name: 'amounts', internalType: 'uint256[]', type: 'uint256[]' },
      { name: 'proofs', internalType: 'bytes32[][]', type: 'bytes32[][]' },
    ],
    name: 'claimMerkl',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'deposit',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'recipient', internalType: 'address', type: 'address' }],
    name: 'harvest',
    outputs: [
      { name: 'yieldAmount', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'isHodlProvider',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'pure',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'pure',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
    ],
    name: 'rescue',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'interfaceId', internalType: 'bytes4', type: 'bytes4' }],
    name: 'supportsInterface',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalAssets',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalDeposited',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'vault',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'withdraw',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'withdrawAll',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'yieldAmount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Harvested',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'distributor',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'MerklRewardsClaimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'TokenRescued',
  },
  { type: 'error', inputs: [], name: 'ArrayLengthMismatch' },
  { type: 'error', inputs: [], name: 'AssetMismatch' },
  { type: 'error', inputs: [], name: 'NotHarvester' },
  { type: 'error', inputs: [], name: 'OnlyVault' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'ProtectedToken',
  },
  { type: 'error', inputs: [], name: 'RescueFailed' },
  { type: 'error', inputs: [], name: 'RescueToZeroAddress' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
  { type: 'error', inputs: [], name: 'UnauthorizedRescue' },
  { type: 'error', inputs: [], name: 'WithdrawExceedsDeposited' },
  { type: 'error', inputs: [], name: 'WithdrawMismatch' },
  { type: 'error', inputs: [], name: 'ZeroAddress' },
  { type: 'error', inputs: [], name: 'ZeroSharesMinted' },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// Provider
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const providerAbi = [
  {
    type: 'function',
    inputs: [],
    name: 'NATIVE_TOKEN',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'asset',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'distributor', internalType: 'address', type: 'address' },
      { name: 'tokens', internalType: 'address[]', type: 'address[]' },
      { name: 'amounts', internalType: 'uint256[]', type: 'uint256[]' },
      { name: 'proofs', internalType: 'bytes32[][]', type: 'bytes32[][]' },
    ],
    name: 'claimMerkl',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'deposit',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'recipient', internalType: 'address', type: 'address' }],
    name: 'harvest',
    outputs: [
      { name: 'yieldAmount', internalType: 'uint256', type: 'uint256' },
    ],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'name',
    outputs: [{ name: '', internalType: 'string', type: 'string' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'to', internalType: 'address', type: 'address' },
    ],
    name: 'rescue',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'interfaceId', internalType: 'bytes4', type: 'bytes4' }],
    name: 'supportsInterface',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalAssets',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'totalDeposited',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'vault',
    outputs: [{ name: '', internalType: 'address', type: 'address' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    name: 'withdraw',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'withdrawAll',
    outputs: [{ name: 'assets', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'yieldAmount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Harvested',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'distributor',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'MerklRewardsClaimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'TokenRescued',
  },
  { type: 'error', inputs: [], name: 'ArrayLengthMismatch' },
  { type: 'error', inputs: [], name: 'AssetMismatch' },
  { type: 'error', inputs: [], name: 'NotHarvester' },
  { type: 'error', inputs: [], name: 'OnlyVault' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'ProtectedToken',
  },
  { type: 'error', inputs: [], name: 'RescueFailed' },
  { type: 'error', inputs: [], name: 'RescueToZeroAddress' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
  { type: 'error', inputs: [], name: 'UnauthorizedRescue' },
  { type: 'error', inputs: [], name: 'WithdrawExceedsDeposited' },
  { type: 'error', inputs: [], name: 'WithdrawMismatch' },
  { type: 'error', inputs: [], name: 'ZeroAddress' },
  { type: 'error', inputs: [], name: 'ZeroSharesMinted' },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// RewardsDistributor
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

export const rewardsDistributorAbi = [
  {
    type: 'constructor',
    inputs: [{ name: 'admin', internalType: 'address', type: 'address' }],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'ALLOCATOR_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'DEFAULT_ADMIN_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'DISTRIBUTOR_ROLE',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      {
        name: 'items',
        internalType: 'struct RewardsDistributor.Allocation[]',
        type: 'tuple[]',
        components: [
          { name: 'user', internalType: 'address', type: 'address' },
          { name: 'amount', internalType: 'uint256', type: 'uint256' },
        ],
      },
    ],
    name: 'addAllocations',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: '', internalType: 'address', type: 'address' },
      { name: '', internalType: 'address', type: 'address' },
    ],
    name: 'allocations',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'claim',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'users', internalType: 'address[]', type: 'address[]' },
    ],
    name: 'claimFor',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'user', internalType: 'address', type: 'address' },
    ],
    name: 'claimable',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: '', internalType: 'address', type: 'address' },
      { name: '', internalType: 'address', type: 'address' },
    ],
    name: 'claimed',
    outputs: [{ name: '', internalType: 'uint256', type: 'uint256' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      { name: 'amount', internalType: 'uint256', type: 'uint256' },
    ],
    name: 'emergencyWithdraw',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'emergencyWithdrawETH',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'role', internalType: 'bytes32', type: 'bytes32' }],
    name: 'getRoleAdmin',
    outputs: [{ name: '', internalType: 'bytes32', type: 'bytes32' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'grantRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'hasRole',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'pause',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [],
    name: 'paused',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [
      { name: 'token', internalType: 'address', type: 'address' },
      {
        name: 'items',
        internalType: 'struct RewardsDistributor.Allocation[]',
        type: 'tuple[]',
        components: [
          { name: 'user', internalType: 'address', type: 'address' },
          { name: 'amount', internalType: 'uint256', type: 'uint256' },
        ],
      },
    ],
    name: 'reduceAllocations',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'callerConfirmation', internalType: 'address', type: 'address' },
    ],
    name: 'renounceRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32' },
      { name: 'account', internalType: 'address', type: 'address' },
    ],
    name: 'revokeRole',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'function',
    inputs: [{ name: 'interfaceId', internalType: 'bytes4', type: 'bytes4' }],
    name: 'supportsInterface',
    outputs: [{ name: '', internalType: 'bool', type: 'bool' }],
    stateMutability: 'view',
  },
  {
    type: 'function',
    inputs: [],
    name: 'unpause',
    outputs: [],
    stateMutability: 'nonpayable',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'AllocationAdded',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'AllocationReduced',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'user', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'Claimed',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'token',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      { name: 'to', internalType: 'address', type: 'address', indexed: true },
      {
        name: 'amount',
        internalType: 'uint256',
        type: 'uint256',
        indexed: false,
      },
    ],
    name: 'EmergencyWithdraw',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: false,
      },
    ],
    name: 'Paused',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'previousAdminRole',
        internalType: 'bytes32',
        type: 'bytes32',
        indexed: true,
      },
      {
        name: 'newAdminRole',
        internalType: 'bytes32',
        type: 'bytes32',
        indexed: true,
      },
    ],
    name: 'RoleAdminChanged',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RoleGranted',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      { name: 'role', internalType: 'bytes32', type: 'bytes32', indexed: true },
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
      {
        name: 'sender',
        internalType: 'address',
        type: 'address',
        indexed: true,
      },
    ],
    name: 'RoleRevoked',
  },
  {
    type: 'event',
    anonymous: false,
    inputs: [
      {
        name: 'account',
        internalType: 'address',
        type: 'address',
        indexed: false,
      },
    ],
    name: 'Unpaused',
  },
  { type: 'error', inputs: [], name: 'AccessControlBadConfirmation' },
  {
    type: 'error',
    inputs: [
      { name: 'account', internalType: 'address', type: 'address' },
      { name: 'neededRole', internalType: 'bytes32', type: 'bytes32' },
    ],
    name: 'AccessControlUnauthorizedAccount',
  },
  { type: 'error', inputs: [], name: 'AddressCannotBeZero' },
  { type: 'error', inputs: [], name: 'CannotReduceBelowClaimed' },
  { type: 'error', inputs: [], name: 'EnforcedPause' },
  { type: 'error', inputs: [], name: 'ExpectedPause' },
  { type: 'error', inputs: [], name: 'NothingToClaim' },
  {
    type: 'error',
    inputs: [{ name: 'token', internalType: 'address', type: 'address' }],
    name: 'SafeERC20FailedOperation',
  },
] as const

//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////
// React
//////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////////

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__
 */
export const useReadAaveV3Provider = /*#__PURE__*/ createUseReadContract({
  abi: aaveV3ProviderAbi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"NATIVE_TOKEN"`
 */
export const useReadAaveV3ProviderNativeToken =
  /*#__PURE__*/ createUseReadContract({
    abi: aaveV3ProviderAbi,
    functionName: 'NATIVE_TOKEN',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"asset"`
 */
export const useReadAaveV3ProviderAsset = /*#__PURE__*/ createUseReadContract({
  abi: aaveV3ProviderAbi,
  functionName: 'asset',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"name"`
 */
export const useReadAaveV3ProviderName = /*#__PURE__*/ createUseReadContract({
  abi: aaveV3ProviderAbi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"pool"`
 */
export const useReadAaveV3ProviderPool = /*#__PURE__*/ createUseReadContract({
  abi: aaveV3ProviderAbi,
  functionName: 'pool',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"receiptToken"`
 */
export const useReadAaveV3ProviderReceiptToken =
  /*#__PURE__*/ createUseReadContract({
    abi: aaveV3ProviderAbi,
    functionName: 'receiptToken',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"supportsInterface"`
 */
export const useReadAaveV3ProviderSupportsInterface =
  /*#__PURE__*/ createUseReadContract({
    abi: aaveV3ProviderAbi,
    functionName: 'supportsInterface',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"totalAssets"`
 */
export const useReadAaveV3ProviderTotalAssets =
  /*#__PURE__*/ createUseReadContract({
    abi: aaveV3ProviderAbi,
    functionName: 'totalAssets',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"totalDeposited"`
 */
export const useReadAaveV3ProviderTotalDeposited =
  /*#__PURE__*/ createUseReadContract({
    abi: aaveV3ProviderAbi,
    functionName: 'totalDeposited',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"vault"`
 */
export const useReadAaveV3ProviderVault = /*#__PURE__*/ createUseReadContract({
  abi: aaveV3ProviderAbi,
  functionName: 'vault',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__
 */
export const useWriteAaveV3Provider = /*#__PURE__*/ createUseWriteContract({
  abi: aaveV3ProviderAbi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useWriteAaveV3ProviderClaimMerkl =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'claimMerkl',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"claimRewards"`
 */
export const useWriteAaveV3ProviderClaimRewards =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'claimRewards',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"deposit"`
 */
export const useWriteAaveV3ProviderDeposit =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'deposit',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"harvest"`
 */
export const useWriteAaveV3ProviderHarvest =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'harvest',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"rescue"`
 */
export const useWriteAaveV3ProviderRescue =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'rescue',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"withdraw"`
 */
export const useWriteAaveV3ProviderWithdraw =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useWriteAaveV3ProviderWithdrawAll =
  /*#__PURE__*/ createUseWriteContract({
    abi: aaveV3ProviderAbi,
    functionName: 'withdrawAll',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__
 */
export const useSimulateAaveV3Provider =
  /*#__PURE__*/ createUseSimulateContract({ abi: aaveV3ProviderAbi })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useSimulateAaveV3ProviderClaimMerkl =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'claimMerkl',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"claimRewards"`
 */
export const useSimulateAaveV3ProviderClaimRewards =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'claimRewards',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"deposit"`
 */
export const useSimulateAaveV3ProviderDeposit =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'deposit',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"harvest"`
 */
export const useSimulateAaveV3ProviderHarvest =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'harvest',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"rescue"`
 */
export const useSimulateAaveV3ProviderRescue =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'rescue',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"withdraw"`
 */
export const useSimulateAaveV3ProviderWithdraw =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useSimulateAaveV3ProviderWithdrawAll =
  /*#__PURE__*/ createUseSimulateContract({
    abi: aaveV3ProviderAbi,
    functionName: 'withdrawAll',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link aaveV3ProviderAbi}__
 */
export const useWatchAaveV3ProviderEvent =
  /*#__PURE__*/ createUseWatchContractEvent({ abi: aaveV3ProviderAbi })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `eventName` set to `"AaveRewardsClaimed"`
 */
export const useWatchAaveV3ProviderAaveRewardsClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: aaveV3ProviderAbi,
    eventName: 'AaveRewardsClaimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `eventName` set to `"Harvested"`
 */
export const useWatchAaveV3ProviderHarvestedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: aaveV3ProviderAbi,
    eventName: 'Harvested',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `eventName` set to `"MerklRewardsClaimed"`
 */
export const useWatchAaveV3ProviderMerklRewardsClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: aaveV3ProviderAbi,
    eventName: 'MerklRewardsClaimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link aaveV3ProviderAbi}__ and `eventName` set to `"TokenRescued"`
 */
export const useWatchAaveV3ProviderTokenRescuedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: aaveV3ProviderAbi,
    eventName: 'TokenRescued',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__
 */
export const useReadErc20 = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"allowance"`
 */
export const useReadErc20Allowance = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'allowance',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"balanceOf"`
 */
export const useReadErc20BalanceOf = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'balanceOf',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"decimals"`
 */
export const useReadErc20Decimals = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'decimals',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"name"`
 */
export const useReadErc20Name = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"symbol"`
 */
export const useReadErc20Symbol = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'symbol',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"totalSupply"`
 */
export const useReadErc20TotalSupply = /*#__PURE__*/ createUseReadContract({
  abi: erc20Abi,
  functionName: 'totalSupply',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link erc20Abi}__
 */
export const useWriteErc20 = /*#__PURE__*/ createUseWriteContract({
  abi: erc20Abi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"approve"`
 */
export const useWriteErc20Approve = /*#__PURE__*/ createUseWriteContract({
  abi: erc20Abi,
  functionName: 'approve',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"transfer"`
 */
export const useWriteErc20Transfer = /*#__PURE__*/ createUseWriteContract({
  abi: erc20Abi,
  functionName: 'transfer',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"transferFrom"`
 */
export const useWriteErc20TransferFrom = /*#__PURE__*/ createUseWriteContract({
  abi: erc20Abi,
  functionName: 'transferFrom',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link erc20Abi}__
 */
export const useSimulateErc20 = /*#__PURE__*/ createUseSimulateContract({
  abi: erc20Abi,
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"approve"`
 */
export const useSimulateErc20Approve = /*#__PURE__*/ createUseSimulateContract({
  abi: erc20Abi,
  functionName: 'approve',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"transfer"`
 */
export const useSimulateErc20Transfer = /*#__PURE__*/ createUseSimulateContract(
  { abi: erc20Abi, functionName: 'transfer' },
)

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link erc20Abi}__ and `functionName` set to `"transferFrom"`
 */
export const useSimulateErc20TransferFrom =
  /*#__PURE__*/ createUseSimulateContract({
    abi: erc20Abi,
    functionName: 'transferFrom',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link erc20Abi}__
 */
export const useWatchErc20Event = /*#__PURE__*/ createUseWatchContractEvent({
  abi: erc20Abi,
})

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link erc20Abi}__ and `eventName` set to `"Approval"`
 */
export const useWatchErc20ApprovalEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: erc20Abi,
    eventName: 'Approval',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link erc20Abi}__ and `eventName` set to `"Transfer"`
 */
export const useWatchErc20TransferEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: erc20Abi,
    eventName: 'Transfer',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__
 */
export const useReadErn = /*#__PURE__*/ createUseReadContract({ abi: ernAbi })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"AAVE_ADDRESSES"`
 */
export const useReadErnAaveAddresses = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'AAVE_ADDRESSES',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"DEX"`
 */
export const useReadErnDex = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'DEX',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"MAX_HARVEST_FEE_BPS"`
 */
export const useReadErnMaxHarvestFeeBps = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'MAX_HARVEST_FEE_BPS',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"MAX_WITHDRAW_FEE_BPS"`
 */
export const useReadErnMaxWithdrawFeeBps = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'MAX_WITHDRAW_FEE_BPS',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"REWARD_TOKEN"`
 */
export const useReadErnRewardToken = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'REWARD_TOKEN',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"UNDERLYING"`
 */
export const useReadErnUnderlying = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'UNDERLYING',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"allowance"`
 */
export const useReadErnAllowance = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'allowance',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"applicableFee"`
 */
export const useReadErnApplicableFee = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'applicableFee',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"balanceOf"`
 */
export const useReadErnBalanceOf = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'balanceOf',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"canHarvest"`
 */
export const useReadErnCanHarvest = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'canHarvest',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"claimableYield"`
 */
export const useReadErnClaimableYield = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'claimableYield',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"cumulativeRewardPerShare"`
 */
export const useReadErnCumulativeRewardPerShare =
  /*#__PURE__*/ createUseReadContract({
    abi: ernAbi,
    functionName: 'cumulativeRewardPerShare',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"decimals"`
 */
export const useReadErnDecimals = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'decimals',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"getAavePool"`
 */
export const useReadErnGetAavePool = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'getAavePool',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"getAaveUnderlying"`
 */
export const useReadErnGetAaveUnderlying = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'getAaveUnderlying',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"hardLockPeriod"`
 */
export const useReadErnHardLockPeriod = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'hardLockPeriod',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"harvestCooldown"`
 */
export const useReadErnHarvestCooldown = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'harvestCooldown',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"harvestFee"`
 */
export const useReadErnHarvestFee = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'harvestFee',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"harvestTimePeriod"`
 */
export const useReadErnHarvestTimePeriod = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'harvestTimePeriod',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"isHardLocked"`
 */
export const useReadErnIsHardLocked = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'isHardLocked',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"isHarvester"`
 */
export const useReadErnIsHarvester = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'isHarvester',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"isLocked"`
 */
export const useReadErnIsLocked = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'isLocked',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"lastHarvest"`
 */
export const useReadErnLastHarvest = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'lastHarvest',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"lockPeriod"`
 */
export const useReadErnLockPeriod = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'lockPeriod',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"minYieldAmount"`
 */
export const useReadErnMinYieldAmount = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'minYieldAmount',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"name"`
 */
export const useReadErnName = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"owner"`
 */
export const useReadErnOwner = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'owner',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"symbol"`
 */
export const useReadErnSymbol = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'symbol',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"totalAssets"`
 */
export const useReadErnTotalAssets = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'totalAssets',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"totalSupply"`
 */
export const useReadErnTotalSupply = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'totalSupply',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"unlockTime"`
 */
export const useReadErnUnlockTime = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'unlockTime',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"users"`
 */
export const useReadErnUsers = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'users',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"withdrawFee"`
 */
export const useReadErnWithdrawFee = /*#__PURE__*/ createUseReadContract({
  abi: ernAbi,
  functionName: 'withdrawFee',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__
 */
export const useWriteErn = /*#__PURE__*/ createUseWriteContract({ abi: ernAbi })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"addHarvester"`
 */
export const useWriteErnAddHarvester = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'addHarvester',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"approve"`
 */
export const useWriteErnApprove = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'approve',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"claimYield"`
 */
export const useWriteErnClaimYield = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'claimYield',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"claimYieldOnBehalf"`
 */
export const useWriteErnClaimYieldOnBehalf =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernAbi,
    functionName: 'claimYieldOnBehalf',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"deposit"`
 */
export const useWriteErnDeposit = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'deposit',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"ensureApprovals"`
 */
export const useWriteErnEnsureApprovals = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'ensureApprovals',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"harvest"`
 */
export const useWriteErnHarvest = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'harvest',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"removeHarvester"`
 */
export const useWriteErnRemoveHarvester = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'removeHarvester',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"renounceOwnership"`
 */
export const useWriteErnRenounceOwnership =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernAbi,
    functionName: 'renounceOwnership',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setHarvestFee"`
 */
export const useWriteErnSetHarvestFee = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'setHarvestFee',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setHarvestTimePeriod"`
 */
export const useWriteErnSetHarvestTimePeriod =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernAbi,
    functionName: 'setHarvestTimePeriod',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setMinYieldAmount"`
 */
export const useWriteErnSetMinYieldAmount =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernAbi,
    functionName: 'setMinYieldAmount',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setWithdrawFee"`
 */
export const useWriteErnSetWithdrawFee = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'setWithdrawFee',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transfer"`
 */
export const useWriteErnTransfer = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'transfer',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transferFrom"`
 */
export const useWriteErnTransferFrom = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'transferFrom',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transferOwnership"`
 */
export const useWriteErnTransferOwnership =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernAbi,
    functionName: 'transferOwnership',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"withdraw"`
 */
export const useWriteErnWithdraw = /*#__PURE__*/ createUseWriteContract({
  abi: ernAbi,
  functionName: 'withdraw',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__
 */
export const useSimulateErn = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"addHarvester"`
 */
export const useSimulateErnAddHarvester =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'addHarvester',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"approve"`
 */
export const useSimulateErnApprove = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
  functionName: 'approve',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"claimYield"`
 */
export const useSimulateErnClaimYield = /*#__PURE__*/ createUseSimulateContract(
  { abi: ernAbi, functionName: 'claimYield' },
)

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"claimYieldOnBehalf"`
 */
export const useSimulateErnClaimYieldOnBehalf =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'claimYieldOnBehalf',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"deposit"`
 */
export const useSimulateErnDeposit = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
  functionName: 'deposit',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"ensureApprovals"`
 */
export const useSimulateErnEnsureApprovals =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'ensureApprovals',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"harvest"`
 */
export const useSimulateErnHarvest = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
  functionName: 'harvest',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"removeHarvester"`
 */
export const useSimulateErnRemoveHarvester =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'removeHarvester',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"renounceOwnership"`
 */
export const useSimulateErnRenounceOwnership =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'renounceOwnership',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setHarvestFee"`
 */
export const useSimulateErnSetHarvestFee =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'setHarvestFee',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setHarvestTimePeriod"`
 */
export const useSimulateErnSetHarvestTimePeriod =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'setHarvestTimePeriod',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setMinYieldAmount"`
 */
export const useSimulateErnSetMinYieldAmount =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'setMinYieldAmount',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"setWithdrawFee"`
 */
export const useSimulateErnSetWithdrawFee =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'setWithdrawFee',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transfer"`
 */
export const useSimulateErnTransfer = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
  functionName: 'transfer',
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transferFrom"`
 */
export const useSimulateErnTransferFrom =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'transferFrom',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"transferOwnership"`
 */
export const useSimulateErnTransferOwnership =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernAbi,
    functionName: 'transferOwnership',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernAbi}__ and `functionName` set to `"withdraw"`
 */
export const useSimulateErnWithdraw = /*#__PURE__*/ createUseSimulateContract({
  abi: ernAbi,
  functionName: 'withdraw',
})

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__
 */
export const useWatchErnEvent = /*#__PURE__*/ createUseWatchContractEvent({
  abi: ernAbi,
})

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"Approval"`
 */
export const useWatchErnApprovalEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'Approval',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"Deposit"`
 */
export const useWatchErnDepositEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'Deposit',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"FeeUpdated"`
 */
export const useWatchErnFeeUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'FeeUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"Harvest"`
 */
export const useWatchErnHarvestEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'Harvest',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"HarvestTimePeriodUpdated"`
 */
export const useWatchErnHarvestTimePeriodUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'HarvestTimePeriodUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"HarvesterUpdated"`
 */
export const useWatchErnHarvesterUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'HarvesterUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"MinYieldAmountUpdated"`
 */
export const useWatchErnMinYieldAmountUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'MinYieldAmountUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"OwnershipTransferred"`
 */
export const useWatchErnOwnershipTransferredEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'OwnershipTransferred',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"Transfer"`
 */
export const useWatchErnTransferEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'Transfer',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"Withdraw"`
 */
export const useWatchErnWithdrawEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'Withdraw',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernAbi}__ and `eventName` set to `"YieldClaimed"`
 */
export const useWatchErnYieldClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernAbi,
    eventName: 'YieldClaimed',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__
 */
export const useReadErnVaultV2 = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"ACC_REWARD_PRECISION"`
 */
export const useReadErnVaultV2AccRewardPrecision =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'ACC_REWARD_PRECISION',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"ASSET_MANAGER_ROLE"`
 */
export const useReadErnVaultV2AssetManagerRole =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'ASSET_MANAGER_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"BPS_BASE"`
 */
export const useReadErnVaultV2BpsBase = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'BPS_BASE',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"DECIMALS_OFFSET"`
 */
export const useReadErnVaultV2DecimalsOffset =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'DECIMALS_OFFSET',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"DEFAULT_ADMIN_ROLE"`
 */
export const useReadErnVaultV2DefaultAdminRole =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'DEFAULT_ADMIN_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"GOVERNANCE_ROLE"`
 */
export const useReadErnVaultV2GovernanceRole =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'GOVERNANCE_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"GUARDRAILS_ROLE"`
 */
export const useReadErnVaultV2GuardrailsRole =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'GUARDRAILS_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"HARVESTER_ROLE"`
 */
export const useReadErnVaultV2HarvesterRole =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'HARVESTER_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"MAX_PROTOCOL_FEE_BPS"`
 */
export const useReadErnVaultV2MaxProtocolFeeBps =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'MAX_PROTOCOL_FEE_BPS',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"MAX_REBALANCE_COOLDOWN"`
 */
export const useReadErnVaultV2MaxRebalanceCooldown =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'MAX_REBALANCE_COOLDOWN',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"MIN_REBALANCE_COOLDOWN"`
 */
export const useReadErnVaultV2MinRebalanceCooldown =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'MIN_REBALANCE_COOLDOWN',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"NATIVE_TOKEN"`
 */
export const useReadErnVaultV2NativeToken = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'NATIVE_TOKEN' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"REWARD_RATE_PRECISION"`
 */
export const useReadErnVaultV2RewardRatePrecision =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'REWARD_RATE_PRECISION',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"UPGRADE_INTERFACE_VERSION"`
 */
export const useReadErnVaultV2UpgradeInterfaceVersion =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'UPGRADE_INTERFACE_VERSION',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"accruedRewards"`
 */
export const useReadErnVaultV2AccruedRewards =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'accruedRewards',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"allocationMargin"`
 */
export const useReadErnVaultV2AllocationMargin =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'allocationMargin',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"allowance"`
 */
export const useReadErnVaultV2Allowance = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'allowance',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"asset"`
 */
export const useReadErnVaultV2Asset = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'asset',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"balanceOf"`
 */
export const useReadErnVaultV2BalanceOf = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'balanceOf',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"convertToAssets"`
 */
export const useReadErnVaultV2ConvertToAssets =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'convertToAssets',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"convertToShares"`
 */
export const useReadErnVaultV2ConvertToShares =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'convertToShares',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"decimals"`
 */
export const useReadErnVaultV2Decimals = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'decimals',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"earned"`
 */
export const useReadErnVaultV2Earned = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'earned',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"feeRecipient"`
 */
export const useReadErnVaultV2FeeRecipient =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'feeRecipient',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"getApprovedRouters"`
 */
export const useReadErnVaultV2GetApprovedRouters =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'getApprovedRouters',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"getProviders"`
 */
export const useReadErnVaultV2GetProviders =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'getProviders',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"getRoleAdmin"`
 */
export const useReadErnVaultV2GetRoleAdmin =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'getRoleAdmin',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"governanceTimelock"`
 */
export const useReadErnVaultV2GovernanceTimelock =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'governanceTimelock',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"hasRole"`
 */
export const useReadErnVaultV2HasRole = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'hasRole',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"isApprovedRouter"`
 */
export const useReadErnVaultV2IsApprovedRouter =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'isApprovedRouter',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"lastRebalanceTimestamp"`
 */
export const useReadErnVaultV2LastRebalanceTimestamp =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'lastRebalanceTimestamp',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"lastUpdateTime"`
 */
export const useReadErnVaultV2LastUpdateTime =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'lastUpdateTime',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"maxAllocationPerProvider"`
 */
export const useReadErnVaultV2MaxAllocationPerProvider =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'maxAllocationPerProvider',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"maxDeposit"`
 */
export const useReadErnVaultV2MaxDeposit = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'maxDeposit',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"maxMint"`
 */
export const useReadErnVaultV2MaxMint = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'maxMint',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"maxRedeem"`
 */
export const useReadErnVaultV2MaxRedeem = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'maxRedeem',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"maxWithdraw"`
 */
export const useReadErnVaultV2MaxWithdraw = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'maxWithdraw' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"name"`
 */
export const useReadErnVaultV2Name = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"periodFinish"`
 */
export const useReadErnVaultV2PeriodFinish =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'periodFinish',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"previewDeposit"`
 */
export const useReadErnVaultV2PreviewDeposit =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'previewDeposit',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"previewMint"`
 */
export const useReadErnVaultV2PreviewMint = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'previewMint' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"previewRedeem"`
 */
export const useReadErnVaultV2PreviewRedeem =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'previewRedeem',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"previewWithdraw"`
 */
export const useReadErnVaultV2PreviewWithdraw =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'previewWithdraw',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"protocolFeeBps"`
 */
export const useReadErnVaultV2ProtocolFeeBps =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'protocolFeeBps',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"providerStatus"`
 */
export const useReadErnVaultV2ProviderStatus =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'providerStatus',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"proxiableUUID"`
 */
export const useReadErnVaultV2ProxiableUuid =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'proxiableUUID',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rebalanceCooldown"`
 */
export const useReadErnVaultV2RebalanceCooldown =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'rebalanceCooldown',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rewardDuration"`
 */
export const useReadErnVaultV2RewardDuration =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'rewardDuration',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rewardPerToken"`
 */
export const useReadErnVaultV2RewardPerToken =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'rewardPerToken',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rewardPerTokenStored"`
 */
export const useReadErnVaultV2RewardPerTokenStored =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'rewardPerTokenStored',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rewardRate"`
 */
export const useReadErnVaultV2RewardRate = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'rewardRate',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rewardToken"`
 */
export const useReadErnVaultV2RewardToken = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'rewardToken' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"supportsInterface"`
 */
export const useReadErnVaultV2SupportsInterface =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'supportsInterface',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"symbol"`
 */
export const useReadErnVaultV2Symbol = /*#__PURE__*/ createUseReadContract({
  abi: ernVaultV2Abi,
  functionName: 'symbol',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"targetAllocation"`
 */
export const useReadErnVaultV2TargetAllocation =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'targetAllocation',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"totalAssets"`
 */
export const useReadErnVaultV2TotalAssets = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'totalAssets' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"totalSupply"`
 */
export const useReadErnVaultV2TotalSupply = /*#__PURE__*/ createUseReadContract(
  { abi: ernVaultV2Abi, functionName: 'totalSupply' },
)

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"userRewardPerToken"`
 */
export const useReadErnVaultV2UserRewardPerToken =
  /*#__PURE__*/ createUseReadContract({
    abi: ernVaultV2Abi,
    functionName: 'userRewardPerToken',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__
 */
export const useWriteErnVaultV2 = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"approve"`
 */
export const useWriteErnVaultV2Approve = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'approve',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"approveRouter"`
 */
export const useWriteErnVaultV2ApproveRouter =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'approveRouter',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"claimRewards"`
 */
export const useWriteErnVaultV2ClaimRewards =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'claimRewards',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"deposit"`
 */
export const useWriteErnVaultV2Deposit = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'deposit',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"depositWithOpts"`
 */
export const useWriteErnVaultV2DepositWithOpts =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'depositWithOpts',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"emergencyExitProvider"`
 */
export const useWriteErnVaultV2EmergencyExitProvider =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'emergencyExitProvider',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"grantRole"`
 */
export const useWriteErnVaultV2GrantRole = /*#__PURE__*/ createUseWriteContract(
  { abi: ernVaultV2Abi, functionName: 'grantRole' },
)

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"harvest"`
 */
export const useWriteErnVaultV2Harvest = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'harvest',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"initialize"`
 */
export const useWriteErnVaultV2Initialize =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'initialize',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"mint"`
 */
export const useWriteErnVaultV2Mint = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'mint',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"moveFunds"`
 */
export const useWriteErnVaultV2MoveFunds = /*#__PURE__*/ createUseWriteContract(
  { abi: ernVaultV2Abi, functionName: 'moveFunds' },
)

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"pauseProvider"`
 */
export const useWriteErnVaultV2PauseProvider =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'pauseProvider',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rebalance"`
 */
export const useWriteErnVaultV2Rebalance = /*#__PURE__*/ createUseWriteContract(
  { abi: ernVaultV2Abi, functionName: 'rebalance' },
)

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"redeem"`
 */
export const useWriteErnVaultV2Redeem = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'redeem',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"redeemWithOpts"`
 */
export const useWriteErnVaultV2RedeemWithOpts =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'redeemWithOpts',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"renounceRole"`
 */
export const useWriteErnVaultV2RenounceRole =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'renounceRole',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rescue"`
 */
export const useWriteErnVaultV2Rescue = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'rescue',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"revokeRole"`
 */
export const useWriteErnVaultV2RevokeRole =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'revokeRole',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"revokeRouter"`
 */
export const useWriteErnVaultV2RevokeRouter =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'revokeRouter',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setAllocationMargin"`
 */
export const useWriteErnVaultV2SetAllocationMargin =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setAllocationMargin',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setFeeRecipient"`
 */
export const useWriteErnVaultV2SetFeeRecipient =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setFeeRecipient',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setMaxAllocationPerProvider"`
 */
export const useWriteErnVaultV2SetMaxAllocationPerProvider =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setMaxAllocationPerProvider',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setProtocolFeeBps"`
 */
export const useWriteErnVaultV2SetProtocolFeeBps =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setProtocolFeeBps',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRebalanceCooldown"`
 */
export const useWriteErnVaultV2SetRebalanceCooldown =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setRebalanceCooldown',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRebalanceTargets"`
 */
export const useWriteErnVaultV2SetRebalanceTargets =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setRebalanceTargets',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRewardDuration"`
 */
export const useWriteErnVaultV2SetRewardDuration =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'setRewardDuration',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"transfer"`
 */
export const useWriteErnVaultV2Transfer = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'transfer',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"transferFrom"`
 */
export const useWriteErnVaultV2TransferFrom =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'transferFrom',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"unpauseProvider"`
 */
export const useWriteErnVaultV2UnpauseProvider =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'unpauseProvider',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"upgradeToAndCall"`
 */
export const useWriteErnVaultV2UpgradeToAndCall =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'upgradeToAndCall',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"withdraw"`
 */
export const useWriteErnVaultV2Withdraw = /*#__PURE__*/ createUseWriteContract({
  abi: ernVaultV2Abi,
  functionName: 'withdraw',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"withdrawWithOpts"`
 */
export const useWriteErnVaultV2WithdrawWithOpts =
  /*#__PURE__*/ createUseWriteContract({
    abi: ernVaultV2Abi,
    functionName: 'withdrawWithOpts',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__
 */
export const useSimulateErnVaultV2 = /*#__PURE__*/ createUseSimulateContract({
  abi: ernVaultV2Abi,
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"approve"`
 */
export const useSimulateErnVaultV2Approve =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'approve',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"approveRouter"`
 */
export const useSimulateErnVaultV2ApproveRouter =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'approveRouter',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"claimRewards"`
 */
export const useSimulateErnVaultV2ClaimRewards =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'claimRewards',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"deposit"`
 */
export const useSimulateErnVaultV2Deposit =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'deposit',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"depositWithOpts"`
 */
export const useSimulateErnVaultV2DepositWithOpts =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'depositWithOpts',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"emergencyExitProvider"`
 */
export const useSimulateErnVaultV2EmergencyExitProvider =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'emergencyExitProvider',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"grantRole"`
 */
export const useSimulateErnVaultV2GrantRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'grantRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"harvest"`
 */
export const useSimulateErnVaultV2Harvest =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'harvest',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"initialize"`
 */
export const useSimulateErnVaultV2Initialize =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'initialize',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"mint"`
 */
export const useSimulateErnVaultV2Mint =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'mint',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"moveFunds"`
 */
export const useSimulateErnVaultV2MoveFunds =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'moveFunds',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"pauseProvider"`
 */
export const useSimulateErnVaultV2PauseProvider =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'pauseProvider',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rebalance"`
 */
export const useSimulateErnVaultV2Rebalance =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'rebalance',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"redeem"`
 */
export const useSimulateErnVaultV2Redeem =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'redeem',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"redeemWithOpts"`
 */
export const useSimulateErnVaultV2RedeemWithOpts =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'redeemWithOpts',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"renounceRole"`
 */
export const useSimulateErnVaultV2RenounceRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'renounceRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"rescue"`
 */
export const useSimulateErnVaultV2Rescue =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'rescue',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"revokeRole"`
 */
export const useSimulateErnVaultV2RevokeRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'revokeRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"revokeRouter"`
 */
export const useSimulateErnVaultV2RevokeRouter =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'revokeRouter',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setAllocationMargin"`
 */
export const useSimulateErnVaultV2SetAllocationMargin =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setAllocationMargin',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setFeeRecipient"`
 */
export const useSimulateErnVaultV2SetFeeRecipient =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setFeeRecipient',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setMaxAllocationPerProvider"`
 */
export const useSimulateErnVaultV2SetMaxAllocationPerProvider =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setMaxAllocationPerProvider',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setProtocolFeeBps"`
 */
export const useSimulateErnVaultV2SetProtocolFeeBps =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setProtocolFeeBps',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRebalanceCooldown"`
 */
export const useSimulateErnVaultV2SetRebalanceCooldown =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setRebalanceCooldown',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRebalanceTargets"`
 */
export const useSimulateErnVaultV2SetRebalanceTargets =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setRebalanceTargets',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"setRewardDuration"`
 */
export const useSimulateErnVaultV2SetRewardDuration =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'setRewardDuration',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"transfer"`
 */
export const useSimulateErnVaultV2Transfer =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'transfer',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"transferFrom"`
 */
export const useSimulateErnVaultV2TransferFrom =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'transferFrom',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"unpauseProvider"`
 */
export const useSimulateErnVaultV2UnpauseProvider =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'unpauseProvider',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"upgradeToAndCall"`
 */
export const useSimulateErnVaultV2UpgradeToAndCall =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'upgradeToAndCall',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"withdraw"`
 */
export const useSimulateErnVaultV2Withdraw =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link ernVaultV2Abi}__ and `functionName` set to `"withdrawWithOpts"`
 */
export const useSimulateErnVaultV2WithdrawWithOpts =
  /*#__PURE__*/ createUseSimulateContract({
    abi: ernVaultV2Abi,
    functionName: 'withdrawWithOpts',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__
 */
export const useWatchErnVaultV2Event =
  /*#__PURE__*/ createUseWatchContractEvent({ abi: ernVaultV2Abi })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"AllocationMarginUpdated"`
 */
export const useWatchErnVaultV2AllocationMarginUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'AllocationMarginUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Approval"`
 */
export const useWatchErnVaultV2ApprovalEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Approval',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Deposit"`
 */
export const useWatchErnVaultV2DepositEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Deposit',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"FeeRecipientUpdated"`
 */
export const useWatchErnVaultV2FeeRecipientUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'FeeRecipientUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"FundsMoved"`
 */
export const useWatchErnVaultV2FundsMovedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'FundsMoved',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"GuardrailsUpdated"`
 */
export const useWatchErnVaultV2GuardrailsUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'GuardrailsUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Harvest"`
 */
export const useWatchErnVaultV2HarvestEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Harvest',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Initialized"`
 */
export const useWatchErnVaultV2InitializedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Initialized',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"ProtocolFeeUpdated"`
 */
export const useWatchErnVaultV2ProtocolFeeUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'ProtocolFeeUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"ProviderEmergencyExited"`
 */
export const useWatchErnVaultV2ProviderEmergencyExitedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'ProviderEmergencyExited',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"ProviderPaused"`
 */
export const useWatchErnVaultV2ProviderPausedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'ProviderPaused',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"ProviderUnpaused"`
 */
export const useWatchErnVaultV2ProviderUnpausedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'ProviderUnpaused',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Rebalanced"`
 */
export const useWatchErnVaultV2RebalancedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Rebalanced',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RewardNotified"`
 */
export const useWatchErnVaultV2RewardNotifiedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RewardNotified',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RewardsClaimed"`
 */
export const useWatchErnVaultV2RewardsClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RewardsClaimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RoleAdminChanged"`
 */
export const useWatchErnVaultV2RoleAdminChangedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RoleAdminChanged',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RoleGranted"`
 */
export const useWatchErnVaultV2RoleGrantedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RoleGranted',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RoleRevoked"`
 */
export const useWatchErnVaultV2RoleRevokedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RoleRevoked',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RouterApproved"`
 */
export const useWatchErnVaultV2RouterApprovedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RouterApproved',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"RouterRevoked"`
 */
export const useWatchErnVaultV2RouterRevokedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'RouterRevoked',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"TargetsUpdated"`
 */
export const useWatchErnVaultV2TargetsUpdatedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'TargetsUpdated',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"TokenRescued"`
 */
export const useWatchErnVaultV2TokenRescuedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'TokenRescued',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Transfer"`
 */
export const useWatchErnVaultV2TransferEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Transfer',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Upgraded"`
 */
export const useWatchErnVaultV2UpgradedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Upgraded',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link ernVaultV2Abi}__ and `eventName` set to `"Withdraw"`
 */
export const useWatchErnVaultV2WithdrawEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: ernVaultV2Abi,
    eventName: 'Withdraw',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__
 */
export const useReadHodlProvider = /*#__PURE__*/ createUseReadContract({
  abi: hodlProviderAbi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"NATIVE_TOKEN"`
 */
export const useReadHodlProviderNativeToken =
  /*#__PURE__*/ createUseReadContract({
    abi: hodlProviderAbi,
    functionName: 'NATIVE_TOKEN',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"asset"`
 */
export const useReadHodlProviderAsset = /*#__PURE__*/ createUseReadContract({
  abi: hodlProviderAbi,
  functionName: 'asset',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"isHodlProvider"`
 */
export const useReadHodlProviderIsHodlProvider =
  /*#__PURE__*/ createUseReadContract({
    abi: hodlProviderAbi,
    functionName: 'isHodlProvider',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"name"`
 */
export const useReadHodlProviderName = /*#__PURE__*/ createUseReadContract({
  abi: hodlProviderAbi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"supportsInterface"`
 */
export const useReadHodlProviderSupportsInterface =
  /*#__PURE__*/ createUseReadContract({
    abi: hodlProviderAbi,
    functionName: 'supportsInterface',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"totalAssets"`
 */
export const useReadHodlProviderTotalAssets =
  /*#__PURE__*/ createUseReadContract({
    abi: hodlProviderAbi,
    functionName: 'totalAssets',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"totalDeposited"`
 */
export const useReadHodlProviderTotalDeposited =
  /*#__PURE__*/ createUseReadContract({
    abi: hodlProviderAbi,
    functionName: 'totalDeposited',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"vault"`
 */
export const useReadHodlProviderVault = /*#__PURE__*/ createUseReadContract({
  abi: hodlProviderAbi,
  functionName: 'vault',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__
 */
export const useWriteHodlProvider = /*#__PURE__*/ createUseWriteContract({
  abi: hodlProviderAbi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useWriteHodlProviderClaimMerkl =
  /*#__PURE__*/ createUseWriteContract({
    abi: hodlProviderAbi,
    functionName: 'claimMerkl',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"deposit"`
 */
export const useWriteHodlProviderDeposit = /*#__PURE__*/ createUseWriteContract(
  { abi: hodlProviderAbi, functionName: 'deposit' },
)

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"harvest"`
 */
export const useWriteHodlProviderHarvest = /*#__PURE__*/ createUseWriteContract(
  { abi: hodlProviderAbi, functionName: 'harvest' },
)

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"rescue"`
 */
export const useWriteHodlProviderRescue = /*#__PURE__*/ createUseWriteContract({
  abi: hodlProviderAbi,
  functionName: 'rescue',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"withdraw"`
 */
export const useWriteHodlProviderWithdraw =
  /*#__PURE__*/ createUseWriteContract({
    abi: hodlProviderAbi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useWriteHodlProviderWithdrawAll =
  /*#__PURE__*/ createUseWriteContract({
    abi: hodlProviderAbi,
    functionName: 'withdrawAll',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__
 */
export const useSimulateHodlProvider = /*#__PURE__*/ createUseSimulateContract({
  abi: hodlProviderAbi,
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useSimulateHodlProviderClaimMerkl =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'claimMerkl',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"deposit"`
 */
export const useSimulateHodlProviderDeposit =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'deposit',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"harvest"`
 */
export const useSimulateHodlProviderHarvest =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'harvest',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"rescue"`
 */
export const useSimulateHodlProviderRescue =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'rescue',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"withdraw"`
 */
export const useSimulateHodlProviderWithdraw =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link hodlProviderAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useSimulateHodlProviderWithdrawAll =
  /*#__PURE__*/ createUseSimulateContract({
    abi: hodlProviderAbi,
    functionName: 'withdrawAll',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link hodlProviderAbi}__
 */
export const useWatchHodlProviderEvent =
  /*#__PURE__*/ createUseWatchContractEvent({ abi: hodlProviderAbi })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link hodlProviderAbi}__ and `eventName` set to `"Harvested"`
 */
export const useWatchHodlProviderHarvestedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: hodlProviderAbi,
    eventName: 'Harvested',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link hodlProviderAbi}__ and `eventName` set to `"MerklRewardsClaimed"`
 */
export const useWatchHodlProviderMerklRewardsClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: hodlProviderAbi,
    eventName: 'MerklRewardsClaimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link hodlProviderAbi}__ and `eventName` set to `"TokenRescued"`
 */
export const useWatchHodlProviderTokenRescuedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: hodlProviderAbi,
    eventName: 'TokenRescued',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__
 */
export const useReadProvider = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"NATIVE_TOKEN"`
 */
export const useReadProviderNativeToken = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
  functionName: 'NATIVE_TOKEN',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"asset"`
 */
export const useReadProviderAsset = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
  functionName: 'asset',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"name"`
 */
export const useReadProviderName = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
  functionName: 'name',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"supportsInterface"`
 */
export const useReadProviderSupportsInterface =
  /*#__PURE__*/ createUseReadContract({
    abi: providerAbi,
    functionName: 'supportsInterface',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"totalAssets"`
 */
export const useReadProviderTotalAssets = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
  functionName: 'totalAssets',
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"totalDeposited"`
 */
export const useReadProviderTotalDeposited =
  /*#__PURE__*/ createUseReadContract({
    abi: providerAbi,
    functionName: 'totalDeposited',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"vault"`
 */
export const useReadProviderVault = /*#__PURE__*/ createUseReadContract({
  abi: providerAbi,
  functionName: 'vault',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__
 */
export const useWriteProvider = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useWriteProviderClaimMerkl = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
  functionName: 'claimMerkl',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"deposit"`
 */
export const useWriteProviderDeposit = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
  functionName: 'deposit',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"harvest"`
 */
export const useWriteProviderHarvest = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
  functionName: 'harvest',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"rescue"`
 */
export const useWriteProviderRescue = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
  functionName: 'rescue',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"withdraw"`
 */
export const useWriteProviderWithdraw = /*#__PURE__*/ createUseWriteContract({
  abi: providerAbi,
  functionName: 'withdraw',
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useWriteProviderWithdrawAll = /*#__PURE__*/ createUseWriteContract(
  { abi: providerAbi, functionName: 'withdrawAll' },
)

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__
 */
export const useSimulateProvider = /*#__PURE__*/ createUseSimulateContract({
  abi: providerAbi,
})

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"claimMerkl"`
 */
export const useSimulateProviderClaimMerkl =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'claimMerkl',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"deposit"`
 */
export const useSimulateProviderDeposit =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'deposit',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"harvest"`
 */
export const useSimulateProviderHarvest =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'harvest',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"rescue"`
 */
export const useSimulateProviderRescue =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'rescue',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"withdraw"`
 */
export const useSimulateProviderWithdraw =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'withdraw',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link providerAbi}__ and `functionName` set to `"withdrawAll"`
 */
export const useSimulateProviderWithdrawAll =
  /*#__PURE__*/ createUseSimulateContract({
    abi: providerAbi,
    functionName: 'withdrawAll',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link providerAbi}__
 */
export const useWatchProviderEvent = /*#__PURE__*/ createUseWatchContractEvent({
  abi: providerAbi,
})

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link providerAbi}__ and `eventName` set to `"Harvested"`
 */
export const useWatchProviderHarvestedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: providerAbi,
    eventName: 'Harvested',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link providerAbi}__ and `eventName` set to `"MerklRewardsClaimed"`
 */
export const useWatchProviderMerklRewardsClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: providerAbi,
    eventName: 'MerklRewardsClaimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link providerAbi}__ and `eventName` set to `"TokenRescued"`
 */
export const useWatchProviderTokenRescuedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: providerAbi,
    eventName: 'TokenRescued',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__
 */
export const useReadRewardsDistributor = /*#__PURE__*/ createUseReadContract({
  abi: rewardsDistributorAbi,
})

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"ALLOCATOR_ROLE"`
 */
export const useReadRewardsDistributorAllocatorRole =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'ALLOCATOR_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"DEFAULT_ADMIN_ROLE"`
 */
export const useReadRewardsDistributorDefaultAdminRole =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'DEFAULT_ADMIN_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"DISTRIBUTOR_ROLE"`
 */
export const useReadRewardsDistributorDistributorRole =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'DISTRIBUTOR_ROLE',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"allocations"`
 */
export const useReadRewardsDistributorAllocations =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'allocations',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claimable"`
 */
export const useReadRewardsDistributorClaimable =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'claimable',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claimed"`
 */
export const useReadRewardsDistributorClaimed =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'claimed',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"getRoleAdmin"`
 */
export const useReadRewardsDistributorGetRoleAdmin =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'getRoleAdmin',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"hasRole"`
 */
export const useReadRewardsDistributorHasRole =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'hasRole',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"paused"`
 */
export const useReadRewardsDistributorPaused =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'paused',
  })

/**
 * Wraps __{@link useReadContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"supportsInterface"`
 */
export const useReadRewardsDistributorSupportsInterface =
  /*#__PURE__*/ createUseReadContract({
    abi: rewardsDistributorAbi,
    functionName: 'supportsInterface',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__
 */
export const useWriteRewardsDistributor = /*#__PURE__*/ createUseWriteContract({
  abi: rewardsDistributorAbi,
})

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"addAllocations"`
 */
export const useWriteRewardsDistributorAddAllocations =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'addAllocations',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claim"`
 */
export const useWriteRewardsDistributorClaim =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'claim',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claimFor"`
 */
export const useWriteRewardsDistributorClaimFor =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'claimFor',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"emergencyWithdraw"`
 */
export const useWriteRewardsDistributorEmergencyWithdraw =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'emergencyWithdraw',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"emergencyWithdrawETH"`
 */
export const useWriteRewardsDistributorEmergencyWithdrawEth =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'emergencyWithdrawETH',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"grantRole"`
 */
export const useWriteRewardsDistributorGrantRole =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'grantRole',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"pause"`
 */
export const useWriteRewardsDistributorPause =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'pause',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"reduceAllocations"`
 */
export const useWriteRewardsDistributorReduceAllocations =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'reduceAllocations',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"renounceRole"`
 */
export const useWriteRewardsDistributorRenounceRole =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'renounceRole',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"revokeRole"`
 */
export const useWriteRewardsDistributorRevokeRole =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'revokeRole',
  })

/**
 * Wraps __{@link useWriteContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"unpause"`
 */
export const useWriteRewardsDistributorUnpause =
  /*#__PURE__*/ createUseWriteContract({
    abi: rewardsDistributorAbi,
    functionName: 'unpause',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__
 */
export const useSimulateRewardsDistributor =
  /*#__PURE__*/ createUseSimulateContract({ abi: rewardsDistributorAbi })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"addAllocations"`
 */
export const useSimulateRewardsDistributorAddAllocations =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'addAllocations',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claim"`
 */
export const useSimulateRewardsDistributorClaim =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'claim',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"claimFor"`
 */
export const useSimulateRewardsDistributorClaimFor =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'claimFor',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"emergencyWithdraw"`
 */
export const useSimulateRewardsDistributorEmergencyWithdraw =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'emergencyWithdraw',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"emergencyWithdrawETH"`
 */
export const useSimulateRewardsDistributorEmergencyWithdrawEth =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'emergencyWithdrawETH',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"grantRole"`
 */
export const useSimulateRewardsDistributorGrantRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'grantRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"pause"`
 */
export const useSimulateRewardsDistributorPause =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'pause',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"reduceAllocations"`
 */
export const useSimulateRewardsDistributorReduceAllocations =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'reduceAllocations',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"renounceRole"`
 */
export const useSimulateRewardsDistributorRenounceRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'renounceRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"revokeRole"`
 */
export const useSimulateRewardsDistributorRevokeRole =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'revokeRole',
  })

/**
 * Wraps __{@link useSimulateContract}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `functionName` set to `"unpause"`
 */
export const useSimulateRewardsDistributorUnpause =
  /*#__PURE__*/ createUseSimulateContract({
    abi: rewardsDistributorAbi,
    functionName: 'unpause',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__
 */
export const useWatchRewardsDistributorEvent =
  /*#__PURE__*/ createUseWatchContractEvent({ abi: rewardsDistributorAbi })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"AllocationAdded"`
 */
export const useWatchRewardsDistributorAllocationAddedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'AllocationAdded',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"AllocationReduced"`
 */
export const useWatchRewardsDistributorAllocationReducedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'AllocationReduced',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"Claimed"`
 */
export const useWatchRewardsDistributorClaimedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'Claimed',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"EmergencyWithdraw"`
 */
export const useWatchRewardsDistributorEmergencyWithdrawEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'EmergencyWithdraw',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"Paused"`
 */
export const useWatchRewardsDistributorPausedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'Paused',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"RoleAdminChanged"`
 */
export const useWatchRewardsDistributorRoleAdminChangedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'RoleAdminChanged',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"RoleGranted"`
 */
export const useWatchRewardsDistributorRoleGrantedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'RoleGranted',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"RoleRevoked"`
 */
export const useWatchRewardsDistributorRoleRevokedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'RoleRevoked',
  })

/**
 * Wraps __{@link useWatchContractEvent}__ with `abi` set to __{@link rewardsDistributorAbi}__ and `eventName` set to `"Unpaused"`
 */
export const useWatchRewardsDistributorUnpausedEvent =
  /*#__PURE__*/ createUseWatchContractEvent({
    abi: rewardsDistributorAbi,
    eventName: 'Unpaused',
  })
