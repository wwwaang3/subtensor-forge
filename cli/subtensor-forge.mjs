#!/usr/bin/env node
import fs from "node:fs";
import path from "node:path";
import { spawnSync } from "node:child_process";
import { PRECOMPILES } from "./registry.mjs";
import { auditPath } from "./auditor.mjs";
import { inspectSubnet, verifyLiveRegistry } from "./rpc.mjs";
import { convertUnits } from "./mcp-server.mjs";

function parseFlags(argv) {
  const flags = { _: [] };
  for (let i = 0; i < argv.length; i++) {
    const a = argv[i];
    if (a.startsWith("--")) {
      const k = a.slice(2);
      const next = argv[i + 1];
      if (next && !next.startsWith("--")) {
        flags[k] = next;
        i++;
      } else {
        flags[k] = true;
      }
    } else {
      flags._.push(a);
    }
  }
  return flags;
}

function generateHydratedSolidity(payload) {
  const poolLines = [];
  const subnetLines = [];
  const metaLines = [];
  for (const s of payload.subnets) {
    poolLines.push(
      `        alpha.setPool(${s.netuid}, ${s.alphaPool.taoInPoolRao}, ${s.alphaPool.alphaInPoolRao}, ${s.alphaPool.alphaOutPoolRao}, ${s.subnet.mechanism});`
    );
    subnetLines.push(
      `        subnet.setSubnetConfig(${s.netuid}, ${s.subnet.kappa}, ${s.subnet.immunityPeriodBlocks}, ${s.subnet.yuma3Enabled}, true, 500_000_000, 100_000_000_000);`
    );
    metaLines.push(`        metagraph.setUidCount(${s.netuid}, ${s.metagraph.uidCount});`);
    if (s.netuid === 1) {
      metaLines.push(
        `        metagraph.setNeuron(1, 0, ${s.metagraph.uid0Hotkey}, bytes32(uint256(0xA1)), 150_000_000_000_000, true, 64_500, true);`
      );
    }
  }
  const firstHotkey = payload.subnets[0]?.metagraph?.uid0Hotkey || "0x" + "11".repeat(32);

  return `// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import "./SubtensorPrecompileHarness.sol";

/// @title FinneyHydratedState
/// @notice Auto-generated from live ${payload.network} block ${payload.blockNumber} (${payload.generatedAtUtc}).
abstract contract FinneyHydratedState is SubtensorPrecompileHarness {
    uint256 internal constant FINNEY_SNAPSHOT_BLOCK = ${payload.blockNumber};
    bytes32 internal constant LIVE_SN1_UID0_HOTKEY = ${firstHotkey};

    function seedFinneyHydrated() internal {
        MockAlphaPrecompile alpha = MockAlphaPrecompile(SubtensorAddresses.ALPHA);
${poolLines.join("\n")}

        MockSubnetPrecompile subnet = MockSubnetPrecompile(SubtensorAddresses.SUBNET);
${subnetLines.join("\n")}

        MockMetagraphPrecompile metagraph = MockMetagraphPrecompile(SubtensorAddresses.METAGRAPH);
${metaLines.join("\n")}
    }
}
`;
}

function usage() {
  console.log(`subtensor-forge v0.1.0 — Bittensor Subtensor EVM Precompile DevKit CLI

Usage:
  subtensor-forge inspect [--net finney|testnet] [--netuid 1] [--json]
  subtensor-forge snapshot [--net finney] [--netuids 1,8,19,64] [--out docs/finney-snapshot.json] [--sol contracts/mocks/FinneyHydratedState.sol]
  subtensor-forge verify-registry [--net finney|testnet] [--json]
  subtensor-forge audit <path> [--json] [--no-fail]
  subtensor-forge convert [--wei N | --rao N | --tao N]
  subtensor-forge registry [--category Subtensor|Crypto] [--json]
  subtensor-forge mcp`);
}

async function main() {
  const [cmd, ...rest] = process.argv.slice(2);
  const flags = parseFlags(rest);

  if (!cmd || cmd === "--help" || cmd === "-h") {
    usage();
    return;
  }

  if (cmd === "inspect") {
    const net = flags.net || "finney";
    const netuid = Number(flags.netuid ?? 1);
    const data = await inspectSubnet(net, netuid);
    if (flags.json) {
      console.log(JSON.stringify(data, null, 2));
      return;
    }
    console.log(`\n=== ${data.network} (chainId=${data.chainId}, block=${data.blockNumber}) | Subnet ${data.netuid} ===`);
    console.log(`Metagraph (0x0802): uidCount=${data.metagraph.uidCount}, uid0Hotkey=${data.metagraph.uid0Hotkey}`);
    console.log(`Subnet    (0x0803): kappa=${data.subnet.kappa}, immunity=${data.subnet.immunityPeriodBlocks}, yuma3=${data.subnet.yuma3Enabled}, dissolving=${data.subnet.isDissolving}`);
    console.log(`AlphaPool (0x0808): spotApprox=${data.alphaPool.alphaPriceTaoApprox} TAO, taoPool=${data.alphaPool.taoInPool} TAO, alphaPool=${data.alphaPool.alphaInPool} α`);
    console.log("Simulated TAO -> Alpha Swap Curve:");
    for (const pt of data.swapCurve) {
      console.log(`  ${String(pt.taoIn).padStart(4)} TAO -> ${pt.alphaOut.toFixed(4)} α  (eff=${pt.effectiveTaoPerAlpha} TAO/α, impact=${pt.priceImpactPct}%)`);
    }
    return;
  }

  if (cmd === "snapshot") {
    const net = flags.net || "finney";
    const netuids = String(flags.netuids || "1,8,19,64").split(",").map((x) => Number(x.trim())).filter(Number.isFinite);
    const subnets = [];
    for (const uid of netuids) {
      subnets.push(await inspectSubnet(net, uid));
    }
    const payload = {
      generatedAtUtc: new Date().toISOString(),
      network: subnets[0]?.network,
      chainId: subnets[0]?.chainId,
      blockNumber: subnets[0]?.blockNumber,
      rpcUrl: subnets[0]?.rpcUrl,
      precompileCount: PRECOMPILES.length,
      subnets,
    };
    const outPath = path.resolve(flags.out || "docs/finney-snapshot.json");
    fs.mkdirSync(path.dirname(outPath), { recursive: true });
    fs.writeFileSync(outPath, JSON.stringify(payload, null, 2));
    console.log(`Saved live ${net} snapshot (block ${payload.blockNumber}, ${subnets.length} subnets) -> ${outPath}`);

    if (flags.sol) {
      const solPath = path.resolve(flags.sol);
      fs.mkdirSync(path.dirname(solPath), { recursive: true });
      fs.writeFileSync(solPath, generateHydratedSolidity(payload));
      console.log(`Generated Solidity hydrated fixture -> ${solPath}`);
    }
    return;
  }

  if (cmd === "verify-registry") {
    const data = await verifyLiveRegistry(flags.net || "finney");
    console.log(JSON.stringify(data, null, 2));
    return;
  }

  if (cmd === "audit") {
    const target = flags._[0] || "contracts";
    const res = auditPath(path.resolve(target));
    if (flags.json) {
      console.log(JSON.stringify(res, null, 2));
    } else {
      console.log(`\nSubtensorForge Audit: scanned ${res.summary.filesScanned} Solidity file(s), found ${res.summary.totalFindings} issue(s) (Critical=${res.summary.bySeverity.Critical}, High=${res.summary.bySeverity.High}, Medium=${res.summary.bySeverity.Medium})`);
      for (const f of res.findings) {
        console.log(`  [${f.severity}] ${f.ruleId} ${f.file}:${f.line} — ${f.detail}`);
      }
    }
    const severe = res.summary.bySeverity.Critical + res.summary.bySeverity.High;
    if (severe > 0 && !flags["no-fail"]) {
      process.exitCode = 1;
    }
    return;
  }

  if (cmd === "convert") {
    console.log(JSON.stringify(convertUnits({ wei: flags.wei, rao: flags.rao, tao: flags.tao }), null, 2));
    return;
  }

  if (cmd === "registry") {
    const cat = flags.category;
    const list = cat ? PRECOMPILES.filter((p) => p.category.toLowerCase() === cat.toLowerCase()) : PRECOMPILES;
    console.log(JSON.stringify({ count: list.length, precompiles: list }, null, 2));
    return;
  }

  if (cmd === "mcp") {
    const mcpPath = path.join(path.dirname(new URL(import.meta.url).pathname), "mcp-server.mjs");
    const res = spawnSync(process.execPath, [mcpPath], { stdio: "inherit" });
    process.exitCode = res.status ?? 0;
    return;
  }

  usage();
  process.exitCode = 1;
}

main().catch((err) => {
  console.error("subtensor-forge error:", err.message || err);
  process.exitCode = 1;
});
