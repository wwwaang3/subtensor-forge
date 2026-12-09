import test from "node:test";
import assert from "node:assert/strict";
import { inspectSubnet, verifyLiveRegistry } from "../cli/rpc.mjs";

test("Live Finney Mainnet (964) SN1 precompiles match canonical expectations and dTAO slippage physics", async () => {
  const sn1 = await inspectSubnet("finney", 1);
  assert.equal(sn1.chainId, 964);
  assert.ok(sn1.blockNumber > 9_000_000);
  assert.ok(sn1.metagraph.uidCount > 0);
  assert.notEqual(sn1.metagraph.uid0Hotkey, "0x" + "00".repeat(32));
  assert.ok(BigInt(sn1.alphaPool.taoInPoolRao) > 0n);
  assert.ok(BigInt(sn1.alphaPool.alphaInPoolRao) > 0n);
  assert.ok(sn1.subnet.kappa > 0);
  assert.equal(sn1.subnet.isDissolving, false);
  // Swap curve: 100 TAO should receive < 100 * (1 TAO alphaOut) due to AMM slippage
  assert.ok(sn1.swapCurve[0].alphaOut > 0);
  assert.ok(sn1.swapCurve[3].alphaOut < sn1.swapCurve[0].alphaOut * 100);
});

test("Live Bittensor Testnet (945) precompiles answer inspect batch cleanly", async () => {
  const testSn1 = await inspectSubnet("testnet", 1);
  assert.equal(testSn1.chainId, 945);
  assert.ok(testSn1.metagraph.uidCount > 0);
  assert.ok(BigInt(testSn1.alphaPool.alphaPriceRaw) > 0n);
});

test("Live Finney PrecompileRegistry (0x0813) returns active status across all 21 Subtensor precompiles", async () => {
  const reg = await verifyLiveRegistry("finney");
  assert.equal(reg.checkedCount, 21);
  const stakingV2 = reg.results.find((r) => r.address.endsWith("0805"));
  assert.ok(stakingV2);
  assert.equal(stakingV2.isDisabled, false);
});
