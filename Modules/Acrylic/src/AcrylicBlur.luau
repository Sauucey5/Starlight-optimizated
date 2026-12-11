local Creator = require(script.Parent.Creator)
local createAcrylic = require(script.Parent.CreateAcrylic)
local Utils = require(script.Parent.Utils)
local viewportPointToWorld, getOffset, isAcrylicEnabled = Utils[1], Utils[2], Utils[3]

local Workspace = game:GetService("Workspace")

-- Resolved on demand so a replaced CurrentCamera is picked up (and a nil camera at load is tolerated).
local function getBlurFolder()
	local camera = Workspace.CurrentCamera
	if not camera then
		return nil
	end
	local folder = camera:FindFirstChild("Starlight Blur Elements")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "Starlight Blur Elements"
		folder.Parent = camera
	end
	return folder
end

local function disconnectAll(list)
	for _, item in list do
		pcall(function()
			item:Disconnect()
		end)
	end
	table.clear(list)
end

-- Returns onChange, model, cleanup. Returns nil, nil, nil when Acrylic is disabled.
local function createAcrylicBlur(distance)
	if not isAcrylicEnabled() then
		return nil, nil, nil
	end

	local model = createAcrylic()
	if not model then
		return nil, nil, nil
	end
	local mesh = model:FindFirstChildWhichIsA("SpecialMesh")

	distance = distance or 0.001
	local positions = {
		topLeft = Vector2.new(),
		topRight = Vector2.new(),
		bottomRight = Vector2.new(),
	}
	local cameraConnections = {}
	local permanentConnections = {}
	local destroyed = false

	local function updatePositions(size, position)
		positions.topLeft = position
		positions.topRight = position + Vector2.new(size.X, 0)
		positions.bottomRight = position + size
	end

	local function render()
		if destroyed then
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local cameraTransform = camera.CFrame

		local topLeft3D = viewportPointToWorld(positions.topLeft, distance)
		local topRight3D = viewportPointToWorld(positions.topRight, distance)
		local bottomRight3D = viewportPointToWorld(positions.bottomRight, distance)

		local width = (topRight3D - topLeft3D).Magnitude
		local height = (topRight3D - bottomRight3D).Magnitude

		model.CFrame = CFrame.fromMatrix(
			(topLeft3D + bottomRight3D) / 2,
			cameraTransform.XVector,
			cameraTransform.YVector,
			cameraTransform.ZVector
		)

		if mesh then
			mesh.Scale = Vector3.new(width, height, 0)
		end
	end

	local function onChange(rbx)
		if destroyed then
			return
		end
		local offset = getOffset()
		local size = rbx.AbsoluteSize - Vector2.new(offset, offset)
		local position = rbx.AbsolutePosition + Vector2.new(offset / 2, offset / 2)

		updatePositions(size, position)
		task.spawn(render)
	end

	-- (Re)attach to whatever the current camera is.
	local function bindCamera()
		disconnectAll(cameraConnections)
		if destroyed then
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local folder = getBlurFolder()
		if folder and model.Parent ~= folder then
			model.Parent = folder
		end
		cameraConnections[#cameraConnections + 1] = camera:GetPropertyChangedSignal("CFrame"):Connect(render)
		cameraConnections[#cameraConnections + 1] = camera:GetPropertyChangedSignal("ViewportSize"):Connect(render)
		cameraConnections[#cameraConnections + 1] = camera:GetPropertyChangedSignal("FieldOfView"):Connect(render)
		task.spawn(render)
	end

	local function cleanup()
		if destroyed then
			return
		end
		destroyed = true
		disconnectAll(cameraConnections)
		disconnectAll(permanentConnections)
		pcall(function()
			model:Destroy()
		end)
	end

	permanentConnections[#permanentConnections + 1] =
		Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	permanentConnections[#permanentConnections + 1] = model.Destroying:Connect(function()
		destroyed = true
		disconnectAll(cameraConnections)
		disconnectAll(permanentConnections)
	end)

	bindCamera()

	return onChange, model, cleanup
end

return function(distance)
	local Blur = {}
	local connections = {}
	local destroyed = false

	local onChange, model, cleanupModel = createAcrylicBlur(distance)
	local enabled = onChange ~= nil
	if not enabled then
		-- Disabled: keep the same API shape. The model is an inert, unparented Part so callers that
		-- set Model.Size or Model.Transparency do not error, and nothing is rendered.
		model = Instance.new("Part")
	end

	local comp = Creator.New("Frame", {
		BackgroundTransparency = 1,
		Size = UDim2.fromScale(1, 1),
	})

	local function track(connection)
		connections[#connections + 1] = connection
		return connection
	end

	if enabled then
		track(comp:GetPropertyChangedSignal("AbsolutePosition"):Connect(function()
			pcall(onChange, comp)
		end))
		track(comp:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
			pcall(onChange, comp)
		end))
	end

	Blur.AddParent = function(Parent)
		if not enabled or destroyed then
			return
		end
		track(Parent:GetPropertyChangedSignal("Visible"):Connect(function()
			Blur.SetVisibility(Parent.Visible)
		end))
		model.Color = Parent.BackgroundColor3
		track(Parent:GetPropertyChangedSignal("BackgroundColor3"):Connect(function()
			model.Color = Parent.BackgroundColor3
		end))
	end

	Blur.SetVisibility = function(Value)
		if not enabled then
			return
		end
		pcall(function()
			model.Transparency = Value and 0.98 or 1
		end)
	end

	-- Disconnects this component's listeners and destroys its 3D model. Also runs automatically
	-- when the component's frame is destroyed (for example when its parent notification is removed).
	Blur.Destroy = function()
		if destroyed then
			return
		end
		destroyed = true
		disconnectAll(connections)
		if cleanupModel then
			cleanupModel()
		else
			model:Destroy()
		end
		comp:Destroy()
	end

	track(comp.Destroying:Connect(function()
		if not destroyed then
			destroyed = true
			disconnectAll(connections)
			if cleanupModel then
				cleanupModel()
			else
				model:Destroy()
			end
		end
	end))

	Blur.Enabled = enabled
	Blur.Frame = comp
	Blur.Model = model

	return Blur
end
