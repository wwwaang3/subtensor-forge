import fs from "node:fs";
import path from "node:path";

/**
 * 8-rule static Solidity analyzer targeting real Bittensor Subtensor EVM pitfalls.
 */
export const AUDIT_RULES = [
  {
    id: "SF-001",
    severity: "High",
    title: "Deprecated StakingPrecompile V1 (0x0801)",
    remediation: "Migrate calls to StakingPrecompileV2 at 0x0000000000000000000000000000000000000805.",
  },
  {
    id: "SF-002",
    severity: "High",
    title: "Deprecated StorageQueryPrecompile (0x0807)",
    remediation: "Replace selectorless storage reads with typed precompiles (0x0802 IMetagraph, 0x0803 ISubnet, 0x0808 IAlpha).",
  },
  {
    id: "SF-003",
    severity: "Critical",
    title: "Raw msg.value (1e18 wei) passed into 9-decimal rao/alpha precompile argument",
    remediation: "Scale msg.value cleanly using TaoUnits.weiToRaoExact(msg.value) (divides by 1e9 & rejects dust) before calling addStakeLimit/simSwapTaoForAlpha.",
  },
  {
    id: "SF-004",
    severity: "High",
    title: "1e18 / ether literal passed directly as rao/alpha parameter",
    remediation: "Subtensor rao/alpha precompiles use 9 decimals (1 TAO = 1e9 rao, NOT 1 ether = 1e18). Use 1e9 scale or TaoUnits helpers.",
  },
  {
    id: "SF-005",
    severity: "Medium",
    title: "Unbounded addStake/removeStake without slippage limit price",
    remediation: "Use addStakeLimit / removeStakeLimit anchored to IAlpha.simSwapTaoForAlpha and TaoUnits.maxLimitPriceRaoPerAlpha.",
  },
  {
    id: "SF-006",
    severity: "High",
    title: "Payable msg.value attached to non-payable moveStakeLimit",
    remediation: "StakingV2.moveStakeLimit(bytes32,bytes32,uint16,uint16,uint64,uint64,bool) is non-payable and rejects attached value; remove `{value: ...}`.",
  },
  {
    id: "SF-007",
    severity: "Medium",
    title: "Staking interaction without checking ISubnet.isSubnetDissolving(netuid)",
    remediation: "Check `ISubnet(0x0803).isSubnetDissolving(netuid)` and revert before committing stake on dissolving subnets.",
  },
  {
    id: "SF-008",
    severity: "High",
    title: "Unchecked low-level .call(...) targeting Subtensor precompile",
    remediation: "Capture `(bool ok, bytes memory ret) = precompile.call(...)` and revert on `!ok`, or prefer typed Solidity interfaces.",
  },
];

function stripLineComment(line) {
  const idx = line.indexOf("//");
  return idx >= 0 ? line.slice(0, idx) : line;
}

export function auditSoliditySource(source, filePath = "<memory>") {
  const lines = source.split(/\r?\n/);
  const findings = [];
  const fullNoComments = lines.map(stripLineComment).join("\n");

  const push = (id, lineNum, detail) => {
    const rule = AUDIT_RULES.find((r) => r.id === id);
    findings.push({
      ruleId: id,
      severity: rule.severity,
      title: rule.title,
      file: filePath,
      line: lineNum,
      detail,
      remediation: rule.remediation,
    });
  };

  lines.forEach((rawLine, idx) => {
    const lineNum = idx + 1;
    const code = stripLineComment(rawLine);
    if (!code.trim()) return;

    if (/0x0{36}0801\b/i.test(code)) {
      push("SF-001", lineNum, "References legacy StakingV1 precompile address 0x...0801.");
    }
    if (/0x0{36}0807\b/i.test(code)) {
      push("SF-002", lineNum, "References deprecation-planned StorageQuery precompile 0x...0807.");
    }
    if (/\b(?:addStake|addStakeLimit|removeStake|removeStakeLimit|simSwapTaoForAlpha|simSwapAlphaForTao)\b[^;\n]*\bmsg\.value\b(?![\s*\/]*weiToRao)/i.test(code)) {
      if (!/weiToRao(?:Exact|Floor)/.test(code) && !/msg\.value\s*\/\s*1e9/.test(code)) {
        push("SF-003", lineNum, "Passes raw `msg.value` (18-dec wei) directly into a 9-dec rao/alpha precompile argument (10^9x over-scaling!).");
      }
    }
    if (/\b(?:addStake|addStakeLimit|removeStake|removeStakeLimit|simSwapTaoForAlpha|simSwapAlphaForTao)\b[^;\n]*(?:\b\d+\s*ether\b|\b1e18\b|\b10\s*\*\*\s*18\b)/i.test(code)) {
      push("SF-004", lineNum, "Uses `ether` / `1e18` literal directly in a 9-decimal rao/alpha precompile call.");
    }
    if (/\.\s*(?:addStake|removeStake)\s*(?:\{[^}]*\})?\s*\(/.test(code)) {
      push("SF-005", lineNum, "Calls unbounded `addStake` or `removeStake` without price-limit protection.");
    }
    if (/moveStakeLimit\s*\{[^}]*value\s*:/.test(code)) {
      push("SF-006", lineNum, "Attaches `{value: ...}` to non-payable `StakingV2.moveStakeLimit`.");
    }
    if (/0x0{36}080[0-9a-fA-F]\b|\b(?:STAKING_V1|STAKING_V2|STORAGE_QUERY|ALPHA|SUBNET|METAGRAPH)\b/.test(code)) {
      if (/\.call\s*(?:\{[^}]*\})?\s*\(/.test(code) && !/^\s*(?:\(\s*bool\s+\w+|bool\s+\w+)/.test(code)) {
        push("SF-008", lineNum, "Low-level `.call(...)` to a Subtensor precompile without checking return boolean `ok`.");
      }
    }
  });

  // File-level guard check for SF-007: staking into 0x0805 without isSubnetDissolving check
  const stakesIntoV2 =
    /addStake(?:Limit)?\s*(?:\{[^}]*\})?\s*\(/.test(fullNoComments) &&
    /0x0{36}0805\b|STAKING_V2/i.test(fullNoComments);
  const checksDissolving = /isSubnetDissolving\s*\(|getSubnetDissolutionStatus\s*\(/.test(fullNoComments);
  if (stakesIntoV2 && !checksDissolving) {
    push("SF-007", 1, "Contract submits stake to 0x0805 without calling ISubnet.isSubnetDissolving(netuid).");
  }

  return findings;
}

export function collectSolFiles(targetPath) {
  const stat = fs.statSync(targetPath);
  if (stat.isFile()) return targetPath.endsWith(".sol") ? [targetPath] : [];
  const results = [];
  for (const entry of fs.readdirSync(targetPath, { withFileTypes: true })) {
    if (entry.name === "out" || entry.name === "cache" || entry.name === "node_modules") continue;
    const full = path.join(targetPath, entry.name);
    if (entry.isDirectory()) results.push(...collectSolFiles(full));
    else if (entry.name.endsWith(".sol")) results.push(full);
  }
  return results.sort();
}

export function auditPath(targetPath) {
  const files = collectSolFiles(targetPath);
  const allFindings = [];
  for (const file of files) {
    const src = fs.readFileSync(file, "utf8");
    allFindings.push(...auditSoliditySource(src, path.relative(process.cwd(), file) || file));
  }
  const summary = {
    filesScanned: files.length,
    totalFindings: allFindings.length,
    bySeverity: {
      Critical: allFindings.filter((f) => f.severity === "Critical").length,
      High: allFindings.filter((f) => f.severity === "High").length,
      Medium: allFindings.filter((f) => f.severity === "Medium").length,
    },
  };
  return { summary, findings: allFindings };
}
