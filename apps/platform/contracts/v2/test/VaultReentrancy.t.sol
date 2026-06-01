// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {TimelockController} from "@openzeppelin/contracts/governance/TimelockController.sol";

import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {ErnVaultV2} from "../src/ErnVaultV2.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockProvider} from "./mocks/MockProvider.sol";
import {MockSwapRouter} from "./mocks/MockSwapRouter.sol";

interface IRewardTransferReceiver {
    function onRewardTransfer(address from, uint256 amount) external;
}

contract ReentrantRewardToken is ERC20 {
    uint8 private immutable _tokenDecimals;

    constructor() ERC20("Reentrant Wrapped BTC", "rWBTC") {
        _tokenDecimals = 8;
    }

    function decimals() public view override returns (uint8) {
        return _tokenDecimals;
    }

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    function transfer(address to, uint256 amount) public override returns (bool) {
        bool success = super.transfer(to, amount);
        if (to.code.length > 0) {
            IRewardTransferReceiver(to).onRewardTransfer(msg.sender, amount);
        }
        return success;
    }
}

contract ReentrancyActor is IRewardTransferReceiver {
    enum Attack {
        None,
        Deposit,
        Withdraw,
        Redeem,
        Claim
    }

    ErnVaultV2 public immutable vault;
    MockERC20 public immutable asset;
    ReentrantRewardToken public immutable reward;

    Attack public attack;
    uint256 public attackAmount;
    uint256 public callbackEarned;
    uint256 public callbackCount;

    constructor(ErnVaultV2 vault_, MockERC20 asset_, ReentrantRewardToken reward_) {
        vault = vault_;
        asset = asset_;
        reward = reward_;
        asset_.approve(address(vault_), type(uint256).max);
    }

    function setAttack(Attack nextAttack, uint256 nextAttackAmount) external {
        attack = nextAttack;
        attackAmount = nextAttackAmount;
    }

    function deposit(uint256 assets) external returns (uint256 shares) {
        shares = vault.deposit(assets, address(this));
    }

    function depositWithClaim(uint256 assets) external returns (uint256 shares) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        shares = vault.depositWithOpts(assets, opts);
    }

    function withdrawWithClaim(uint256 assets) external returns (uint256 shares) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        shares = vault.withdrawWithOpts(assets, opts);
    }

    function redeemWithClaim(uint256 sharesToRedeem) external returns (uint256 assetsOut) {
        IErnVaultV2.Options memory opts;
        opts.claimRewards = true;
        assetsOut = vault.redeemWithOpts(sharesToRedeem, opts);
    }

    function claimRewards() external returns (uint256 rewardsOut) {
        rewardsOut = vault.claimRewards();
    }

    function onRewardTransfer(address from, uint256) external {
        require(msg.sender == address(reward), "invalid-caller");
        if (from != address(vault)) return;
        callbackCount += 1;
        callbackEarned = vault.earned(address(this));

        if (attack == Attack.Deposit) {
            vault.deposit(attackAmount, address(this));
        } else if (attack == Attack.Withdraw) {
            vault.withdraw(attackAmount, address(this), address(this));
        } else if (attack == Attack.Redeem) {
            vault.redeem(attackAmount, address(this), address(this));
        } else if (attack == Attack.Claim) {
            vault.claimRewards();
        }
    }
}

contract VaultReentrancyTest is Test {
    ErnVaultV2 public vault;
    MockERC20 public usdc;
    ReentrantRewardToken public rewardToken;
    MockProvider public providerA;
    MockProvider public providerB;
    MockSwapRouter public swapRouter;
    ReentrancyActor public attacker;
    TimelockController public timelock;

    address public owner = makeAddr("owner");
    address public harvester = makeAddr("harvester");

    uint256 public constant REWARD_DURATION = 7 days;
    uint16 public constant PROTOCOL_FEE_BPS = 500;

    function setUp() public {
        vm.warp(1_700_000_000);

        usdc = new MockERC20("USD Coin", "USDC", 6);
        rewardToken = new ReentrantRewardToken();
        swapRouter = new MockSwapRouter();

        vm.startPrank(owner);
        address[] memory proposers = new address[](1);
        proposers[0] = owner;
        address[] memory executors = new address[](1);
        executors[0] = owner;
        timelock = new TimelockController(48 hours, proposers, executors, owner);

        ErnVaultV2 implementation = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), bytes(""));
        vault = ErnVaultV2(address(proxy));
        providerA = new MockProvider(address(vault), address(usdc));
        providerB = new MockProvider(address(vault), address(usdc));
        HodlProvider hodl = new HodlProvider(address(vault), address(usdc));

        address[] memory providers = new address[](3);
        providers[0] = address(providerA);
        providers[1] = address(providerB);
        providers[2] = address(hodl);

        uint256[] memory allocations = new uint256[](2);
        allocations[0] = 6000;
        allocations[1] = 4000;

        vault.initialize(
            address(usdc),
            address(rewardToken),
            address(swapRouter),
            providers,
            allocations,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 TST RWD",
            "ernV2-TST-RWD"
        );

        vault.grantRole(vault.HARVESTER_ROLE(), harvester);
        vm.stopPrank();

        attacker = new ReentrancyActor(vault, usdc, rewardToken);
        usdc.mint(address(attacker), 100_000e6);
    }

    function test_reentrancy_depositWithOpts_callbackDeposit_reverts() public {
        attacker.deposit(10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        attacker.setAttack(ReentrancyActor.Attack.Deposit, 1e6);
        uint256 earnedBefore = vault.earned(address(attacker));
        uint256 sharesBefore = vault.balanceOf(address(attacker));
        uint256 assetBalanceBefore = usdc.balanceOf(address(attacker));

        vm.expectRevert(ReentrancyGuardUpgradeable.ReentrancyGuardReentrantCall.selector);
        attacker.depositWithClaim(1e6);

        assertEq(vault.earned(address(attacker)), earnedBefore, "earned must remain unchanged after revert");
        assertEq(vault.balanceOf(address(attacker)), sharesBefore, "shares must rollback on reentrancy revert");
        assertEq(usdc.balanceOf(address(attacker)), assetBalanceBefore, "assets must rollback on reentrancy revert");
    }

    function test_reentrancy_claimRewards_callbackWithdraw_revertsAndStateConsistent() public {
        attacker.deposit(10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        attacker.setAttack(ReentrancyActor.Attack.Withdraw, 1e6);
        uint256 earnedBefore = vault.earned(address(attacker));
        uint256 rewardBalanceBefore = rewardToken.balanceOf(address(attacker));
        uint256 sharesBefore = vault.balanceOf(address(attacker));
        uint256 assetBalanceBefore = usdc.balanceOf(address(attacker));

        vm.expectRevert(ReentrancyGuardUpgradeable.ReentrancyGuardReentrantCall.selector);
        attacker.claimRewards();

        assertEq(vault.earned(address(attacker)), earnedBefore, "earned must rollback on reentrancy revert");
        assertEq(vault.balanceOf(address(attacker)), sharesBefore, "shares must rollback on reentrancy revert");
        assertEq(usdc.balanceOf(address(attacker)), assetBalanceBefore, "assets must rollback on reentrancy revert");
        assertEq(
            rewardToken.balanceOf(address(attacker)),
            rewardBalanceBefore,
            "reward transfer must rollback on reentrancy revert"
        );
    }

    function test_reentrancy_withdrawWithOpts_callbackClaim_reverts() public {
        attacker.deposit(10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        attacker.setAttack(ReentrancyActor.Attack.Claim, 0);
        uint256 earnedBefore = vault.earned(address(attacker));
        uint256 sharesBefore = vault.balanceOf(address(attacker));
        uint256 assetBalanceBefore = usdc.balanceOf(address(attacker));

        vm.expectRevert(ReentrancyGuardUpgradeable.ReentrancyGuardReentrantCall.selector);
        attacker.withdrawWithClaim(1e6);

        assertEq(vault.earned(address(attacker)), earnedBefore, "earned must remain unchanged after revert");
        assertEq(vault.balanceOf(address(attacker)), sharesBefore, "shares must rollback on reentrancy revert");
        assertEq(usdc.balanceOf(address(attacker)), assetBalanceBefore, "assets must rollback on reentrancy revert");
    }

    function test_reentrancy_redeemWithOpts_callbackRedeem_reverts() public {
        attacker.deposit(10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        attacker.setAttack(ReentrancyActor.Attack.Redeem, 1e6);
        uint256 earnedBefore = vault.earned(address(attacker));
        uint256 sharesBefore = vault.balanceOf(address(attacker));
        uint256 assetBalanceBefore = usdc.balanceOf(address(attacker));

        vm.expectRevert(ReentrancyGuardUpgradeable.ReentrancyGuardReentrantCall.selector);
        attacker.redeemWithClaim(1e6);

        assertEq(vault.earned(address(attacker)), earnedBefore, "earned must remain unchanged after revert");
        assertEq(vault.balanceOf(address(attacker)), sharesBefore, "shares must rollback on reentrancy revert");
        assertEq(usdc.balanceOf(address(attacker)), assetBalanceBefore, "assets must rollback on reentrancy revert");
    }

    function test_reentrancy_cei_zeroesAccruedBeforeTransferCallback() public {
        attacker.deposit(10_000e6);
        _simulateHarvest(1e8);
        _skipTime(7 days);

        uint256 earnedBefore = vault.earned(address(attacker));
        attacker.claimRewards();

        assertEq(attacker.callbackCount(), 1, "callback should run exactly once");
        assertEq(attacker.callbackEarned(), 0, "accrued rewards must be zero during callback");
        assertEq(vault.earned(address(attacker)), 0, "post-claim earned must be zero");
        assertGt(earnedBefore, 0, "test precondition: attacker had accrued rewards");
    }

    function _simulateHarvest(uint256 rewardAmount) internal {
        usdc.mint(address(providerA), rewardAmount);
        providerA.simulateYield(rewardAmount);
        address[] memory providers = new address[](1);
        providers[0] = address(providerA);
        vm.prank(harvester);
        vault.harvest(providers, 1e18, address(swapRouter), "");
    }

    function _skipTime(uint256 seconds_) internal {
        vm.warp(block.timestamp + seconds_);
    }
}
