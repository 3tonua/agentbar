# Release checklist for AgentBar 0.1.0

This is a local candidate checklist. It does not publish a GitHub Release.

## Before tagging

- [ ] `grok/initial-release` contains the verified sources.
- [ ] `swift test --package-path Packages/AgentBarCore` passes.
- [ ] Debug and Release builds succeed with isolated DerivedData.
- [ ] `--demo` shows fictional sessions and a Demo label.
- [ ] Real mode listens on a support directory created for the test.
- [ ] Two sessions in one project stay distinct.
- [ ] Duplicate events do not create a second notification decision.
- [ ] README lists supported versions and limits.
- [ ] `scripts/package.sh` writes `dist/AgentBar-0.1.0.zip` and a SHA-256 file.
- [ ] The zip is ad hoc signed and is not described as a public installable build.

## Signing later

Developer ID signing and notarization need a separate owner decision, a Developer ID certificate, and Apple notarization credentials. Do not reuse keys from other products. Do not disable Gatekeeper.

## Out of scope for 0.1.0

- Public GitHub Release
- Homebrew
- Sparkle updates
- Automatic edits of Claude, Codex or Grok configuration
