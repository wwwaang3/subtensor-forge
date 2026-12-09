// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./TestBase.sol";
import "../contracts/interfaces/IAlpha.sol";
import "../contracts/interfaces/IStakingV2.sol";
import "../contracts/interfaces/SubtensorAddresses.sol";
import "../contracts/mocks/FinneyHydratedState.sol";
import "../contracts/examples/SafeAlphaVault.sol";

/// @title FinneyHydratedParityTest
/// @notice Offline Foundry parity suite hydrated directly from live Finney Mainnet block 9684104 (`docs/finney-snapshot.json`, chainId 964).
contract FinneyHydratedParityTest is TestBase, FinneyHydratedState {
    uint256 internal constant LIVE_SN1_ONE_TAO_QUOTE = 194_928_517_559;

    SafeAlphaVault internal vault;
    address internal alice = address(0xCAFE);

    function setUp() public {
        vm.chainId(SubtensorAddresses.FINNEY_CHAIN_ID);
        vm.roll(FINNEY_SNAPSHOT_BLOCK);
        etchSubtensorPrecompiles();
        seedFinneyHydrated();
        vault = new SafeAlphaVault();
        vm.deal(alice, 100 ether);
    }

    function testHydrated_SafeAlphaVaultOnFinneyBlock9684104() public {
        assertEq(block.chainid, SubtensorAddresses.FINNEY_CHAIN_ID, "Expected Finney chainId 964");
        assertEq(block.number, FINNEY_SNAPSHOT_BLOCK, "Expected hydrated Finney block 9684104");

        MockStakingV2Precompile mockStaking = MockStakingV2Precompile(SubtensorAddresses.STAKING_V2);
        bytes32 vaultColdkey = mockStaking.mockColdkey(address(vault));

        vm.prank(alice);
        (uint64 taoRao, uint256 limitPrice) = vault.stakeSafeTaoForAlpha{value: 2 ether}(
            1,
            0,
            LIVE_SN1_UID0_HOTKEY,
            300
        );
        assertEq(uint256(taoRao), 2e9, "2 TAO == 2e9 rao");
        assertGt(limitPrice, 0, "limitPrice > 0");
        assertGt(
            IStakingV2(SubtensorAddresses.STAKING_V2).getStake(LIVE_SN1_UID0_HOTKEY, vaultColdkey, 1),
            0,
            "Hydrated Finney block should credit staked alpha"
        );
    }

    function testHydrated_MonotonicSlippageAcrossAllFourSubnets() public view {
        IAlpha alpha = IAlpha(SubtensorAddresses.ALPHA);
        uint16[4] memory netuids = [uint16(1), uint16(8), uint16(19), uint16(64)];
        for (uint256 i = 0; i < netuids.length; i++) {
            uint16 uid = netuids[i];
            assertGt(uint256(alpha.getTaoInPool(uid)), 0, "Hydrated subnet must have TAO reserve");
            uint256 q1 = alpha.simSwapTaoForAlpha(uid, 1e9);
            uint256 q10 = alpha.simSwapTaoForAlpha(uid, 10e9);
            uint256 q50 = alpha.simSwapTaoForAlpha(uid, 50e9);
            assertGt(q1, 0, "1 TAO quote > 0");
            assertGt(q10, q1, "10 TAO quote > 1 TAO quote");
            assertGt(q50, q10, "50 TAO quote > 10 TAO quote");
            assertLt(q10, q1 * 10, "10 TAO order exhibits constant-product slippage");
            assertLt(q50, q10 * 5, "50 TAO order exhibits monotonic effective-price decay");
        }
    }

    function testHydrated_Sn1OneTaoQuoteMatchesLiveFinneyWithinHalfPercent() public view {
        uint256 simQuote = IAlpha(SubtensorAddresses.ALPHA).simSwapTaoForAlpha(1, 1e9);
        uint256 diff = simQuote > LIVE_SN1_ONE_TAO_QUOTE
            ? simQuote - LIVE_SN1_ONE_TAO_QUOTE
            : LIVE_SN1_ONE_TAO_QUOTE - simQuote;
        assertLt(diff * 10_000, LIVE_SN1_ONE_TAO_QUOTE * 50, "Sim quote must stay within 0.5% of live Finney block 9684104");
    }
}
