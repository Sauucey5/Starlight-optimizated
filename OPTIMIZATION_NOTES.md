# Starlight — Optimization and Source Audit Notes

This file summarizes the edits made to the supplied Roblox Luau UI library. Items 1 to 11 are the first optimisation pass, items 14 to 23 are the later bug-review pass, and items 12 and 13 cover the Acrylic module. Items 24 to 32 are a third pass that used the Luau compiler and analyzer. Items 33 to 38 are a performance pass. It applies to `Prerelease Beta 5.03Meow` (interface build `B5B9`), as declared in `Source.lua`. The code was inspected statically. No Roblox Studio client, executor, or Luau compiler/analyzer was available for runtime verification, so these changes must be tested before release.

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

## Bug-review pass (items 14 to 23)

All changes are in `Source.lua`. `SOURCE_CHANGES.patch` is the full diff from the original upload to the current file.

### 14. Register Switch, Checkbox, PrimaryButton, and SecondaryButton for config

**Original issue:** These four elements had no `Class` and were missing from `ClassInterfacer`. Saving wrote empty, untyped entries. Every load logged "Unsupported config element class" and `ApplyConfig` always returned `false`. Switch and checkbox values were never saved.

**Change:** Added `Class` to each and whitelist entries (`CurrentValue` for switch and checkbox, none for the buttons).

### 15. Make Switch and Checkbox `Set` apply the value

**Original issue:** `Set` updated the name and icon but never the visual state, so config loading and script updates had no effect.

**Change:** `Set` now redraws the control and fires the callback when `CurrentValue` changed.

### 16. Fix `x or true` option defaults

**Original issue:** `InitialCallback` (switch, checkbox), `SyncToggleState` (bind), and `Enter` (type 2 dialog action) were always `true` because `false or true` is `true`.

**Change:** Each defaults to `true` only when it is `nil`.

### 17. Keep the element registry correct for the four elements above

**Original issue:** Primary and secondary button `Set` stored the settings table in the registry instead of the element and left the old name key. Switch and checkbox `Set` indexed a key that did not exist after a rename, which errors. None removed themselves on `Destroy`.

**Change:** `Set` moves the registry entry to the new name and keeps it pointing at the element. `Destroy` removes the entry.

### 18. Default `Callback` for the four elements above

**Original issue:** Without a `Callback`, a click ran `pcall(nil)` and flashed "Callback Error".

**Change:** Default `Callback = function() end`.

### 19. Do not require `NebulaIcons` unguarded in Studio

**Original issue:** `require(ReplicatedStorage.NebulaIcons)` ran on load in Studio and stopped the whole library if the module was missing.

**Change:** The require runs inside `pcall` with a short wait. On failure `NebulaIcons` is `false`.

### 20 to 23. Review notes (no code change)

- The Studio demo still calls `NebulaIcons:GetIcon` and errors without the module.
- Toggle, slider, input, and button callbacks are not defaulted.
- Primary and secondary buttons ignore `NotifyOnCallbackError`.
- (Fixed in item 28.) The `Ctrl+F` search hotkey now respects `processed`.

## Analyzer pass (items 24 to 32)

This pass ran `luau-compile` and `luau-analyze` over `Source.lua` and the Acrylic sources. `Source.lua` compiles with no syntax errors. The analyzer reports only Roblox and executor globals it does not know (expected outside Studio) plus lint warnings. The fixes below come from the findings and from reading the flagged code. Still not run in Studio or an executor.

### 24. Config functions returned a truthy string when unavailable

**Original issue:** `SaveConfig` and `LoadConfig` returned the bare string `"Config system unavailable."` in Studio or without file functions. Callers use `local success, returned = ...`, so `success` was that string (truthy). The UI reported "Configuration Created" and "Autoloaded Configuration" when nothing happened.

**Change:** Both return `false, "Config system unavailable."`. `RefreshConfigList` returns `{}` in that case (it was a string used as dropdown `Options`).

### 25. Theme Create and Overwrite always reported success

**Original issue:** Both buttons wrapped the work in `pcall` and only checked pcall's first value. An inner `return false, "Unable to encode..."` or the "File System unavailable" return still made pcall succeed, so the "Theme Created / Updated" notification showed. The failure branch also concatenated a possibly non-string value.

**Change:** The inner function now returns `true` or `false, message`, the outer code reads all three pcall results, and messages go through `tostring`. The create button no longer calls `isfile` before checking it exists.

### 26. Config name validation

**Original issue:** `SaveConfig`, `LoadConfig` and autosave used the file name as given, so `../x` or names with slashes wrote outside the configs folder.

**Change:** Names must be non-empty and contain no `/`, `\` or `..`. Otherwise the call returns `false, "Invalid config name."`. This closes the "config path names are only partly sanitized" row of the table below.

### 27. Slider validation

**Original issue:** A missing or reversed `Range` or a zero `Increment` caused divide-by-zero (`NaN` progress) or an unclear nil-index error.

**Change:** `Range` must be two numbers with `min < max` or `CreateSlider` raises a clear error. `CurrentValue` is clamped into the range, and an invalid `Increment` becomes `1`.

### 28. `Ctrl+F` ignored `processed`

**Change:** The search hotkey now does nothing when the key press was already handled by the game or a text box.

### 29. Stale `Camera` upvalue

**Change:** `Source.lua` listens for `workspace.CurrentCamera` changes and updates its `Camera` reference (disconnected on destroy with the other connections). Already-positioned windows are not moved.

### 30. `RefreshConfigList` fixes

**Change:** The "not a folder" message no longer calls `identifyexecutor()` unguarded (it errors when that function is missing) and no longer uses profanity. The config file name is cut using the last occurrence of the extension instead of the first.

### 31. Autoload fixes

**Change:** `LoadAutoloadConfig` trims whitespace and newlines around the name read from `autoload.txt`, and the error notification no longer concatenates a nil value.

### 32. Cleanup

**Change:** Removed the duplicated "Interface Variables" block (the variables were declared twice and shadowed). The two "Autoload Cleared" notifications passed an unused extra argument to `string.format`.

## Performance pass (items 33 to 38)

These are changes made to reduce work, found by reading the per-frame and per-toggle code paths. **Nothing here was profiled.** No Roblox Studio, executor, or frame-time measurement was available, so the effect sizes below are reasoning about how much work is removed, not measured gains. The pure logic (Acrylic scheduler, `Tween.Info` cache, FPS sampler) was exercised in the Luau runtime against mock objects; the Roblox behavior was not.

### 33. Acrylic: one shared render scheduler (`Modules/Acrylic/src/AcrylicBlur.luau`)

**Original issue:** Every blur component had its own three camera listeners (`CFrame`, `ViewportSize`, `FieldOfView`) and started a new thread for each change. One camera movement caused (components x 3) renders, a moved window rendered twice (`AbsolutePosition` and `AbsoluteSize` both fire), and hidden components kept rendering. Each render does three `ScreenPointToRay` calls plus a CFrame and mesh write.

**Change:**
- One set of camera listeners for the whole module, bound when the first component is created and removed when the last is destroyed. A `CurrentCamera` swap re-binds once and re-parents every model.
- A change only marks a component dirty. All dirty components render once in a single deferred flush, so a window move or a camera move costs one render per visible component per frame.
- `Blur.SetVisibility(false)` stops rendering for that component. `SetVisibility(true)` marks it dirty so it catches up. Components that `Source.lua` hides by writing `Model.Transparency` directly are not detected and keep rendering.
- Public API is unchanged (`Blur.Frame`, `Blur.Model`, `Blur.AddParent`, `Blur.SetVisibility`, `Blur.Destroy`, `Blur.Enabled`). The disabled state is unchanged.

**Tested with mocks:** coalescing of position and size events, camera spam, hidden skip and catch-up, camera swap, per-component destroy, last-component teardown, double destroy, re-create after teardown.

**Needs hosting:** `Build.luau` was rebuilt from `src/` (the old `AcrylicBlur` body matched the old `src/` file exactly before it was replaced). Executors only get this after you host `Build.luau` (see item 13). `Acrylic.rbxm` was not regenerated.

### 34. `Tween.Info` returns cached `TweenInfo` objects

**Original issue:** Nearly every hover, click and toggle called `TweenInfo.new` and two enum lookups. The default `Tween(...)` call path builds it again every time.

**Change:** One `TweenInfo` per (style, direction, time), kept in a nested table. `TweenInfo` values are immutable, so sharing them is safe. Verified that 5 calls with 3 distinct arguments create 3 objects and equal arguments return the same object.

### 35. Theme re-apply skips unchanged properties

**Change:** `applyThemeBinding` only assigns `object[property]` when the value differs. Switching themes that share colors, or re-applying the current theme, no longer writes every bound instance. Gradient bindings built from a single `Color3` still rebuild their `ColorSequence`.

### 36. `Hide` no longer counts descendants on every toggle

**Original issue:** Even with the fast path for windows over 150 instances, `Hide` called `GetDescendants()` (a table of every instance in the window) on each toggle only to count it.

**Change:** Interfaces found to be over the threshold are remembered (weak table), and later hides skip the call. A window that is over the threshold stays on the fast path.

### 37. Home tab network calls moved off the build path and protected

**Original issue:** `MarketplaceService:GetProductInfo`, `GetCountryRegionForPlayerAsync`, and `checkFriends()` (`GetFriendsAsync` with pagination, plus `GetFriendsOnline`) ran inline while the Home tab was being built, with no `pcall`. They delayed the tab by the full network time, and any failure (for example `GetProductInfo` on an unpublished place in Studio, or a rate limit) raised an error that aborted the rest of the Home tab setup, including the FPS connection and theme bindings.

**Change:** The place name and region run in one background task with `pcall`, and the friends panel runs in another with `pcall` and a `warn` on failure. The labels keep their default text until the data arrives.

### 38. Home tab FPS sampler is O(1) per frame

**Original issue:** Every `Heartbeat` the sampler shifted a table of about one second of timestamps (around 60 entries) to count frames in the last second. The label code also rebuilt `convertToHMS` on every refresh and resolved the label instances through a long path each time.

**Change:** Each frame only increments a counter. Twice a second the label divides the counter by the elapsed time. The label instances are cached and `convertToHMS` is defined once. While the window is minimized the label is not written, and the first refresh after restoring shows the average over that period. `Start` is now taken before any yielding work, so the first reading is no longer skewed by the network calls.

### Not optimized in this pass

- Element construction still runs groupboxes in `task.spawn`, and `ThemeMethods.bindTheme` still creates one `Destroying` connection per binding.
- The Studio `Testing` demo and the legacy `BlurredGui` string at the top of the extensions section are unchanged. The `BlurredGui` code is stored in a string and is not run by the library.
- `Source.lua` is still one 12k line file that is compiled on every load.
- To measure the effect, use the built-in profiler (`Starlight:ToggleProfiler()`): compare FPS and GUI instance count with Acrylic on and off, with a window open and being dragged.

### About `SOURCE_CHANGES.patch`

The previous patch also contained hunks for `Modules/Acrylic/src/AcrylicBlur.luau` and `README.md` that did not match the files in this archive (the Acrylic changes in items 12 and 13 were not in the archive at that point; they are applied now). It was replaced with a `Source.lua`-only diff so it matches what is shipped.

## Changes applied to `Modules/Acrylic/`

`ACRYLIC_CHANGES.patch` is the diff of `Modules/Acrylic/src/` against the original upload. `Modules/Acrylic/Build.luau` was regenerated from the updated sources.

### 12. One Acrylic feature gate, and a safe disabled state

**Original issue:** The three modules used different, wrong gate expressions. `AcrylicBlur.luau` returned when the gate was true, the opposite of `init.luau` and `CreateAcrylic.luau`, and read an undeclared `isStudio`. The expression `(NoAnticheat or not SecureMode)` also let `NoAnticheat = true` override `SecureMode`. When Acrylic was disabled, `Blur.Model` was `nil`, and `Source.lua` code such as `AcrylicObject.Model.Transparency = 1` (colour picker and dropdown) would error.

**Change:** `Utils.luau` now exports `isAcrylicEnabled()` as its third value, and `init.luau`, `CreateAcrylic.luau`, and `AcrylicBlur.luau` all use it. It matches the logic already in the shipped `Build.luau`: in an executor Acrylic is on unless `NoAnticheat == false`, always off when `SecureMode` is set, and always on in Studio. When disabled, `AcrylicBlur` returns the same API with an inert, unparented `Part` as `Model`, so callers do not error and nothing renders. `Blur.Enabled` reports the state.

### 13. Per-component cleanup and camera handling

**Original issue:** Position, size, and parent listeners were added to a shared `Creator.Signals` list that was never cleaned, so destroyed components leaked listeners and 3D parts. `BlurFolder` and the render listeners were bound to the camera that existed at load.

**Change:**
- Each component keeps its own connection list and gets `Blur.Destroy()` (also exposed as `AcrylicPaint.Destroy`). It runs automatically when the component's frame is destroyed, for example when its notification is removed.
- The blur folder is resolved on demand. A listener on `Workspace.CurrentCamera` re-binds the camera signals and re-parents the model, and a missing camera at load is tolerated.
- `Utils.luau` no longer errors when `CurrentCamera` is `nil`.

**Still true:** The bundled asset `Modules/Acrylic/Acrylic.rbxm` was not regenerated (it is a binary Roblox file). The hosted `AcrylicModule.luau` that executors download is not in this archive. To use the fix, host the new `Build.luau` as your Acrylic module and set `getgenv().StarlightAcrylicSource` to its URL (and `getgenv().StarlightAcrylicRefresh = true` once to bypass the cache). In Studio, rebuild `ReplicatedStorage.AcrylicBundled` from `src/`.

## Files intentionally not rewritten

- `Modules/Acrylic/Build.luau` is marked as autogenerated by Maui. It was regenerated by hand from `src/` for this update (module bodies replaced, loader unchanged). Rebuild it with your normal bundler when you can.
- `Modules/Acrylic/Acrylic.rbxm` is a bundled asset representation.
- The hosted `AcrylicModule.luau` is not included as a standalone hosted source file in this archive.

The updated Acrylic code only takes effect once it is hosted or bundled as described under item 13.

## Issues identified but not patched

| Issue | Why it matters | Recommended next step |
|---|---|---|
| `KeySystem`, `Discord` auto-join, and `InterfaceAdvertisingPrompts` appear only in the `CreateWindow` comment block and the bundled example; `Source.lua` never reads them | Users may believe a key system, automatic Discord join, or advertising prompts exist | Remove the stale options from the template or implement them with clear security boundaries. The documentation now lists them as not implemented. |
| `Notification` does not return a handle; the notification is created inside `task.spawn` | Callers cannot update or dismiss a notification they created | Create the object synchronously and return it, or document the call as fire-and-forget. |
| `PromptDialog` has its modal return commented out | Consumers cannot reliably retain a modal handle | Return a modal controller with `Close`/`Destroy` methods. |
| Asynchronous element construction | `Instance` may not be ready immediately after a constructor returns (groupboxes build in `task.spawn`) | Build synchronously or expose `Ready` and `OnReady`. |
| Connections created directly throughout element methods | Destroying a control may leave active listeners or loops | Give each control a connection registry and disconnect it on `Destroy`. |
| Blur render code in `Source.lua` binds to the camera that existed when each blur was created | The `Camera` reference now updates, but existing blur parts stay parented to the old camera folder | Rebuild blur parts on camera change, or use the fixed Acrylic module. |
| Acrylic init and blur modules have multiple representations | Editing one source copy may not affect deployed bundle | Set up a reproducible build and a single versioned artifact pipeline. |
| Theme input is not schema-validated | Incomplete custom themes can assign nil or wrong types | Validate every group/key/value type before `SetTheme`. |
| Remote Acrylic source is compiled without hash/signature verification | A modified remote response executes as code. Source is cached on disk after the first download, so a bad response persists until `StarlightAcrylicRefresh` is set | Pin the version and verify a trusted digest/signature before `loadstring`. |

## Recommended test order

0. After hosting the new `Build.luau`: drag the window and move the camera with Acrylic on and confirm the blur follows once per frame without lag or flicker; hide and show the window and confirm the blur returns in the right place; open a colour picker and a dropdown; replace `workspace.CurrentCamera` and confirm the blur follows.
Host or bundle the updated Acrylic module first (item 13), otherwise executors keep loading the old one.

1. Test the `getgenv` guard in Studio and executor contexts.
2. Test normal startup with interface model build `B5B9` and the matching Acrylic bundle.
3. Save and load a config containing a switch, a checkbox, and primary and secondary buttons, then change a switch with `Set` and confirm it redraws.
3a. Test PremiumGroup in both premium and non-premium states; verify the builder receives the Groupbox as its first argument.
4. Save/load configs containing toggles, sliders, inputs, binds, dropdowns, and nested color pickers.
5. Force a write failure and confirm autosave retries and the prebuilt Create Config UI does not show a false success.
6. Test `MaxCharacters` with `-1`, `0`, `1`, and a larger value in both inputs and dialogs.
7. Rename a section and verify only the new key remains in `Window.TabSections`.
8. Call `Groupbox:Set` with a partial settings table and confirm its column/style/name remain correct.
9. Run with `SecureMode = true` and with `NoAnticheat = false`: no blur parts should appear, and opening a colour picker or dropdown must not error. Then run normally, remove notifications, and check that no `Starlight Blur Elements` parts remain. Replace `workspace.CurrentCamera` and confirm the blur follows the new camera.
10. Run repeated create/destroy and notification stress tests while watching the built-in profiler.

## Verification statement

Items 1 to 23 were static source-level changes made without a compiler. Items 24 to 38 were checked with `luau-compile` (no syntax errors) and `luau-analyze`, and the pure logic of items 33, 34 and 38 was run in the Luau runtime against mock objects. None of the performance changes were measured. No Roblox Studio session, executor session, or live game test was available in any pass. The edits have not been runtime-certified. Verify the resulting project in the target Roblox environment before publishing it.
