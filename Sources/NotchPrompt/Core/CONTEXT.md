# Core

`PrompterEngine` tracks weighted words with an injected monotonic clock. `TextLayout` wraps with TextKit, gives blank lines one beat and carries positions across edits. `ScriptMatcher` uses a bounded, forward-only match against recognised words. `NotchGeometry` computes top-anchored placement.

`ScriptLibrary` owns UTF-8 text and the JSON index. It copies the old script and recovers orphan files. A failed text read must remain an error. `Preferences` wraps defaults. `HotKeys` owns Carbon registration. `LaunchAtLogin` wraps user-initiated login registration. `Strings.swift` owns authored app copy.

The [unit suite](../../../Tests/NotchPromptTests/CONTEXT.md) exercises these boundaries without hardware.
