# Debug

`DebugSupport.swift` seeds temporary scripts and separate defaults with `-demo YES`. It can start the overlay, drive snapshots or log voice progress before exiting. It temporarily allows its own snapshot capture. Release builds omit this code.

Use `-demo YES -snapshots tour` to drive the first-run tour. It logs step changes, repeats, and the reader’s script count and position. It saves PNGs to a temporary folder.

[AGENTS.md](../../../AGENTS.md) lists launch arguments. Fake notch geometry lives in the controller. File audio lives in `VoiceFollower.swift`. A simulated notch or recorded input gives no hardware result.
