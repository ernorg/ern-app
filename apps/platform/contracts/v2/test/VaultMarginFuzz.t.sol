// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {BaseTest} from "./Base.t.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {IProvider} from "src/interfaces/IProvider.sol";
import {Math} from "@openzeppelin/contracts/utils/math/Math.sol";

contract VaultMarginFuzzTest is BaseTest {
    uint16 constant MARGIN_BPS = 500; // 5%

    function setUp() public override {
        super.setUp();

        vm.prank(owner);
        vault.setAllocationMargin(MARGIN_BPS);

        // Seed with 10k so ratios are established
        _deposit(alice, 10_000e6);
    }

    // ========== Helpers ==========

    function _optsAllTo(bool toA) internal pure returns (IErnVaultV2.Options memory) {
        uint256[] memory ratios = new uint256[](2);
        ratios[0] = toA ? 10_000 : 0;
        ratios[1] = toA ? 0 : 10_000;
        return IErnVaultV2.Options({claimRewards: false, providerRatios: ratios});
    }

    function _assertAllWithinMargin() internal view {
        uint256 totalDeposited = providerA.totalDeposited() + providerB.totalDeposited();
        if (totalDeposited == 0) return;

        address[] memory providers = vault.getProviders();
        for (uint256 i; i < providers.length; ++i) {
            uint256 currentBps = Math.mulDiv(IProvider(providers[i]).totalDeposited(), 10_000, totalDeposited);
            uint256 target = vault.targetAllocation(providers[i]);
            uint256 drift = currentBps > target ? currentBps - target : target - currentBps;
            assertLe(drift, MARGIN_BPS, "allocation outside margin after successful operation");
        }
    }

    function _getDrift(address provider, uint256 totalDeposited) internal view returns (uint256) {
        if (totalDeposited == 0) return 0;
        uint256 currentBps = Math.mulDiv(IProvider(provider).totalDeposited(), 10_000, totalDeposited);
        uint256 target = vault.targetAllocation(provider);
        return currentBps > target ? currentBps - target : target - currentBps;
    }

    /// @dev Fuzz deposit amounts and provider choice: only succeeds when final allocation is within bounds
    function testFuzz_depositWithRatios_onlySucceedsWithinMargin(uint256 amount, bool toProviderA) public {
        amount = bound(amount, 1e6, 50_000e6);
        address provider = toProviderA ? address(providerA) : address(providerB);

        // Predict resulting allocation (deposit-based, matching production logic)
        uint256 newTotal = providerA.totalDeposited() + providerB.totalDeposited() + amount;
        uint256 providerTotal = IProvider(provider).totalDeposited() + amount;
        uint256 newBps = Math.mulDiv(providerTotal, 10_000, newTotal);
        uint256 target = vault.targetAllocation(provider);
        uint256 drift = newBps > target ? newBps - target : target - newBps;

        // Also check the other provider
        address other = toProviderA ? address(providerB) : address(providerA);
        uint256 otherBps = Math.mulDiv(IProvider(other).totalDeposited(), 10_000, newTotal);
        uint256 otherTarget = vault.targetAllocation(other);
        uint256 otherDrift = otherBps > otherTarget ? otherBps - otherTarget : otherTarget - otherBps;

        bool shouldSucceed = drift <= MARGIN_BPS && otherDrift <= MARGIN_BPS;

        vm.prank(bob);
        if (shouldSucceed) {
            vault.depositWithOpts(amount, _optsAllTo(toProviderA));
            _assertAllWithinMargin();
        } else {
            // Don't predict which provider triggers first — BPS floor rounding
            // can make either provider the first to exceed the margin in iteration order.
            vm.expectRevert();
            vault.depositWithOpts(amount, _optsAllTo(toProviderA));
        }
    }

    /// @dev Fuzz withdraw amounts and provider choice
    function testFuzz_withdrawWithRatios_onlySucceedsWithinMargin(uint256 amount, bool fromProviderA) public {
        // Bob also deposits so there are shares to withdraw
        _deposit(bob, 10_000e6);

        address provider = fromProviderA ? address(providerA) : address(providerB);
        uint256 providerBal = IProvider(provider).totalDeposited();

        // Bound to withdrawable range
        amount = bound(amount, 1e6, providerBal > 1e6 ? providerBal - 1 : 1e6);

        // Ensure bob has enough shares
        uint256 sharesNeeded = vault.previewWithdraw(amount);
        vm.assume(vault.balanceOf(bob) >= sharesNeeded);

        // Predict resulting allocation (deposit-based, matching production logic)
        uint256 newTotal = providerA.totalDeposited() + providerB.totalDeposited() - amount;
        if (newTotal == 0) return; // skip division by zero

        uint256 maxDrift;
        address[] memory providers = vault.getProviders();
        for (uint256 i; i < providers.length; ++i) {
            uint256 pDeposited = IProvider(providers[i]).totalDeposited();
            if (providers[i] == provider) pDeposited -= amount;
            uint256 currentBps = Math.mulDiv(pDeposited, 10_000, newTotal);
            uint256 pTarget = vault.targetAllocation(providers[i]);
            uint256 pDrift = currentBps > pTarget ? currentBps - pTarget : pTarget - currentBps;
            if (pDrift > maxDrift) maxDrift = pDrift;
        }

        bool shouldSucceed = maxDrift <= MARGIN_BPS;

        vm.prank(bob);
        if (shouldSucceed) {
            vault.withdrawWithOpts(amount, _optsAllTo(fromProviderA));
            _assertAllWithinMargin();
        } else {
            // Don't predict which provider triggers first — BPS floor rounding
            // can make either provider the first to exceed the margin in iteration order.
            vm.expectRevert();
            vault.withdrawWithOpts(amount, _optsAllTo(fromProviderA));
        }
    }

    /// @dev Fuzz sequences of deposit/withdraw with custom ratios
    function testFuzz_sequenceOfOperations_staysWithinMargin(
        uint256 depositAmount1,
        uint256 depositAmount2,
        uint256 withdrawAmount
    ) public {
        depositAmount1 = bound(depositAmount1, 1e6, 500e6); // Small amounts to stay within margin
        depositAmount2 = bound(depositAmount2, 1e6, 500e6);
        withdrawAmount = bound(withdrawAmount, 1e6, 300e6);

        // Step 1: deposit to providerB (under-allocated relative to A)
        vm.prank(bob);
        try vault.depositWithOpts(depositAmount1, _optsAllTo(false)) {
            _assertAllWithinMargin();
        } catch {}

        // Step 2: deposit to providerA
        vm.prank(charlie);
        try vault.depositWithOpts(depositAmount2, _optsAllTo(true)) {
            _assertAllWithinMargin();
        } catch {}

        // Step 3: withdraw from providerA (if bob has shares)
        if (vault.balanceOf(bob) > 0) {
            uint256 maxWithdraw = vault.convertToAssets(vault.balanceOf(bob));
            uint256 toWithdraw = withdrawAmount > maxWithdraw ? maxWithdraw : withdrawAmount;
            if (toWithdraw > 0) {
                vm.prank(bob);
                try vault.withdrawWithOpts(toWithdraw, _optsAllTo(true)) {
                    _assertAllWithinMargin();
                } catch {}
            }
        }
    }

    /// @dev Invariant: deposit to under-allocated provider reduces drift from target
    function testFuzz_depositToUnderAllocated_reducesDrift(uint256 amount) public {
        amount = bound(amount, 1e6, 400e6); // Keep small to stay within margin

        // Make B under-allocated by depositing to A first
        vm.prank(bob);
        try vault.depositWithOpts(400e6, _optsAllTo(true)) {}
        catch {
            return; // skip if initial deposit fails
        }

        uint256 depositedBefore = providerA.totalDeposited() + providerB.totalDeposited();
        uint256 bDriftBefore = _getDrift(address(providerB), depositedBefore);

        // Now deposit to under-allocated B
        vm.prank(charlie);
        try vault.depositWithOpts(amount, _optsAllTo(false)) {
            uint256 depositedAfter = providerA.totalDeposited() + providerB.totalDeposited();
            uint256 bDriftAfter = _getDrift(address(providerB), depositedAfter);
            assertLe(bDriftAfter, bDriftBefore, "drift should not increase when depositing to under-allocated");
        } catch {
            // If it reverts, that's fine — the operation was outside margin
        }
    }
}
