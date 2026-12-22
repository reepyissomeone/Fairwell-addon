# Fairwell — native MSDoors addon

Fairwell is being rebuilt as an Obsidian-backed MSDoors addon using the loader bridge exposed by the fork. The new entry point is `Fairwell.lua`; place it in `msdoors/addons/Fairwell.lua`.

The addon creates a Fairwell tab on the existing MSDoors window. It does not create a second window and does not use executor GC inspection. The managed runtime currently includes Delete Gate, Anti-Creak, Anti Groundskeeper, Auto Closet, Stem ESP, item notifications with floor-aware pickup filtering, Spam Teleport to Doors, room-scoped Auto Open Locked Doors, Auto Giggle Glowstick, Friendly Entities diagnostics, and developer-gated Stairwell farming. Remaining legacy features are still being migrated and are not presented as operational.

See [`docs/native-addon-rebuild.md`](docs/native-addon-rebuild.md) for the integration details and migration inventory. Legacy files under `src/features/` are behavioral references, not entry points for the new addon.