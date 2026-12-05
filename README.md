# tlaplus-workflow

A [Claude Code](https://docs.anthropic.com/en/docs/claude-code) plugin for formal verification without learning TLA+. Describe your system through conversation (or point at code), and get back a verified TLA+ spec with results presented narratively.

## Installation

Install the plugin once — it's then available in every project you open with Claude Code.

On Claude Code 2.1.275 or later, this one line installs it:

```
/plugin install tlaplus-workflow --marketplace richashworth/tlaplus-workflow
```

Or clone it into your skills directory, and update it with `git pull`:

```
git clone https://github.com/richashworth/tlaplus-workflow ~/.claude/skills/tlaplus-workflow
```

The [tlaplus-mcp](https://github.com/richashworth/tlaplus-mcp) MCP server is installed automatically via npx when the plugin is used. It runs TLC and SANY using `tla2tools.jar`, which you set up once with `/tlaplus-workflow:setup` (see [Prerequisites](#prerequisites)).

## Usage in an existing project

Open Claude Code in your project directory and run the skill:

```
cd your-project/
claude
> /tlaplus-workflow
```

Or point it at specific code to bootstrap from:

```
> /tlaplus-workflow src/booking/
```

Specs are written into your project (default: `specs/`). No configuration needed.

## Quick Start

### From conversation

```
/tlaplus-workflow
```

Walks you through describing your system — entities, states, transitions, constraints, concurrency, edge cases. Then: generate spec → verify → results.

### From code

```
/tlaplus-workflow src/booking/
```

Scans your code for stateful patterns (state machines, locks, queues, shared resources), pre-fills the interview with what it finds, then asks you to confirm and fill gaps. When implementation details are found (transaction boundaries, concurrency primitives), the spec models operations at that granularity.

### With a structured summary

```
/tlaplus-workflow summary.md
```

Skip the interview — go straight to: generate spec → verify.

### Typical flow

```
/tlaplus-workflow
    ↓ interview (or bootstrap from code)
    ↓ specifier agent  → .tla + .cfg
    ↓ reviewer agent   → coverage + semantic check
    ↓ verifier agent   → TLC check + state graph
    ↓ results presented narratively in conversation
    ↓ violations? → discuss, fix, refine
    ↓ optionally: generate implementation tests from spec
```

### Standalone usage

Already have a spec? Just ask Claude directly — it picks the right agent:

```
"Verify specs/LockManager.tla"         # Runs the verifier agent
```

## Agents

Specialist workers invoked by the skill or used standalone. They contain all the domain expertise.

| Agent | Role |
|---|---|
| **extractor** | Scans source code for stateful/concurrent patterns. Produces a draft structured summary. |
| **specifier** | Translates a structured summary into a TLA+ module (`.tla`) and TLC config (`.cfg`). |
| **reviewer**  | Reviews a spec against its structured summary for coverage gaps and semantic mismatches. |
| **verifier**  | Runs TLC, parses output, translates counterexamples to plain-language bug reports. |
| **test-gen**  | Generates or updates implementation tests from a verified spec — PBTs, state transition tests, boundary tests. |

## Hook

A SANY syntax check runs automatically whenever a `.tla` file is written or edited, catching syntax errors immediately.

## Output

The pipeline asks where to store spec files on first run (default: `specs/`). If the project already has a directory with `.tla` files, it reuses that automatically.

```
specs/                          # (or .tlaplus/, or custom path)
  LockManager.tla               # TLA+ specification
  LockManager.cfg               # TLC model-checking config
  LockManager/                  # Derived artifacts
    states.dot                  # TLC state graph dump (DOT format)
    tlc-output.txt              # Captured TLC stdout/stderr
    state-graph.json            # Parsed state graph (structured JSON)
    traces.md                   # Mermaid sequence diagrams for violation traces
```

For interactive state-space exploration, load the spec in [Spectacle](https://github.com/will62794/spectacle).

## Requirements

- **[Claude Code](https://docs.anthropic.com/en/docs/claude-code)** — the CLI tool this plugin extends
- **Java 11+** — runs TLC and SANY
- **Node.js 22.12+** — runs the tlaplus-mcp MCP server
- **`tla2tools.jar` v1.7.4** — run `/tlaplus-workflow:setup`, or download it yourself from the [official release](https://github.com/tlaplus/tlaplus/releases/download/v1.7.4/tla2tools.jar) and save it as `~/.tlaplus-mcp/lib/tla2tools-1.7.4.jar`. Nothing downloads it unless you run setup, and its SHA-256 is checked before use. If an earlier version already saved it there, you're set

The [tlaplus-mcp](https://github.com/richashworth/tlaplus-mcp) MCP server is installed via npx from npm on first use. It only reads and writes files under the directory Claude Code was started in, unless `TLAPLUS_MCP_ROOTS` says otherwise, so specs elsewhere are refused.

## File Structure

```
agents/
  extractor.md       # Code → draft structured summary
  specifier.md       # Structured summary → TLA+ spec
  reviewer.md        # Spec ↔ summary coverage + semantic check
  verifier.md        # TLC runner + narrative translator
  test-gen.md        # Verified spec → implementation tests
skills/
  tlaplus-workflow/SKILL.md  # Full pipeline: interview → specify → verify → results

hooks/
  hooks.json                   # SANY syntax check on .tla writes
  check-tla-syntax.sh          # Hook implementation (uses the same jar as tlaplus-mcp)

commands/
  setup.md                     # /tlaplus-workflow:setup

scripts/
  setup-tla2tools.sh           # Downloads and verifies tla2tools.jar

.mcp.json                      # MCP server configuration (tlaplus-mcp)
.claude-plugin/plugin.json     # Plugin manifest (name, description, author)
```
