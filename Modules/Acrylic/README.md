# AcrylicModule

All credits go to dawid-scripts and 7kayoh for porting 0886's acrylic module to lua.  

This is just a slightly modified version of the Fluent Module to work on Starlight.  


EDIT:
will be rewritten soon, with better src, compiling, etc.

---

Update: the three modules now share one feature gate (`isAcrylicEnabled` in `src/Utils.luau`), each blur component cleans up after itself (`Blur.Destroy`), and camera changes are followed. `Build.luau` was regenerated from `src/`. Host it as your `AcrylicModule.luau` (or point `getgenv().StarlightAcrylicSource` at it) for executors to use it. `Acrylic.rbxm` was not regenerated.
