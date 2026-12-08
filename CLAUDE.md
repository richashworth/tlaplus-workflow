# tlaplus-workflow

Claude Code plugin that hides TLA+ formal verification behind a conversational interface. Users describe systems in plain language (or point at code); the plugin produces verified TLA+ specs.

## Structure

```
skills/tlaplus-workflow/SKILL.md   # Orchestrator — owns all user interaction
agents/*.md                        # Five specialist agents (extractor, specifier, reviewer, verifier, test-gen)
hooks/check-tla-syntax.sh          # Post-write hook — runs SANY on .tla files
hooks/hooks.json                   # Hook registration (Write/Edit on .tla)
commands/setup.md                  # /tlaplus-workflow:setup (user-invoked only)
scripts/setup-tla2tools.sh         # Downloads and verifies tla2tools.jar
.mcp.json                          # MCP server config (tlaplus-mcp)
```

## tla2tools.jar

The jar version and SHA-256 are written in three places, which must change together: `src/lib/java.ts` in `tlaplus-mcp`, `hooks/check-tla-syntax.sh` and `scripts/setup-tla2tools.sh`. Only the setup script downloads, and only when the user runs it.

## Tests

```bash
tests/run.sh
```

Plain bash tests (no framework) for the hook and the setup script, with `java`, `curl` and `shasum` stubbed, plus checks that the jar version and checksum agree across this repo and `tlaplus-mcp`, and that every tool or parameter name in the prompts exists in the server. `tests/guardrails.sh` checks that the skill, verifier and specifier still say what to do when the MCP server never started (point the user to `/mcp`, no Bash fallback) and name the same Node.js version as the server's `engines`. The version and drift checks need a sibling `tlaplus-mcp` checkout (`MCP_DIR`) built with `npm run build`; they skip without it. CI (`.github/workflows/tests.yml`) builds the server and requires them.

The hook reports SANY errors by exiting 2 with the text on stderr, because that is the only way Claude Code shows a PostToolUse hook's output to the model.

## Development

The MCP server lives in a sibling repo (`tlaplus-mcp`). To run Claude Code against a local server build, create `.mcp.local.json` (gitignored) in `tlaplus-workflow` pointing at the built `tlaplus-mcp/dist/index.js`:

```json
{ "mcpServers": { "tlaplus": { "command": "node", "args": ["/absolute/path/to/tlaplus-mcp/dist/index.js"] } } }
```

Claude Code doesn't read that file by itself. Pass it explicitly:

```bash
claude --plugin-dir /path/to/tlaplus-workflow \
  --strict-mcp-config --mcp-config /path/to/tlaplus-workflow/.mcp.local.json
```

`--strict-mcp-config` skips every other MCP server, including the plugin's own npm one.

Runtime instructions (what agents can/cannot do, tool usage rules, critical path) live in the skill and agent prompts — not here. Edit those files directly when changing runtime behavior.
