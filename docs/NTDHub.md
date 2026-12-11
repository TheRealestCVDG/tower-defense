# NTDHub v0.1.1

Standalone entry script: NTDHub.lua. A copy named NTDHub.lua is installed in the connected Madium workspace.

UI: WindUI, with Summon, Rewards, Crates, and Settings tabs. Right Shift toggles the window; the floating NTDHub button is also available on touch devices. Re-running unloads the previous hub and replaces the UI. Stop All pauses each feature; Unload removes the window and stops workers. A request already submitted to the game may finish after stopping.

Features:
- Auto Summon: current standard banner, 1 or 10 pulls, 2-30 second delay, configurable gold reserve. Normal game cost is read from SummonConfig. Uses a GUID per request and the current banner hour. Server rejection pauses summoning. No auto-delete settings are changed.
- Auto Claim Daily: checks DailyDay/DailyNext and claims only when ready.
- Auto Claim Playtime: decodes the replicated Playtime record with the game's PlaytimeConfig and claims only earned, unclaimed gift indices.
- Auto Claim Pass: checks season XP, claimed reward bits and premium ownership before calling ClaimAll. Does not buy premium or skip tiers.
- Auto Open Crates: selects a crate type and opens 1-3 owned crates per request. Does not buy crates. Server rejection pauses crate opening.

All features start OFF on script execution. Numeric/selection preferences are saved in NTDHub/settings.json if file APIs exist. Toggles are session-only. Daily/playtime/pass checks run roughly every eight seconds when enabled. Crates run every four seconds; summoning uses its selected delay. Each feature has one worker, so it cannot overlap its own requests. A request pending over 20 seconds pauses its toggle; the worker remains busy until the reply arrives. A network error pauses the toggle instead of retrying uncertain spending.

Observed live interfaces (2026-12-12):
- Remotes.Summon:InvokeServer(amount, requestGuid, SummonConfig.hourOf(serverTime))
- Remotes.DailyReward:InvokeServer("Claim")
- Remotes.Playtime:InvokeServer("Claim", giftIndex)
- Remotes.Season:InvokeServer("ClaimAll")
- Remotes.Crate:InvokeServer("Open", crateId, amount)

Game guard: universe 10772127386 and lobby place 107692872394679. The lobby's module and UI set differs from match servers, even where the PlaceId is the same. Modules used: SummonConfig, DailyRewardConfig, PlaytimeConfig, SeasonConfig, CrateConfig. UI library source: https://github.com/Footagesus/WindUI (MIT). The installed WindUI copy is NTDHub/WindUI.lua; if absent, the entry script retrieves the upstream distribution. WindUI can fetch its own icons/assets.

Validation performed:
- StyLua Luau parsing and formatting verification passed.
- Loaded v0.1.1 in the live lobby; four tabs and WindUI labels were confirmed.
- Reload confirmed the old custom hub stopped and its panel was removed.
- Readiness checks correctly reported insufficient gold for a ten-pull batch, no owned crates, and no currently eligible reward claims.
- Invoked the insufficient-gold summon branch and verified its summon count stayed unchanged.
- The user enabled daily/playtime/pass/crates in the new UI during testing; their worker statuses updated correctly. Auto Summon remained off. Do not reset the user's live toggles while doing future read-only checks.
- No successful summon, crate open, or reward claim has been confirmed in this testing session. Those need available currency/items/rewards; no currency was spent for testing.

The earlier macro framework is preserved in macro-reference/. It has not yet been ported into this entry script.
