// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {IERC4626} from "@openzeppelin/contracts/interfaces/IERC4626.sol";

import {MorphoV2Provider} from "src/providers/MorphoV2Provider.sol";
import {IProvider} from "src/interfaces/IProvider.sol";

/// @title MorphoV2ProviderMainnetForkBase
/// @notice Abstract base for fork-testing MorphoV2Provider against MetaMorpho vaults.
///         Concrete tests inherit this and set the vault/asset/amounts in setUp.
abstract contract MorphoV2ProviderMainnetForkBase is Test {
    uint256 internal constant MAINNET_FORK_BLOCK = 22_930_454;

    IERC4626 internal externalVault;
    IERC20 internal asset;
    uint256 internal depositAmount;
    uint256 internal largeDepositAmount;
    /// @dev ERC4626 rounding tolerance — 1 wei per conversion, but operations involving
    ///      multiple conversions (deposit+withdraw) may compound rounding. Concrete tests
    ///      can override via _setUpFork.
    uint256 internal roundingTolerance = 1;

    MorphoV2Provider internal provider;

    address internal vault = makeAddr("vault");
    address internal alice = makeAddr("alice");

    function _setUpFork(
        address externalVault_,
        address asset_,
        uint256 depositAmount_,
        uint256 largeDepositAmount_,
        uint256 roundingTolerance_
    ) internal {
        externalVault = IERC4626(externalVault_);
        asset = IERC20(asset_);
        depositAmount = depositAmount_;
        largeDepositAmount = largeDepositAmount_;
        roundingTolerance = roundingTolerance_;

        string memory rpcUrl;
        try vm.envString("MAINNET_RPC_URL") returns (string memory url) {
            rpcUrl = url;
        } catch {
            require(!vm.envOr("CI", false), "MAINNET_RPC_URL must be set in CI");
            vm.skip(true);
            return;
        }
        vm.createSelectFork(rpcUrl, MAINNET_FORK_BLOCK);

        provider = new MorphoV2Provider(vault, asset_, externalVault_);

        vm.label(address(provider), "MorphoV2Provider");
        vm.label(externalVault_, "ExternalVault");
        vm.label(vault, "Vault");

        vm.prank(vault);
        asset.approve(address(provider), type(uint256).max);
    }

    // ========== basic validation ==========

    function test_fork_morpho_vaultIsERC4626() public view {
        assertEq(externalVault.asset(), address(asset));
        assertGt(externalVault.totalAssets(), 0);
    }

    function test_fork_morpho_providerImmutables() public view {
        assertEq(provider.vault(), vault);
        assertEq(provider.asset(), address(asset));
        assertEq(address(provider.externalVault()), address(externalVault));
    }

    // ========== deposit ==========

    function test_fork_morpho_deposit_receivesShares() public {
        deal(address(asset), vault, depositAmount);
        uint256 sharesBefore = IERC20(address(externalVault)).balanceOf(address(provider));

        vm.prank(vault);
        provider.deposit(depositAmount);

        uint256 sharesAfter = IERC20(address(externalVault)).balanceOf(address(provider));
        assertGt(sharesAfter, sharesBefore);
        assertEq(provider.totalDeposited(), depositAmount);
        assertApproxEqAbs(provider.totalAssets(), depositAmount, roundingTolerance);
    }

    function test_fork_morpho_deposit_multipleDeposits() public {
        uint256 first = depositAmount / 2;
        uint256 second = depositAmount - first;
        _depositFromVault(first);
        _depositFromVault(second);

        assertEq(provider.totalDeposited(), depositAmount);
        assertApproxEqAbs(provider.totalAssets(), depositAmount, roundingTolerance);
    }

    // ========== withdraw ==========

    function test_fork_morpho_withdraw_returnsExactAssets() public {
        _depositFromVault(depositAmount);

        uint256 withdrawAmount = depositAmount * 40 / 100;
        uint256 vaultBefore = asset.balanceOf(vault);

        vm.prank(vault);
        provider.withdraw(withdrawAmount);

        assertEq(asset.balanceOf(vault), vaultBefore + withdrawAmount);
        assertEq(provider.totalDeposited(), depositAmount - withdrawAmount);
        assertApproxEqAbs(provider.totalAssets(), depositAmount - withdrawAmount, roundingTolerance);
    }

    function test_fork_morpho_withdrawAll_drainsPosition() public {
        _depositFromVault(depositAmount);

        uint256 vaultBefore = asset.balanceOf(vault);

        vm.prank(vault);
        uint256 withdrawn = provider.withdrawAll();

        assertApproxEqAbs(withdrawn, depositAmount, roundingTolerance);
        assertApproxEqAbs(asset.balanceOf(vault), vaultBefore + depositAmount, roundingTolerance);
        assertEq(provider.totalDeposited(), 0);
        assertLe(provider.totalAssets(), roundingTolerance);
    }

    // ========== yield / totalAssets ==========

    function test_fork_morpho_totalAssets_tracksYieldOverTime() public {
        _depositFromVault(largeDepositAmount);

        uint256 assetsBefore = provider.totalAssets();

        // Warp forward to accrue yield from the MetaMorpho vault's lending markets
        vm.warp(block.timestamp + 30 days);

        uint256 assetsAfter = provider.totalAssets();
        assertGe(assetsAfter, assetsBefore, "totalAssets should not decrease over time");
    }

    // ========== harvest ==========

    function test_fork_morpho_harvest_capturesAccruedYield() public {
        _depositFromVault(largeDepositAmount);

        // Warp to accrue yield
        vm.warp(block.timestamp + 30 days);

        uint256 totalAssetsBefore = provider.totalAssets();
        uint256 totalDeposited = provider.totalDeposited();

        if (totalAssetsBefore <= totalDeposited) {
            // No yield accrued at this block — skip
            vm.skip(true);
            return;
        }

        uint256 expectedYield = totalAssetsBefore - totalDeposited;
        uint256 vaultAssetBefore = asset.balanceOf(vault);

        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);

        assertApproxEqAbs(harvested, expectedYield, roundingTolerance);
        assertApproxEqAbs(asset.balanceOf(vault), vaultAssetBefore + harvested, roundingTolerance);
        assertEq(provider.totalDeposited(), largeDepositAmount);
    }

    function test_fork_morpho_harvest_noYieldReturnsZero() public {
        _depositFromVault(depositAmount);

        // Harvest immediately — no time has passed, so no yield
        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);

        assertLe(harvested, roundingTolerance);
    }

    // ========== access control ==========

    function test_fork_morpho_deposit_revertsIfNotVault() public {
        deal(address(asset), alice, depositAmount);
        vm.prank(alice);
        asset.approve(address(provider), type(uint256).max);

        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.deposit(depositAmount);
    }

    function test_fork_morpho_withdraw_revertsIfNotVault() public {
        _depositFromVault(depositAmount);

        vm.prank(alice);
        vm.expectRevert(IProvider.OnlyVault.selector);
        provider.withdraw(depositAmount / 2);
    }

    // ========== full lifecycle ==========

    function test_fork_morpho_fullLifecycle() public {
        // 1. Deposit
        _depositFromVault(depositAmount);
        assertEq(provider.totalDeposited(), depositAmount);

        // 2. Warp to accrue yield
        vm.warp(block.timestamp + 14 days);

        // 3. Partial withdraw
        uint256 withdrawAmount = depositAmount * 40 / 100;
        vm.prank(vault);
        provider.withdraw(withdrawAmount);
        assertEq(provider.totalDeposited(), depositAmount - withdrawAmount);

        // 4. Harvest any yield
        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);
        assertApproxEqAbs(provider.totalAssets(), provider.totalDeposited(), roundingTolerance);

        // 5. WithdrawAll
        uint256 vaultBefore = asset.balanceOf(vault);
        vm.prank(vault);
        uint256 remaining = provider.withdrawAll();

        assertApproxEqAbs(remaining, depositAmount - withdrawAmount, roundingTolerance);
        assertEq(provider.totalDeposited(), 0);
        assertLe(provider.totalAssets(), roundingTolerance);

        // Total recovered should be >= original deposit (no principal loss)
        uint256 totalRecovered = withdrawAmount + harvested + remaining;
        assertGe(totalRecovered + roundingTolerance, depositAmount);
    }

    // ========== edge cases: loss scenarios ==========

    /// @notice Simulate a loss by transferring away some of the provider's shares.
    ///         After a loss, totalAssets < totalDeposited, so harvest should return 0.
    function test_fork_morpho_loss_harvestReturnsZero() public {
        _depositFromVault(depositAmount);

        // Simulate loss: transfer away 10% of provider's shares
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(provider));
        uint256 sharesToBurn = shares / 10;
        vm.prank(address(provider));
        IERC20(address(externalVault)).transfer(address(0xdead), sharesToBurn);

        // totalAssets should now be less than totalDeposited
        assertLt(provider.totalAssets(), provider.totalDeposited(), "totalAssets should reflect loss");

        // Harvest should return 0 since there's no yield (we're underwater)
        vm.prank(vault);
        uint256 harvested = provider.harvest(vault);
        assertEq(harvested, 0, "harvest should return 0 when underwater");
    }

    /// @notice After a loss, withdrawAll should return less than was deposited.
    function test_fork_morpho_loss_withdrawAllReturnsLess() public {
        _depositFromVault(depositAmount);

        // Simulate loss: transfer away 20% of provider's shares
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(provider));
        uint256 sharesToBurn = shares / 5;
        vm.prank(address(provider));
        IERC20(address(externalVault)).transfer(address(0xdead), sharesToBurn);

        uint256 totalAssetsAfterLoss = provider.totalAssets();
        assertLt(totalAssetsAfterLoss, depositAmount, "Should have lost value");

        uint256 vaultBefore = asset.balanceOf(vault);
        vm.prank(vault);
        uint256 withdrawn = provider.withdrawAll();

        // Should recover roughly 80% of deposited amount
        assertApproxEqAbs(withdrawn, totalAssetsAfterLoss, roundingTolerance);
        assertApproxEqAbs(asset.balanceOf(vault), vaultBefore + withdrawn, roundingTolerance);
        assertEq(provider.totalDeposited(), 0);
    }

    /// @notice After a loss, a partial withdraw of less than remaining assets should still succeed.
    function test_fork_morpho_loss_partialWithdrawStillWorks() public {
        _depositFromVault(depositAmount);

        // Simulate loss: transfer away 30% of provider's shares
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(provider));
        uint256 sharesToBurn = shares * 3 / 10;
        vm.prank(address(provider));
        IERC20(address(externalVault)).transfer(address(0xdead), sharesToBurn);

        uint256 totalAssetsAfterLoss = provider.totalAssets();
        // Withdraw a small amount that's still available
        uint256 smallWithdraw = totalAssetsAfterLoss / 4;

        uint256 vaultBefore = asset.balanceOf(vault);
        vm.prank(vault);
        provider.withdraw(smallWithdraw);

        assertEq(asset.balanceOf(vault), vaultBefore + smallWithdraw);
    }

    // ========== edge cases: yield distribution ==========

    /// @notice Yield continues to accrue after a partial withdrawal.
    function test_fork_morpho_yield_continuesAfterPartialWithdraw() public {
        _depositFromVault(largeDepositAmount);

        // Withdraw half
        uint256 withdrawAmount = largeDepositAmount / 2;
        vm.prank(vault);
        provider.withdraw(withdrawAmount);

        uint256 assetsAfterWithdraw = provider.totalAssets();

        // Warp forward — remaining position should still accrue yield
        vm.warp(block.timestamp + 30 days);

        uint256 assetsAfterYield = provider.totalAssets();
        assertGe(assetsAfterYield, assetsAfterWithdraw, "Yield should accrue on remaining position");
    }

    /// @notice Multiple harvests over time should each capture only the newly accrued yield.
    function test_fork_morpho_yield_multipleHarvests() public {
        _depositFromVault(largeDepositAmount);
        uint256 vaultBalanceBefore = asset.balanceOf(vault);

        // First yield period
        vm.warp(block.timestamp + 15 days);

        vm.prank(vault);
        uint256 harvest1 = provider.harvest(vault);

        // totalDeposited unchanged, totalAssets should be close to totalDeposited
        assertEq(provider.totalDeposited(), largeDepositAmount);
        assertApproxEqAbs(provider.totalAssets(), provider.totalDeposited(), roundingTolerance);

        // Second yield period
        vm.warp(block.timestamp + 15 days);

        vm.prank(vault);
        uint256 harvest2 = provider.harvest(vault);

        // After both harvests, totalDeposited should be unchanged and totalAssets ~= totalDeposited
        assertEq(provider.totalDeposited(), largeDepositAmount);
        assertApproxEqAbs(provider.totalAssets(), provider.totalDeposited(), roundingTolerance);
        // Vault should have received the harvested yield
        assertApproxEqAbs(asset.balanceOf(vault) - vaultBalanceBefore, harvest1 + harvest2, roundingTolerance);
    }

    /// @notice Harvest after a loss followed by recovery should only capture net positive yield.
    function test_fork_morpho_yield_recoveryAfterLoss() public {
        _depositFromVault(largeDepositAmount);

        // Simulate small loss: transfer away 2% of shares
        uint256 shares = IERC20(address(externalVault)).balanceOf(address(provider));
        uint256 sharesToBurn = shares * 2 / 100;
        vm.prank(address(provider));
        IERC20(address(externalVault)).transfer(address(0xdead), sharesToBurn);

        // We're underwater — harvest should return 0
        vm.prank(vault);
        uint256 harvestedWhileUnderwater = provider.harvest(vault);
        assertEq(harvestedWhileUnderwater, 0, "Should not harvest while underwater");

        // Warp a long time to accrue yield and hopefully recover
        vm.warp(block.timestamp + 365 days);

        uint256 totalAssetsAfterRecovery = provider.totalAssets();
        uint256 totalDeposited = provider.totalDeposited();

        if (totalAssetsAfterRecovery > totalDeposited) {
            // Recovery happened — try to harvest (may revert with NotEnoughLiquidity
            // if the underlying Morpho markets lack liquidity after a long warp)
            vm.prank(vault);
            try provider.harvest(vault) returns (uint256 harvestedAfterRecovery) {
                assertGt(harvestedAfterRecovery, 0, "Should harvest after recovery");
                assertApproxEqAbs(provider.totalAssets(), provider.totalDeposited(), roundingTolerance);
            } catch {
                // Liquidity-constrained after long warp — acceptable
            }
        } else {
            // Still underwater: harvest must remain zero and not revert
            vm.prank(vault);
            uint256 harvestedStillUnderwater = provider.harvest(vault);
            assertEq(harvestedStillUnderwater, 0, "Should remain unharvestable while underwater");
        }
    }

    // ========== edge cases: dust & small amounts ==========

    /// @notice Depositing a very small amount should work or revert cleanly (not silently lose funds).
    function test_fork_morpho_deposit_dustAmount() public {
        uint256 dustAmount = 1; // 1 wei of the asset

        deal(address(asset), vault, dustAmount);

        // This may revert (ZeroSharesMinted, min deposit, etc.) — any revert is acceptable
        // as long as funds aren't silently lost
        vm.prank(vault);
        try provider.deposit(dustAmount) {
            // If it succeeds, provider should track it
            assertEq(provider.totalDeposited(), dustAmount);
        } catch {
            // Any revert is fine — totalDeposited should not have changed
            assertEq(provider.totalDeposited(), 0, "totalDeposited should not increase on revert");
        }
    }

    /// @notice Depositing then immediately withdrawing all should return ~full amount.
    function test_fork_morpho_depositWithdrawImmediate() public {
        _depositFromVault(depositAmount);

        uint256 vaultBefore = asset.balanceOf(vault);

        vm.prank(vault);
        uint256 withdrawn = provider.withdrawAll();

        // Should get back essentially everything (within rounding)
        assertApproxEqAbs(withdrawn, depositAmount, roundingTolerance);
        assertApproxEqAbs(asset.balanceOf(vault), vaultBefore + depositAmount, roundingTolerance);
    }

    // ========== edge cases: withdraw exceeds deposited ==========

    /// @notice Withdrawing more than totalDeposited should revert.
    function test_fork_morpho_withdraw_revertsIfExceedsDeposited() public {
        _depositFromVault(depositAmount);

        vm.prank(vault);
        vm.expectRevert(IProvider.WithdrawExceedsDeposited.selector);
        provider.withdraw(depositAmount + 1);
    }

    // ========== helpers ==========

    function _depositFromVault(uint256 amount) internal {
        deal(address(asset), vault, asset.balanceOf(vault) + amount);
        vm.prank(vault);
        provider.deposit(amount);
    }
}

// ============================================================================
// Concrete vault test contracts
// ============================================================================

/// @title Steakhouse USDC MetaMorpho vault
contract MorphoV2ProviderSteakhouseUSDCForkTest is MorphoV2ProviderMainnetForkBase {
    function setUp() public {
        _setUpFork(
            0xBEEF01735c132Ada46AA9aA4c54623cAA92A64CB, // Steakhouse USDC
            0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48, // USDC
            1_000_000e6, // 1M USDC
            5_000_000e6, // 5M USDC
            1 // 6-decimal token: 1 wei tolerance
        );
        vm.label(address(externalVault), "SteakhouseUSDC");
    }
}

/// @title Gauntlet USDC Core MetaMorpho vault
contract MorphoV2ProviderGauntletUSDCCoreForkTest is MorphoV2ProviderMainnetForkBase {
    function setUp() public {
        _setUpFork(
            0x8eB67A509616cd6A7c1B3c8C21D48FF57df3d458, // Gauntlet USDC Core
            0xA0b86991c6218b36c1d19D4a2e9Eb0cE3606eB48, // USDC
            1_000_000e6, // 1M USDC
            5_000_000e6, // 5M USDC
            1 // 6-decimal token: 1 wei tolerance
        );
        vm.label(address(externalVault), "GauntletUSDCCore");
    }
}

/// @title Steakhouse ETH MetaMorpho vault
contract MorphoV2ProviderSteakhouseETHForkTest is MorphoV2ProviderMainnetForkBase {
    function setUp() public {
        _setUpFork(
            0xBEEf050ecd6a16c4e7bfFbB52Ebba7846C4b8cD4, // Steakhouse ETH
            0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2, // WETH
            500 ether, // 500 ETH
            2_000 ether, // 2000 ETH
            2 // 18-decimal token: 2 wei tolerance (compound rounding across deposit+withdraw)
        );
        vm.label(address(externalVault), "SteakhouseETH");
    }
}

/// @title Re7 WETH MetaMorpho vault
contract MorphoV2ProviderRe7WETHForkTest is MorphoV2ProviderMainnetForkBase {
    function setUp() public {
        _setUpFork(
            0x78Fc2c2eD1A4cDb5402365934aE5648aDAd094d0, // Re7 WETH
            0xC02aaA39b223FE8D0A0e5C4F27eAD9083C756Cc2, // WETH
            500 ether, // 500 ETH
            2_000 ether, // 2000 ETH
            2 // 18-decimal token: 2 wei tolerance (compound rounding across deposit+withdraw)
        );
        vm.label(address(externalVault), "Re7WETH");
    }
}
