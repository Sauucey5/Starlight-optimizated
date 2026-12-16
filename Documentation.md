# Starlight Interface Suite: Developer Reference

> Hosted docs: [Nebula Softworks Docs](https://docs.nebulasoftworks.xyz)

This reference describes the public API in `Source.lua` for **Prerelease Beta 5.03Meow** (interface build `B5B9`). It was written from the source code. Where a feature is only mentioned in comments or in the bundled test example, this page says so instead of documenting it as working. See `OPTIMIZATION_NOTES.md` for the list of changes and known gaps.

Starlight is a GUI model-based library. The window, tab, and element templates are built as Roblox GUI assets in Studio and cloned at runtime.

## Contents

1. [Loading the library](#loading-the-library)
2. [Global flags and environment](#global-flags-and-environment)
3. [Top-level fields](#top-level-fields)
4. [Creating a window](#creating-a-window)
5. [Window, tab section, and tab](#window-tab-section-and-tab)
6. [Groupboxes](#groupboxes)
7. [Elements](#elements)
8. [Nested elements](#nested-elements)
9. [Element methods](#element-methods)
10. [Dialogs](#dialogs)
11. [Notifications](#notifications)
12. [Themes](#themes)
13. [Configs and the file system](#configs-and-the-file-system)
14. [Premium helpers](#premium-helpers)
15. [Utilities](#utilities)
16. [Limitations](#limitations)

---

## Loading the library

`Source.lua` returns the `Starlight` table. In an executor, load it with `loadstring`:

```lua
local Starlight = loadstring(game:HttpGet("YOUR_URL_TO_Source.lua"))()
```

The script depends on services and on the `StarlightUI` interface model. In Roblox Studio the Acrylic module is read from `ReplicatedStorage.AcrylicBundled`.

## Global flags and environment

The library reads these optional globals before it loads. Set them with `getgenv()` in an executor.

| Global | Type | Effect |
|---|---|---|
| `SecureMode` | boolean | When truthy, disables `VirtualInputManager` and forces the Acrylic flag off. |
| `NoAnticheat` | boolean | Defaults to enabled when `nil`. Setting it to `false` turns off the Acrylic flag. |
| `StarlightAcrylicSource` | string | URL of a custom `AcrylicModule.luau` to load instead of the default host. |
| `StarlightAcrylicRefresh` | boolean | Ignores the disk cache and downloads the Acrylic module again. |

The Acrylic module is cached at `Starlight/AcrylicModule.luau` in the executor workspace when file functions are available. Later launches compile the cached copy and skip the download. The module is compiled with `loadstring`, so the source is not verified by hash or signature.

Acrylic components share one render scheduler: camera and layout changes only mark a component dirty, and each dirty component re-renders once per frame. Components that are hidden (`AcrylicPaint.SetVisibility(false)`) are skipped until they are shown again. A hidden component whose `Model.Transparency` was set directly by `Source.lua` code (colour picker, dropdown) is not detected as hidden and still renders.

In Studio, Acrylic is always on and the bundled module is read. In an executor, Acrylic is on unless `NoAnticheat` is `false`, and `SecureMode` always turns it off. When it is off, `AcrylicPaint` objects still exist but their `Model` is an inert part and nothing is drawn.

## Top-level fields

These fields are set on the `Starlight` table.

| Field | Default | Description |
|---|---|---|
| `InterfaceBuild` | `"B5B9"` | Build this version expects. A mismatch triggers a warning unless `BuildWarnings` is `false`. |
| `WindowKeybind` | `"K"` | Key that shows or hides the window. |
| `MaxVisibleNotifications` | `6` | Notifications shown at once. Extra notifications wait in a queue. |
| `Themes` | (table) | Built-in themes, keyed by name. See [Themes](#themes). |
| `CurrentTheme` | (set by `SetTheme`) | Copy of the active theme. |
| `Window` | `nil` | Set by `CreateWindow`. Holds the window's `Instance`, `TabSections`, `Values`, and related state. |
| `FileSystem.Folder` | `"Starlight Interface Suite"` | Root folder for configs and themes. |
| `FileSystem.FileExtension` | `".starlight"` | Extension for config and theme files. |
| `Minimized`, `Maximized` | `false` | Window state flags. |

## Creating a window

```lua
local Window = Starlight:CreateWindow({
    Name = "My Script",
    Subtitle = "optional subtitle",
    Icon = 92936499827985,          -- asset id, optional

    LoadingEnabled = false,
    LoadingSettings = {
        Title = "My Script",
        Subtitle = "Loading",
        Logo = 0,                   -- asset id, optional
    },

    StartHidden = false,            -- open with the window hidden; press WindowKeybind to show it
    BuildWarnings = true,           -- warn when StarlightUI build does not match InterfaceBuild
    NotifyOnCallbackError = true,   -- show a notification when a callback errors

    FileSettings = {
        RootFolder = nil,           -- optional subfolder under FileSystem.Folder
        ConfigFolder = "configs",   -- folder name for configs
        ThemesInRoot = true,        -- only used when RootFolder is set; defaults to true then
    },

    DefaultSize = UDim2.fromOffset(600, 450), -- optional
})
```

### Options that are implemented

| Option | Notes |
|---|---|
| `Name`, `Subtitle`, `Icon` | Shown in the sidebar, topbar, and mobile toggle. |
| `LoadingEnabled`, `LoadingSettings` | Shows the loading screen. `LoadingSettings.Logo` is read; `Title` and `Subtitle` are not shown in the active code path. |
| `StartHidden` | Opens with the interface hidden. |
| `BuildWarnings` | Warns on a build mismatch. Defaults to on. |
| `NotifyOnCallbackError` | Notifies when an element callback fails. Defaults to on. |
| `FileSettings` | Sets config and theme folders. `RootFolder`, `ConfigFolder`, and `ThemesInRoot` are read. `ThemeFolder` is declared in the comment block but is not read. |
| `DefaultSize` | Initial window size as a `UDim2`. |
| `ConfigurationSettings` | Legacy form. `RootFolder` and `FolderName` are copied into `FileSettings` when the newer fields are missing. |

### Options that are not implemented

These appear in the options comment block or in the bundled example, but `Source.lua` never reads them. Do not rely on them.

| Option | Status |
|---|---|
| `KeySystem` (all fields) | Not implemented. Nothing checks keys or shows a key prompt. |
| `Discord` (auto-join) | Not implemented. The Discord invite is only a home-tab button; see `CreateHomeTab`. |
| `InterfaceAdvertisingPrompts` | Not implemented. |

## Window, tab section, and tab

A window holds **tab sections**. Each tab section holds **tabs**. Each tab holds **groupboxes**, and groupboxes hold **elements**.

```lua
local Section = Window:CreateTabSection("MAIN")
local Tab = Section:CreateTab({
    Name = "Combat",
    Columns = 2,        -- 1 to 3
    Icon = 0,           -- asset id or string, optional
})
local Box = Tab:CreateGroupbox({
    Name = "Aim",
    Column = 1,         -- which column the box sits in
    Style = 1,          -- 1 or 2
    Icon = 0,           -- optional
})
```

### Window methods

| Method | Description |
|---|---|
| `Window:CreateTabSection(Name, Visible)` | Adds a tab section. `Name` defaults to `"Empty Section"`. |
| `Window:CreateHomeTab(TabSettings)` | Adds the home tab once per window. Later calls return without making another. Fields: `SupportedExecutors`, `UnsupportedExecutors`, `DiscordInvite`, `Changelog`, `IconStyle`. The place name, region and friends counts are loaded in the background and appear after the tab is shown. |
| `Window:PromptDialog(ModalSettings)` | Shows a modal dialog. See [Dialogs](#dialogs). |

### Tab section methods

| Method | Description |
|---|---|
| `TabSection:CreateTab(TabSettings, TabIndex)` | Adds a tab. |
| `TabSection:CreateCustomTab(TabSettings, TabIndex)` | Adds a tab with a custom page. |
| `TabSection:Set(NewName)` | Renames the section. Returns `true`, or `false` plus a message when the name is empty or already in use. The old name is removed from `Window.TabSections`. |
| `TabSection:Destroy()` | Removes the section and its tabs. |

### Tab methods

| Method | Description |
|---|---|
| `Tab:CreateGroupbox(GroupboxSettings, GroupIndex)` | Adds a groupbox. |
| `Tab:CreateTabbox(TabboxSettings, TabboxIndex)` | Adds a groupbox with a tab strip. Settings: `Name`, `Icon`, `Column`, `Style`, `Tabs = {"A","B"}`, `Default`. Returns a tabbox with `AddTab(name)`, `SelectTab(name)`, `GetActiveTab()`, `Destroy()` and `Tabs[name]`. Each sub-tab has the normal groupbox `Create*` methods. Element Indexes must be unique across the whole tabbox. |
| `Tab:Set(NewTabSettings)` | Replaces the tab's settings and updates its button label. |
| `Tab:Destroy()` | Removes the tab's page and button. |
| `Tab:BuildThemeGroupbox(Column, Style, ButtonsCentered)` | Adds a ready-made theme picker, editor, and theme save/load UI. |
| `Tab:BuildConfigGroupbox(Column, Style, ButtonsCentered)` | Adds a ready-made config create/load/save/delete/autoload UI. Shows a notice in Studio or when file functions are missing. |

### The Index argument

Constructors for tabs, groupboxes, and most elements take an optional **Index** string after the settings table, for example `CreateTab(settings, "main")` or `CreateToggle(settings, "esp")`. Starlight stores each object under that key in `Window.TabSections[...].Tabs[...].Groupboxes[...].Elements[...]`.

- Config files save each element under the dotted path of these keys, so renaming an Index orphans its saved value.
- Two objects with the same Index in the same parent overwrite each other.
- `CreateSwitch`, `CreateCheckbox`, `CreatePrimaryButton`, and `CreateSecondaryButton` take no Index and are keyed by their `Name`. Keep those names unique inside a groupbox.

## Groupboxes

Settings: `Name`, `Icon` (optional), `Column` (default `1`), `Style` (default `1`).

| Method | Description |
|---|---|
| `Groupbox:Set(NewGroupboxSettings)` | Partial update. Missing fields keep their current value. The box is rebuilt and the new settings are saved. |
| `Groupbox:Destroy()` | Removes the groupbox and all its elements. |
| `Groupbox:CreateToggle`, `CreateSwitch`, `CreateCheckbox`, `CreateButton`, `CreatePrimaryButton`, `CreateSecondaryButton`, `CreateDropdown`, `CreateBind`, `CreateSlider`, `CreateInput`, `CreateLabel`, `CreateParagraph`, `CreateDivider` | Element constructors. See below. |

## Elements

Every element takes a settings table. `Name` is required for most elements. Fields marked optional can be left out.

### Button

`Groupbox:CreateButton(Settings, Index)`

| Field | Notes |
|---|---|
| `Name` | Label. |
| `Icon` | Optional asset id. |
| `Style` | Defaults to `2`. |
| `Tooltip` | Optional tooltip text. |
| `CenterContent` | Optional horizontal alignment for the header. |
| `Callback` | `function()`. |

`CreatePrimaryButton` and `CreateSecondaryButton` are separate constructors with the same fields. Their comments say these will be merged into `CreateButton` in a later update.

### Toggle

`Groupbox:CreateToggle(Settings, Index)`

| Field | Notes |
|---|---|
| `Name`, `Icon`, `Tooltip` | As above. |
| `CurrentValue` | Starting value. Defaults to `false`. |
| `Style` | Defaults to `1`. |
| `CheckboxIcon` | Optional. |
| `Callback` | `function(bool)`. |

A toggle can hold nested elements. See [Nested elements](#nested-elements).

### Switch and checkbox

`Groupbox:CreateSwitch(Settings)` and `Groupbox:CreateCheckbox(Settings)`

Both take `Name`, `Icon`, `ImageSource`, `CurrentValue` (default `false`), `InitialCallback` (default `true`), and `Callback(bool)`.

### Dropdown

`Groupbox:CreateDropdown(Settings)`

| Field | Notes |
|---|---|
| `Options` | Array of strings. |
| `CurrentOption` | String or array. Defaults to the first option. |
| `MultipleOptions` | Allows more than one selection. Defaults to `false`. |
| `Special` | `0` or `nil` for none, `1` for players, `2` for teams. |
| `Callback` | `function(string)` in single-select mode, `function(table)` when `MultipleOptions = true`. |

### Bind

`Groupbox:CreateBind(Settings)`

| Field | Notes |
|---|---|
| `CurrentValue` | Key name as a string. |
| `HoldToInteract` | Defaults to `false`. |
| `SyncToggleState` | Defaults to `true`. The source comment says it is required when the bind sits on a toggle. |
| `Callback(bool)` | Fires when the bind activates or releases. |
| `ChangedCallback(string)` | Fires when the key changes. |

Use `Starlight:FindKeybindConflicts()` to find keys that are bound more than once.

### Slider

`Groupbox:CreateSlider(Settings, Index)`

| Field | Notes |
|---|---|
| `Range` | `{min, max}` numbers with `min < max`. Required. |
| `CurrentValue` | Defaults to `Range[1]`. Clamped into `Range`. |
| `Increment` | Defaults to `1`. A non-number or a value of `0` or less is replaced with `1`. |
| `HideMax` | Hides the maximum label. Defaults to `false`. |
| `Suffix` | Text after the value. `"%"` is written without a space. |
| `Callback(number)` | |

`CreateSlider` raises an error if `Range` is missing, is not two numbers, or has `min >= max`.

### Input

`Groupbox:CreateInput(Settings, Index)`

| Field | Notes |
|---|---|
| `CurrentValue` | Defaults to `""`. |
| `PlaceholderText` | Defaults to `""`. |
| `RemoveTextAfterFocusLost` | Defaults to `false`. |
| `RemoveTextOnFocus` | Optional. |
| `Numeric` | Accepts numbers only. |
| `Enter` | Only fires on Enter. |
| `MaxCharacters` | `-1` (default) is unlimited, `0` allows no characters, and a positive number caps the length. Text longer than the cap is truncated. |
| `Callback(string)` | |

### Label, paragraph, and divider

- `CreateLabel(Settings, Index)`: `Name`, `Icon`. Labels can hold nested elements.
- `CreateParagraph(Settings, Index)`: `Name`, `Icon`, `Content`.
- `CreateDivider()`: no settings.

## Nested elements

Toggles and labels can hold nested controls. Nested controls are created from the parent element:

```lua
local toggle = Box:CreateToggle({
    Name = "ESP",
    CurrentValue = false,
    Callback = function(on) end,
})

toggle:AddColorPicker({
    CurrentValue = Color3.fromRGB(255, 0, 0),
    Callback = function(color: Color3, transparency: number) end,
})

toggle:AddBind({ CurrentValue = "E", Callback = function(active) end })
toggle:AddDropdown({ Options = { "Head", "Torso" }, CurrentOption = "Head", Callback = function(v) end })
```

`AddBind`, `AddDropdown`, and `AddColorPicker` are methods on the element object. They are not top-level constructors. Nested colour picker values are saved as RGB tables and turned back into `Color3` on load.

## Element methods

These methods are on the object returned by a constructor.

| Method | Description |
|---|---|
| `element:Set(NewSettings)` | Updates the element. Fields left out of `NewSettings` keep their current value. |
| `element:Lock(Reason)` | Greys the element out and blocks input. |
| `element:Unlock()` | Reverses `Lock`. |
| `element:SetVisible(bool)` | Shows or hides the element. |
| `element:IsVisible()` | Returns whether any part of the element is visible. |
| `element:Destroy()` | Removes the element from the groupbox. |
| `element:AddBind`, `AddDropdown`, `AddColorPicker` | Adds a nested control. See [Nested elements](#nested-elements). |

## Dialogs

```lua
Window:PromptDialog({
    Name = "Are you sure?",
    Content = "This cannot be undone.",
    Type = 1,
    Actions = {
        Primary = { Name = "Confirm", Callback = function() end },
        { Name = "Cancel", Callback = function() end },
    },
})
```

- `Type = 1`: a confirmation dialog with actions as above.
- `Type = 2`: a dialog with a text input. Each action has `PlaceholderText` and `Callback(Text)`. The input respects `MaxCharacters`.

`PromptDialog` does not return a handle. The source comments out the return value, so you cannot close the dialog from code.

## Notifications

```lua
Starlight:Notification({
    Title = "Saved",
    Content = "Your settings were saved.",
    Icon = 6026568227,   -- optional asset id
    Duration = 5,        -- optional, seconds
})
```

Notifications are queued. At most `Starlight.MaxVisibleNotifications` appear at once. `Notification` does not return a handle, so you cannot update or dismiss a notification you created.

## Themes

Built-in themes are in `Starlight.Themes`:

Starlight (default), Hollywood Dark, Hollywood Light, Hollywood Fluent, Orca, Glacier, Pacific, Neo, Neo (Dark), Crimson, Nebula, Evergreen, Ubuntu, Luna, Tokyo Night, OperaGX, BBot, Catppuccin Mocha, Catppuccin Macchiato, Catppuccin Frappe, Catppuccin Latte.

```lua
Starlight:SetTheme("Tokyo Night")          -- by name
Starlight:SetTheme(customThemeTable)       -- by table
```

A theme table has the groups `Backgrounds`, `Foregrounds`, `Miscellaneous`, and `Accents` (with `Main` and `Brighter` as `ColorSequence`). `SetTheme` copies the table and does not validate it. A theme with a missing or mistyped key can leave parts of the UI with a nil colour.

Internal helpers `encodeTheme` and `decodeTheme` convert themes to and from JSON. The autoload theme loader reads themes saved as `.starlight` files from the themes folder.

## Configs and the file system

Configs are stored as JSON in `Starlight Interface Suite/<RootFolder>/<ConfigFolder>/configs/`. The config file extension is `.starlight`.

### What gets saved

Only fields listed in each element class's whitelist are saved. Callbacks and UI metadata are not. Buttons (including primary and secondary), labels, paragraphs, and dividers have no saved state. Switches and checkboxes save `CurrentValue`. Colour pickers store their colour as an RGB table.

Elements with `IgnoreConfig = true` are skipped.

### Functions

| Function | Returns | Description |
|---|---|---|
| `Starlight.FileSystem:SerializeConfig()` | `true, json` or `false, message` | Builds the JSON for the current window without writing a file. |
| `Starlight.FileSystem:SaveConfig(file, path)` | `true` or `false, message` | Writes a config file. The write is protected with `pcall`. |
| `Starlight.FileSystem:LoadConfig(file, path)` | `true` or `false, message` | Reads a config file and applies it. |
| `Starlight.FileSystem:ApplyConfig(json)` | `true` or `false, message` | Applies a JSON string. Entries apply in saved order. Malformed or failed entries are skipped with a warning, and the result is `false` if any entry failed. |
| `Starlight.FileSystem:ExportConfig()` | `true, json` | Copies the config to the clipboard when `setclipboard` exists, and returns it. |
| `Starlight.FileSystem:ImportConfig(json)` | `true` or `false, message` | Applies a JSON string, for example one shared by another user. |
| `Starlight.FileSystem:EnableAutosave(file, path, interval)` | `true` or `false, message` | Saves every `interval` seconds, with a minimum of 5. It writes only when the serialized state changes. A failed write is logged and retried on a later interval. |
| `Starlight.FileSystem:DisableAutosave()` | none | Stops autosave. |
| `Starlight.FileSystem:RefreshConfigList(path)` | table of names | Lists config names in a folder. |
| `Starlight:LoadAutoloadConfig()` | none | Loads the config named in `autoload.txt` in the configs folder. |
| `Starlight:LoadAutoloadTheme()` | none | Loads the theme named in `autoload.txt` in the themes folder. |

In Studio or when the file functions are missing, `SaveConfig`, `LoadConfig` and `EnableAutosave` return `false, "Config system unavailable."`, and `RefreshConfigList` returns an empty table. `SaveConfig`, `LoadConfig` and `EnableAutosave` also return `false, "Invalid config name."` when the file name is empty or contains `/`, `\` or `..`.

`Starlight:LoadAutoloadConfig()` and `Starlight:LoadAutoloadTheme()` still return the string `"Config system unavailable."` in those environments.

Config entries are applied after the elements that they target have been created. Callbacks may run before every value is restored.

### Path handling

The prebuilt **Create Config** button removes `/` and `\` from the name. `SaveConfig`, `LoadConfig`, and `ImportConfig` do not normalise paths, so pass only trusted names.

## Premium helpers

These are client-side presentation helpers. **They are not authorisation.** Any user can change them.

```lua
Starlight:SetPremiumStatus(true, "https://example.com/unlock")
Starlight:IsPremium()   -- true or false

local ok, group = Starlight:PremiumGroup(Tab, {
    Name = "Premium",
    Icon = 0,
    Column = 1,
    Style = 1,
    Features = { "Feature A", "Feature B" },
}, function(groupbox, tab)
    groupbox:CreateToggle({ Name = "Feature A", Callback = function() end })
end)
```

- Premium users: the builder runs with the new groupbox as its first argument and the tab as the second.
- Non-premium users: each feature becomes a locked button. Clicking one shows a notification and copies the unlock URL when `setclipboard` exists.
- `PremiumGroup` returns `false, group` for non-premium users and `true, group` for premium users. A builder error returns `false, group, err`.

## Utilities

| Function | Description |
|---|---|
| `Starlight:SetScale(scale)` | Scales the window. Pass a number from `0.6` to `1.5`, or `"auto"` to fit the screen. |
| `Starlight:ToggleSearch()` | Opens or closes the element search. |
| `Starlight:SearchElements(query)` | Returns matching elements as a list. |
| `Starlight:FilterElements(query)` | Hides elements that do not match the query. Returns the count of visible matches. |
| `Starlight:FindKeybindConflicts()` | Returns a table of keys to the names of the actions that use them. |
| `Starlight:WarnKeybindConflict(newKey)` | Sends a notification when `newKey` is already in use. |
| `Starlight:DisableAllToggles(exclude)` | Turns off every toggle. `exclude` is a table of names to skip. |
| `Starlight:ToggleProfiler()` | Shows or hides the built-in profiler. |
| `Starlight:HideInterface(notify)`, `ShowInterface()`, `ToggleInterface()` | Hide or show the window. The window keybind uses these. |
| `Starlight:OnDestroy(func)` | Sets a function to run when the interface is destroyed. |
| `Starlight:Destroy()` | Destroys the interface. |

## Source.lua map

Line numbers are approximate and are for the current `Source.lua` (12,342 lines).

| Lines | What is there |
|---|---|
| 1-67 | Header comment: credits, notes, meaning of `**` and `****` in settings comments. |
| 69-~1030 | Core variables, services, Acrylic loader, themes, helper tables, `Tween`, `PathCache`, `ClassInterfacer`, `ConfigMethods`. |
| ~1230-2110 | Extensions: element search, `SetScale`, keybind conflicts, profiler, `Color.Pack`/`Unpack`, `BlurredGui`. |
| ~2800-2950 | Interface management: loads and parents the `Starlight V2` model, build check. |
| ~2950-3370 | `OnDestroy`, `Destroy`, show/hide, `DisableAllToggles`, `Notification`. |
| ~3370 | `CreateWindow`, then `PromptDialog`, `CreateHomeTab`, `CreateTabSection`, `CreateTab`, `CreateGroupbox`. |
| ~5190-9920 | Element constructors and nested `AddBind`/`AddColorPicker`/`AddDropdown`. |
| ~9940 and ~10800 | `Tab:BuildThemeGroupbox`, `Tab:BuildConfigGroupbox`. |
| ~11460-11800 | Config system, `SetTheme`, autoload helpers. |
| ~11810-12190 | Studio-only demo (`Testing`). Does not run in an executor. |
| ~12200-end | Premium helpers, then `return Starlight`. |

## Bug-review fixes

See `OPTIMIZATION_NOTES.md`, items 14 to 23, for the full list. The ones that change behavior:

- Switch, Checkbox, PrimaryButton, and SecondaryButton now carry a `Class`, so configs save and load them without errors. Switch and checkbox save `CurrentValue`.
- `Set({ CurrentValue = ... })` on a switch or checkbox now redraws it and fires the callback when the value changed.
- `InitialCallback` (switch, checkbox), `SyncToggleState` (bind), and `Enter` (type 2 dialog) can now be set to `false`.
- Renaming or destroying those four elements keeps the registry correct. A missing `Callback` no longer shows "Callback Error".
- A missing `NebulaIcons` module no longer stops the library loading in Studio.
- Performance pass (see `OPTIMIZATION_NOTES.md`, items 33 to 38): Acrylic blur renders once per frame through one shared scheduler and skips hidden components, `Tween.Info` returns cached `TweenInfo` objects, theme changes only write properties whose value changed, hiding a large window no longer builds a descendants table each time, and the Home tab's FPS counter is O(1) per frame.
- The Home tab's "Currently Playing" name, Region and friends counts now fill in a moment after the tab appears instead of blocking it. If the request fails (unpublished place in Studio, HTTP errors, rate limits) those labels keep their defaults and the rest of the tab still works.
- `SaveConfig` and `LoadConfig` now return `false, message` (not a bare string) when the config system is unavailable, so callers no longer treat that as success. Config names are validated. The prebuilt theme Create and Overwrite buttons now report encode and file-system failures instead of showing success. `CreateSlider` validates `Range` and `Increment`. `Ctrl+F` search ignores key presses that the game already handled (such as typing in a chat box). The camera reference follows `CurrentCamera` changes.

## Limitations

- **Acrylic needs re-hosting.** `Modules/Acrylic/` was fixed (one shared gate, per-component cleanup, camera changes, one shared render scheduler), but executors download the Acrylic module from a remote host. Host the updated `Modules/Acrylic/Build.luau` and set `getgenv().StarlightAcrylicSource`, or they keep running the old module. See `OPTIMIZATION_NOTES.md`, items 12, 13 and 33.
- **Element constructors are not all synchronous.** An element's `Instance` may not exist right after the constructor returns.
- **Connections.** Element methods create connections directly and do not keep a registry. `Destroy` on an element does not disconnect every listener it created.
- **Camera.** `Source.lua` now re-reads `workspace.CurrentCamera` when it changes. Window positions that were already computed are not recalculated until the window is next moved or reset.
- **Not tested at runtime.** The source changes listed in `OPTIMIZATION_NOTES.md` have not been checked in Studio or an executor.
- **Studio demo.** The `Testing` block calls `NebulaIcons:GetIcon`, so it still errors in Studio without that module.
- **Missing callbacks.** Toggle, slider, input, and button callbacks are not defaulted. Always pass a `Callback`.
- **Planned merges.** Comments say Primary/Secondary buttons will merge into `CreateButton`, and checkbox into switch, so those names may change.
- **Remote code.** The Acrylic module is downloaded and compiled with `loadstring` without a hash or signature check.
