--!strict
-- Other players' weapons as you see them: the gun model (with its attachments)
-- in their hands, arms posed to hold and aim it, plus their tracers, muzzle
-- flashes and gunshot sounds. Everything here is local-only visuals.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local WeaponDefs = require(Shared.WeaponDefs)
local GunModels = require(Shared.GunModels)
local Remotes = require(Shared.Remotes)

local player = Players.LocalPlayer
local ThirdPersonWeapons = {}
local rad = math.rad

type Held = { model: Model, info: GunModels.Info, key: string, isGun: boolean }
local held: { [Model]: Held } = {}

local function parseKit(kit: string?): { [string]: string? }
	local out: { [string]: string? } = {}
	if kit then
		for k, v in string.gmatch(kit, "(%w+)=(%w*)") do
			out[k] = if v ~= "" then v else nil
		end
	end
	return out
end

local function clear(character: Model)
	local h = held[character]
	if h then
		h.model:Destroy()
		held[character] = nil
	end
end

local function refresh(character: Model)
	local id = character:GetAttribute("WeaponId") :: string?
	local kit = character:GetAttribute("WeaponKit") :: string?
	local key = (id or "") .. "|" .. (kit or "")
	local h = held[character]
	if h and h.key == key then
		return
	end
	clear(character)
	local hand = character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm")
	if not id or not hand or not hand:IsA("BasePart") then
		return
	end
	local model, info = GunModels.build(id, parseKit(kit))
	local root = model.PrimaryPart :: BasePart
	root.Anchored = false
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = true
		end
	end
	-- gun forward (-Z) along the hand's down axis (-Y), grip in the palm
	root.CFrame = hand.CFrame * CFrame.new(0, -hand.Size.Y / 2, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = hand
	weld.Part1 = root
	weld.Parent = root
	model.Parent = character
	held[character] = { model = model, info = info, key = key, isGun = WeaponDefs.Guns[id] ~= nil }
end

local function watchCharacter(character: Model)
	if character == player.Character then
		return -- your own gun is the first-person viewmodel
	end
	for _, name in { "WeaponId", "WeaponKit" } do
		character:GetAttributeChangedSignal(name):Connect(function()
			refresh(character)
		end)
	end
	character.Destroying:Connect(function()
		held[character] = nil
	end)
	task.defer(refresh, character)
end

-- Arm poses for holding a gun (R15). Stepped runs after the Animator.
local function poseArms(character: Model, h: Held)
	if not h.isGun or character:GetAttribute("UseAnim") then
		return
	end
	local function motor(part: string, joint: string): Motor6D?
		local p = character:FindFirstChild(part)
		local m = p and p:FindFirstChild(joint)
		return if m and m:IsA("Motor6D") then m else nil
	end
	local rs, re = motor("RightUpperArm", "RightShoulder"), motor("RightLowerArm", "RightElbow")
	local ls, le = motor("LeftUpperArm", "LeftShoulder"), motor("LeftLowerArm", "LeftElbow")
	if not rs or not ls then
		return
	end
	local aiming = character:GetAttribute("Aiming") == true
	local prone = character:GetAttribute("Stance") == "Prone"
	local lift = if prone then 75 elseif aiming then 8 else 0
	rs.Transform = CFrame.Angles(rad(80 + lift), rad(-10), 0)
	if re then
		re.Transform = CFrame.Angles(rad(if aiming then 15 else 25), 0, 0)
	end
	ls.Transform = CFrame.Angles(rad(85 + lift), rad(-45), 0)
	if le then
		le.Transform = CFrame.Angles(rad(30), 0, 0)
	end
end

---------------------------------------------------------------------------
-- Other players' shots
---------------------------------------------------------------------------

type Tracer = { pos: Vector3, vel: Vector3, age: number, life: number, part: Part, offset: Vector3 }
local tracers: { Tracer } = {}

local function newTracer(): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 150)
	p.Transparency = 0.3
	p.Size = Vector3.new(0.05, 0.05, 1)
	p.Parent = workspace.CurrentCamera
	return p
end

local function muzzleOf(character: Model?): Vector3?
	local h = character and held[character]
	if h and h.model.PrimaryPart then
		return h.model.PrimaryPart.CFrame:PointToWorldSpace(h.info.muzzle)
	end
	return nil
end

local function onShot(msg: any)
	local origin = msg.origin :: Vector3
	local dir = msg.dir :: Vector3
	local muzzle = muzzleOf(msg.shooter) or origin
	-- flash
	if not msg.suppressed then
		local p = Instance.new("Part")
		p.Anchored = true
		p.CanCollide = false
		p.CanQuery = false
		p.CastShadow = false
		p.Material = Enum.Material.Neon
		p.Color = Color3.fromRGB(255, 190, 90)
		p.Size = Vector3.new(0.3, 0.3, 0.5)
		p.CFrame = CFrame.lookAt(muzzle, muzzle + dir)
		local light = Instance.new("PointLight")
		light.Color = Color3.fromRGB(255, 180, 90)
		light.Range = 16
		light.Brightness = 3
		light.Parent = p
		p.Parent = workspace.CurrentCamera
		task.delay(0.05, function()
			p:Destroy()
		end)
	end
	-- sound (3D, carries as far as the gun's sound range)
	local sounds = (Config :: any).WeaponSounds
	local sid = sounds and sounds[msg.weaponId]
	if typeof(sid) == "string" and sid ~= "" then
		local holder = Instance.new("Part")
		holder.Anchored = true
		holder.CanCollide = false
		holder.CanQuery = false
		holder.Transparency = 1
		holder.Size = Vector3.one * 0.1
		holder.Position = origin
		holder.Parent = workspace.CurrentCamera
		local s = Instance.new("Sound")
		s.SoundId = sid
		s.RollOffMaxDistance = msg.soundRange or 500
		s.RollOffMinDistance = 15
		s.Volume = if msg.suppressed then 0.35 else 1
		s.Parent = holder
		s:Play()
		task.delay(4, function()
			holder:Destroy()
		end)
	end
	-- tracers (visual only; damage is the shooter's job)
	local pellets = math.clamp(msg.pellets or 1, 1, 12)
	for i = 1, pellets do
		if i == 1 or i % 3 == 0 then
			local d = dir
			if pellets > 1 then
				local a = math.random() * math.pi * 2
				local r = math.sqrt(math.random()) * rad(msg.spread or 3)
				d = (CFrame.lookAt(Vector3.zero, dir) * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
			end
			table.insert(tracers, {
				pos = origin,
				vel = d * (msg.speed or 1500),
				age = 0,
				life = 1.5,
				part = newTracer(),
				offset = muzzle - origin,
			})
		end
	end
end

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function stepTracers(dt: number)
	if #tracers == 0 then
		return
	end
	params.FilterDescendantsInstances = { workspace.CurrentCamera }
	local g = Vector3.new(0, -WeaponDefs.BulletGravity, 0)
	for i = #tracers, 1, -1 do
		local t = tracers[i]
		local nextPos = t.pos + t.vel * dt + 0.5 * g * dt * dt
		local hit = workspace:Raycast(t.pos, nextPos - t.pos, params)
		local endPos = if hit then hit.Position else nextPos
		t.age += dt
		local fadeA = math.clamp(1 - t.age / 0.08, 0, 1)
		local a = t.pos + t.offset * fadeA
		local len = (endPos - a).Magnitude
		if len > 0.01 then
			t.part.Size = Vector3.new(0.05, 0.05, math.min(len, 40))
			t.part.CFrame = CFrame.lookAt(endPos, a) * CFrame.new(0, 0, -math.min(len, 40) / 2)
		end
		if hit or t.age > t.life then
			t.part:Destroy()
			table.remove(tracers, i)
		else
			t.pos, t.vel = nextPos, t.vel + g * dt
		end
	end
end

function ThirdPersonWeapons.start()
	local function watchPlayer(p: Player)
		p.CharacterAdded:Connect(watchCharacter)
		if p.Character then
			watchCharacter(p.Character)
		end
	end
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	Remotes.WeaponEvent.OnClientEvent:Connect(function(msg)
		if typeof(msg) == "table" and msg.kind == "Shot" and typeof(msg.origin) == "Vector3" and typeof(msg.dir) == "Vector3" then
			onShot(msg)
		end
	end)

	RunService.Stepped:Connect(function()
		for character, h in held do
			if character.Parent then
				poseArms(character, h)
			else
				held[character] = nil
			end
		end
	end)
	RunService.Heartbeat:Connect(stepTracers)
end

return ThirdPersonWeapons
