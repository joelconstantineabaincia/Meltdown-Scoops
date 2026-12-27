# Project rules
- Game design: co-op roguelite ice cream shop (Meltdown Scoops).
- Use Luau with --!strict, one job per ModuleScript.
- Never trust the client: it sends IDs or intent only, never prices or rewards.
- Validate types, NaN and ranges, and rate-limit every RemoteEvent.
- Use task.wait(), not wait(). Don't invent Roblox APIs.
- Use ProfileStore for player data.
- Edit only the files relevant to the task.
- Don't claim something is fixed without a playtest.

