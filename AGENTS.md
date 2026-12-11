# Shared project instructions

- This repository is the destination for ongoing NTDHub updates requested in the originating chat.
- NTDHub.lua is the canonical NTDHub entry script. docs/NTDHub.md documents its interfaces and behavior.
- Read PROJECT_STATE.md and inspect git status/diff before making changes. Preserve uncommitted edits from the user or another agent. Do not reset, clean, or force-push over their work.
- Codex and Antigravity may share a checkout. Keep edits focused and record completed work, verification, and next steps in PROJECT_STATE.md.
- Keep ShenTD.lua separate unless the user requests changes to it.
- Use confirmed game interfaces. Recheck the current client and lobby/match context before live inspection.
- For live validation, keep currency-spending automation off unless the user explicitly asks to activate it. Treat rewards and inventory state as real account state.
- Keep all automation off on initial script execution unless an explicit Autoload config is set. Named configs in NTDHub/configs/ save and load full settings (preferences + toggles), ShenTD-style.
- Preserve stop/unload behavior, one in-flight request per feature, eligibility checks, and gold reserve checks.
- Parse/check Luau before uploading; report which paths were verified live and which remain untested.
- Do not commit tokens, player-specific settings, debug dumps, personal account snapshots, or downloaded third-party UI distributions. WindUI is an external MIT-licensed dependency.
