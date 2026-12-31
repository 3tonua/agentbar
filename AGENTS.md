# Working on AgentBar

AgentBar is a macOS menu bar app that shows which local AI agents need
attention. Keep it independent from other apps.

## Project conventions

- Swift 6, strict concurrency, macOS 14+, bundle ID `com.3tonua.agentbar`.
  Use XcodeGen with a root `project.yml` and a shared `AgentBar` scheme.
  Keep generated projects out of Git. Use local ad hoc signing for Debug.
- `App/` owns the NSStatusItem, SwiftUI popover, settings, notifications,
  persistence wiring and lifecycle. Keep UI state on the main actor.
- `Packages/AgentBarCore/` is a local Swift package. It owns typed models,
  event ingestion, aggregation and providers. Keep it free of AppKit and
  SwiftUI. Inject clock, storage and transport where needed.
- Prefer Apple frameworks and small testable components. Keep UI strings
  localizable. Use English for public docs, identifiers and commit messages.

## Safety and privacy

- Public repository. Use invented examples in tests, screenshots and docs.
  Never commit tokens, real session IDs, prompts, transcripts or account data.
- Do not read tokens, process arguments, request or response bodies, private
  databases or full transcripts. Do not edit existing tool configs.
- Do not execute commands from event fields or approve agent actions.
- Demo and test runs must work offline without reading real agent sessions,
  contacting the network, scheduling notifications or writing to a live profile.
- `--demo` uses fictional data, temporary storage and a visible Demo label.
  It must not access real folders, sessions, the pasteboard or deletion.

## Validation once the scaffold exists

```sh
swift test --package-path Packages/AgentBarCore
xcodegen generate
xcodebuild -project AgentBar.xcodeproj -scheme AgentBar -configuration Debug \
  -destination 'platform=macOS' -derivedDataPath "$PWD/.build/DerivedData" build
git diff --check
```
