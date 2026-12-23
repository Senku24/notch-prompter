# Scripts

`verify.sh` builds a Debug app, checks frontmost focus and window data, then feeds a recording to voice mode. It needs an unlocked desktop and restarts NotchPrompt. `front.swift` and `panel_windows.swift` are its probes. `make_icon.swift` generates the catalog icon PNGs.

`release.sh` builds universal GitHub download artifacts in `dist/`, checks the entitlement allowlist and notarizes with authorized credentials. `appstore.sh` archives and exports or uploads with the Xcode team's signing. See [AGENTS.md](../AGENTS.md) for commands.
