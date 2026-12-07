> [!IMPORTANT]
> Our Discord Server Got Nuked Recently! If you were in it, please join back, we are sorry for the inconvenience caused.
> Nuked by @skid_for_life on discord. Please spread this information!

[![starlight](https://raw.githubusercontent.com/Nebula-Softworks/Documentation/refs/heads/master/docs/img/starlight/banner.png)](https://dsc.gg/nebulasoftworks)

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
| `Modules/Acrylic/` | Acrylic blur module source and bundle. See its README. |
| `SOURCE_CHANGES.patch` | Diff of the optimisation pass against the original `Source.lua`. |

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

This release has been checked by reading the code. It has not been runtime-tested in Studio or an executor. Some documented features are not implemented, and the Acrylic blur gate needs a fix. See `OPTIMIZATION_NOTES.md` for details.

> Maybe Star The Repo?
