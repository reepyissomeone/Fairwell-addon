# MSDoors Addon SDK Reference

**Reference repository:** [reepyissomeone/Msdoors.gg-addom-check](https://github.com/reepyissomeone/Msdoors.gg-addom-check)  
**Reference file:** `misc/main/tabs/addons.luau`  
**Reference branch inspected:** `main`

This document records behavior verified directly from the fork's addon loader. It is not a claim that every behavior of the live MSDoors release is identical to this snapshot. Re-check the source when the fork changes.

## 1. Addon discovery and execution

The loader:

1. Creates an **Addons** tab on the existing window with `Window:AddTab({ Name = ..., Icon = "diamond-plus" })`.
2. Waits for the MSDoors loaded flag (`shared.loaded` or `getgenv().mspaint_loaded`).
3. Reads files from `msdoors/addons`.
4. Accepts `.lua`, `.luau`, and `.txt` files.
5. Reads each file and compiles it with `loadstring`.
6. Runs the compiled chunk asynchronously with `task.spawn` after applying an addon environment using `setfenv`.

The loader checks for filesystem support before loading addons. If the folder does not exist, it creates `msdoors/addons` and returns; it does not scan again during that same initialization pass. The addon file therefore needs to exist before the next addon scan/reload.

## 2. Native return-table format

The compiled addon chunk must return a table. The minimum accepted shape is:

```lua
return {
    Name = "ExampleAddon",
    Elements = {
        {
            Type = "Label",
            Arguments = {
                Text = "Hello from an MSDoors addon",
            },
        },
    },
}
```

The loader rejects a non-table return value, a missing/non-string `Name`, or a non-table `Elements`.

Supported optional top-level fields observed in the loader:

| Field | Verified behavior |
|---|---|
| `Name` | Required string. Whitespace is removed before use. |
| `Elements` | Required array/table of element definitions. |
| `Title` | Display title; defaults to `Name`. |
| `Description` | Displayed below the title when a string. |
| `Author` | Displayed as text; tables are joined with commas. |
| `Version` | Displayed with a `v` prefix when a string. |
| `Side` | Optional preferred groupbox side: `"Left"` or `"Right"`. |
| `Game` | Optional game filter; see below. |

### Game filtering

- Omitted or falsy `Game`: accepted.
- String `Game`: accepted without place-ID filtering.
- Number `Game`: must equal `game.PlaceId`.
- Table `Game`: numeric entries are treated as allowed place IDs. If the table has no numeric entries, it is accepted.

## 3. Element definition and naming

Every element is a table with a string `Type`. The loader also accepts a type prefixed with `Add` (for example, `AddToggle` is normalized to `Toggle`).

Most interactive elements require a unique `Name`. The loader prefixes it with the addon name to form the key passed to the UI library. Use stable, unique names such as `"auto_collect"`; do not use display text as an unstable key.

```lua
{
    Type = "Toggle",
    Name = "auto_collect",
    Arguments = {
        Text = "Auto collect",
        Default = false,
        Callback = function(enabled)
            -- enabled is the toggle's new state
        end,
    },
}
```

`Arguments` defaults to an empty table when omitted. A missing name on an element that requires one causes that element to be skipped with a warning. Labels, dividers, dependency boxes, and buttons are handled before the name requirement.

Nested elements are supported through an element's `Elements` table. When an element creates a container (notably `DependencyBox`), the loader recursively adds its child elements to the returned container.

## 4. Element types verified in the loader

The following list reflects the dispatch branches in `misc/main/tabs/addons.luau`. The wrapper forwards these argument names to the underlying Obsidian/Linoria-style container methods.

| Type | Underlying method | Important arguments |
|---|---|---|
| `Divider` | `AddDivider` | `Text` |
| `DependencyBox` | `AddDependencyBox` | none |
| `Label` | `AddLabel` | `Text`, `DoesWrap`; if `Text` is absent and Arguments is a table, it calls `table.unpack(Arguments)` |
| `Paragraph` | `AddLabel` | `Text` (wrap enabled) |
| `Button` | `AddButton` | `Text`, `Func` or `Callback`, `DoubleClick`, `Tooltip`, `DisabledTooltip`, `Risky`, `Disabled`, `Visible` |
| `Toggle` | `AddToggle` | `Text`, `Default`, `Callback` or `Changed`, `Tooltip`, `DisabledTooltip`, `Risky`, `Disabled`, `Visible` |
| `Checkbox` | `AddCheckbox` | Same core fields as Toggle |
| `Slider` | `AddSlider` | `Text`, `Min`, `Max`, `Default`, `Rounding`, `Prefix`, `Suffix`, `Compact`, `HideMax`, `FormatDisplayValue`, callback and display flags |
| `Input` | `AddInput` | `Text`, `Default`, `Numeric`, `Finished`, `ClearTextOnFocus`, `ClearTextOnBlur`, `Placeholder`, `AllowEmpty`, `EmptyReset`, `MaxLength`, `VerifyValue`, callback and display flags |
| `Dropdown` | `AddDropdown` | `Text`, `Values`, `DisabledValues`, `Default`, `Multi`, `AllowNull`, `Searchable`, `MaxVisibleDropdownItems`, `SpecialType`, player/image formatting options, callback and display flags |
| `ColorPicker` | `AddColorPicker` | `Default`, `Title`, `Transparency`, `Tooltip`, `DisabledTooltip`, `Callback`, `Visible` |
| `KeyPicker` | `AddKeyPicker` | `Text`, `Default`, modifier/mode fields, callback fields, `Visible` |
| `Viewport` | `AddViewport` | `Object`, `Camera`, `Clone`, `AutoFocus`, `Interactive`, `Height`, `Visible` |
| `Image` | `AddImage` | `Image`, `Transparency`, `BackgroundTransparency`, `Color`, `RectOffset`, `RectSize`, `ScaleType`, `Height`, `Visible` |
| `Video` | `AddVideo` | `Video`, `Looped`, `Playing`, `Volume`, `Height`, `Visible` |
| `UIPassthrough` | `AddUIPassthrough` | `Instance`, `Height`, `Visible` |

For buttons, the wrapper maps `Arguments.Func` first and falls back to `Arguments.Callback`. For most value controls it maps `Arguments.Callback` first and falls back to `Arguments.Changed`. The inspected Obsidian implementation runs Toggle and Dropdown callbacks through `Library:SafeCallback`; that helper ignores non-functions, executes valid callbacks through `xpcall`, defers a traceback error, and optionally notifies. Toggle `RunChanged` passes the current boolean value to both `Callback` and `Changed`. Dropdown `RunChanged` passes the current dropdown value to both. This confirms the callback argument shape for those controls in this snapshot; other control types should be checked at their own `RunChanged` implementations before relying on exact callback values.

Defaults applied by the wrapper include:
- Button text: `"Button"`.
- Toggle text: `"Toggle"`.
- Slider range/default/rounding: `0`, `100`, `0`, `0`.
- Input default: empty string.
- Dropdown values and disabled values: empty tables.
- ColorPicker default: white.
- KeyPicker default: `"None"`, mode: `"Toggle"`, modes: `{"Always", "Toggle", "Hold"}`.
- Viewport/Image/Video/UIPassthrough height: `200` for the first three and `24` for UIPassthrough.

Unknown element types are warned about and skipped. Each element is created inside its own protected call, so one malformed element should not abort the entire element traversal.

## 5. Runtime environment exposed to addon chunks

The loader builds an addon environment that falls back to the real execution environment. It explicitly injects:

- `mspaint`: compatibility proxy for the legacy addon format.
- `Library`: `getgenv().Library` or `getgenv().lib`.
- `Toggles`: `Library.Toggles`, otherwise `shared.Toggles`, otherwise an empty table.
- `Options`: `Library.Options`, otherwise `shared.Options`, otherwise an empty table.

The loader initializes `getgenv().Linoria` from shared Toggles/Options if it is absent, and sets `getgenv().lib` to Linoria or Library.

Do not assume every executor global is available. The environment fallback is executor/runtime-dependent.

## 6. Legacy mspaint-style addon compatibility

The loader also supports a legacy format using the injected `mspaint` proxy. The proxy recognizes:

- `mspaint.AddonInfo = { Name = "...", ... }`
- `mspaint.Groupbox` to lazily create the addon's groupbox.

Accessing `mspaint.Groupbox` marks the chunk as a legacy addon and creates a groupbox with a Reload Addon button, title, and description. The loader sets the group's `Tab` to the Addons tab when needed and fills `Tab.Window` with the Addons API's window when missing.

This compatibility path is separate from the native return-table path. Do not mix the two formats in one addon unless there is a deliberate compatibility reason.

## 7. Error and reload behavior

- File compilation errors are raised as `Syntax error: ...`.
- Native addon validation errors are logged as warnings.
- Each element is protected independently with `pcall`; element errors are warned with the addon filename.
- A legacy addon gets a generated groupbox with a `Reload Addon` button.
- A failed top-level load may create an error groupbox with a Copy Error button.
- Reload destroys the previous legacy groupbox inside `pcall`, then reruns the addon file.

The loader does not expose a documented native addon unload callback or a guaranteed cleanup hook. Addons that create connections, tasks, or GUI instances should implement their own explicit lifecycle and cleanup controls. Do not assume reloading a native return-table addon automatically cleans up its external resources.

## 8. Safe implementation conventions for Fairwell

1. Prefer the native return-table format for new addons.
2. Use unique, stable `Name` values for every interactive element.
3. Normalize callback inputs explicitly (for example, `enabled = value == true` for toggles).
4. Validate tables before iterating with `pairs` or `ipairs`.
5. Store every `RBXScriptConnection` created by the addon and disconnect it only after checking that it exists and is still connected where supported.
6. Guard delayed/task callbacks with a running flag and check that referenced Instances still have a parent.
7. Wrap optional executor APIs and notification integrations in `pcall`.
8. Avoid mutating shared UI registries unless the exact lifecycle is verified.
9. Keep addon UI definitions separate from feature runtime logic so each can be tested independently.
10. Treat this fork's source as the implementation authority; update this document when the source changes.

## 9. Source links

- [Addon loader](https://github.com/reepyissomeone/Msdoors.gg-addom-check/blob/main/misc/main/tabs/addons.luau)
- [Obsidian library](https://github.com/reepyissomeone/Msdoors.gg-addom-check/blob/main/misc/main/librarys/Obsidian/Library.lua)
- [Linoria library](https://github.com/reepyissomeone/Msdoors.gg-addom-check/blob/main/misc/main/librarys/Linoria/Library.lua)
- [Fairwell Companion native addon reference](https://github.com/reepyissomeone/Companion-addon/blob/main/addons/FairwellCompanion.lua)
