// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";

import {IProvider} from "src/interfaces/IProvider.sol";
import {Provider} from "src/Provider.sol";
import {MorphoV2Provider} from "src/providers/MorphoV2Provider.sol";
import {MockERC20} from "./mocks/MockERC20.sol";
import {MockERC4626Vault} from "./mocks/MockERC4626Vault.sol";
import {MockAccessControlVault} from "./mocks/MockAccessControlVault.sol";
import {MockMerklDistributor} from "./mocks/MockMerklDistributor.sol";

contract MorphoV2ProviderTest is Test {
    MorphoV2Provider public provider;
    MockERC20 public usdc;
    MockERC4626Vault public externalVault;

    // claimMerkl infrastructure
    MockAccessControlVault public vaultAC;
    MockMerklDistributor public distributor;
    MockERC20 public morpho;

    address public admin;
    address public harvester;
    address public alice;

    function setUp() public {
        admin = makeAddr("admin");
        harvester = makeAddr("harvester");
        alice = makeAddr("alice");

        usdc = new MockERC20("USD Coin", "USDC", 6);
        morpho = new MockERC20("Morpho", "MORPHO", 18);
        externalVault = new MockERC4626Vault(address(usdc));

        // Deploy a vault mock with AccessControl
        vaultAC = new MockAccessControlVault(admin);
        vm.prank(admin);
        vaultAC.grantHarvester(harvester);

        provider = new MorphoV2Provider(address(vaultAC), address(usdc), address(externalVault));

        // Fund the vault and approve the provider
        usdc.mint(address(vaultAC), 10_000_000e6);
        vm.prank(address(vaultAC));
        usdc.approve(address(provider), type(uint256).max);

        // Set up Merkl distributor
        distributor = new MockMerklDistributor();
    }

    // ========== constructor ==========

    function test_constructor_setsImmutables() public view {
        assertEq(provider.vault(), address(vaultAC));
        assertEq(provider.asset(), address(usdc));
        assertEq(address(provider.externalVault()), address(externalVault));
    }

    function test_constructor_revertsOnZeroExternalVault() public {
        vm.expectRevert(IProvider.ZeroAddress.selector);
        new MorphoV2Provider(address(vaultAC), address(usdc), address(0));
    }

    function test_constructor_revertsOnAssetMismatch() public {
        MockERC20 weth = new MockERC20("Wrapped ETH", "WETH", 18);
        MockERC4626Vault wrongVault = new MockERC4626Vault(address(weth));

        vm.expectRevert(IProvider.AssetMismatch.selector);
        new MorphoV2Provider(address(vaultAC), address(usdc), address(wrongVault));
    }

    // ========== name ==========

    function test_name_includesExternalVaultName() public view {
        assertEq(provider.name(), "Ern Provider - ERC4626 - Mock ERC4626 Vault");
    }

    // ========== basic deposit/withdraw ==========

    function test_deposit_withdraw_roundtrip() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        assertEq(provider.totalAssets(), 1000e6);
        assertEq(provider.totalDeposited(), 1000e6);

        uint256 vaultBefore = usdc.balanceOf(address(vaultAC));

        vm.prank(address(vaultAC));
        provider.withdraw(1000e6);

        assertEq(usdc.balanceOf(address(vaultAC)), vaultBefore + 1000e6);
        assertEq(provider.totalAssets(), 0);
        assertEq(provider.totalDeposited(), 0);
    }

    // ========== harvest ==========

    function test_harvest_withdrawsYield() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        // Simulate yield
        usdc.mint(address(externalVault), 50e6);

        uint256 vaultBefore = usdc.balanceOf(address(vaultAC));

        vm.prank(address(vaultAC));
        uint256 yieldAmount = provider.harvest(address(vaultAC));

        assertApproxEqAbs(yieldAmount, 50e6, 1);
        assertApproxEqAbs(usdc.balanceOf(address(vaultAC)), vaultBefore + 50e6, 1);
        assertEq(provider.totalDeposited(), 1000e6);
    }

    // ========== claimMerkl helpers ==========

    function _buildClaimArgs(address token, uint256 amount)
        internal
        pure
        returns (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs)
    {
        tokens = new address[](1);
        tokens[0] = token;
        amounts = new uint256[](1);
        amounts[0] = amount;
        proofs = new bytes32[][](1);
        proofs[0] = new bytes32[](0);
    }

    // ========== claimMerkl ==========

    function test_claimMerkl_claimsTokensToProvider() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        // Fund distributor with MORPHO reward tokens
        uint256 claimAmount = 100e18;
        morpho.mint(address(distributor), claimAmount);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), claimAmount);

        vm.prank(harvester);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);

        // Tokens should be sitting in the provider, recoverable via rescue
        assertEq(morpho.balanceOf(address(provider)), claimAmount);
    }

    function test_claimMerkl_multipleTokens_batchWorks() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        MockERC20 rewardB = new MockERC20("RewardB", "RWB", 18);

        // Fund distributor
        morpho.mint(address(distributor), 50e18);
        rewardB.mint(address(distributor), 30e18);

        address[] memory tokens = new address[](2);
        tokens[0] = address(morpho);
        tokens[1] = address(rewardB);
        uint256[] memory amounts = new uint256[](2);
        amounts[0] = 50e18;
        amounts[1] = 30e18;
        bytes32[][] memory proofs = new bytes32[][](2);
        proofs[0] = new bytes32[](0);
        proofs[1] = new bytes32[](0);

        vm.prank(harvester);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);

        assertEq(morpho.balanceOf(address(provider)), 50e18);
        assertEq(rewardB.balanceOf(address(provider)), 30e18);
    }

    function test_claimMerkl_onlyHarvesterOrAdmin() public {
        morpho.mint(address(distributor), 100e18);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 100e18);

        vm.prank(alice);
        vm.expectRevert(Provider.NotHarvester.selector);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);
    }

    function test_claimMerkl_adminCanCall() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        morpho.mint(address(distributor), 100e18);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 100e18);

        // admin has DEFAULT_ADMIN_ROLE
        vm.prank(admin);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);

        assertEq(morpho.balanceOf(address(provider)), 100e18);
    }

    function test_claimMerkl_revertsOnArrayLengthMismatch() public {
        address[] memory tokens = new address[](2);
        tokens[0] = address(morpho);
        tokens[1] = address(morpho);
        uint256[] memory amounts = new uint256[](1); // mismatch
        amounts[0] = 100e18;
        bytes32[][] memory proofs = new bytes32[][](2);
        proofs[0] = new bytes32[](0);
        proofs[1] = new bytes32[](0);

        vm.prank(harvester);
        vm.expectRevert(Provider.ArrayLengthMismatch.selector);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);
    }

    function test_claimMerkl_revertsIfDistributorReverts() public {
        distributor.setShouldRevert(true);
        morpho.mint(address(distributor), 100e18);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 100e18);

        vm.prank(harvester);
        vm.expectRevert("MockMerklDistributor: revert");
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);
    }

    function test_claimMerkl_zeroClaim_noRevert() public {
        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 0);

        vm.prank(harvester);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);
    }

    function test_claimMerkl_tokensRescuableAfterClaim() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        // Claim MORPHO rewards
        morpho.mint(address(distributor), 100e18);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 100e18);

        vm.prank(harvester);
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);

        // Admin can rescue the claimed tokens
        vm.prank(admin);
        provider.rescue(address(morpho), admin);

        assertEq(morpho.balanceOf(admin), 100e18);
        assertEq(morpho.balanceOf(address(provider)), 0);
    }

    function test_claimMerkl_emitsEvent() public {
        vm.prank(address(vaultAC));
        provider.deposit(1000e6);

        morpho.mint(address(distributor), 100e18);

        (address[] memory tokens, uint256[] memory amounts, bytes32[][] memory proofs) =
            _buildClaimArgs(address(morpho), 100e18);

        vm.prank(harvester);
        vm.expectEmit(true, false, false, true);
        emit Provider.MerklRewardsClaimed(address(distributor));
        provider.claimMerkl(address(distributor), tokens, amounts, proofs);
    }
}
