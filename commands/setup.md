---
description: Download and verify the tla2tools.jar used by the TLA+ tools
disable-model-invocation: true
allowed-tools: ["Bash(${CLAUDE_PLUGIN_ROOT}/scripts/setup-tla2tools.sh)"]
---

The user has asked to set up the TLA+ toolchain. Run exactly this command, once:

```
"${CLAUDE_PLUGIN_ROOT}/scripts/setup-tla2tools.sh"
```

Report its output to the user. If it fails, report the error and stop: do not download the jar another way, delete or overwrite files, or change environment variables.
