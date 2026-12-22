# Fairwell rebuild

## Integration model

Fairwell is an Obsidian-backed addon loaded through the MSDoors addon loader. The tutorial's returned `Name`/`Elements` table is one supported addon format, but it is not the only path in the fork.

The fork's addon loader also supports the `mspaint` compatibility environment:

- `mspaint.AddonInfo` registers addon metadata.
- `mspaint.Groupbox` creates the addon's loader-managed groupbox.
- The groupbox receives `Tab`, and the loader assigns `Tab.Window` to the existing Obsidian window.
- The loader injects `Library`, `Toggles`, and `Options` into the addon environment.
- Fairwell can therefore create its own tab with the existing window's `AddTab({ Name = "Fairwell", Icon = "sparkles" })` API and build Obsidian groupboxes there.

This avoids executor GC inspection and avoids creating a second UI window. The bridge is confirmed by static inspection of the fork's addon loader; runtime behavior still needs an in-game test.

## Current entry point

- `Fairwell.lua` — addon-loader entry point, creates the Fairwell tab and groupbox layout, owns cleanup, and currently migrates Delete Gate, Anti Groundskeeper, Auto Closet, Anti-Creak, Stem ESP, item notifications, Spam Teleport to Doors, Auto Open Locked Doors, Auto Giggle Glowstick Friendly Entities diagnostics and developer-gated Stairwell farming.
- `src/features/` — legacy behavior references. These are not loaded directly by the new entry point; each feature is being migrated into the managed runtime.

## Planned layout and migration inventory

| Section | Features |
| --- | --- |
| Companion | Fairwell Pet (pending), Stem interactions (pending), Stem ESP (migrated) |
| Survival | Anti-Creak (migrated; local detection/highlight), Anti-Groundskeeper (migrated), Auto Closet (migrated; prompt-based first pass) |
| Hotel | Delete Gate and Auto Open Locked Doors (migrated) |
| The Mines | Auto Giggle Glowstick (migrated; normal Tool activation) |
| Items & Notifications | Item notifications, floor detection and item selection (migrated; simplified popup styling) |
| Movement & Utilities | Spam Teleport to Doors (migrated), Roblox music player (pending) |
| Experiments | Friendly Entities (migrated; observational only), Stairwell farming (migrated; legacy developer UserId gate retained) |
| Diagnostics | Runtime status, feature status, configuration |

## Runtime rules

- Stop the previous runtime before creating a replacement.
- Every feature owns one worker at most and has an explicit enabled/running state.
- Disconnect event connections and destroy temporary instances on shutdown.
- Never claim a client-side prompt, teleport, or mutation was accepted by the server without observable confirmation.
- Mark experimental or executor-dependent behavior clearly.
- Do not show an unported feature as operational.
- Avoid `getgc` and other memory-scanning fallbacks; use the loader-provided bridge.

## Progress

- [x] Inspect tutorial contract.
- [x] Inspect fork loader bridge and confirm injected Obsidian references.
- [x] Create Obsidian-backed addon entry point and section layout.
- [x] Migrate Delete Gate with room-bounds validation and managed worker state.
- [x] Migrate Anti Groundskeeper with a managed Heartbeat connection and respawn handling.
- [x] Migrate Auto Closet with threat detection, nearest hiding-prompt selection and managed activation.
- [x] Migrate Stem ESP with tracked Highlight cleanup.
- [x] Migrate Anti-Creak as a local detection/highlight assist (no server AI modification).
- [x] Restore item notifications with pickup selection, test popup, duplicate suppression and floor-aware filtering.
- [x] Migrate Spam Teleport to Doors with exact-name target filtering and managed toggle state.
- [x] Migrate Auto Open Locked Doors with current-room targeting, inventory checks and prompt-based activation.
- [ ] Migrate Fairwell Pet and Stem interaction automation.
- [ ] Complete Auto Closet migration with the legacy rebound-threat encounter monitor.
- [x] Migrate Auto Giggle Glowstick using the carried Tool activation path (no direct remote firing).
- [x] Migrate Friendly Entities as client-side Creak/Noise movement diagnostics.
- [x] Migrate Stairwell farming with the legacy developer UserId restriction and managed worker state.
- [ ] Migrate Roblox music player and remaining experiments.
- [ ] Replace executor-only config persistence where possible.
- [ ] Static validation and in-game runtime testing.
