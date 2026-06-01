// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {Test} from "forge-std/Test.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

import {Provider} from "src/Provider.sol";
import {AaveV3Provider} from "src/providers/AaveV3Provider.sol";
import {IRewardsController} from "src/interfaces/IRewardsController.sol";
import {MockAccessControlVault} from "../mocks/MockAccessControlVault.sol";

/// @dev Extended interface for querying reward token lists (view-only, not in production interface)
interface IRewardsControllerFork is IRewardsController {
    function getRewardsByAsset(address asset) external view returns (address[] memory);
}

/// @title AaveV3ProviderClaimRewardsForkBase
/// @notice Abstract base for claimRewards fork tests. Override virtual getters per chain.
///         Reward tokens are claimed and left in the provider for off-chain rescue.
abstract contract AaveV3ProviderClaimRewardsForkBase is Test {
    AaveV3Provider internal provider;
    MockAccessControlVault internal vaultAC;
    IERC20 internal receiptToken;

    address internal admin = makeAddr("admin");
    address internal harvester = makeAddr("harvester");
    address internal nobody = makeAddr("nobody");

    // ──────────────────────────────────────────────
    //  Chain-specific — override in concrete tests
    // ──────────────────────────────────────────────
    function _rpcEnvVar() internal pure virtual returns (string memory);
    function _pool() internal pure virtual returns (address);
    function _usdc() internal pure virtual returns (address);
    function _forkBlock() internal pure virtual returns (uint256);
    function _rewardsController() internal pure virtual returns (address);

    function setUp() public {
        string memory rpcUrl;
        try vm.envString(_rpcEnvVar()) returns (string memory url) {
            rpcUrl = url;
        } catch {
            require(!vm.envOr("CI", false), string.concat(_rpcEnvVar(), " must be set in CI"));
            vm.skip(true);
            return;
        }

        uint256 blockNum = _forkBlock();
        if (blockNum > 0) {
            vm.createSelectFork(rpcUrl, blockNum);
        } else {
            vm.createSelectFork(rpcUrl);
        }

        // Deploy MockAccessControlVault with admin
        vaultAC = new MockAccessControlVault(admin);
        vm.prank(admin);
        vaultAC.grantHarvester(harvester);

        // Deploy provider with vault = MockAccessControlVault
        provider = new AaveV3Provider(address(vaultAC), _usdc(), _pool());
        receiptToken = provider.receiptToken();

        // Approve provider to spend vault's USDC
        vm.prank(address(vaultAC));
        IERC20(_usdc()).approve(address(provider), type(uint256).max);

        // Labels
        vm.label(address(provider), "AaveV3Provider");
        vm.label(address(vaultAC), "MockAccessControlVault");
        vm.label(address(receiptToken), "receiptToken");
        vm.label(_usdc(), "USDC");
        vm.label(_rewardsController(), "RewardsController");
    }

    // ──────────────────────────────────────────────
    //  Tests
    // ──────────────────────────────────────────────

    /// @notice Deposit, warp, call claimRewards — should not revert regardless of reward amount.
    function test_fork_claimRewards_realController_noRevert() public {
        _depositFromVault(1_000_000e6);

        vm.warp(block.timestamp + 30 days);

        vm.prank(harvester);
        provider.claimRewards(_rewardsController());

        // Verify reward tokens landed in the provider (if any accrued)
        address[] memory rewardTokens = _getRewardTokens();
        for (uint256 i; i < rewardTokens.length; ++i) {
            uint256 bal = IERC20(rewardTokens[i]).balanceOf(address(provider));
            if (bal > 0) {
                emit log_named_address("Reward token claimed", rewardTokens[i]);
                emit log_named_uint("Amount", bal);
            }
        }
    }

    /// @notice Verify claimed tokens are rescuable by admin.
    function test_fork_claimRewards_tokensAreRescuable() public {
        _depositFromVault(1_000_000e6);

        vm.warp(block.timestamp + 30 days);

        vm.prank(harvester);
        provider.claimRewards(_rewardsController());

        address[] memory rewardTokens = _getRewardTokens();
        for (uint256 i; i < rewardTokens.length; ++i) {
            uint256 bal = IERC20(rewardTokens[i]).balanceOf(address(provider));
            if (bal > 0) {
                vm.prank(admin);
                provider.rescue(rewardTokens[i], admin);
                assertEq(IERC20(rewardTokens[i]).balanceOf(admin), bal);
            }
        }
    }

    /// @notice Verify NotHarvester revert from unprivileged address.
    function test_fork_claimRewards_accessControl() public {
        _depositFromVault(1_000_000e6);

        vm.prank(nobody);
        vm.expectRevert(Provider.NotHarvester.selector);
        provider.claimRewards(_rewardsController());
    }

    // ──────────────────────────────────────────────
    //  Helpers
    // ──────────────────────────────────────────────

    function _depositFromVault(uint256 amount) internal {
        deal(_usdc(), address(vaultAC), amount);
        vm.prank(address(vaultAC));
        provider.deposit(amount);
    }

    function _getRewardTokens() internal view returns (address[] memory) {
        return IRewardsControllerFork(_rewardsController()).getRewardsByAsset(address(receiptToken));
    }
}
