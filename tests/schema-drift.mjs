#!/usr/bin/env node
// Checks that every tool or parameter name written in the agent prompts and the
// skill exists in the real server. Catches a rename (e.g. tla_file -> spec_file)
// that would leave the prompts telling agents to call something that is gone.
//
// Needs a built tlaplus-mcp: MCP_DIR (default ../tlaplus-mcp) with dist/index.js.
// Skips if it is missing, unless MCP_REQUIRED=1.

import { spawn } from "node:child_process";
import { existsSync, readdirSync, readFileSync } from "node:fs";
import { dirname, join, resolve } from "node:path";
import { fileURLToPath } from "node:url";

const root = resolve(dirname(fileURLToPath(import.meta.url)), "..");
const mcpDir = resolve(process.env.MCP_DIR ?? join(root, "..", "tlaplus-mcp"));
const entry = join(mcpDir, "dist", "index.js");

if (!existsSync(entry)) {
  const msg = `tlaplus-mcp is not built at ${entry}`;
  if (process.env.MCP_REQUIRED === "1") {
    console.error(`FAIL: ${msg}`);
    process.exit(1);
  }
  console.log(`skip: ${msg}`);
  process.exit(0);
}

/** Ask the server for tools/list over stdio JSON-RPC. */
function listTools() {
  return new Promise((resolvePromise, reject) => {
    const child = spawn("node", [entry], { stdio: ["pipe", "pipe", "inherit"] });
    let buffer = "";
    const timer = setTimeout(() => {
      child.kill();
      reject(new Error("timed out waiting for tools/list"));
    }, 20000);
    const send = (m) => child.stdin.write(JSON.stringify(m) + "\n");
    child.on("error", reject);
    child.stdout.on("data", (chunk) => {
      buffer += chunk;
      let nl;
      while ((nl = buffer.indexOf("\n")) >= 0) {
        const line = buffer.slice(0, nl);
        buffer = buffer.slice(nl + 1);
        if (!line.trim()) continue;
        const msg = JSON.parse(line);
        if (msg.id === 1) {
          send({ jsonrpc: "2.0", method: "notifications/initialized" });
          send({ jsonrpc: "2.0", id: 2, method: "tools/list" });
        } else if (msg.id === 2) {
          clearTimeout(timer);
          child.kill();
          resolvePromise(msg.result.tools);
        }
      }
    });
    send({
      jsonrpc: "2.0",
      id: 1,
      method: "initialize",
      params: {
        protocolVersion: "2024-11-05",
        capabilities: {},
        clientInfo: { name: "schema-drift", version: "1.0.0" },
      },
    });
  });
}

const tools = await listTools();
const toolNames = new Set(tools.map((t) => t.name));
const paramNames = new Set(
  tools.flatMap((t) => Object.keys(t.inputSchema?.properties ?? {})),
);
// Names the prompts use that are not part of the MCP API: fields of the
// verifier -> specifier hand-off format.
const promptOnly = new Set(["tla_snippet"]);
const known = new Set([...toolNames, ...paramNames, ...promptOnly]);

// Identifiers that look like tool or parameter names, from the prompts.
const files = [
  join(root, "skills", "tlaplus-workflow", "SKILL.md"),
  ...readdirSync(join(root, "agents")).map((f) => join(root, "agents", f)),
];
const pattern = /\b(?:tla|tlc|pcal)_[a-z][a-z_]*\b/g;

const unknown = [];
const mentioned = new Set();
for (const file of files) {
  const lines = readFileSync(file, "utf-8").split("\n");
  lines.forEach((line, i) => {
    for (const token of line.match(pattern) ?? []) {
      if (known.has(token)) mentioned.add(token);
      else unknown.push(`${file.slice(root.length + 1)}:${i + 1}: ${token}`);
    }
  });
}

console.log(
  `server has ${toolNames.size} tools; prompts mention ${mentioned.size} known names`,
);
if (unknown.length) {
  console.error("FAIL: names in the prompts that the server does not have:");
  for (const u of unknown) console.error(`  ${u}`);
  process.exit(1);
}
console.log("ok: every tool or parameter name in the prompts exists");
