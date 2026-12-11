local RunService = game:GetService("RunService")
local isStudio = RunService:IsStudio()

local function map(value, inMin, inMax, outMin, outMax)
    return (value - inMin) * (outMax - outMin) / (inMax - inMin) + outMin
end

local function viewportPointToWorld(location, distance)
    local camera = workspace.CurrentCamera
    if not camera then
        return Vector3.zero
    end
    local unitRay = camera:ScreenPointToRay(location.X, location.Y)
    return unitRay.Origin + unitRay.Direction * distance
end

local function getOffset()
    local camera = workspace.CurrentCamera
    local viewportSizeY = camera and camera.ViewportSize.Y or 1080
    return map(viewportSizeY, 0, 2560, 8, 56)
end

-- Single definition of the Acrylic feature gate, shared by init, CreateAcrylic and AcrylicBlur.
-- Executor: on unless getgenv().NoAnticheat == false, and always off when getgenv().SecureMode is set.
-- Studio: always on.
local function isAcrylicEnabled()
    local enabled = false
    if getgenv then
        local env = getgenv()
        if env.NoAnticheat == nil or env.NoAnticheat == true then
            enabled = true
        end
        if env.SecureMode then
            enabled = false
        end
    end
    if isStudio then
        enabled = true
    end
    return enabled
end

return {viewportPointToWorld, getOffset, isAcrylicEnabled}
