# Fairwell native MSDoors addon rebuild

## Goal

Replace the legacy executor-injected Fairwell tab with a native MSDoors addon. The native addon is the product; the previous tab script and feature fragments are behavioral references only.

## Native contract (from the supplied MSDoors addon tutorial)

- The addon is a Lua file returning a table with `Name` and `Elements`.
- Metadata fields: `Title`, `Description`, `Author`, `Version`, `Side`, and optional `Game`.
- Documented elements: `Label`, `Divider`, `Button`, `Toggle`, `Slider`, `Input`, `Dropdown`, `ColorPicker`, `KeyPicker`, and `DependencyBox`.
- Toggle/option values are exposed through `Toggles.AddonName_ElementName.Value` and `Options.AddonName_ElementName.Value`.
- The tutorial documents a single `Elements` list. It does not document custom tabs, groupboxes, or arbitrary custom GUI instances.

Do not assume undocumented UI methods. Any required API extension must be proposed separately after the native implementation is mapped and tested.

## Proposed Fairwell layout

1. **Overview** — addon identity, current status, concise usage notes.
2. **Companion** — Fairwell Pet, Stem interaction, and related ESP controls.
3. **Survival** — Anti-Creak, Anti-Groundskeeper, and Auto Closet.
4. **Hotel** — Delete Gate and Auto Open Locked Doors.
5. **The Mines** — Auto Giggle Glowstick.
6. **Items & Notifications** — item detection, floor detection, notification selection, and popup customization.
7. **Movement & Utilities** — teleport-to-Doors utility and Roblox music player.
8. **Experiments** — Friendly Entities and Stairwell farming, visibly marked experimental.
9. **Diagnostics & Settings** — feature status/diagnostics and configuration controls where the native environment supports persistence.

The exact order and control wording may be refined while implementing, but every existing feature must be accounted for.

## Feature migration inventory

| Feature | Legacy source | Rebuild notes |
| --- | --- | --- |
| Fairwell Pet / Companion | `01-communicator-and-stem.txt` | Rebuild tool lifecycle and presentation; preserve ownership restriction and safe cleanup. |
| Stem interactions and ESP | `01-communicator-and-stem.txt` | Separate controls and lifecycle from the companion item. |
| Stairwell farming | `01-communicator-and-stem.txt` | Keep experimental; validate current room/object assumptions. |
| Anti-Creak | `02-anti-creak.txt` | Local detection/coaching only; no claims of changing server AI. |
| Anti-Groundskeeper | `03-anti-groundskeeper.txt` | Rebuild hover lifecycle and character respawn cleanup. |
| Auto Closet | `04-auto-closet.txt` | Rebuild threat detection, prompt handling, and stop conditions. |
| Delete Gate | `05-delete-gate.txt` | Hotel feature; preserve room-scoped deletion behavior. |
| Friendly Entities | `06-friendly-entities.txt` | Experimental, client-side diagnostics only; preserve any intended user restriction until reviewed. |
| Item Notifications / Floor Detection | `07-item-notifications-and-floor-detection.txt` | Rebuild detection, item selection, popup settings, and floor state. |
| Auto Giggle Glowstick | `08-auto-giggle-glowstick.txt` | Rebuild targeting and normal Tool activation with bounded safety conditions. |
| Auto Open Locked Doors | `09-auto-open-locked-doors.txt` | Rebuild room-scoped targeting and honest server-verification status. |
| Roblox Music Player | `11-roblox-music-player.txt` | Rebuild search/playback UI and cleanup; availability depends on client AssetService behavior and asset permissions. |
| Spam Teleport to Doors | `12-spam-teleport-to-doors.txt` | Rebuild as a separately gated movement utility with clear stop control. |
| Config manager | `src/config/config-manager.txt` | Replace executor file APIs with native persistence if available; otherwise defer and document the missing capability. |

## Architecture rules

- Native UI declarations must not depend on Obsidian methods such as `AddLeftGroupbox`, `AddRightGroupbox`, or `AddToggle`.
- Feature behavior should be separated into start/stop/update functions. UI callbacks should only change feature state or invoke explicit actions.
- Every long-lived connection, task, temporary instance, and sound must have a cleanup path.
- Re-enabling a feature must not create duplicate workers or connections.
- Features must report unavailable dependencies and failed actions honestly.
- Experimental features must be labeled as experimental.
- Avoid relying on executor-only APIs unless the feature is explicitly identified as executor-dependent and the native addon runtime documents that capability.
- Do not claim a feature is complete until its code and in-game behavior have been tested.

## Milestones

- [x] Audit the native addon tutorial and legacy feature inventory.
- [ ] Implement the native addon entry point and section layout.
- [ ] Rebuild feature lifecycle helpers and diagnostics.
- [ ] Migrate companion and ESP features.
- [ ] Migrate survival features.
- [ ] Migrate Hotel and Mines features.
- [ ] Migrate item notifications and floor detection.
- [ ] Migrate movement and music utilities.
- [ ] Rebuild experiments and configuration.
- [ ] Validate syntax and static structure.
- [ ] Test in MSDoors and record runtime results.
- [ ] Propose API extensions only for demonstrated gaps.
