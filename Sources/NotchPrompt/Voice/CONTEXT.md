# Voice

`VoiceFollower.swift` wraps microphone permission, model installation and recognition state. On macOS 26 and later, AVAudioEngine feeds converted buffers into SpeechAnalyzer with SpeechTranscriber or DictationTranscriber. The controller feeds recent words to the pure Core matcher and owns when listening should start or stop.

Every request bumps `generation` at once and ends the previous session, so a late start never opens the microphone. Voice is off by default. No audio or transcript is persisted. Capture can stay active during a manual scrub. The engine ignores voice advances until the scrub ends. Clearing the recogniser's recent words after manual motion keeps it anchored to the reader. Use the Debug file-input path for recorded checks. Live input and release entitlement behavior still need verification. See [compatibility](../../../docs/compatibility.md).
