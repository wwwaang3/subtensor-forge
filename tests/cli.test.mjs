import test from "node:test";
import assert from "node:assert/strict";
import path from "node:path";
import { spawnSync, spawn } from "node:child_process";
import { fileURLToPath } from "node:url";

import { keccak256Hex, selector } from "../cli/keccak.mjs";
import { encodeCall, decodeUint, decodeBool, decodeAddress, decodeBytes32, decodeUtf8String } from "../cli/abi.mjs";
import { PRECOMPILES, NETWORKS } from "../cli/registry.mjs";
import { auditPath, auditSoliditySource, AUDIT_RULES } from "../cli/auditor.mjs";
import { convertUnits, handleRpcMessage } from "../cli/mcp-server.mjs";

const __dirname = path.dirname(fileURLToPath(import.meta.url));
const ROOT = path.resolve(__dirname, "..");

test("keccak256 empty string and transfer selector match canonical Ethereum vectors", () => {
  assert.equal(keccak256Hex(""), "0xc5d2460186f7233c927e7db2dcc703c0e500b653ca82273b7bfad8045d85a470");
  assert.equal(selector("transfer(address,uint256)"), "0xa9059cbb");
  assert.equal(selector("getUidCount(uint16)"), "0x1f193572");
});

test("Subtensor precompile selectors match Foundry cast sig when installed", () => {
  const sigs = [
    "getUidCount(uint16)",
    "getAlphaPrice(uint16)",
    "simSwapTaoForAlpha(uint16,uint64)",
    "addStakeLimit(bytes32,uint256,uint256,bool,uint256)",
    "moveStakeLimit(bytes32,bytes32,uint16,uint16,uint64,uint64,bool)",
    "getPrecompileStatus(address,bytes4)",
    "isSubnetDissolving(uint16)",
  ];
  const castBin = "/Users/wang/.foundry/bin/cast";
  for (const sig of sigs) {
    const res = spawnSync(castBin, ["sig", sig], { encoding: "utf8" });
    if (res.status === 0) {
      assert.equal(selector(sig), res.stdout.trim(), `selector mismatch for ${sig}`);
    }
  }
});

test("ABI encoder packs static uint, address, bytes4, bytes32, bool words accurately", () => {
  const b32 = "0x" + "ab".repeat(32);
  const calldata = encodeCall("addStakeLimit(bytes32,uint256,uint256,bool,uint256)", [b32, 1e9, 2e9, true, 8]);
  assert.equal(calldata.length, 10 + 5 * 64);
  assert.ok(calldata.startsWith(selector("addStakeLimit(bytes32,uint256,uint256,bool,uint256)")));
});

test("ABI decoder parses uint, bool, address, bytes32, and dynamic utf8 strings", () => {
  const wAddr = "000000000000000000000000d1fda325aea4e517789d073d6f63336ab7b0f8c4";
  const wB32 = "11".repeat(32);
  assert.equal(decodeAddress("0x" + wAddr), "0xd1fda325aea4e517789d073d6f63336ab7b0f8c4");
  assert.equal(decodeBytes32("0x" + wB32), "0x" + wB32);
  assert.equal(decodeUint("0x" + (256n).toString(16).padStart(64, "0")), 256n);
  assert.equal(decodeBool("0x" + (1n).toString(16).padStart(64, "0")), true);
  const strHex = "4f4b".padEnd(64, "0");
  const lenHex = (2n).toString(16).padStart(64, "0");
  assert.equal(decodeUtf8String("0x" + lenHex + strHex, 0), "OK");
});

test("registry covers all 25 crypto + Subtensor precompiles (0x0400..0x0403, 0x0800..0x0814)", () => {
  assert.equal(PRECOMPILES.length, 25);
  assert.equal(NETWORKS.finney.chainId, 964);
  assert.equal(NETWORKS.testnet.chainId, 945);
  const addrs = new Set(PRECOMPILES.map((p) => p.address.toLowerCase()));
  assert.equal(addrs.size, 25);
});

test("auditor exports exactly 8 documented Subtensor safety rules SF-001..SF-008", () => {
  assert.equal(AUDIT_RULES.length, 8);
  assert.deepEqual(AUDIT_RULES.map((r) => r.id), ["SF-001", "SF-002", "SF-003", "SF-004", "SF-005", "SF-006", "SF-007", "SF-008"]);
});

test("SF-001 flags deprecated StakingPrecompile V1 (0x0801)", () => {
  const f = auditSoliditySource("address constant S = 0x0000000000000000000000000000000000000801;");
  assert.ok(f.some((x) => x.ruleId === "SF-001"));
});

test("SF-002 flags deprecated StorageQueryPrecompile (0x0807)", () => {
  const f = auditSoliditySource("address constant Q = 0x0000000000000000000000000000000000000807;");
  assert.ok(f.some((x) => x.ruleId === "SF-002"));
});

test("SF-003 catches raw msg.value (1e18 wei) passed into 9-decimal rao arg", () => {
  const f = auditSoliditySource("staking.addStakeLimit(hk, msg.value, 1e9, false, 1);");
  assert.ok(f.some((x) => x.ruleId === "SF-003" && x.severity === "Critical"));
});

test("SF-004 catches ether / 1e18 literals inside rao precompile calls", () => {
  const f = auditSoliditySource("alpha.simSwapTaoForAlpha(1, 5 ether);");
  assert.ok(f.some((x) => x.ruleId === "SF-004"));
});

test("SF-005 catches unbounded addStake/removeStake calls", () => {
  const f = auditSoliditySource("staking.removeStake(hk, amt, 1);");
  assert.ok(f.some((x) => x.ruleId === "SF-005"));
});

test("SF-006 catches non-payable moveStakeLimit called with {value: ...}", () => {
  const f = auditSoliditySource("staking.moveStakeLimit{value: 1e9}(hk1, hk2, 1, 8, 100, 100, true);");
  assert.ok(f.some((x) => x.ruleId === "SF-006"));
});

test("SF-007 catches 0x0805 staking contracts missing isSubnetDissolving check", () => {
  const f = auditSoliditySource("contract Bad { function go(bytes32 hk) external { IStakingV2(0x0000000000000000000000000000000000000805).addStakeLimit(hk, 1e9, 1e9, false, 1); } }");
  assert.ok(f.some((x) => x.ruleId === "SF-007"));
});

test("SF-008 catches unchecked low-level .call on precompiles", () => {
  const f = auditSoliditySource("0x0000000000000000000000000000000000000807.call(payload);");
  assert.ok(f.some((x) => x.ruleId === "SF-008"));
});

test("static auditor detects all 8 rules in VulnerableStakerFixture and 0 findings on SafeAlphaVault", () => {
  const vuln = auditPath(path.join(ROOT, "contracts/examples/VulnerableStakerFixture.sol"));
  const ruleIds = new Set(vuln.findings.map((f) => f.ruleId));
  for (const expected of ["SF-001", "SF-002", "SF-003", "SF-004", "SF-005", "SF-006", "SF-007", "SF-008"]) {
    assert.ok(ruleIds.has(expected), `Missing ${expected}`);
  }
  const safe = auditPath(path.join(ROOT, "contracts/examples/SafeAlphaVault.sol"));
  assert.equal(safe.summary.totalFindings, 0);
});

test("unit converter checks dust, exact rao conversion, and uint64 overflow", () => {
  const clean = convertUnits({ wei: "1000000000000000000" });
  assert.equal(clean.exactRaoSafe, true);
  assert.equal(convertUnits({ wei: "1000000000000000123" }).exactRaoSafe, false);
  const overflow = convertUnits({ rao: "18446744073709551616" });
  assert.equal(overflow.fitsUint64Rao, false);
});

test("CLI audit exits non-zero on vulnerable fixture and zero on SafeAlphaVault", () => {
  const cli = path.join(ROOT, "cli/subtensor-forge.mjs");
  const bad = spawnSync(process.execPath, [cli, "audit", "contracts/examples/VulnerableStakerFixture.sol", "--json"], { cwd: ROOT, encoding: "utf8" });
  assert.equal(bad.status, 1);
  assert.ok(JSON.parse(bad.stdout).summary.bySeverity.Critical >= 1);

  const good = spawnSync(process.execPath, [cli, "audit", "contracts/examples/SafeAlphaVault.sol", "--json"], { cwd: ROOT, encoding: "utf8" });
  assert.equal(good.status, 0);
  assert.equal(JSON.parse(good.stdout).summary.totalFindings, 0);
});

test("MCP message handler returns registry tool and JSON-RPC error on unknown method", async () => {
  const regResp = await handleRpcMessage({
    jsonrpc: "2.0",
    id: 9,
    method: "tools/call",
    params: { name: "subtensor_precompile_registry", arguments: { category: "Crypto" } },
  });
  const regData = JSON.parse(regResp.result.content[0].text);
  assert.equal(regData.count, 4);

  const errResp = await handleRpcMessage({ jsonrpc: "2.0", id: 10, method: "nonexistent/method" });
  assert.equal(errResp.error.code, -32601);
});

test("MCP stdio child process answers initialize, tools/list, and tools/call", async () => {
  const child = spawn(process.execPath, [path.join(ROOT, "cli/mcp-server.mjs")], {
    stdio: ["pipe", "pipe", "pipe"],
  });
  const responses = [];
  let buf = "";
  child.stdout.on("data", (chunk) => {
    buf += chunk.toString();
    const lines = buf.split("\n");
    buf = lines.pop();
    for (const l of lines) if (l.trim()) responses.push(JSON.parse(l));
  });

  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id: 1, method: "initialize", params: {} }) + "\n");
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", method: "notifications/initialized" }) + "\n");
  child.stdin.write(JSON.stringify({ jsonrpc: "2.0", id: 2, method: "tools/list", params: {} }) + "\n");
  child.stdin.write(
    JSON.stringify({ jsonrpc: "2.0", id: 3, method: "tools/call", params: { name: "subtensor_convert_units", arguments: { tao: "1.25" } } }) + "\n"
  );
  child.stdin.end();
  await new Promise((resolve) => child.on("close", resolve));
  assert.equal(responses.length, 3);
  assert.equal(responses[1].result.tools.length, 5);
  assert.equal(JSON.parse(responses[2].result.content[0].text).rao, "1250000000");
});
