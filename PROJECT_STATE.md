# NTDHub shared project state

Updated: 2026-12-12.

## Current build

NTDHub v0.1.1 targets Noob Tower Defense 2, universe 10772127386, lobby PlaceId 107692872394679. Main entry: NTDHub.lua.

WindUI tabs: Summon, Rewards, Crates, Settings.

Implemented: auto summon (1/10, delay, reserve), daily claim, playtime claim, season pass claim (eligible owned tracks), and opening owned crates (1-3 at a time). Preference persistence is supported; feature toggles start off on each execution. No automatic purchases of premium passes or crates are implemented.

## Verified

- Luau syntax/format verification with StyLua.
- Loaded v0.1.1 in the live lobby.
- Four WindUI tabs and relevant controls were confirmed.
- Reload stopped the previous hub and removed its custom panel.
- Live readiness reads worked for gold, daily cooldown, playtime claim bits, pass ownership/claim bits, and crate count.
- Insufficient-gold summon guard returned without submitting a summon.
- Enabled reward/crate workers updated their statuses correctly.

Successful summon/open/claim paths have not yet been confirmed live because the required resources or eligible rewards were not available for the test. No currency was spent for validation.

## Future work

The user wants a near-identical semantic macro recording/playback framework adapted from a previously decoded Sorcerer Tower Defense hub. Source reference is saved locally in the originating Codex task's outputs/macro-reference folder. It is not integrated into NTDHub yet. Its relevant patterns are confirmed-action recording, stable tower handles, token/serial cancellation, sequential time-and-cash playback, pending-spend accounting, verified JSON saves/backups, import validation, and match lifecycle integration.

Before implementing macros, inspect this game's actual placement, upgrade, sale, targeting, clock/currency, loadout and match lifecycle interfaces. The current hub work covers lobby features only. Do not assume the previous game's remote paths or schemas apply.

## Collaboration

Use the same local clone for Codex and Antigravity. Inspect the current diff before editing and update this file with concrete changes and test results. The originating user requested future NTDHub uploads to this GitHub repository.
