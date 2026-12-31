# AgentBar

See which local AI coding agents need your attention.

AgentBar is a macOS menu bar app. It shows running sessions, sessions waiting for a decision, finished work and failures, plus how fresh that information is.

## Requirements

- macOS 14 or later
- Xcode and XcodeGen
- Optional: Claude Code 2.1.347 or later for the first documented hook integration

## Build

```sh
swift test --package-path Packages/AgentBarCore
xcodegen generate
xcodebuild -project AgentBar.xcodeproj -scheme AgentBar -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
```

The Debug app is:

```sh
open .build/DerivedData/Build/Products/Debug/AgentBar.app
```

Demo mode uses fictional sessions, temporary storage, a visible Demo label and a Demo window:

```sh
open .build/DerivedData/Build/Products/Debug/AgentBar.app --args --demo
```

Screenshots below use fictional Demo data.

![AgentBar Demo in light appearance](docs/screenshots/demo-light.png)

![AgentBar Demo in dark appearance](docs/screenshots/demo-dark.png)

## First real scenario

1. Launch AgentBar.
2. Build the hook helper:

```sh
swift build --package-path Packages/AgentBarCore --product agentbar-hook
```

3. Connect Claude Code with the reviewable snippet in [docs/INTEGRATIONS.md](docs/INTEGRATIONS.md). AgentBar does not edit existing tool configs.
4. Start two Claude sessions in the same temporary project.
5. When one session needs approval or finishes a turn, the menu bar count changes.
6. Use Reveal Project or Open App. Mark a finished row as seen.

A local scenario check that uses the same receiver, without scanning your home folder:

```sh
SUPPORT="$(mktemp -d /tmp/agentbar-support.XXXXXX)"
.build/DerivedData/Build/Products/Debug/AgentBar.app/Contents/MacOS/AgentBar \
  --scenario-check --support-dir "$SUPPORT"
```

## Observation mode

If you only want start, duration and exit code for a command you launch yourself:

```sh
swift run --package-path Packages/AgentBarCore agentbar-run --project "$PWD" -- /usr/bin/true
```

This is not full Claude, Codex or Grok support. The runner does not store the command or its output.

## Supported sources and limits

| Source | Status in 0.1.0 | Limit |
| --- | --- | --- |
| Claude Code hooks | First integration | No session deeplink; Open App or Reveal Project |
| Grok Build hooks | Parser ready | Not the first verified live cycle |
| Codex hooks | Parser ready | Codex CLI was not on PATH during this candidate |
| CLI runner | Observation mode | Exit status only |

See [docs/INTEGRATIONS.md](docs/INTEGRATIONS.md) for the capability table, connect steps and clean disconnect.

## Privacy

- No accounts, telemetry or content upload.
- Hook payloads are size-checked and stripped of transcripts, prompts and tool bodies.
- Notifications hide details by default.
- `--demo` does not touch real folders, sessions, the network, notifications, the pasteboard or deletion of user data.

## Data

Real mode stores a bounded history in `~/Library/Application Support/AgentBar`. Clear it from Settings. Quit from the popover.

## License

MIT. See [LICENSE](LICENSE).
