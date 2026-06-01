// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {IHodlProvider} from "src/interfaces/IHodlProvider.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {IERC165} from "@openzeppelin/contracts/utils/introspection/IERC165.sol";

/// @title VaultHodlProviderTest
/// @notice Tests for HodlProvider auto-integration into every vault.
///         Covers: auto-append during init, shorter ratio arrays, moveFunds to/from HodlProvider,
///         rebalance to HodlProvider, and allocation status with idle funds.
contract VaultHodlProviderTest is BaseTest {
    address public hodlProvider;

    function setUp() public override {
        super.setUp();

        // HodlProvider is always the last provider
        address[] memory providers = vault.getProviders();
        hodlProvider = providers[providers.length - 1];
    }

    // ========== AUTO-APPEND ==========

    function test_hodlProvider_autoAppended() public view {
        address[] memory providers = vault.getProviders();
        assertEq(providers.length, 3, "2 user + 1 HodlProvider");
    }

    function test_hodlProvider_isLastProvider() public view {
        address[] memory providers = vault.getProviders();
        // Last provider should be a HodlProvider
        assertEq(IProvider(providers[2]).name(), "Reserve Provider");
    }

    function test_hodlProvider_hasZeroAllocation() public view {
        assertEq(vault.targetAllocation(hodlProvider), 0, "HodlProvider starts at 0%");
    }

    function test_hodlProvider_supportsIProvider() public view {
        assertTrue(
            IERC165(hodlProvider).supportsInterface(type(IProvider).interfaceId), "HodlProvider implements IProvider"
        );
    }

    function test_hodlProvider_supportsIHodlProvider() public view {
        assertTrue(
            IERC165(hodlProvider).supportsInterface(type(IHodlProvider).interfaceId),
            "HodlProvider implements IHodlProvider"
        );
    }

    function test_hodlProvider_interfaceId_isNonZero() public pure {
        // Regression: IHodlProvider must have at least one function so that its
        // interfaceId (XOR of selectors) is non-zero. A zero interfaceId would be
        // undesirable for ERC-165 checks and would cause vault initialisation to fail.
        assertNotEq(type(IHodlProvider).interfaceId, bytes4(0), "IHodlProvider interfaceId must not be zero");
    }

    function test_hodlProvider_supportsInterface_zeroId_returnsFalse() public view {
        // EIP-165 only explicitly reserves 0xffffffff as invalid; bytes4(0) is also
        // undesirable because it matches no declared interface. Confirm it returns false.
        assertFalse(
            IERC165(hodlProvider).supportsInterface(bytes4(0)), "supportsInterface(bytes4(0)) must return false"
        );
    }

    function test_hodlProvider_vaultIsCorrect() public view {
        assertEq(IProvider(hodlProvider).vault(), address(vault), "HodlProvider vault matches");
    }

    function test_hodlProvider_assetIsCorrect() public view {
        assertEq(IProvider(hodlProvider).asset(), address(usdc), "HodlProvider asset matches");
    }

    // ========== SHORTER RATIO ARRAYS ==========

    function test_shorterRatios_rebalance_twoElements() public {
        _deposit(alice, 10_000e6);

        // 2-element array for 3 providers: HodlProvider implicitly gets 0
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerA.totalDeposited(), 5_000e6);
        assertEq(providerB.totalDeposited(), 5_000e6);
        assertEq(IProvider(hodlProvider).totalDeposited(), 0);
    }

    function test_shorterRatios_setRebalanceTargets_twoElements() public {
        vm.startPrank(owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);

        uint256[] memory ratios = new uint256[](2);
        ratios[0] = 5000;
        ratios[1] = 5000;

        vault.setRebalanceTargets(ratios);
        vm.stopPrank();

        assertEq(vault.targetAllocation(address(providerA)), 5000);
        assertEq(vault.targetAllocation(address(providerB)), 5000);
        assertEq(vault.targetAllocation(hodlProvider), 0);
    }

    function test_shorterRatios_deposit_twoElements() public {
        // Standard deposit uses target allocation which is shorter-array compatible
        _deposit(alice, 10_000e6);

        assertEq(providerA.totalDeposited(), 6_000e6, "A gets 60%");
        assertEq(providerB.totalDeposited(), 4_000e6, "B gets 40%");
        assertEq(IProvider(hodlProvider).totalDeposited(), 0, "HodlProvider gets 0%");
    }

    function test_fullLengthRatios_rebalance_threeElements() public {
        _deposit(alice, 10_000e6);

        // Full 3-element array: explicitly assign to HodlProvider
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(providerA.totalDeposited(), 4_000e6);
        assertEq(providerB.totalDeposited(), 4_000e6);
        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6, "HodlProvider holds idle funds");
    }

    // ========== REBALANCE TO/FROM HODL PROVIDER ==========

    function test_rebalance_moveToHodlProvider() public {
        _deposit(alice, 10_000e6);

        // Move 20% to HodlProvider
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 5000;
        ratios[1] = 3000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6, "HodlProvider has 20%");
        assertEq(IProvider(hodlProvider).totalAssets(), 2_000e6, "no yield in HodlProvider");
    }

    function test_rebalance_moveFromHodlProvider() public {
        _deposit(alice, 10_000e6);

        // First rebalance: put some in HodlProvider
        uint256[] memory ratios1 = new uint256[](3);
        ratios1[0] = 4000;
        ratios1[1] = 4000;
        ratios1[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios1);
        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6);

        // Second rebalance: pull from HodlProvider back to user providers
        uint256[] memory ratios2 = new uint256[](2);
        ratios2[0] = 6000;
        ratios2[1] = 4000;

        vm.prank(owner);
        vault.rebalance(ratios2);

        assertEq(IProvider(hodlProvider).totalDeposited(), 0, "HodlProvider emptied");
        assertEq(providerA.totalDeposited(), 6_000e6);
        assertEq(providerB.totalDeposited(), 4_000e6);
    }

    function test_rebalance_allToHodlProvider() public {
        _deposit(alice, 10_000e6);

        // All idle
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 0;
        ratios[1] = 0;
        ratios[2] = 10_000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(IProvider(hodlProvider).totalDeposited(), 10_000e6, "all funds in HodlProvider");
        assertEq(providerA.totalDeposited(), 0);
        assertEq(providerB.totalDeposited(), 0);
    }

    // ========== MOVE FUNDS ==========

    function test_moveFunds_toHodlProvider() public {
        _deposit(alice, 10_000e6);
        // Initial: A=6000, B=4000, Hodl=0

        vm.startPrank(owner);
        // First set targets that give HodlProvider some allocation
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 3000;
        ratios[2] = 3000;
        vault.setRebalanceTargets(ratios);

        // Move funds from providerA to HodlProvider
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 0, toIndex: 2, amount: 2_000e6});
        vault.moveFunds(movements);
        vm.stopPrank();

        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6, "HodlProvider received funds");
        assertEq(providerA.totalDeposited(), 4_000e6);
    }

    function test_moveFunds_fromHodlProvider() public {
        _deposit(alice, 10_000e6);

        vm.startPrank(owner);
        // Rebalance to put funds in HodlProvider first
        uint256[] memory ratios1 = new uint256[](3);
        ratios1[0] = 4000;
        ratios1[1] = 3000;
        ratios1[2] = 3000;
        vault.rebalance(ratios1);

        // Now set targets that move back to user providers
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);
        uint256[] memory ratios2 = new uint256[](3);
        ratios2[0] = 5000;
        ratios2[1] = 4000;
        ratios2[2] = 1000;
        vault.setRebalanceTargets(ratios2);

        // Move funds from HodlProvider to providerA
        IErnVaultV2.AssetManagerMovement[] memory movements = new IErnVaultV2.AssetManagerMovement[](1);
        movements[0] = IErnVaultV2.AssetManagerMovement({fromIndex: 2, toIndex: 0, amount: 2_000e6});
        vault.moveFunds(movements);
        vm.stopPrank();

        assertEq(IProvider(hodlProvider).totalDeposited(), 1_000e6);
        assertEq(providerA.totalDeposited(), 6_000e6);
    }

    // ========== INVARIANTS ==========

    function test_hodlProvider_totalAssetsUnchangedAfterRebalance() public {
        _deposit(alice, 10_000e6);
        uint256 totalBefore = vault.totalAssets();

        // Rebalance with HodlProvider allocation
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(vault.totalAssets(), totalBefore, "total assets preserved");
    }

    function test_hodlProvider_sharesUnchangedAfterRebalance() public {
        _deposit(alice, 10_000e6);
        uint256 sharesBefore = vault.totalSupply();

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        assertEq(vault.totalSupply(), sharesBefore, "shares preserved");
    }

    function test_hodlProvider_noYieldGenerated() public {
        _deposit(alice, 10_000e6);

        // Rebalance some to HodlProvider
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        // Skip time — HodlProvider should still have same totalAssets (no yield)
        _skipTime(30 days);

        assertEq(IProvider(hodlProvider).totalAssets(), 2_000e6, "no yield accrued");
        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6);
    }

    // ========== ALLOCATION STATUS ==========

    function test_allocationStatus_includesHodlProvider() public {
        _deposit(alice, 10_000e6);

        // Rebalance to include HodlProvider
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;

        vm.prank(owner);
        vault.rebalance(ratios);

        // Verify HodlProvider state after rebalance
        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6, "hodl deposited");
        assertEq(IProvider(hodlProvider).totalAssets(), 2_000e6, "hodl assets");
        assertEq(vault.targetAllocation(hodlProvider), 2000, "hodl target allocation");
    }

    // ========== DEPOSIT/WITHDRAWAL WITH HODL ALLOCATION ==========

    function test_deposit_respectsHodlAllocation() public {
        // Set targets with HodlProvider allocation
        vm.startPrank(owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;
        vault.setRebalanceTargets(ratios);
        vm.stopPrank();

        _deposit(alice, 10_000e6);

        assertEq(providerA.totalDeposited(), 4_000e6, "A at 40%");
        assertEq(providerB.totalDeposited(), 4_000e6, "B at 40%");
        assertEq(IProvider(hodlProvider).totalDeposited(), 2_000e6, "Hodl at 20%");
    }

    function test_withdrawal_pullsFromHodlProvider() public {
        // Set targets including HodlProvider
        vm.startPrank(owner);
        vault.grantRole(vault.GUARDRAILS_ROLE(), owner);
        uint256[] memory ratios = new uint256[](3);
        ratios[0] = 4000;
        ratios[1] = 4000;
        ratios[2] = 2000;
        vault.setRebalanceTargets(ratios);
        vm.stopPrank();

        _deposit(alice, 10_000e6);
        uint256 hodlBefore = IProvider(hodlProvider).totalDeposited();
        assertEq(hodlBefore, 2_000e6, "HodlProvider has 20% before withdrawal");

        _withdraw(alice, 5_000e6);

        uint256 totalAfter =
            providerA.totalDeposited() + providerB.totalDeposited() + IProvider(hodlProvider).totalDeposited();
        assertEq(totalAfter, 5_000e6, "total deposited after withdrawal");
        assertLt(IProvider(hodlProvider).totalDeposited(), hodlBefore, "HodlProvider was pulled from");
    }

    // ========== FUZZ ==========

    function testFuzz_rebalance_withHodlProvider_preservesTotal(uint256 depositAmount, uint256 ratioA, uint256 ratioB)
        public
    {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        ratioA = bound(ratioA, 0, 10_000);
        ratioB = bound(ratioB, 0, 10_000 - ratioA);
        uint256 ratioHodl = 10_000 - ratioA - ratioB;

        _deposit(alice, depositAmount);
        uint256 totalBefore =
            providerA.totalDeposited() + providerB.totalDeposited() + IProvider(hodlProvider).totalDeposited();

        uint256[] memory ratios = new uint256[](3);
        ratios[0] = ratioA;
        ratios[1] = ratioB;
        ratios[2] = ratioHodl;

        vm.prank(owner);
        vault.rebalance(ratios);

        uint256 totalAfter =
            providerA.totalDeposited() + providerB.totalDeposited() + IProvider(hodlProvider).totalDeposited();
        assertEq(totalAfter, totalBefore, "total deposited preserved");
    }

    function testFuzz_shorterRatios_equivalentToFullLength(uint256 depositAmount, uint256 ratioA) public {
        depositAmount = bound(depositAmount, 1e6, 50_000e6);
        ratioA = bound(ratioA, 0, 10_000);
        uint256 ratioB = 10_000 - ratioA;

        _deposit(alice, depositAmount);

        // Snapshot state to compare both paths
        uint256 snap = vm.snapshot();

        // Path 1: shorter 2-element array (HodlProvider implicitly 0)
        uint256[] memory shortRatios = new uint256[](2);
        shortRatios[0] = ratioA;
        shortRatios[1] = ratioB;

        vm.prank(owner);
        vault.rebalance(shortRatios);

        uint256 shortAllocA = vault.targetAllocation(address(providerA));
        uint256 shortAllocB = vault.targetAllocation(address(providerB));
        uint256 shortAllocHodl = vault.targetAllocation(hodlProvider);
        uint256 shortDepA = providerA.totalDeposited();
        uint256 shortDepB = providerB.totalDeposited();
        uint256 shortDepHodl = IProvider(hodlProvider).totalDeposited();

        // Path 2: full-length 3-element array with explicit 0 for HodlProvider
        vm.revertTo(snap);

        uint256[] memory fullRatios = new uint256[](3);
        fullRatios[0] = ratioA;
        fullRatios[1] = ratioB;
        fullRatios[2] = 0;

        vm.prank(owner);
        vault.rebalance(fullRatios);

        // Both paths must produce identical results
        assertEq(vault.targetAllocation(address(providerA)), shortAllocA, "allocA mismatch");
        assertEq(vault.targetAllocation(address(providerB)), shortAllocB, "allocB mismatch");
        assertEq(vault.targetAllocation(hodlProvider), shortAllocHodl, "allocHodl mismatch");
        assertEq(providerA.totalDeposited(), shortDepA, "depA mismatch");
        assertEq(providerB.totalDeposited(), shortDepB, "depB mismatch");
        assertEq(IProvider(hodlProvider).totalDeposited(), shortDepHodl, "depHodl mismatch");
        assertEq(shortAllocHodl, 0, "HodlProvider implicitly 0");
    }
}
