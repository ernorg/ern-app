// SPDX-License-Identifier: MIT
pragma solidity ^0.8.25;

import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {ErnVaultV2} from "src/ErnVaultV2.sol";
import {IErnVaultV2} from "src/interfaces/IErnVaultV2.sol";
import {HodlProvider} from "src/providers/HodlProvider.sol";
import {BaseTest} from "./Base.t.sol";

contract VaultInitializeTest is BaseTest {
    function _deployUninitializedVault() internal returns (ErnVaultV2 v) {
        ErnVaultV2 impl = new ErnVaultV2();
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), bytes(""));
        v = ErnVaultV2(address(proxy));
    }

    function test_revert_assetEqualsRewardToken() public {
        ErnVaultV2 v = _deployUninitializedVault();

        address[] memory providers = new address[](1);
        providers[0] = address(new HodlProvider(address(v), address(usdc)));

        uint256[] memory allocations = new uint256[](1);
        allocations[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.AssetEqualsRewardToken.selector);
        v.initialize(
            address(usdc),
            address(usdc),
            address(swapRouter),
            providers,
            allocations,
            7 days,
            500,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 USDC WBTC",
            "ernV2-USDC-WBTC"
        );
    }

    function test_initialize_emptyName_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(new HodlProvider(address(v), address(usdc)));
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.EmptyString.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "",
            "ernV2-USDC-WBTC"
        );
    }

    function test_initialize_emptySymbol_reverts() public {
        ErnVaultV2 v = _deployUninitializedVault();
        address[] memory providers = new address[](1);
        providers[0] = address(new HodlProvider(address(v), address(usdc)));
        uint256[] memory allocs = new uint256[](1);
        allocs[0] = 10_000;

        vm.prank(owner);
        vm.expectRevert(IErnVaultV2.EmptyString.selector);
        v.initialize(
            address(usdc),
            address(wbtc),
            address(swapRouter),
            providers,
            allocs,
            REWARD_DURATION,
            PROTOCOL_FEE_BPS,
            owner,
            owner,
            address(timelock),
            "Ern Vault V2 USDC WBTC",
            ""
        );
    }
}
