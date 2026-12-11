# tower-defense

supports: shenanigans td (slighty broken)
          ntd 2 (indev)
# everything will remain opensource, idgaf about skidders

## NTDHub

[NTDHub.lua](NTDHub.lua) is the Noob Tower Defense 2 lobby hub. It uses WindUI and includes:

- Auto join empty elevators, select map/mode/modifiers, and auto start matches.
- Auto summon with one/ten pulls, a delay, and a gold reserve.
- Auto claim daily, playtime, and eligible season pass rewards.
- Auto open selected crates already in your inventory.
- ShenTD-style named config profiles (save, load, delete, autoload, reset) in Settings.

See [NTDHub documentation](docs/NTDHub.md) for controls, requirements, and validation limits.

To load the current main-branch build in a compatible Luau environment:

```lua
loadstring(game:HttpGet("https://raw.githubusercontent.com/TheRealestCVDG/tower-defense/main/NTDHub.lua"))()
```

Named configs (including autoload) and session preferences persist when file APIs are available. Automation starts off unless an Autoload config is configured. Right Shift or the floating NTDHub button toggles the window.

## Shared development

Codex and Antigravity should work from the same local clone. Read [AGENTS.md](AGENTS.md) and [PROJECT_STATE.md](PROJECT_STATE.md) before editing. Check the working tree first, preserve the other agent's changes, and update the project state after completing work.

[ShenTD.lua](ShenTD.lua) is the repository's existing separate script.
