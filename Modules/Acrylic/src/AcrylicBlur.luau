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

--[[
	Shared render scheduler.

	Every blur component used to own three camera listeners and spawn a new thread for every
	position, size or camera change, so one camera movement caused (components x 3) renders and a
	moved window rendered twice (AbsolutePosition and AbsoluteSize both fire). Now:
	  * there is one set of camera listeners for the whole module,
	  * a change only marks a component dirty, and each dirty component renders once per flush,
	  * a flush is a single deferred thread, however many changes happened that frame,
	  * hidden components are skipped and catch up when they become visible again.
]]
local renderers = {} -- [render function] = model, for every live component
local activeCount = 0
local pending = {} -- [render function] = true while a render is wanted
local spare = {} -- second buffer so a flush never allocates
local flushQueued = false
local cameraConnections = {}
local cameraWatcher = nil

local function flush()
	flushQueued = false
	local batch = pending
	pending = spare
	spare = batch
	for render in batch do
		batch[render] = nil
		render()
	end
end

local function markDirty(render)
	pending[render] = true
	if not flushQueued then
		flushQueued = true
		task.defer(flush)
	end
end

local function markAllDirty()
	for render in renderers do
		pending[render] = true
	end
	if activeCount > 0 and not flushQueued then
		flushQueued = true
		task.defer(flush)
	end
end

-- (Re)attach the shared listeners to whatever the current camera is.
local function bindCamera()
	disconnectAll(cameraConnections)
	local camera = Workspace.CurrentCamera
	if not camera or activeCount == 0 then
		return
	end
	local folder = getBlurFolder()
	if folder then
		for _, model in renderers do
			if model.Parent ~= folder then
				model.Parent = folder
			end
		end
	end
	cameraConnections[1] = camera:GetPropertyChangedSignal("CFrame"):Connect(markAllDirty)
	cameraConnections[2] = camera:GetPropertyChangedSignal("ViewportSize"):Connect(markAllDirty)
	cameraConnections[3] = camera:GetPropertyChangedSignal("FieldOfView"):Connect(markAllDirty)
	markAllDirty()
end

local function register(render, model)
	renderers[render] = model
	activeCount += 1
	if activeCount == 1 then
		cameraWatcher = Workspace:GetPropertyChangedSignal("CurrentCamera"):Connect(bindCamera)
	end
	bindCamera()
end

local function unregister(render)
	if renderers[render] == nil then
		return
	end
	renderers[render] = nil
	pending[render] = nil
	activeCount -= 1
	if activeCount <= 0 then
		activeCount = 0
		disconnectAll(cameraConnections)
		if cameraWatcher then
			cameraWatcher:Disconnect()
			cameraWatcher = nil
		end
	end
end

-- Returns onChange, model, cleanup, setVisible. Returns nil when Acrylic is disabled.
local function createAcrylicBlur(distance)
	if not isAcrylicEnabled() then
		return nil, nil, nil, nil
	end

	local model = createAcrylic()
	if not model then
		return nil, nil, nil, nil
	end
	local mesh = model:FindFirstChildWhichIsA("SpecialMesh")

	distance = distance or 0.001
	local topLeft, topRight, bottomRight = Vector2.zero, Vector2.zero, Vector2.zero
	local destroyed = false
	local visible = true

	local function render()
		if destroyed or not visible then
			return
		end
		local camera = Workspace.CurrentCamera
		if not camera then
			return
		end
		local cameraTransform = camera.CFrame

		local topLeft3D = viewportPointToWorld(topLeft, distance)
		local topRight3D = viewportPointToWorld(topRight, distance)
		local bottomRight3D = viewportPointToWorld(bottomRight, distance)

		model.CFrame = CFrame.fromMatrix(
			(topLeft3D + bottomRight3D) / 2,
			cameraTransform.XVector,
			cameraTransform.YVector,
			cameraTransform.ZVector
		)

		if mesh then
			mesh.Scale = Vector3.new((topRight3D - topLeft3D).Magnitude, (topRight3D - bottomRight3D).Magnitude, 0)
		end
	end

	local function onChange(rbx)
		if destroyed then
			return
		end
		local offset = getOffset()
		local half = Vector2.new(offset / 2, offset / 2)
		local size = rbx.AbsoluteSize - Vector2.new(offset, offset)
		local position = rbx.AbsolutePosition + half

		topLeft = position
		topRight = position + Vector2.new(size.X, 0)
		bottomRight = position + size
		markDirty(render)
	end

	local function setVisible(value)
		visible = value and true or false
		if visible then
			markDirty(render) -- catch up on anything that moved while hidden
		end
	end

	local destroyingConnection
	local function cleanup()
		if destroyed then
			return
		end
		destroyed = true
		unregister(render)
		if destroyingConnection then
			destroyingConnection:Disconnect()
			destroyingConnection = nil
		end
		pcall(function()
			model:Destroy()
		end)
	end

	destroyingConnection = model.Destroying:Connect(function()
		if not destroyed then
			destroyed = true
			unregister(render)
		end
	end)

	register(render, model)

	return onChange, model, cleanup, setVisible
end

return function(distance)
	local Blur = {}
	local connections = {}
	local destroyed = false

	local onChange, model, cleanupModel, setModelVisible = createAcrylicBlur(distance)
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
		if setModelVisible then
			setModelVisible(Value)
		end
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
