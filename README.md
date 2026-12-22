# Fairwell — native MSDoors addon

Fairwell is being rebuilt as an Obsidian-backed MSDoors addon using the loader bridge exposed by the fork. The new entry point is `Fairwell.lua`; place it in `msdoors/addons/Fairwell.lua`.

The addon creates a Fairwell tab on the existing MSDoors window. It does not create a second window and does not use executor GC inspection. The managed runtime currently includes Delete Gate, Anti Groundskeeper and Auto Closet. Remaining legacy features are still being migrated and are not presented as operational.

See [`docs/native-addon-rebuild.md`](docs/native-addon-rebuild.md) for the integration details and migration inventory. Legacy files under `src/features/` are behavioral references, not entry points for the new addon.