# AgentBar integrations

Checked on 2026-12-31 against official docs and local `--help`.

| Tool | Local version | Documented local source | Session open | First 0.1.0 role |
| --- | --- | --- | --- | --- |
| Claude Code | 2.1.347 | Command hooks on stdin: `SessionStart`, `PermissionRequest`, `Notification`, `Stop`, `StopFailure`, `SessionEnd`, tool events | No documented session deeplink | First full integration |
| Grok Build | 0.2.101 | JSON hooks in `~/.grok/hooks` or project hooks; camelCase stdin | No documented session deeplink | Adapter present; not the first verified cycle |
| Codex CLI | not on PATH | Official hooks docs exist; CLI was not available locally | No documented session deeplink | Adapter present; unverified locally |
| CLI runner | AgentBar helper | Explicit `agentbar-run` | Reveal project | Observation mode, not provider support |

## What AgentBar reads

The hook helper keeps only `session_id`, `cwd` / workspace root, event name, notification type, safe reason/error type, timestamp and optional agent id. It drops transcripts, prompts, tool input, tool output and assistant messages.

## Connect Claude Code

1. Build AgentBar and the `agentbar-hook` helper.
2. Copy this snippet into a settings file you control. AgentBar does not edit existing configs.

```json
{
  "hooks": {
    "SessionStart": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "PermissionRequest": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "Notification": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "Stop": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "StopFailure": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "SessionEnd": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "UserPromptSubmit": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "PreToolUse": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }],
    "PostToolUse": [{ "hooks": [{ "type": "command", "command": "/ABSOLUTE/PATH/agentbar-hook --provider claude" }] }]
  }
}
```

3. Launch AgentBar, then start Claude Code with that settings file, for example `claude --settings /path/to/agentbar-claude-hooks.json`.

## Disconnect

Remove the snippet or stop passing `--settings`. Quit AgentBar. Delete `~/Library/Application Support/AgentBar` if you want the local history gone.

## Limits

- A finished tool call stays Running.
- `Stop` means the turn ended and the session is waiting, not that the whole task is finished.
- Missing output is not treated as a question.
- A PID is never used as a result.
- Unsupported events become Unknown.
- If the exact session cannot be opened, the row offers Reveal Project or Open App.
- A live Claude Code cycle on 2026-12-31 used `claude --settings` with a temporary hooks file. AgentBar received `SessionStart`, `UserPromptSubmit`, `StopFailure` and `SessionEnd` for two sessions in one temporary project. The model turn itself stopped because the local Claude login had expired. Existing Claude, Codex and Grok configs were not edited.
