// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./TestBase.sol";
import "../contracts/libraries/TaoUnits.sol";
import "../contracts/interfaces/IAlpha.sol";
import "../contracts/interfaces/IMetagraph.sol";
import "../contracts/interfaces/ISubnet.sol";
import "../contracts/interfaces/IStakingV2.sol";
import "../contracts/interfaces/IUidLookup.sol";
import "../contracts/interfaces/IPrecompileRegistry.sol";
import "../contracts/interfaces/SubtensorAddresses.sol";
import "../contracts/mocks/SubtensorPrecompileHarness.sol";
import "../contracts/examples/SafeAlphaVault.sol";

contract UnitMathHarness {
    function toRaoExact(uint256 weiAmt) external pure returns (uint64) {
        return TaoUnits.weiToRaoExact(weiAmt);
    }
    function minOut(uint256 expOut, uint16 bps) external pure returns (uint256) {
        return TaoUnits.minOutWithSlippageBps(expOut, bps);
    }
}

contract SubtensorForgeTest is TestBase, SubtensorPrecompileHarness {
    SafeAlphaVault internal vault;
    UnitMathHarness internal unitHarness;
    address internal alice = address(0xA11CE);

    function setUp() public {
        etchSubtensorPrecompiles();
        seedFinneyMainnetDefaults();
        vault = new SafeAlphaVault();
        unitHarness = new UnitMathHarness();
        vm.deal(alice, 500 ether);
    }

    function test_WeiToRaoExact_Conversions() public pure {
        assertEq(TaoUnits.weiToRaoExact(1 ether), 1_000_000_000, "1 TAO == 1e9 rao");
        assertEq(TaoUnits.weiToRaoExact(1e9), 1, "1e9 wei == 1 rao");
        assertEq(TaoUnits.raoToWei(2_500_000_000), 2.5 ether, "2.5 TAO roundtrip");
    }

    function test_WeiToRaoExact_RevertsOnDust() public {
        vm.expectRevert(abi.encodeWithSelector(TaoUnits.SubRaoDust.selector, 1 ether + 123, 123));
        unitHarness.toRaoExact(1 ether + 123);
    }

    function test_WeiToRaoExact_RevertsOnZeroAndOverflow() public {
        vm.expectRevert(TaoUnits.ZeroAmount.selector);
        unitHarness.toRaoExact(0);

        uint256 hugeWei = (uint256(type(uint64).max) + 1) * 1e9;
        vm.expectRevert(abi.encodeWithSelector(TaoUnits.RaoOverflow.selector, uint256(type(uint64).max) + 1));
        unitHarness.toRaoExact(hugeWei);
    }

    function test_WeiToRaoFloor_ExtractsDust() public pure {
        (uint64 rao, uint256 dust) = TaoUnits.weiToRaoFloor(1.5 ether + 777);
        assertEq(rao, 1_500_000_000, "floored rao mismatch");
        assertEq(dust, 777, "dust remainder mismatch");
    }

    function test_SlippageAndLimitPriceMath() public {
        assertEq(TaoUnits.minOutWithSlippageBps(10_000, 250), 9_750, "2.5% slippage minOut");
        assertEq(TaoUnits.maxLimitPriceRaoPerAlpha(10_000, 200), 10_200, "2% ceiling limit price");
        assertEq(TaoUnits.priceImpactBps(10_000, 10_350), 350, "3.5% price impact");
        vm.expectRevert(abi.encodeWithSelector(TaoUnits.InvalidSlippageBps.selector, 10_000));
        unitHarness.minOut(1_000, 10_000);
    }

    function testFuzz_RaoWeiRoundtrip(uint64 rao) public pure {
        if (rao == 0) return;
        uint256 weiVal = TaoUnits.raoToWei(rao);
        uint64 recovered = TaoUnits.weiToRaoExact(weiVal);
        assertEq(uint256(recovered), uint256(rao), "fuzz roundtrip mismatch");
    }

    function test_MockAlphaPrecompile_FinneyMetricsAndSwapMonotonicity() public view {
        IAlpha alpha = IAlpha(SubtensorAddresses.ALPHA);
        assertEq(uint256(alpha.getRootNetuid()), 0, "root netuid must be 0");
        uint256 spot = alpha.getAlphaPrice(1);
        assertGt(spot, 5_000_000, "SN1 alpha price seeded > 0.005 TAO");

        uint256 out1 = alpha.simSwapTaoForAlpha(1, 1e9);
        uint256 out10 = alpha.simSwapTaoForAlpha(1, 10e9);
        assertGt(out1, 100e9, "1 TAO buys >100 SN1 alpha");
        assertLt(out10, out1 * 10, "constant product slippage makes 10 TAO < 10x single-TAO output");
    }

    function test_MockStakingV2_AddAndRemoveStakeLimit() public {
        IStakingV2 staking = IStakingV2(SubtensorAddresses.STAKING_V2);
        MockStakingV2Precompile mockStaking = MockStakingV2Precompile(SubtensorAddresses.STAKING_V2);
        uint256 quote = IAlpha(SubtensorAddresses.ALPHA).simSwapTaoForAlpha(1, 2e9);
        uint256 execPrice = (2e9 * 1e9) / quote;

        vm.prank(alice);
        staking.addStakeLimit(SN1_VALIDATOR_HOTKEY, 2e9, execPrice + 1_000, false, 1);

        bytes32 coldkey = mockStaking.mockColdkey(alice);
        uint256 stakedAlpha = staking.getStake(SN1_VALIDATOR_HOTKEY, coldkey, 1);
        assertEq(stakedAlpha, quote, "alpha credited should match simulated AMM swap");

        // Unstake half with reasonable floor limit price
        uint256 half = stakedAlpha / 2;
        vm.prank(alice);
        staking.removeStakeLimit(SN1_VALIDATOR_HOTKEY, half, 1, false, 1);
        assertEq(staking.getStake(SN1_VALIDATOR_HOTKEY, coldkey, 1), stakedAlpha - half, "remaining stake mismatch");
    }

    function test_MockStakingV2_RevertsWhenLimitPriceTooTight() public {
        IStakingV2 staking = IStakingV2(SubtensorAddresses.STAKING_V2);
        vm.expectRevert();
        vm.prank(alice);
        staking.addStakeLimit(SN1_VALIDATOR_HOTKEY, 10e9, 100, false, 1);
    }

    function test_MoveStakeLimit_MovesAlphaAcrossSubnets() public {
        IStakingV2 staking = IStakingV2(SubtensorAddresses.STAKING_V2);
        MockStakingV2Precompile mockStaking = MockStakingV2Precompile(SubtensorAddresses.STAKING_V2);
        bytes32 coldkey = mockStaking.mockColdkey(alice);

        vm.prank(alice);
        staking.addStakeLimit(SN1_VALIDATOR_HOTKEY, 1e9, type(uint64).max, false, 1);
        uint256 initStake = staking.getStake(SN1_VALIDATOR_HOTKEY, coldkey, 1);
        uint64 moveAmt = uint64(initStake / 2);

        vm.prank(alice);
        staking.moveStakeLimit(SN1_VALIDATOR_HOTKEY, SN1_MINER_HOTKEY, 1, 8, moveAmt, 1_000_000_000, false);

        assertEq(staking.getStake(SN1_VALIDATOR_HOTKEY, coldkey, 1), initStake - moveAmt, "origin stake deducted");
        assertEq(staking.getStake(SN1_MINER_HOTKEY, coldkey, 8), moveAmt, "destination stake credited");
    }

    function test_SafeAlphaVault_HappyPath() public {
        MockStakingV2Precompile mockStaking = MockStakingV2Precompile(SubtensorAddresses.STAKING_V2);
        bytes32 vaultColdkey = mockStaking.mockColdkey(address(vault));

        vm.prank(alice);
        (uint64 taoRao, uint256 limitPrice) = vault.stakeSafeTaoForAlpha{value: 5 ether}(1, 0, SN1_VALIDATOR_HOTKEY, 200);
        assertEq(uint256(taoRao), 5e9, "5 ether should map to 5e9 rao");
        assertGt(limitPrice, 5_000_000, "limit price should reflect spot + bps");
        assertGt(
            IStakingV2(SubtensorAddresses.STAKING_V2).getStake(SN1_VALIDATOR_HOTKEY, vaultColdkey, 1),
            0,
            "vault stake must be > 0"
        );
    }

    function test_SafeAlphaVault_RevertsOnSubRaoDust() public {
        vm.expectRevert(abi.encodeWithSelector(TaoUnits.SubRaoDust.selector, 1 ether + 555, 555));
        vm.prank(alice);
        vault.stakeSafeTaoForAlpha{value: 1 ether + 555}(1, 0, SN1_VALIDATOR_HOTKEY, 200);
    }

    function test_SafeAlphaVault_RevertsOnDissolvingSubnet() public {
        MockSubnetPrecompile(SubtensorAddresses.SUBNET).setDissolutionStatus(1, true, true, 4);
        vm.expectRevert(abi.encodeWithSelector(SafeAlphaVault.SubnetIsDissolving.selector, 1));
        vm.prank(alice);
        vault.stakeSafeTaoForAlpha{value: 1 ether}(1, 0, SN1_VALIDATOR_HOTKEY, 200);
    }

    function test_SafeAlphaVault_RevertsOnDisabledPrecompile() public {
        MockPrecompileRegistry(SubtensorAddresses.PRECOMPILE_REGISTRY).setPrecompileStatus(
            SubtensorAddresses.STAKING_V2,
            false,
            true,
            address(0),
            bytes4(0),
            "Paused by governance"
        );
        vm.expectRevert(abi.encodeWithSelector(SafeAlphaVault.PrecompileDisabled.selector, SubtensorAddresses.STAKING_V2));
        vm.prank(alice);
        vault.stakeSafeTaoForAlpha{value: 1 ether}(1, 0, SN1_VALIDATOR_HOTKEY, 200);
    }

    function test_SafeAlphaVault_RevertsOnNonValidatorHotkey() public {
        vm.expectRevert(abi.encodeWithSelector(SafeAlphaVault.HotkeyNotActiveValidator.selector, 1, 1));
        vm.prank(alice);
        vault.stakeSafeTaoForAlpha{value: 1 ether}(1, 1, SN1_MINER_HOTKEY, 200);
    }

    function test_SafeAlphaVault_RevertsOnExcessSlippage() public {
        // Shallow pool so 100 TAO impact far exceeds 10 bps
        MockAlphaPrecompile(SubtensorAddresses.ALPHA).setPool(8, 200e9, 10_000e9, 0, 1);
        MockMetagraphPrecompile(SubtensorAddresses.METAGRAPH).setNeuron(
            8, 0, SN1_VALIDATOR_HOTKEY, bytes32(uint256(1)), 100e9, true, 65_000, true
        );
        vm.expectRevert();
        vm.prank(alice);
        vault.stakeSafeTaoForAlpha{value: 100 ether}(8, 0, SN1_VALIDATOR_HOTKEY, 10);
    }

    function test_RegistryAndUidLookupMocks() public {
        IPrecompileRegistry.PrecompileStatus memory stV1 = IPrecompileRegistry(
            SubtensorAddresses.PRECOMPILE_REGISTRY
        ).getPrecompileStatus(SubtensorAddresses.STAKING_V1, bytes4(0));
        assertTrue(stV1.isDeprecated, "0x0801 should be deprecated");
        assertEq(stV1.newPrecompile, SubtensorAddresses.STAKING_V2, "0x0801 migration target should be 0x0805");

        MockUidLookupPrecompile lookup = MockUidLookupPrecompile(SubtensorAddresses.UID_LOOKUP);
        lookup.setAssociation(1, 7, alice, 4_500_000);
        (bool exists, address evmAddr, uint64 blk) = IUidLookup(SubtensorAddresses.UID_LOOKUP).getAssociatedEvmAddress(1, 7);
        assertTrue(exists, "association should exist");
        assertEq(evmAddr, alice, "associated EVM address mismatch");
        assertEq(uint256(blk), 4_500_000, "associated block mismatch");
    }

    function test_GetStakeInfoForColdkey_DuplicateHotkeyReverts() public {
        IStakingV2 staking = IStakingV2(SubtensorAddresses.STAKING_V2);
        bytes32[] memory badHotkeys = new bytes32[](2);
        badHotkeys[0] = SN1_VALIDATOR_HOTKEY;
        badHotkeys[1] = SN1_VALIDATOR_HOTKEY;
        vm.expectRevert(MockStakingV2Precompile.DuplicateHotkey.selector);
        staking.getStakeInfoForColdkeyAndNetuid(bytes32(uint256(1)), 1, badHotkeys);
    }
}
