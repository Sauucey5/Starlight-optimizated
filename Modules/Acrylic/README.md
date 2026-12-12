# AcrylicModule

All credits go to dawid-scripts and 7kayoh for porting 0886's acrylic module to lua.  

This is just a slightly modified version of the Fluent Module to work on Starlight.  


EDIT:
will be rewritten soon, with better src, compiling, etc.

---

Update: the three modules now share one feature gate (`isAcrylicEnabled` in `src/Utils.luau`), each blur component cleans up after itself (`Blur.Destroy`), and camera changes are followed. `Build.luau` was regenerated from `src/`. Host it as your `AcrylicModule.luau` (or point `getgenv().StarlightAcrylicSource` at it) for executors to use it. `Acrylic.rbxm` was not regenerated.

Performance update: `AcrylicBlur` now uses one shared render scheduler. All components share one set of camera listeners, changes are coalesced into one render per component per frame, and hidden components are skipped until shown (`Blur.SetVisibility`). The public API is unchanged. `Build.luau` was rebuilt from `src/` again; re-host it to get this. See `OPTIMIZATION_NOTES.md`, item 33.
