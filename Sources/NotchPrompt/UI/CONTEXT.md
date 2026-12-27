# UI

`AppModel` owns the library, settings, wrapped text and current session. The editor, Settings and main menu share it. A read error at load blocks editing. `saveNow()` writes only text that changed and returns false when the write fails. The script then stays open, so callers must check it before switching. `AppDelegate` owns window activation and delegates overlay behavior to `PrompterController`.

`PrompterController` translates engine state into visible motion and drives manual input and voice. `PrompterPanel` must never become key or main. Keep its frame steady during animation. `PrompterView` owns the metrics, theme and states. `NotchShape` draws the shell.

`WelcomeView` presents the first-run tour. `Tour` drives its own `AppModel` and `PrompterController` with a temporary library and separate defaults. It uses the reader’s display and shortcuts. It advances after a pause, a scrub, or a hide and show cycle. `AppDelegate` routes shortcuts to the tour while Welcome is open. The final voice switch applies to the reader’s settings.

See [design](../../../design.md) for tokens and [Debug modes](../Debug/CONTEXT.md) for snapshots.
