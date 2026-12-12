--!strict
-- Projected weapon lights and lasers, and clip-on flashlights, for every
-- character (so you see other players' beams and laser dots too).
--
--   L  = cycle the held gun's laser / light (or the clip-on flashlight if the
--        gun has none)
--   N  = flip helmet night vision down / up
--
-- The server owns the state (character attributes GunLight = Light | Laser |
-- Both, and Light = true for the clip-on); this only draws it.

local ContextActionService = game:GetService("ContextActionService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer
local TacticalLights = {}

type Fx = {
	gunLight: SpotLight?,
	beam: Part?,
	dot: Part?,
	headLight: SpotLight?,
}
local fx: { [Model]: Fx } = {}

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude

local LASER_RANGE = 300

local function gunModel(character: Model): Model?
	local id = character:GetAttribute("WeaponId") :: string?
	if not id then
		return nil
	end
	if character == player.Character then
		local cam = workspace.CurrentCamera
		local m = cam and cam:FindFirstChild(id)
		if m and m:IsA("Model") then
			return m
		end
	end
	local m = character:FindFirstChild(id)
	return if m and m:IsA("Model") then m else nil
end

local function spot(parent: BasePart, brightness: number, range: number, angle: number): SpotLight
	local s = Instance.new("SpotLight")
	s.Face = Enum.NormalId.Front
	s.Brightness = brightness
	s.Range = range
	s.Angle = angle
	s.Shadows = true
	s.Color = Color3.fromRGB(255, 246, 225)
	s.Parent = parent
	return s
end

local function neon(name: string, size: Vector3, color: Color3): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Material = Enum.Material.Neon
	p.Color = color
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = workspace.CurrentCamera
	return p
end

local function clearGun(f: Fx)
	if f.gunLight then
		f.gunLight:Destroy()
		f.gunLight = nil
	end
	if f.beam then
		f.beam:Destroy()
		f.beam = nil
	end
	if f.dot then
		f.dot:Destroy()
		f.dot = nil
	end
end

local function night(): boolean
	local t = Lighting.ClockTime
	return t < 6.3 or t > 18.2
end

local function update()
	local cam = workspace.CurrentCamera
	if not cam then
		return
	end
	for _, p in Players:GetPlayers() do
		local character = p.Character
		if character and not fx[character] then
			fx[character] = {}
		end
	end
	for character, f in fx do
		if not character.Parent then
			clearGun(f)
			if f.headLight then
				f.headLight:Destroy()
			end
			fx[character] = nil
			continue
		end
		local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
		local far = not hrp or (hrp.Position - cam.CFrame.Position).Magnitude > 600

		-- clip-on flashlight
		local wantHead = character:GetAttribute("Light") == true and not far
		local head = character:FindFirstChild("Head") :: BasePart?
		if wantHead and head and not f.headLight then
			f.headLight = spot(head, 3, 50, 55)
		elseif (not wantHead or not head) and f.headLight then
			f.headLight:Destroy()
			f.headLight = nil
		end

		-- gun light / laser
		local mode = character:GetAttribute("GunLight") :: string?
		local model = mode and not far and gunModel(character) or nil
		if not model or not mode then
			clearGun(f)
			continue
		end
		local lightE = model:FindFirstChild("LightEmitter", true) :: BasePart?
		local laserE = model:FindFirstChild("LaserEmitter", true) :: BasePart?
		local wantLight = (mode == "Light" or mode == "Both") and lightE ~= nil
		local wantLaser = (mode == "Laser" or mode == "Both") and laserE ~= nil

		if wantLight and lightE then
			if not f.gunLight or f.gunLight.Parent ~= lightE then
				if f.gunLight then
					f.gunLight:Destroy()
				end
				f.gunLight = spot(lightE, 5, 70, 42)
			end
		elseif f.gunLight then
			f.gunLight:Destroy()
			f.gunLight = nil
		end

		if wantLaser and laserE then
			local origin = laserE.Position
			local dir = laserE.CFrame.LookVector
			rayParams.FilterDescendantsInstances = { character, cam }
			local hit = workspace:Raycast(origin, dir * LASER_RANGE, rayParams)
			local stop = if hit then hit.Position else origin + dir * LASER_RANGE
			local len = (stop - origin).Magnitude
			local beam = f.beam or neon("LaserBeam", Vector3.new(0.015, 0.015, 1), Color3.fromRGB(255, 30, 20))
			local dot = f.dot or neon("LaserDot", Vector3.new(0.12, 0.12, 0.12), Color3.fromRGB(255, 40, 30))
			f.beam, f.dot = beam, dot
			dot.Shape = Enum.PartType.Ball
			beam.Size = Vector3.new(0.015, 0.015, len)
			beam.CFrame = CFrame.lookAt(origin, stop) * CFrame.new(0, 0, -len / 2)
			-- the beam is faint in daylight, the dot always shows
			beam.Transparency = if night() then 0.45 else 0.85
			dot.Transparency = if hit then 0 else 1
			dot.CFrame = CFrame.new(stop + (if hit then hit.Normal * 0.03 else Vector3.zero))
			if not dot:FindFirstChildOfClass("PointLight") then
				local pl = Instance.new("PointLight")
				pl.Color = Color3.fromRGB(255, 40, 30)
				pl.Range = 3
				pl.Brightness = 2
				pl.Parent = dot
			end
		else
			if f.beam then
				f.beam:Destroy()
				f.beam = nil
			end
			if f.dot then
				f.dot:Destroy()
				f.dot = nil
			end
		end
	end
end

function TacticalLights.start()
	ContextActionService:BindAction("ToggleLight", function(_, state)
		if state ~= Enum.UserInputState.Begin then
			return Enum.ContextActionResult.Pass
		end
		local character = player.Character
		local kit = character and character:GetAttribute("WeaponKit") :: string?
		local tactical = kit and string.match(kit, "Tactical=(%w+)")
		if tactical then
			Remotes.WeaponAction:FireServer({ type = "Tactical" })
		else
			Remotes.InventoryAction:FireServer({ type = "ToggleLight" })
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.L)
	ContextActionService:BindAction("ToggleNVG", function(_, state)
		if state == Enum.UserInputState.Begin then
			Remotes.InventoryAction:FireServer({ type = "ToggleNVG" })
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.N)
	-- G: throw a frag grenade where you're looking
	ContextActionService:BindAction("ThrowGrenade", function(_, state)
		if state == Enum.UserInputState.Begin then
			local cam = workspace.CurrentCamera
			if cam then
				Remotes.InventoryAction:FireServer({ type = "Throw", dir = cam.CFrame.LookVector })
			end
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.G)
	-- after the viewmodel has been placed (Weapons runs at Camera + 3)
	RunService:BindToRenderStep("TacticalLights", Enum.RenderPriority.Camera.Value + 4, update)
end

return TacticalLights
