# Starlight — Optimization and Source Audit Notes

This file summarizes the edits made to the supplied Roblox Luau UI library. The code was inspected statically. No Roblox Studio client, executor, or Luau compiler/analyzer was available for runtime verification, so these changes must be tested before release.

## Changes applied to `Source.lua`

### 1. Guard `getgenv`

**Original issue:** The source immediately indexed `getgenv().SecureMode` while setting up `VirtualInputManager`. `getgenv` is executor-specific and can be absent in Studio or other environments.

**Change:** The access is now guarded with `if getgenv and not getgenv().SecureMode then`.

**Result:** Avoids that immediate nil-global access in environments without `getgenv`. This does not make the full source executor-independent; the asset and Studio dependencies described in the developer guide still apply.

### 2. Serialize only supported config state

**Original issue:** The old serializer saved most of an element's whole `Values` table. That table can contain callback functions and other values that are not valid JSON data.

**Change:** `ConfigMethods.Save` now serializes only the fields in `ClassInterfacer` for the element class. It also converts a ColorPicker's `Color3` value into the library's RGB table representation.

**Result:** Less accidental data in config files and fewer JSON encoding failures. Buttons, labels, paragraphs, and dividers remain stateless in the whitelist.

### 3. Repair nested ColorPicker config round-trip

**Original issue:** Nested objects were passed to the serializer without their class, so nested ColorPicker data did not take the color-specific serialization path. Loading also needed to reconstruct RGB values as a Roblox `Color3`.

**Change:** Nested serialization passes `nestedobject.Class`. `ConfigMethods.Load` uses the target object's class whitelist and converts nested ColorPicker RGB data back with `Color.Pack`.

**Result:** Main and nested ColorPicker settings use the same explicit serialization path.

### 4. Validate config targets and apply config entries sequentially

**Original issue:** The previous loader spawned one task per saved object. That allowed independent calls to `Set` and callbacks to overlap, and could silently ignore invalid paths.

**Change:** The loader validates the JSON root and each entry's path/data types, checks for a compatible `Set` method and supported class, and applies array entries in saved order under `pcall`. Failed or skipped entries are reported with `warn`, and the method returns failure if any entry could not be applied. `LoadConfig` also protects the `readfile` call.

**Result:** Deterministic application order, better malformed-import handling, and clearer diagnostics. Configs should still be loaded only after every target element has been created.

### 5. Protect config writes

**Original issue:** `SaveConfig` called `writefile` without protecting the call or returning a write error.

**Change:** The write is wrapped in `pcall`; the method returns `false, error` on failure and `true` on success.

**Result:** File-write failures can be handled by the caller instead of surfacing as an unhandled error.

### 6. Correct autosave retry behavior

**Original issue:** Autosave updated its `lastSaved` snapshot before confirming that `writefile` succeeded. After a failed write, the unchanged data could be treated as already saved and never retried.

**Change:** `lastSaved` is only updated after a successful protected write. Failures are logged.

**Result:** Autosave retries the same serialized state on a later interval after a write failure.

### 7. Fix `MaxCharacters`

**Original issue:** The previous condition checked `MaxCharacters < 0` and then compared the input length against `-1`. This did not implement a normal positive character cap.

**Change:** Both the standard input element and Type 2 dialog input now truncate when `MaxCharacters` is non-negative and the entered string is longer than the configured limit. The stored `CurrentValue` is updated from the truncated text.

**Result:** `-1` is unlimited; `0` allows no characters; positive values cap the input at that number of characters.

### 8. Keep TabSection registry in sync after rename

**Original issue:** Renaming a tab section inserted a new key but left the old key pointing to the same section.

**Change:** `TabSection:Set` now validates a non-empty string, removes the old key if it still points to this section, writes the new key, and returns a success value.

**Result:** Avoids stale duplicate registry entries after rename and prevents overwriting a different tab section that already uses the requested name.

### 9. Make Groupbox updates partial and persistent

**Original issue:** `Groupbox:Set` rebuilt the groupbox using the supplied settings and referenced the old captured `GroupboxSettings` for layout migration. A partial update could omit important prior values or leave the closure with stale settings.

**Change:** Missing fields are copied from the current settings before reconstruction. The updated settings are written back to the closure, `Groupbox.Values`, and the window's groupbox registry.

**Result:** Partial updates such as changing only `Name` or `Style` preserve the other configuration fields.

### 10. Repair the PremiumGroup API mismatch

**Original issue:** `PremiumGroup` called `CreateSection` and `CreateButton` on the Tab object, but the active API creates groupboxes from a Tab and buttons from a Groupbox. It also supplied unsupported button fields and used a `Warn` method that was not part of the documented window API.

**Change:** `PremiumGroup` now validates its Tab argument, creates a Groupbox, invokes a premium builder as `builder(groupbox, tab)`, and creates locked feature buttons through `groupbox:CreateButton` for non-premium users. It uses Starlight notifications and only attempts clipboard copying when the optional function exists.

**Result:** The helper now follows the active Tab → Groupbox → Button hierarchy. This changes the builder callback contract: builder code should add controls to the first `groupbox` argument. This remains untested in Roblox and should be validated.

### 11. Correct config creation feedback

**Original issue:** The prebuilt Create Config button displayed a failure notification when the write failed, but then continued and displayed a second success notification.

**Change:** The callback now returns immediately after a failed save and converts the failure detail to a string before displaying it.

**Result:** The UI no longer reports a config as created after a failed write.

## Changes applied to `Modules/Acrylic/src/AcrylicBlur.luau`

### 12. Align the Acrylic feature gate and handle disabled Acrylic

**Original issue:** The original early-return condition was inverted relative to the intended feature flag logic and could reference an undeclared `isStudio` variable. If the feature was disabled, the component could still continue and later dereference a missing model.

**Change:** The source now uses local `RunService`/`Workspace` references and an explicit `enabled` flag consistent with the bundled Acrylic gate. In disabled mode it returns `nil, nil`; component methods check whether the model exists before trying to update it.

**Result:** Avoids creating or dereferencing the Acrylic model when the effect is disabled. Studio enables the feature gate.

### 13. Add per-component connection cleanup

**Original issue:** Absolute position/size and parent property listeners were registered through the Creator module's global signal list, making ownership and cleanup unclear. Component destruction did not explicitly remove all listeners or the Acrylic model.

**Change:** The Acrylic blur component now keeps its own connection list, disconnects those connections when its frame is destroyed, and destroys the associated model if it still exists.

**Result:** Better ownership of resources and fewer leaked listeners/models when the component is removed.

## Files intentionally not rewritten

- `Modules/Acrylic/Build.luau` is autogenerated and is marked in the source as not intended for manual editing.
- `Modules/Acrylic/Acrylic.rbxm` is a bundled asset representation.
- The hosted `AcrylicModule.luau` is not included as a standalone hosted source file in this archive.

The Acrylic source changes in `Modules/Acrylic/src/` will not automatically reach the live executor loader. The hosted Acrylic module and Studio's `ReplicatedStorage.AcrylicBundled` must be regenerated/replaced using the original bundling process. That bundling process is not fully included in this archive.

## Issues identified but not patched

| Issue | Why it matters | Recommended next step |
|---|---|---|
| Some `CreateWindow` options are only listed in comments | Users may believe key system, automatic Discord join, or advertising prompt behavior exists | Remove stale settings from the template or implement them with clear security boundaries. |
| `Notification` returns its notification instance only inside `task.spawn` | Callers cannot synchronously receive a notification handle | Create and return the notification object from the outer method or keep it explicitly fire-and-forget. |
| `PromptDialog` has its modal return commented out | Consumers cannot reliably retain a modal handle | Return a modal controller with `Close`/`Destroy` methods. |
| Asynchronous element construction | `Instance` may not be ready immediately after a constructor returns | Build synchronously or expose `Ready` and `OnReady`. |
| Connections created directly throughout element methods | Destroying a control may leave active listeners or loops | Give each control a connection registry and disconnect it on `Destroy`. |
| Camera references may become stale after `CurrentCamera` changes | Acrylic and positioning logic can keep observing the old camera | Listen for `Workspace:GetPropertyChangedSignal("CurrentCamera")` and rebind camera signals. |
| Acrylic init and blur modules have multiple representations | Editing one source copy may not affect deployed bundle | Set up a reproducible build and a single versioned artifact pipeline. |
| Slider input validation is limited | Invalid/degenerate ranges can cause bad math or display state | Validate numeric bounds and increments before constructing the slider. |
| Theme input is not schema-validated | Incomplete custom themes can assign nil or wrong types | Validate every group/key/value type before `SetTheme`. |
| Config path names need centralized sanitation | Special path characters and traversal patterns can cause unexpected locations | Normalize and reject unsafe names in the file-system layer. |
| Remote Acrylic source is compiled without hash/signature verification | A modified remote response executes as code | Pin the version and verify a trusted digest/signature before `loadstring`. |
| Notification pruning should also own Acrylic cleanup | GUI/blur resources may survive notification removal | Destroy Acrylic objects and disconnect all related listeners when history entries are pruned. |

## Recommended test order

1. Test the `getgenv` guard in Studio and executor contexts.
2. Test normal startup with interface model build `B5B9` and the matching Acrylic bundle.
3. Test PremiumGroup in both premium and non-premium states; verify the builder receives the Groupbox as its first argument.
4. Save/load configs containing toggles, sliders, inputs, binds, dropdowns, and nested color pickers.
5. Force a write failure and confirm autosave retries and the prebuilt Create Config UI does not show a false success.
6. Test `MaxCharacters` with `-1`, `0`, `1`, and a larger value in both inputs and dialogs.
7. Rename a section and verify only the new key remains in `Window.TabSections`.
8. Call `Groupbox:Set` with a partial settings table and confirm its column/style/name remain correct.
9. Toggle Acrylic feature flags, destroy components, and check for orphaned parts/connections.
10. Run repeated create/destroy and notification stress tests while watching the built-in profiler.

## Verification statement

These are static source-level changes. No Luau compiler, Roblox Studio session, executor session, or live game test was available during this pass. The edits have not been runtime-certified. Verify the resulting project in the target Roblox environment before publishing it.
