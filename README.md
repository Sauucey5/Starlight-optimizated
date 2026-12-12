# Starlight Interface Suite

Starlight is a Roblox Luau UI library by Nebula Softworks. Its windows, tabs, and elements are built as GUI assets in Studio and cloned at runtime, so the layout is designed visually rather than drawn in code.

**Current release:** `Prerelease Beta 5.03Meow` (interface build `B5B9`)

### Documentation And Example

- [Developer reference in this repository](Documentation.md) (matches `Source.lua`)
- [Hosted documentation](https://docs.nebulasoftworks.xyz/starlight)

### Repository contents

| Path | Purpose |
|---|---|
| `Source.lua` | The library. Returns the `Starlight` table. |
| `Documentation.md` | API reference written from `Source.lua`. |
| `OPTIMIZATION_NOTES.md` | Changes made in the optimisation pass, and known gaps. Read this before release. |
| `Modules/Acrylic/` | Acrylic blur module source and bundle (`Build.luau`). Host the bundle to use the fixes. See its README. |
| `ACRYLIC_CHANGES.patch` | Diff of `Modules/Acrylic/src/` against the original upload (bug fixes and the shared render scheduler). |
| `SOURCE_CHANGES.patch` | Full diff of `Source.lua` from the original upload to the current file. |
| `AI_PROMPT.md` | Prompt to paste into an AI so it writes correct Starlight scripts. |

### Quick start

```lua
local Starlight = loadstring(game:HttpGet("YOUR_URL_TO_Source.lua"))()

local Window = Starlight:CreateWindow({
    Name = "My Script",
    Subtitle = "by me",
})

local Tab = Window:CreateTabSection("MAIN"):CreateTab({ Name = "Main", Columns = 1 })
local Box = Tab:CreateGroupbox({ Name = "Features" })

Box:CreateToggle({
    Name = "Enabled",
    CurrentValue = false,
    Callback = function(on)
        print("Enabled:", on)
    end,
})
```

See [Documentation.md](Documentation.md) for every option, the config system, themes, and premium helpers.

### Status

This release has been checked by reading the code and reviewed for bugs and tuned for performance (see items 14 to 38 in `OPTIMIZATION_NOTES.md`). It compiles with the Luau compiler and passes the analyzer apart from unknown Roblox and executor globals. The performance changes were not profiled, so the notes describe work removed rather than measured gains. It has not been runtime-tested in Studio or an executor. Some documented features are not implemented. The Acrylic fixes only take effect after you host the updated `Build.luau`. See `OPTIMIZATION_NOTES.md` for details.

> Maybe Star The Repo?


---

## Credits & Attribution

This repository is a modified and optimized fork of **Starlight Interface Suite**, originally developed by **Nebula Softworks**.

### Original Project
- **Creator:** [Nebula Softworks](https://github.com/Nebula-Softworks)
- **Original Repository:** https://github.com/Nebula-Softworks/Starlight-Interface-Suite
- **Official Website:** https://starlight.best
- **Documentation:** https://docs.nebulasoftworks.xyz/starlight

### Modifications
- **Fork and optimization:** [Sauucey5](https://github.com/Sauucey5)
- Optimization changes and modifications are documented in `OPTIMIZATION_NOTES.md` and `SOURCE_CHANGES.patch`.

### Third-Party Credits
The Acrylic module is based on the work of:
- **0886** — Original acrylic module
- **dawid-scripts** — Lua port
- **7kayoh** — Lua port

### License
This project retains the original **Creative Commons Attribution-NonCommercial 4.0 International (CC BY-NC 4.0)** license.

https://creativecommons.org/licenses/by-nc/4.0/

Modifications have been made to the original project. This repository is an independent fork and is not officially affiliated with or endorsed by Nebula Softworks.
