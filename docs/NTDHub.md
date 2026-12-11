# NTDHub v0.3.1

Standalone entry script: NTDHub.lua. A copy named NTDHub.lua is installed in the connected Madium workspace.

UI: WindUI, with Lobby, Summon, Rewards, Crates, and Settings tabs. Right Shift toggles the window; the floating NTDHub button is also available on touch devices. Re-running unloads the previous hub and replaces the UI. Stop All pauses each feature; Unload removes the window and stops workers. A request already submitted to the game may finish after stopping.

Features:
- Lobby Match Setup: map, mode (difficulty), and multi-select modifiers from `MatchConfig`. Separate toggles control Auto Join Empty Elevator, Auto Select Map, Auto Select Mode, Auto Select Modifiers, and Auto Start. Enable all five for the complete lobby sequence.
- Modifier selection is exact: unchecked modifiers are removed; an empty selection means none. Leave Auto Select Modifiers off to keep manual choices. Sandbox gives no rewards. Only the elevator leader can change selections or start.
- Auto Start confirms the modifiers and sends Start once the replicated elevator state is ready. Keeping it off leaves setup at the modifiers page. Map-specific mode restrictions block start. Once an elevator is already Ready, leave and rejoin to change its selections; the game's own countdown can still launch a Ready elevator after automation stops.
- Auto Summon: current standard banner, 1 or 10 pulls, 2-30 second delay, configurable gold reserve. Normal game cost is read from SummonConfig. Uses a GUID per request and the current banner hour. Server rejection pauses summoning. No auto-delete settings are changed.
- Auto Claim Daily: checks DailyDay/DailyNext and claims only when ready.
- Auto Claim Playtime: decodes the replicated Playtime record with the game's PlaytimeConfig and claims only earned, unclaimed gift indices.
- Auto Claim Pass: checks season XP, claimed reward bits and premium ownership before calling ClaimAll. Does not buy premium or skip tiers.
- Auto Open Crates: selects a crate type and opens 1-3 owned crates per request. Does not buy crates. Server rejection pauses crate opening.
- Settings -> Configuration (ShenTD-style): save, load, delete, list/refresh, set/clear autoload, and reset to defaults.

Configuration storage:
- Named configs are stored as JSON at `NTDHub/configs/<name>.json` and save/load full settings (all 10 automation toggles plus all 8 lobby/summon/crate preferences, including the modifier list).
- Autoload pointer is stored at `NTDHub/configs/_autoload.txt`. If set and valid on startup, that profile loads automatically after UI initialization.
- When no Autoload config is set, all automation starts OFF and fallback numeric/selection preferences load from `NTDHub/settings.json`. Unloading or re-running never overwrites saved named configs.

Daily/playtime/pass checks run roughly every eight seconds when enabled. Crates run every four seconds; summoning uses its selected delay; lobby automation polls every 0.6 seconds. Each feature has one worker, so it cannot overlap its own requests. A request pending over 20 seconds pauses its toggle (or all lobby toggles for `PartyAction`); the worker remains busy until the reply arrives. A network error pauses the toggle instead of retrying uncertain spending.

Observed live interfaces (2026-12-12):
- Remotes.Summon:InvokeServer(amount, requestGuid, SummonConfig.hourOf(serverTime))
- Remotes.DailyReward:InvokeServer("Claim")
- Remotes.Playtime:InvokeServer("Claim", giftIndex)
- Remotes.Season:InvokeServer("ClaimAll")
- Remotes.Crate:InvokeServer("Open", crateId, amount)
- Remotes.PartyAction:InvokeServer("SetMap", mapId)
- Remotes.PartyAction:InvokeServer("SetDifficulty", difficultyId)
- Remotes.PartyAction:InvokeServer("ToggleModifier", modifierId)
- Remotes.PartyAction:InvokeServer("BackToDifficulty") / ("BackToMap") to rewind in order
- Remotes.PartyAction:InvokeServer("ConfirmModifiers"), then ("Start")

Lobby operations share one worker and wait for replicated confirmation after each change. Rejection, missing confirmation, or a request pending over 20 seconds pauses all lobby toggles. Start is submitted once per elevator session. Auto Join moves the character to the nearest empty elevator's Zone; it never chooses an occupied elevator. Disabling a toggle or Stop All prevents later requests, but cannot retract a request or the game's countdown already in progress.

Game guard: universe 10772127386 and lobby place 107692872394679. The lobby's module and UI set differs from match servers, even where the PlaceId is the same. Modules used: SummonConfig, DailyRewardConfig, PlaytimeConfig, SeasonConfig, CrateConfig, MatchConfig. UI library source: https://github.com/Footagesus/WindUI (MIT). The installed WindUI copy is NTDHub/WindUI.lua; if absent, the entry script retrieves the upstream distribution. WindUI can fetch its own icons/assets.

Validation performed:
- StyLua Luau parsing and formatting verification passed.
- v0.3.1 loaded live with the new Lobby controls and the shared config manager preserved.
- All 32 checks in `tests/lobby-plan.spec.luau` passed, covering selection order, leader checks, map restrictions, modifier add/remove, manual choices, Ready-state guards, and duplicate-start prevention. The suite only plans actions; it sends no remotes or character movement.
- Live elevator test confirmed Auto Join, Plains/Hard, Swarm and HalfCash selection, ordered rewind, Baseplate/Easy, and clearing both modifiers. The test then left the elevator and restored position/preferences. Auto Start remained off throughout; ConfirmModifiers and Start were verified from the game controller and planning checks, but their final teleport was not triggered live.
- Modifier lists and their toggle passed a named-config save/load round trip with invalid modifier IDs filtered out; the temporary profile was removed and previous settings restored.
- Loaded v0.1.1 in the live lobby; four tabs and WindUI labels were confirmed.
- Reload confirmed the old custom hub stopped and its panel was removed.
- Readiness checks correctly reported insufficient gold for a ten-pull batch, no owned crates, and no currently eligible reward claims.
- Invoked the insufficient-gold summon branch and verified its summon count stayed unchanged.
- The user enabled daily/playtime/pass/crates in the new UI during testing; their worker statuses updated correctly. Auto Summon remained off. Do not reset the user's live toggles while doing future read-only checks.
- No successful summon, crate open, or reward claim has been confirmed in this testing session. Those need available currency/items/rewards; no currency was spent for testing.

The earlier macro framework is preserved in macro-reference/. It has not yet been ported into this entry script.
