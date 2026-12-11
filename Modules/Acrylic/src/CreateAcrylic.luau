local Creator = require(script.Parent.Creator)
local isAcrylicEnabled = require(script.Parent.Utils)[3]

local function createAcrylic()
	-- Returns nil when Acrylic is disabled (SecureMode / NoAnticheat = false in an executor).
	if not isAcrylicEnabled() then
		return nil
	end

	local Part = Creator.New("Part", {
		Name = "Body",
		Color = Color3.new(0, 0, 0),
		Material = Enum.Material.Glass,
		Size = Vector3.new(1.04, 1.12, 0),
		Anchored = true,
		CanCollide = false,
		Locked = true,
		CastShadow = false,
		Transparency = 0.98,
	}, {
		Creator.New("SpecialMesh", {
			MeshType = Enum.MeshType.Brick,
			Offset = Vector3.new(0, 0, -0.000001),
		})
	})

	return Part
end

return createAcrylic
