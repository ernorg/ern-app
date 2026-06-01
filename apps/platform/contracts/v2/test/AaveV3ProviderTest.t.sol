// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {IRescuable} from "src/interfaces/IRescuable.sol";
import {Provider} from "src/Provider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockAavePool} from "./mocks/MockAavePool.sol";
import {MockAccessControlVault} from "./mocks/MockAccessControlVault.sol";
import {MockRewardsController} from "./mocks/MockRewardsController.sol";

/// @notice Minimal vault with AccessControl for rescue tests
contract MockVaultAC is AccessControl {
    constructor(address admin_) {
        _grantRole(DEFAULT_ADMIN_ROLE, admin_);
    }
}

contract AaveV3ProviderTest is Test {
    AaveV3Provider public provider;
    MockERC20 public usdc;
    MockAavePool public aavePool;

    address public vaultAddr;
    address public alice;

    function setUp() public {
        vaultAddr = makeAddr("vault");
        alice = makeAddr("alice");

        usdc = new MockERC20("USD Coin", "USDC", 6);

        aavePool = new MockAavePool();
        aavePool.addReserve(address(usdc));

        provider = new AaveV3Provider(vaultAddr, address(usdc), address(aavePool));

        // Fund vault and approve
        usdc.mint(vaultAddr, 10_000_000e6);
        vm.prank(vaultAddr);
        usdc.approve(address(provider), type(uint256).max);
    }

    // ========== constructor ==========

    function test_constructor_setsImmutables() public view {
        assertEq(provider.vault(), vaultAddr);
        assertEq(provider.asset(), address(usdc));
        assertEq(address(provider.pool()), address(aavePool));
    }

    function test_constructor_derivesReceiptToken() public view {
        address expectedToken = aavePool.getReserveData(address(usdc)).aTokenAddress;
        assertEq(address(provider.receiptToken()), expectedToken);
        assertTrue(address(provider.receiptToken()) != address(0));
    }

    function test_constructor_revertsOnZeroPool() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new AaveV3Provider(vaultAddr, address(usdc), address(0));
    }

    function test_constructor_approvesPool() public view {
        uint256 allowance = usdc.allowance(address(provider), address(aavePool));
        assertEq(allowance, type(uint256).max);
    }

    // ========== name ==========

    function test_name_returnsAaveV3() public view {
        assertEq(provider.name(), "Ern Provider - AaveV3");
    }

    // ========== deposit ==========

    function test_deposit_suppliesToPool() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);
        assertEq(usdc.balanceOf(address(provider)), 0);
        assertEq(usdc.balanceOf(address(aavePool)), 1000e6);
    }

    function test_deposit_multipleDeposits() public {
        vm.startPrank(vaultAddr);
        provider.deposit(1000e6);
        provider.deposit(500e6);
        vm.stopPrank();

        assertEq(provider.totalAssets(), 1500e6);
        assertEq(provider.totalDeposited(), 1500e6);
    }

    function test_deposit_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(1000e6);
    }

    // ========== withdraw ==========

    function test_withdraw_withdrawsFromPool() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(400e6);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 400e6);
        assertEq(provider.totalAssets(), 600e6);
        assertEq(provider.totalDeposited(), 600e6);
    }

    function test_withdraw_revertsIfExceedsDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(1001e6);
    }

    function test_withdraw_revertsIfNotVault() public {
        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(100e6);
    }

    // ========== withdrawAll ==========

    function test_withdrawAll_withdrawsEverything() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 1050e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1050e6);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    function test_withdrawAll_noOpWhenEmpty() public {
        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();

        assertEq(withdrawn, 0);
    }

    // ========== totalAssets / yield tracking ==========

    function test_totalAssets_reflectsYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        assertEq(provider.totalAssets(), 1000e6);

        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        assertEq(provider.totalAssets(), 1050e6);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    function test_totalAssets_returnsZeroInitially() public view {
        assertEq(provider.totalAssets(), 0);
    }

    // ========== harvest ==========

    function test_harvest_withdrawsYieldAndTransfersToVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        assertEq(provider.totalAssets(), 1050e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 50e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 50e6);

        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    function test_harvest_callableByVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 50e6);
    }

    function test_harvest_revertsIfNotVault() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.harvest(vaultAddr);
    }

    function test_harvest_returnsZeroIfNoYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertEq(yieldAmount, 0);
    }

    function test_harvest_returnsZeroIfNoDeposits() public {
        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertEq(yieldAmount, 0);
    }

    function test_harvest_emitsEvent() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        vm.prank(vaultAddr);
        vm.expectEmit(false, false, false, true);
        emit IProvider.Harvested(50e6);
        provider.harvest(vaultAddr);
    }

    function test_harvest_doesNotAffectTotalDeposited() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);
        aavePool.simulateYield(address(usdc), address(provider), 50e6);

        uint256 depositedBefore = provider.totalDeposited();

        vm.prank(vaultAddr);
        provider.harvest(vaultAddr);

        assertEq(provider.totalDeposited(), depositedBefore);
    }

    function test_harvest_multipleHarvests() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        aavePool.simulateYield(address(usdc), address(provider), 50e6);
        vm.prank(vaultAddr);
        uint256 yield1 = provider.harvest(vaultAddr);

        aavePool.simulateYield(address(usdc), address(provider), 30e6);
        vm.prank(vaultAddr);
        uint256 yield2 = provider.harvest(vaultAddr);

        assertEq(yield1, 50e6);
        assertEq(yield2, 30e6);

        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    // ========== rescue (receipt token protection) ==========

    function test_rescue_revertsForReceiptToken() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        AaveV3Provider acProvider = new AaveV3Provider(address(acVault), address(usdc), address(aavePool));

        address rt = address(acProvider.receiptToken());

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IRescuable.ProtectedToken.selector, rt));
        acProvider.rescue(rt, admin);
    }

    function test_rescue_allowsUnderlying() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        AaveV3Provider acProvider = new AaveV3Provider(address(acVault), address(usdc), address(aavePool));

        usdc.mint(address(acProvider), 500e6);

        vm.prank(admin);
        acProvider.rescue(address(usdc), admin);

        assertEq(usdc.balanceOf(admin), 500e6);
        assertEq(usdc.balanceOf(address(acProvider)), 0);
    }

    function test_rescue_allowsStrayToken() public {
        address admin = makeAddr("admin");
        MockVaultAC acVault = new MockVaultAC(admin);

        AaveV3Provider acProvider = new AaveV3Provider(address(acVault), address(usdc), address(aavePool));

        MockERC20 stray = new MockERC20("Stray", "STRAY", 18);
        stray.mint(address(acProvider), 100e18);

        vm.prank(admin);
        acProvider.rescue(address(stray), admin);

        assertEq(stray.balanceOf(admin), 100e18);
        assertEq(stray.balanceOf(address(acProvider)), 0);
    }

    // ========== dust amount edge cases ==========

    function test_deposit_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        assertEq(provider.totalDeposited(), 1);
        assertEq(provider.totalAssets(), 1);
        assertEq(usdc.balanceOf(address(aavePool)), 1);
    }

    function test_withdraw_dustAmount() public {
        vm.prank(vaultAddr);
        provider.deposit(1);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        provider.withdraw(1);

        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1);
        assertEq(provider.totalDeposited(), 0);
        assertEq(provider.totalAssets(), 0);
    }

    function test_harvest_dustYield() public {
        vm.prank(vaultAddr);
        provider.deposit(1000e6);

        aavePool.simulateYield(address(usdc), address(provider), 1);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);

        assertEq(yieldAmount, 1);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 1);
        assertEq(provider.totalAssets(), 1000e6);
    }

    // ========== deposit + withdraw + harvest integration ==========

    function test_depositWithdrawHarvest_fullCycle() public {
        vm.prank(vaultAddr);
        provider.deposit(5000e6);
        assertEq(provider.totalAssets(), 5000e6);

        aavePool.simulateYield(address(usdc), address(provider), 100e6);
        assertEq(provider.totalAssets(), 5100e6);

        vm.prank(vaultAddr);
        provider.withdraw(2000e6);
        assertEq(provider.totalDeposited(), 3000e6);
        assertEq(provider.totalAssets(), 3100e6);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);
        vm.prank(vaultAddr);
        uint256 yieldAmount = provider.harvest(vaultAddr);
        assertEq(yieldAmount, 100e6);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + 100e6);

        assertEq(provider.totalAssets(), 3000e6);
        assertEq(provider.totalDeposited(), 3000e6);

        aavePool.simulateYield(address(usdc), address(provider), 25e6);

        vm.prank(vaultAddr);
        uint256 withdrawn = provider.withdrawAll();
        assertEq(withdrawn, 3025e6);
    }

    // ========== fuzz tests ==========

    function testFuzz_deposit_withdraw_roundtrip(uint256 amount) public {
        amount = bound(amount, 1, 1_000_000e6);

        vm.prank(vaultAddr);
        provider.deposit(amount);

        assertEq(provider.totalAssets(), amount);
        assertEq(provider.totalDeposited(), amount);

        vm.prank(vaultAddr);
        provider.withdraw(amount);

        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    function testFuzz_harvest_yieldAmount(uint256 depositAmt, uint256 yieldAmt) public {
        depositAmt = bound(depositAmt, 1e6, 1_000_000e6);
        yieldAmt = bound(yieldAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);
        aavePool.simulateYield(address(usdc), address(provider), yieldAmt);

        uint256 vaultBefore = usdc.balanceOf(vaultAddr);

        vm.prank(vaultAddr);
        uint256 harvested = provider.harvest(vaultAddr);

        assertEq(harvested, yieldAmt);
        assertEq(usdc.balanceOf(vaultAddr), vaultBefore + yieldAmt);
        assertEq(provider.totalAssets(), depositAmt);
        assertEq(provider.totalDeposited(), depositAmt);
    }

    function testFuzz_deposit_partialWithdraw(uint256 depositAmt, uint256 withdrawAmt) public {
        depositAmt = bound(depositAmt, 1, 1_000_000e6);
        withdrawAmt = bound(withdrawAmt, 1, depositAmt);

        vm.prank(vaultAddr);
        provider.deposit(depositAmt);

        vm.prank(vaultAddr);
        provider.withdraw(withdrawAmt);

        uint256 remaining = depositAmt - withdrawAmt;
        assertEq(provider.totalAssets(), remaining);
        assertEq(provider.totalDeposited(), remaining);
    }

    // ========== claimRewards infrastructure ==========

    function _setupClaimRewards()
        internal
        returns (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,
            address admin,
            address harvester
        )
    {
        admin = makeAddr("admin");
        harvester = makeAddr("harvester");

        vaultAC = new MockAccessControlVault(admin);
        vm.prank(admin);
        vaultAC.grantHarvester(harvester);

        providerAC = new AaveV3Provider(address(vaultAC), address(usdc), address(aavePool));

        // Fund the vault and approve provider
        usdc.mint(address(vaultAC), 10_000_000e6);
        vm.prank(address(vaultAC));
        usdc.approve(address(providerAC), type(uint256).max);

        rewardsCtrl = new MockRewardsController();
        rewardToken = new MockERC20("Aave Reward", "AAVE", 18);
    }

    // ========== claimRewards ==========

    function test_claimRewards_claimsTokensToProvider() public {
        (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,,
            address harvester
        ) = _setupClaimRewards();

        vm.prank(address(vaultAC));
        providerAC.deposit(1000e6);

        // Configure reward
        uint256 claimAmount = 100e18;
        rewardToken.mint(address(rewardsCtrl), claimAmount);
        rewardsCtrl.addReward(address(rewardToken), claimAmount);

        vm.prank(harvester);
        providerAC.claimRewards(address(rewardsCtrl));

        // Tokens should be sitting in the provider, recoverable via rescue
        assertEq(rewardToken.balanceOf(address(providerAC)), claimAmount);
    }

    function test_claimRewards_multipleTokens_batchWorks() public {
        (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,,
            address harvester
        ) = _setupClaimRewards();

        vm.prank(address(vaultAC));
        providerAC.deposit(1000e6);

        MockERC20 rewardB = new MockERC20("RewardB", "RWB", 18);

        rewardToken.mint(address(rewardsCtrl), 50e18);
        rewardB.mint(address(rewardsCtrl), 30e18);
        rewardsCtrl.addReward(address(rewardToken), 50e18);
        rewardsCtrl.addReward(address(rewardB), 30e18);

        vm.prank(harvester);
        providerAC.claimRewards(address(rewardsCtrl));

        assertEq(rewardToken.balanceOf(address(providerAC)), 50e18);
        assertEq(rewardB.balanceOf(address(providerAC)), 30e18);
    }

    function test_claimRewards_onlyHarvesterOrAdmin() public {
        (AaveV3Provider providerAC,, MockRewardsController rewardsCtrl,,,) = _setupClaimRewards();

        vm.prank(alice);
        vm.expectRevert(Provider.NotHarvester.selector);
        providerAC.claimRewards(address(rewardsCtrl));
    }

    function test_claimRewards_adminCanCall() public {
        (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,
            address admin,
        ) = _setupClaimRewards();

        vm.prank(address(vaultAC));
        providerAC.deposit(1000e6);

        rewardToken.mint(address(rewardsCtrl), 100e18);
        rewardsCtrl.addReward(address(rewardToken), 100e18);

        vm.prank(admin);
        providerAC.claimRewards(address(rewardsCtrl));
        assertEq(rewardToken.balanceOf(address(providerAC)), 100e18);
    }

    function test_claimRewards_emitsEvent() public {
        (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,,
            address harvester
        ) = _setupClaimRewards();

        vm.prank(address(vaultAC));
        providerAC.deposit(1000e6);

        rewardToken.mint(address(rewardsCtrl), 100e18);
        rewardsCtrl.addReward(address(rewardToken), 100e18);

        vm.prank(harvester);
        vm.expectEmit(true, false, false, true);
        emit AaveV3Provider.AaveRewardsClaimed(address(rewardsCtrl));
        providerAC.claimRewards(address(rewardsCtrl));
    }

    function test_claimRewards_revertsOnZeroRewardsController() public {
        (AaveV3Provider providerAC,,,,, address harvester) = _setupClaimRewards();

        vm.prank(harvester);
        vm.expectRevert(IProvider.ZeroAddress.selector);
        providerAC.claimRewards(address(0));
    }

    function test_claimRewards_zeroClaim_noRevert() public {
        (AaveV3Provider providerAC,, MockRewardsController rewardsCtrl,,, address harvester) = _setupClaimRewards();

        vm.prank(harvester);
        providerAC.claimRewards(address(rewardsCtrl));
    }

    function test_claimRewards_revertsIfRewardsControllerReverts() public {
        (AaveV3Provider providerAC,, MockRewardsController rewardsCtrl,,, address harvester) = _setupClaimRewards();

        rewardsCtrl.setShouldRevert(true);

        vm.prank(harvester);
        vm.expectRevert("MockRewardsController: revert");
        providerAC.claimRewards(address(rewardsCtrl));
    }

    function test_claimRewards_tokensRescuableAfterClaim() public {
        (
            AaveV3Provider providerAC,
            MockAccessControlVault vaultAC,
            MockRewardsController rewardsCtrl,
            MockERC20 rewardToken,
            address admin,
            address harvester
        ) = _setupClaimRewards();

        vm.prank(address(vaultAC));
        providerAC.deposit(1000e6);

        rewardToken.mint(address(rewardsCtrl), 100e18);
        rewardsCtrl.addReward(address(rewardToken), 100e18);

        vm.prank(harvester);
        providerAC.claimRewards(address(rewardsCtrl));

        // Admin can rescue the claimed tokens
        vm.prank(admin);
        providerAC.rescue(address(rewardToken), admin);

        assertEq(rewardToken.balanceOf(admin), 100e18);
        assertEq(rewardToken.balanceOf(address(providerAC)), 0);
    }
}
