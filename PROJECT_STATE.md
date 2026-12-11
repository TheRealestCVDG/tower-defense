# NTDHub shared project state

Updated: 2026-12-12.

## Current build

NTDHub v0.3.1 targets Noob Tower Defense 2, universe 10772127386, lobby PlaceId 107692872394679. Main entry: NTDHub.lua.

WindUI tabs: Lobby, Summon, Rewards, Crates, Settings.

Implemented: lobby match setup (auto join empty elevator, map/mode selection, auto start), auto summon (1/10, delay, reserve), daily claim, playtime claim, season pass claim (eligible owned tracks), opening owned crates (1-3 at a time), and a ShenTD-style Settings -> Configuration menu (`NTDHub/configs/<name>.json` and `NTDHub/configs/_autoload.txt`) supporting saving, loading, deleting, listing/refreshing, autoloading full settings (preferences + toggles), clearing autoload, and resetting to defaults. When no Autoload config is set, fallback preferences load from `NTDHub/settings.json` with toggles off. No automatic purchases of premium passes or crates are implemented.

## Verified

- v0.3.1 adds exact modifier selection (including clearing unchecked choices), preserves the shared config manager, and includes modifiers in both fallback preferences and named profiles. Configs include 10 feature toggles and 8 preferences.
- All 32 planner checks in `tests/lobby-plan.spec.luau` passed, plus StyLua parsing/format verification.
- Modifier config save/load round trip and invalid-ID filtering passed live; temporary profile removed and prior settings restored. All lobby toggles were left off after validation.
- Live v0.3.1 test entered an empty elevator, selected Plains/Hard, enabled Swarm and HalfCash, rewound through Difficulty then Map, selected Baseplate/Easy, and cleared both modifiers. Each remote operation was confirmed through replicated attributes. Test exited the elevator and restored position and preferences.
- Auto Start was off during the live test. ConfirmModifiers and Start match the inspected game controller and pass planning checks; the actual match launch was not triggered for validation. A Ready elevator must be left/rejoined to change selections; its server countdown continues independently of automation.
- Luau bytecode compilation via Madium `loadstring(readfile("NTDHub.lua"), "NTDHub")` passed (`v0.3.0`, zero errors) and SHA-256 hash matched `NTDHub.luau`.
- Loaded `v0.3.0` live in the lobby (`PlaceId 107692872394679`), fixed cached WindUI reload guard (`globals.__NTDHubWindUI`), and verified all 5 tabs and Settings Configuration UI initialized cleanly.
- Verified `hub.Configs` end-to-end live in the lobby (`Save`, `ListConfigs`, `SetAutoload`, `GetAutoload`, `Load` with full `RefreshUI` widget sync, and `Delete` auto-clearing `_autoload.txt`) using temporary profile `ntdhub_verify_tmp` with `AutoSummon = false`, then cleaned up and restored prior state.
- Prior v0.1.1 live checks: reload cleanup, readiness reads (gold, daily cooldown, playtime claim bits, pass ownership/claim bits, crate count), insufficient-gold summon guard, and reward/crate worker status updates.

Successful summon/open/claim paths, the final match launch, and end-to-end startup autoload across a fresh lobby rejoin have not yet been confirmed live. No currency was spent for validation.

## Future work

The user wants a near-identical semantic macro recording/playback framework adapted from a previously decoded Sorcerer Tower Defense hub. Source reference is saved locally in the originating Codex task's outputs/macro-reference folder. It is not integrated into NTDHub yet. Its relevant patterns are confirmed-action recording, stable tower handles, token/serial cancellation, sequential time-and-cash playback, pending-spend accounting, verified JSON saves/backups, import validation, and match lifecycle integration.

Before implementing macros, inspect this game's actual placement, upgrade, sale, targeting, clock/currency, loadout and match lifecycle interfaces. The current hub work covers lobby features only. Do not assume the previous game's remote paths or schemas apply.

## Collaboration

Use the same local clone for Codex and Antigravity. Inspect the current diff before editing and update this file with concrete changes and test results. The originating user requested future NTDHub uploads to this GitHub repository.
