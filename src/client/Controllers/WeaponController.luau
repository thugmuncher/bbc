--!strict
-- Your weapons, first person.
--   1 / 2        draw primary / secondary (press again to holster)
--   LMB          fire / swing      RMB  aim down sights
--   R reload     B fire mode       V    switch sight (ACOG hybrid)
--   Mouse wheel  zoom (Blue Steel, while aiming)
--
-- Bullets are simulated here (speed + drop) so hits feel instant; each hit is
-- reported to the server, which checks it and applies damage.

local ContextActionService = game:GetService("ContextActionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ItemDefs = require(Shared.ItemDefs)
local WeaponDefs = require(Shared.WeaponDefs)
local GunModels = require(Shared.GunModels)
local Remotes = require(Shared.Remotes)
local Theme = require(script.Parent.Theme)
local InventoryUI = require(script.Parent.InventoryUI)

local player = Players.LocalPlayer
local WeaponController = {}

local BASE_FOV = 70
local rad = math.rad

---------------------------------------------------------------------------
-- State
---------------------------------------------------------------------------

type Bullet = {
	pos: Vector3,
	vel: Vector3,
	age: number,
	clientId: number,
	tracer: Part?,
	visualOffset: Vector3,
	life: number,
}

local held: {
	slot: string?,
	id: string?,
	kit: string?,
	model: Model?,
	info: GunModels.Info?,
	gun: WeaponDefs.Gun?,
	melee: WeaponDefs.Melee?,
	drawnAt: number,
	drawTime: number,
} = { drawnAt = 0, drawTime = 0.5 }

local aim = 0 -- 0 hip .. 1 aimed
local aiming = false
local altSight = false
local zoomLevel = 4
local triggerDown = false
local lastShot = 0
local rounds = 0
local reloadingUntil = 0
local reloadStart = 0
local reloadTube = false -- shell-by-shell reloads can be interrupted by firing
local swingStart = -10
local inspecting = false
local recoilPitch, recoilYaw = 0, 0
local kick = 0
local bob = 0

-- Weapon feel (Tarkov-style): the gun lags behind mouse movement, tilts
-- into strafes, dips on landing, and the aim breathes while scoped.
local swayX, swayY = 0, 0 -- inertia (radians)
local lastLook: CFrame? = nil
local strafeTilt = 0
local landDip = 0
local wasInAir = false
local breathT = 0
local holdBreath = 0 -- seconds the breath has been held
local gasp = 0 -- recovering after holding too long
local breathPitch, breathYaw = 0, 0
local HOLD_MAX = 5

local bullets: { Bullet } = {}
local clientShotId = 0
local ackMap: { [number]: number } = {} -- client shot id -> server shot id
local pendingHits: { [number]: { { part: BasePart, pos: Vector3 } } } = {}

---------------------------------------------------------------------------
-- Viewmodel arms
---------------------------------------------------------------------------

local function armPart(name: string): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.SmoothPlastic
	p.Size = Vector3.new(0.28, 0.28, 1)
	return p
end

local arms = Instance.new("Model")
arms.Name = "ViewmodelArms"
local rArm, lArm, rHand, lHand = armPart("RArm"), armPart("LArm"), armPart("RHand"), armPart("LHand")
rHand.Size, lHand.Size = Vector3.new(0.3, 0.26, 0.3), Vector3.new(0.3, 0.26, 0.3)
for _, p in { rArm, lArm, rHand, lHand } do
	p.Parent = arms
end

local function placeArm(arm: BasePart, hand: BasePart, elbow: Vector3, handPos: Vector3)
	local len = (handPos - elbow).Magnitude
	arm.Size = Vector3.new(0.27, 0.27, math.max(len, 0.1))
	arm.CFrame = CFrame.lookAt((elbow + handPos) / 2, handPos)
	hand.CFrame = CFrame.lookAt(handPos, handPos + (handPos - elbow).Unit)
end

local function colorArms()
	local character = player.Character
	local skinPart = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	local sleevePart = character and (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm"))
	local skin = if skinPart and skinPart:IsA("BasePart") then skinPart.Color else Color3.fromRGB(234, 184, 146)
	local sleeve = if sleevePart and sleevePart:IsA("BasePart") then sleevePart.Color else Color3.fromRGB(70, 70, 70)
	rHand.Color, lHand.Color = skin, skin
	rArm.Color, lArm.Color = sleeve, sleeve
end

---------------------------------------------------------------------------
-- HUD bits: ammo, crosshair, hitmarker, damage direction
---------------------------------------------------------------------------

local gui = Instance.new("ScreenGui")
gui.Name = "WeaponHUD"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 6
gui.Parent = player:WaitForChild("PlayerGui")

local ammoFrame = Instance.new("Frame")
ammoFrame.BackgroundTransparency = 1
ammoFrame.AnchorPoint = Vector2.new(1, 1)
ammoFrame.Position = UDim2.new(1, -28, 1, -24)
ammoFrame.Size = UDim2.fromOffset(320, 60)
ammoFrame.Visible = false
ammoFrame.Parent = gui
local ammoBig = Theme.label("", 34, Theme.Fonts.Header)
ammoBig.TextXAlignment = Enum.TextXAlignment.Right
ammoBig.RichText = true
ammoBig.Size = UDim2.new(1, 0, 0, 36)
ammoBig.Position = UDim2.fromOffset(0, 22)
ammoBig.TextStrokeTransparency = 0.6
ammoBig.Parent = ammoFrame
local ammoName = Theme.label("", 14, Theme.Fonts.Header)
ammoName.TextXAlignment = Enum.TextXAlignment.Right
ammoName.TextColor3 = Theme.Colors.Muted
ammoName.Size = UDim2.new(1, 0, 0, 18)
ammoName.TextStrokeTransparency = 0.7
ammoName.Parent = ammoFrame

-- spread crosshair: 4 lines that open up with spread
local cross: { Frame } = {}
for i = 1, 4 do
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.new(1, 1, 1)
	f.BackgroundTransparency = 0.15
	f.BorderSizePixel = 0
	f.AnchorPoint = Vector2.new(0.5, 0.5)
	f.Size = if i <= 2 then UDim2.fromOffset(2, 9) else UDim2.fromOffset(9, 2)
	f.Visible = false
	f.Parent = gui
	cross[i] = f
end

local hitmarker = Instance.new("Frame")
hitmarker.BackgroundTransparency = 1
hitmarker.AnchorPoint = Vector2.new(0.5, 0.5)
hitmarker.Position = UDim2.fromScale(0.5, 0.5)
hitmarker.Size = UDim2.fromOffset(26, 26)
hitmarker.Visible = false
hitmarker.Parent = gui
for i = 0, 3 do
	local l = Instance.new("Frame")
	l.BorderSizePixel = 0
	l.BackgroundColor3 = Color3.new(1, 1, 1)
	l.AnchorPoint = Vector2.new(0.5, 0.5)
	l.Size = UDim2.fromOffset(2, 8)
	local a = math.pi / 4 + i * math.pi / 2
	l.Position = UDim2.new(0.5, math.cos(a) * 9, 0.5, math.sin(a) * 9)
	l.Rotation = math.deg(a) + 90
	l.Parent = hitmarker
end
local hitUntil = 0

local damageArrow = Instance.new("Frame")
damageArrow.BackgroundColor3 = Color3.fromRGB(200, 30, 30)
damageArrow.BorderSizePixel = 0
damageArrow.AnchorPoint = Vector2.new(0.5, 0.5)
damageArrow.Size = UDim2.fromOffset(60, 5)
damageArrow.Visible = false
damageArrow.Parent = gui
local damageFrom: Vector3? = nil
local damageUntil = 0
local shakeAmount = 0 -- camera shake from slams, rocks and explosions

local function flashHit(head: boolean, killed: boolean)
	local color = if killed then Color3.fromRGB(230, 50, 40) elseif head then Color3.fromRGB(255, 210, 60) else Color3.new(1, 1, 1)
	for _, l in hitmarker:GetChildren() do
		(l :: Frame).BackgroundColor3 = color
	end
	hitmarker.Visible = true
	hitUntil = os.clock() + (if killed then 0.45 else 0.18)
end

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

local function heldItem(): any?
	local st = InventoryUI.getState()
	return held.slot and st.equipment[held.slot] or nil
end

local function parseKit(kit: string?): { [string]: string? }
	local out: { [string]: string? } = {}
	if kit then
		for k, v in string.gmatch(kit, "(%w+)=(%w*)") do
			out[k] = if v ~= "" then v else nil
		end
	end
	return out
end

local function spareRounds(): number
	local st = InventoryUI.getState()
	local gun = held.gun
	local id = held.id
	if not gun or not id then
		return 0
	end
	local total = 0
	local function scan(list: { any }?)
		for _, it in (list or {}) :: { any } do
			if gun.mag and it.id == gun.mag then
				total += it.rounds or 0
			elseif not gun.mag and it.id == gun.ammo then
				total += it.amount
			end
		end
	end
	scan(st.pockets)
	for _, slot in ItemDefs.GridSlots do
		local worn = st.equipment[slot]
		scan(worn and worn.contents)
	end
	return total
end

local function roundsFromState(): number
	local it = heldItem()
	if not it then
		return 0
	end
	if it.attachments and it.attachments.Mag then
		return it.attachments.Mag.rounds or 0
	end
	return it.rounds or 0
end

local function currentMode(): string
	local it = heldItem()
	local gun = held.id and WeaponDefs.Guns[held.id]
	if not gun then
		return ""
	end
	return (it and it.mode) or gun.modes[1]
end

local function opticZoom(): number
	local kit = parseKit(held.kit)
	local optic = kit.Optic and WeaponDefs.Attachments[kit.Optic]
	if not optic or (altSight and optic.altSight) then
		return 1.25
	end
	if optic.zoomMax then
		return zoomLevel
	end
	return optic.zoom or 1.25
end

local function destroyModel()
	if held.model then
		held.model:Destroy()
		held.model = nil
	end
end

local function rebuild()
	destroyModel()
	if not held.id then
		return
	end
	local kit = parseKit(held.kit)
	local model, info = GunModels.build(held.id, kit)
	for _, d in model:GetDescendants() do
		if d:IsA("BasePart") then
			d.CastShadow = false
		end
	end
	held.model, held.info = model, info
	held.gun = WeaponDefs.effective(held.id, kit)
	held.melee = WeaponDefs.Melee[held.id]
	local optic = kit.Optic and WeaponDefs.Attachments[kit.Optic]
	if optic and optic.zoomMax then
		zoomLevel = math.clamp(zoomLevel, optic.zoom or 4, optic.zoomMax)
	end
end

-- React to the server telling everyone what we hold.
local function syncHeld()
	local character = player.Character
	local slot = character and character:GetAttribute("Weapon") :: string?
	local id = character and character:GetAttribute("WeaponId") :: string?
	local kit = character and character:GetAttribute("WeaponKit") :: string?
	if slot ~= held.slot or id ~= held.id then
		held.slot, held.id, held.kit = slot, id, kit
		held.drawnAt = os.clock()
		local def = id and WeaponDefs.weapon(id)
		held.drawTime = def and def.draw or 0.4
		aiming, altSight = false, false
		reloadingUntil = 0
		rebuild()
		rounds = roundsFromState()
		colorArms()
	elseif kit ~= held.kit then
		held.kit = kit
		rebuild()
		rounds = roundsFromState()
	end
end

---------------------------------------------------------------------------
-- Shooting
---------------------------------------------------------------------------

local rayParams = RaycastParams.new()
rayParams.FilterType = Enum.RaycastFilterType.Exclude
rayParams.IgnoreWater = true

local function newTracer(): Part
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 220, 150)
	p.Transparency = 0.25
	p.Size = Vector3.new(0.035, 0.035, 1)
	p.Parent = workspace.CurrentCamera
	return p
end

local function impact(pos: Vector3, normal: Vector3, flesh: boolean)
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.Size = Vector3.new(0.15, 0.15, 0.15)
	p.Material = Enum.Material.Neon
	p.Color = if flesh then Color3.fromRGB(140, 10, 10) else Color3.fromRGB(255, 200, 120)
	p.CFrame = CFrame.new(pos + normal * 0.05)
	p.Parent = workspace.CurrentCamera
	task.delay(0.08, function()
		p:Destroy()
	end)
end

local function sendHit(clientId: number, part: BasePart, pos: Vector3)
	local sid = ackMap[clientId]
	if sid then
		Remotes.WeaponAction:FireServer({ type = "Hit", shotId = sid, part = part, pos = pos })
	else
		pendingHits[clientId] = pendingHits[clientId] or {}
		table.insert(pendingHits[clientId], { part = part, pos = pos })
	end
end

local function ignoreList(): { Instance }
	local list: { Instance } = { workspace.CurrentCamera }
	if player.Character then
		table.insert(list, player.Character)
	end
	local gi = workspace:FindFirstChild("GroundItems")
	if gi then
		table.insert(list, gi)
	end
	return list
end

local function stepBullets(dt: number)
	if #bullets == 0 then
		return
	end
	rayParams.FilterDescendantsInstances = ignoreList()
	local g = Vector3.new(0, -WeaponDefs.BulletGravity, 0)
	for i = #bullets, 1, -1 do
		local b = bullets[i]
		local nextPos = b.pos + b.vel * dt + 0.5 * g * dt * dt
		local nextVel = b.vel + g * dt
		local seg = nextPos - b.pos
		local result = workspace:Raycast(b.pos, seg, rayParams)
		-- skip invisible roots / glass-thin stuff
		while result and (result.Instance.Name == "HumanoidRootPart" or (result.Instance.Transparency >= 0.95 and not result.Instance.CanCollide)) do
			local start = result.Position + seg.Unit * 0.05
			local remain = nextPos - start
			if remain:Dot(seg) <= 0 then
				result = nil
				break
			end
			result = workspace:Raycast(start, remain, rayParams)
		end
		local endPos = if result then result.Position else nextPos
		b.age += dt
		-- tracer from the muzzle converging onto the real path
		if b.tracer then
			local fade = math.clamp(1 - b.age / 0.08, 0, 1)
			local a = b.pos + b.visualOffset * fade
			local c = endPos + b.visualOffset * math.clamp(1 - (b.age + dt) / 0.08, 0, 1)
			local len = (c - a).Magnitude
			if len > 0.01 then
				b.tracer.Size = Vector3.new(0.035, 0.035, math.min(len, 40))
				b.tracer.CFrame = CFrame.lookAt(c, a) * CFrame.new(0, 0, -math.min(len, 40) / 2)
			end
		end
		if result then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			local isChar = model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil
			impact(result.Position, result.Normal, isChar)
			if isChar then
				sendHit(b.clientId, result.Instance :: BasePart, result.Position)
			end
		end
		if result or b.age > b.life then
			if b.tracer then
				b.tracer:Destroy()
			end
			table.remove(bullets, i)
		else
			b.pos, b.vel = nextPos, nextVel
		end
	end
end

local function muzzleWorld(): Vector3?
	local model, info = held.model, held.info
	if model and model.PrimaryPart and info then
		return model.PrimaryPart.CFrame:PointToWorldSpace(info.muzzle)
	end
	return nil
end

local function flash()
	local kit = parseKit(held.kit)
	local m = kit.Muzzle and WeaponDefs.Attachments[kit.Muzzle]
	local pos = muzzleWorld()
	if not pos or (m and m.hideFlash) then
		return
	end
	local p = Instance.new("Part")
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CastShadow = false
	p.Material = Enum.Material.Neon
	p.Color = Color3.fromRGB(255, 190, 90)
	p.Size = Vector3.new(0.25, 0.25, 0.4)
	p.CFrame = CFrame.new(pos) * CFrame.Angles(math.random() * 6, math.random() * 6, 0)
	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 180, 90)
	light.Range = 14
	light.Brightness = 3
	light.Parent = p
	p.Parent = workspace.CurrentCamera
	task.delay(0.045, function()
		p:Destroy()
	end)
end

local function playSound(id: string?)
	local sounds = (Config :: any).WeaponSounds
	local sid = sounds and id and sounds[id]
	if typeof(sid) ~= "string" or sid == "" then
		return
	end
	local s = Instance.new("Sound")
	s.SoundId = sid
	s.Volume = 0.8
	s.Parent = workspace.CurrentCamera
	s:Play()
	s.Ended:Once(function()
		s:Destroy()
	end)
end

local function currentSpread(): number
	local gun = held.gun
	if not gun then
		return 0
	end
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local moving = humanoid and humanoid.MoveDirection.Magnitude > 0.1
	local s = gun.spreadHip + (gun.spreadAds - gun.spreadHip) * aim
	if moving then
		s *= 1 + 0.6 * (1 - aim)
	end
	local stance = character and character:GetAttribute("Stance")
	if stance == "Crouch" then
		s *= 0.8
	elseif stance == "Prone" then
		s *= 0.6
	end
	return s
end

local function randomCone(dir: Vector3, degrees: number): Vector3
	local cf = CFrame.lookAt(Vector3.zero, dir)
	local a = math.random() * math.pi * 2
	local r = math.sqrt(math.random()) * rad(degrees)
	return (cf * CFrame.Angles(math.sin(a) * r, math.cos(a) * r, 0)).LookVector
end

local function canAct(): boolean
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not character or not humanoid or humanoid.Health <= 0 then
		return false
	end
	if InventoryUI.isOpen() or inspecting or character:GetAttribute("UseAnim") then
		return false
	end
	return os.clock() - held.drawnAt >= held.drawTime
end

local function fire()
	local gun = held.gun
	local cam = workspace.CurrentCamera
	if not gun or not cam or not canAct() or (os.clock() < reloadingUntil and not (reloadTube and rounds > 0)) then
		return
	end
	if reloadTube and os.clock() < reloadingUntil then
		reloadingUntil = 0
	end
	local now = os.clock()
	if now - lastShot < 60 / gun.rpm then
		return
	end
	if rounds <= 0 then
		triggerDown = false
		return
	end
	lastShot = now
	rounds -= 1
	clientShotId += 1
	local id = clientShotId
	local origin = cam.CFrame.Position
	local look = cam.CFrame.LookVector
	Remotes.WeaponAction:FireServer({ type = "Fire", origin = origin, dir = look, clientId = id })

	local spread = currentSpread()
	local muzzle = muzzleWorld() or origin
	for p = 1, gun.pellets do
		local dir = randomCone(look, spread)
		table.insert(bullets, {
			pos = origin,
			vel = dir * gun.speed,
			age = 0,
			clientId = id,
			tracer = if p == 1 or p % 3 == 0 then newTracer() else nil,
			visualOffset = muzzle - origin,
			life = gun.range / gun.speed,
		})
	end
	flash()
	playSound(held.id)

	-- recoil (springs back; lower when crouched/prone/aiming)
	local character = player.Character
	local stance = character and character:GetAttribute("Stance")
	local mult = (if stance == "Crouch" then 0.85 elseif stance == "Prone" then 0.6 else 1) * (1 - 0.2 * aim)
	recoilPitch += gun.recoilV * mult * (0.85 + 0.3 * math.random())
	recoilYaw += gun.recoilH * mult * (math.random() * 2 - 1)
	kick = 1

	local mode = currentMode()
	if mode ~= "Auto" then
		triggerDown = false
	end
	if rounds <= 0 then
		triggerDown = false
	end
end

local function swing()
	local m = held.melee
	local cam = workspace.CurrentCamera
	if not m or not cam or not canAct() then
		return
	end
	local now = os.clock()
	if now - swingStart < m.cooldown then
		return
	end
	swingStart = now
	task.delay(m.cooldown * 0.3, function()
		rayParams.FilterDescendantsInstances = ignoreList()
		local result = workspace:Spherecast(cam.CFrame.Position, 0.6, cam.CFrame.LookVector * m.range, rayParams)
		local part = result and result.Instance
		Remotes.WeaponAction:FireServer({ type = "Melee", part = part })
		if result then
			local model = result.Instance:FindFirstAncestorOfClass("Model")
			impact(result.Position, result.Normal, model ~= nil and model:FindFirstChildOfClass("Humanoid") ~= nil)
		end
	end)
end

local function reload()
	if not held.gun or not canAct() or os.clock() < reloadingUntil then
		return
	end
	Remotes.WeaponAction:FireServer({ type = "Reload" })
end

---------------------------------------------------------------------------
-- Viewmodel placement (runs after the camera)
---------------------------------------------------------------------------

local updateBreath: (dt: number) -> ()

local function setAim(on: boolean)
	if on == aiming then
		return
	end
	aiming = on
	Remotes.WeaponAction:FireServer({ type = "Aim", on = on })
	if on then
		Remotes.MovementIntent:FireServer("Sprint", false)
	end
end

-- Scoped breathing: a slow figure-eight drift of the real aim. Bigger when
-- tired, smaller crouched / prone. Hold Shift while aiming (standing still)
-- to hold your breath for a few seconds.
updateBreath = function(dt: number)
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local a = aim * aim * (3 - 2 * aim)
	breathT += dt
	local stance = character and character:GetAttribute("Stance") or "Stand"
	local amount = if stance == "Prone" then 0.3 elseif stance == "Crouch" then 0.6 else 1
	local stamina = (player:GetAttribute("Stamina") :: number?) or 100
	amount *= 1 + 1.5 * math.clamp(1 - stamina / 40, 0, 1)
	local still = humanoid ~= nil and humanoid.MoveDirection.Magnitude < 0.1
	local holding = a > 0.8 and still and gasp <= 0 and UserInputService:IsKeyDown(Enum.KeyCode.LeftShift)
	if holding then
		holdBreath += dt
		amount *= 0.12
		if holdBreath > HOLD_MAX then
			gasp = 2
			holdBreath = 0
		end
	else
		holdBreath = math.max(0, holdBreath - dt * 2)
	end
	if gasp > 0 then
		gasp -= dt
		amount *= 2.2
	end
	local zoom = opticZoom()
	local deg = 0.32 * amount * a / math.sqrt(math.max(zoom, 1)) -- same feel on every scope
	breathPitch = deg * math.sin(breathT * 1.3)
	breathYaw = deg * 0.7 * math.sin(breathT * 0.65 + 0.8)
end

local function render(dt: number)
	local cam = workspace.CurrentCamera
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if not cam then
		return
	end

	-- recoil springs back
	local rec = 1 - math.exp(-dt * 9)
	recoilPitch -= recoilPitch * rec
	recoilYaw -= recoilYaw * rec
	kick -= kick * (1 - math.exp(-dt * 14))

	local model = held.model
	local usingItem = character and character:GetAttribute("UseAnim") ~= nil
	if not model or not held.info or not humanoid or humanoid.Health <= 0 or usingItem then
		if model then
			model.Parent = nil
		end
		arms.Parent = nil
		cam.FieldOfView += (BASE_FOV - cam.FieldOfView) * (1 - math.exp(-dt * 12))
		UserInputService.MouseDeltaSensitivity = 1
		ammoFrame.Visible = held.id ~= nil and not usingItem
		for _, c in cross do
			c.Visible = false
		end
		return
	end

	-- aim
	local sprinting = UserInputService:IsKeyDown(Enum.KeyCode.LeftShift) and humanoid.MoveDirection.Magnitude > 0.1
	local wantAim = aiming and held.gun ~= nil and not sprinting and not inspecting and os.clock() >= reloadingUntil
	local adsTime = if held.gun then held.gun.ads else 0.2
	aim = math.clamp(aim + (if wantAim then dt else -dt) / adsTime, 0, 1)
	local a = aim * aim * (3 - 2 * aim)

	-- FOV from optic magnification
	local zoom = if held.gun then opticZoom() else 1
	local aimFov = math.deg(2 * math.atan(math.tan(rad(BASE_FOV / 2)) / zoom))
	local fov = BASE_FOV + (aimFov - BASE_FOV) * a
	cam.FieldOfView = fov
	UserInputService.MouseDeltaSensitivity = fov / BASE_FOV

	-- movement bob: figure-eight in step with the footsteps (still there,
	-- smaller, while aiming)
	local hrp = character and character:FindFirstChild("HumanoidRootPart") :: BasePart?
	local vel = if hrp then hrp.AssemblyLinearVelocity else Vector3.zero
	local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
	local runK = math.clamp((speed - 12) / 8, 0, 1)
	bob += dt * speed * (0.62 - 0.14 * runK)
	local bobAmt = (1 - 0.8 * a) * math.clamp(speed / 12, 0, 1.4)
	local bobCF = CFrame.new(math.sin(bob) * 0.035 * bobAmt, math.cos(2 * bob) * 0.025 * bobAmt, 0)
		* CFrame.Angles(math.cos(2 * bob) * rad(0.8) * bobAmt, 0, math.sin(bob) * rad(1.4) * bobAmt)

	-- inertia: the gun trails behind where you're turning
	local rot = cam.CFrame.Rotation
	if lastLook then
		local d = (lastLook :: CFrame):ToObjectSpace(rot)
		local dx, dy = d:ToEulerAnglesYXZ() -- pitch, yaw
		local tx = math.clamp(-dy / math.max(dt, 1 / 240) * 0.012, -0.12, 0.12)
		local ty = math.clamp(-dx / math.max(dt, 1 / 240) * 0.012, -0.1, 0.1)
		local k = 1 - math.exp(-dt * 11)
		swayX += (tx - swayX) * k
		swayY += (ty - swayY) * k
	end
	lastLook = rot
	-- strafing tilts the gun, landing from a jump dips it
	local right = if hrp then vel:Dot(cam.CFrame.RightVector) else 0
	strafeTilt += (math.clamp(right / 16, -1, 1) - strafeTilt) * (1 - math.exp(-dt * 8))
	local inAir = humanoid.FloorMaterial == Enum.Material.Air
	if wasInAir and not inAir then
		landDip = math.clamp(-vel.Y / 60, 0.25, 1)
	end
	wasInAir = inAir
	landDip -= landDip * (1 - math.exp(-dt * 7))
	local m = 1 - 0.75 * a
	local swayCF = CFrame.new(swayX * 0.18 * m, swayY * 0.14 * m - landDip * 0.12 * m, 0)
		* CFrame.Angles(swayY * m - landDip * rad(4) * m, swayX * m, swayX * 0.6 * m - strafeTilt * rad(5) * m)
	bobCF = bobCF * swayCF

	local info = held.info :: GunModels.Info
	local eye = if altSight and info.eyeAlt then info.eyeAlt else info.eye
	if info.lens and info.lensRadius and not (altSight and info.eyeAlt) then
		-- keep the scope picture the same size at every zoom (like a real
		-- eyepiece): lens radius = 62% of half the screen height
		local d = info.lensRadius / (0.62 * math.tan(rad(aimFov / 2)))
		eye = Vector3.new(info.lens.X, info.lens.Y, info.lens.Z + d)
	end
	local hipCF = if held.melee then CFrame.new(0.6, -0.65, -1.0) * CFrame.Angles(rad(10), rad(8), 0) else CFrame.new(0.55, -0.62, -0.85)
	if sprinting then
		hipCF = CFrame.new(0.35, -0.75, -0.75) * CFrame.Angles(rad(-12), rad(45), rad(15))
	end
	local adsCF = CFrame.new(-eye)
	local gunCF = hipCF:Lerp(adsCF, a)

	-- draw (raise from below)
	local drawP = math.clamp((os.clock() - held.drawnAt) / math.max(held.drawTime, 0.05), 0, 1)
	local d = 1 - drawP * drawP * (3 - 2 * drawP)
	gunCF = CFrame.new(0, -0.9 * d, 0.2 * d) * CFrame.Angles(rad(-40 * d), 0, 0) * gunCF

	-- reload dip
	local now = os.clock()
	if now < reloadingUntil then
		local p = (now - reloadStart) / math.max(reloadingUntil - reloadStart, 0.05)
		local dip = math.sin(math.clamp(p, 0, 1) * math.pi)
		gunCF = gunCF * CFrame.new(0, -0.25 * dip, 0) * CFrame.Angles(rad(15 * dip), 0, rad(-35 * dip))
	end

	-- melee swing
	if held.melee then
		local p = (now - swingStart) / held.melee.cooldown
		if p < 1 then
			local s = math.sin(math.clamp(p * 1.6, 0, 1) * math.pi)
			gunCF = gunCF * CFrame.new(-0.5 * s, 0.1 * s, -0.4 * s) * CFrame.Angles(rad(-50 * s), rad(60 * s), rad(-30 * s))
		end
	end

	-- inspect pose for the attachment screen
	if inspecting then
		gunCF = CFrame.new(0.15, -0.25, -1.7) * CFrame.Angles(rad(5), rad(65), rad(8)) * CFrame.new(0, 0, 0.6)
	end

	-- kick
	gunCF = gunCF * CFrame.new(0, 0, 0.09 * kick * (1 - 0.6 * a)) * CFrame.Angles(rad(2.5 * kick * (1 - a)), 0, 0)
	gunCF = bobCF * gunCF

	local world = cam.CFrame * gunCF
	model.Parent = cam
	model:PivotTo(world)

	-- scope eyepiece only when fully scoped in
	local scoped = info.magnified and a > 0.97 and not (altSight and info.eyeAlt)
	for _, p in info.eyepiece do
		p.Transparency = if scoped then 0 else 1
	end

	-- arms
	arms.Parent = cam
	local rH = world.Position
	local lH = world:PointToWorldSpace(info.leftHand)
	local rE = cam.CFrame:PointToWorldSpace(gunCF.Position + Vector3.new(0.3, -0.55, 0.6))
	local lE = cam.CFrame:PointToWorldSpace(gunCF:PointToWorldSpace(info.leftHand) + Vector3.new(-0.35, -0.55, 0.45))
	placeArm(rArm, rHand, rE, rH)
	placeArm(lArm, lHand, lE, lH)
	local hideArms = scoped
	for _, p in { rArm, lArm, rHand, lHand } do
		p.Transparency = if hideArms then 1 else 0
	end

	-- HUD
	ammoFrame.Visible = true
	local def = held.id and ItemDefs.get(held.id)
	if held.gun then
		local mode = currentMode()
		ammoName.Text = string.upper((def and def.name or "") .. "   " .. mode .. (if zoom > 1.3 and aim > 0.5 then string.format("   %.0fx", zoom) else ""))
		ammoBig.Text = string.format('%d <font size="20" color="#8a8a80">/ %d</font>', rounds, spareRounds())
	else
		ammoName.Text = string.upper(def and def.name or "")
		ammoBig.Text = ""
	end

	-- spread crosshair (hidden while aiming)
	local hud = player.PlayerGui:FindFirstChild("HUD")
	local dot = hud and hud:FindFirstChild("Crosshair") :: Frame?
	if dot then
		dot.Visible = a < 0.5
	end
	local spreadPx = math.tan(rad(currentSpread())) / math.tan(rad(fov / 2)) * cam.ViewportSize.Y / 2 + 6
	local showCross = held.gun ~= nil and a < 0.3 and not inspecting
	for i, c in cross do
		c.Visible = showCross
		local off = if i == 1 then UDim2.fromOffset(0, -spreadPx) elseif i == 2 then UDim2.fromOffset(0, spreadPx) elseif i == 3 then UDim2.fromOffset(-spreadPx, 0) else UDim2.fromOffset(spreadPx, 0)
		c.Position = UDim2.fromScale(0.5, 0.5) + off
	end
end

local function hudTick()
	local now = os.clock()
	hitmarker.Visible = now < hitUntil
	local cam = workspace.CurrentCamera
	local from = damageFrom
	if from and now < damageUntil and cam then
		local rel = cam.CFrame:PointToObjectSpace(from)
		local ang = math.atan2(rel.X, -rel.Z)
		damageArrow.Visible = true
		damageArrow.Position = UDim2.new(0.5, math.sin(ang) * 140, 0.5, -math.cos(ang) * 140)
		damageArrow.Rotation = math.deg(ang)
		damageArrow.BackgroundTransparency = 0.2 + 0.8 * (1 - (damageUntil - now) / 1.2)
	else
		damageArrow.Visible = false
	end
end

---------------------------------------------------------------------------
-- Public (for the attachment screen)
---------------------------------------------------------------------------

function WeaponController.setInspect(on: boolean)
	inspecting = on
	if on then
		setAim(false)
		triggerDown = false
	end
end

function WeaponController.held(): (string?, string?, Model?, GunModels.Info?)
	return held.slot, held.id, held.model, held.info
end

---------------------------------------------------------------------------

function WeaponController.start()
	local function bindCharacter(character: Model)
		for _, name in { "Weapon", "WeaponId", "WeaponKit" } do
			character:GetAttributeChangedSignal(name):Connect(syncHeld)
		end
		syncHeld()
	end
	player.CharacterAdded:Connect(bindCharacter)
	if player.Character then
		bindCharacter(player.Character)
	end
	InventoryUI.onState(function()
		if os.clock() >= reloadingUntil then
			rounds = roundsFromState()
		end
	end)

	ContextActionService:BindAction("EquipPrimary", function(_, s)
		if s == Enum.UserInputState.Begin then
			Remotes.WeaponAction:FireServer({ type = "Equip", slot = "Primary" })
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.One)
	ContextActionService:BindAction("EquipSecondary", function(_, s)
		if s == Enum.UserInputState.Begin then
			Remotes.WeaponAction:FireServer({ type = "Equip", slot = "Secondary" })
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.Two)
	ContextActionService:BindAction("Reload", function(_, s)
		if s == Enum.UserInputState.Begin then
			reload()
		end
		return Enum.ContextActionResult.Sink
	end, true, Enum.KeyCode.R, Enum.KeyCode.ButtonX)
	ContextActionService:SetTitle("Reload", "Reload")
	ContextActionService:BindAction("FireMode", function(_, s)
		if s == Enum.UserInputState.Begin and held.gun then
			Remotes.WeaponAction:FireServer({ type = "FireMode" })
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.B)
	ContextActionService:BindAction("SwitchSight", function(_, s)
		if s == Enum.UserInputState.Begin then
			altSight = not altSight
		end
		return Enum.ContextActionResult.Sink
	end, false, Enum.KeyCode.V)

	UserInputService.InputBegan:Connect(function(input, processed)
		if processed or InventoryUI.isOpen() then
			return
		end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			if held.gun then
				triggerDown = true
				fire()
			elseif held.melee then
				swing()
			end
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			if held.gun then
				setAim(true)
			end
		end
	end)
	UserInputService.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.KeyCode == Enum.KeyCode.ButtonR2 then
			triggerDown = false
		elseif input.UserInputType == Enum.UserInputType.MouseButton2 or input.KeyCode == Enum.KeyCode.ButtonL2 then
			setAim(false)
		end
	end)
	UserInputService.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseWheel and aiming then
			local kit = parseKit(held.kit)
			local optic = kit.Optic and WeaponDefs.Attachments[kit.Optic]
			if optic and optic.zoomMax then
				zoomLevel = math.clamp(zoomLevel + (if input.Position.Z > 0 then 1 else -1), optic.zoom or 4, optic.zoomMax)
			end
		end
	end)

	Remotes.WeaponEvent.OnClientEvent:Connect(function(msg)
		if typeof(msg) ~= "table" then
			return
		end
		if msg.kind == "ShotAck" then
			ackMap[msg.clientId] = msg.shotId
			local queued = pendingHits[msg.clientId]
			if queued then
				pendingHits[msg.clientId] = nil
				for _, h in queued do
					Remotes.WeaponAction:FireServer({ type = "Hit", shotId = msg.shotId, part = h.part, pos = h.pos })
				end
			end
			-- trust the server's count when idle
			if not triggerDown and typeof(msg.rounds) == "number" then
				rounds = msg.rounds
			end
		elseif msg.kind == "HitConfirm" then
			flashHit(msg.head == true, msg.killed == true)
		elseif msg.kind == "Shake" then
			if typeof(msg.amount) == "number" then
				shakeAmount = math.clamp(math.max(shakeAmount, msg.amount), 0, 1.5)
			end
		elseif msg.kind == "Damaged" then
			damageFrom = msg.from
			damageUntil = os.clock() + 1.2
		elseif msg.kind == "Reload" then
			reloadStart = os.clock()
			reloadingUntil = os.clock() + (msg.duration or 1)
			reloadTube = msg.tube == true
			setAim(false)
		elseif msg.kind == "Rounds" then
			rounds = msg.rounds or rounds
			reloadStart = os.clock()
			reloadingUntil = os.clock() + 0.5
		elseif msg.kind == "ReloadDone" then
			reloadingUntil = 0
			if typeof(msg.rounds) == "number" then
				rounds = msg.rounds
			end
		end
	end)

	RunService:BindToRenderStep("Weapons", Enum.RenderPriority.Camera.Value + 3, function(dt)
		-- recoil moves the real aim: apply it before any shot this frame
		local cam = workspace.CurrentCamera
		if cam and held.gun then
			updateBreath(dt)
			cam.CFrame = cam.CFrame * CFrame.Angles(rad(recoilPitch + breathPitch), rad(recoilYaw + breathYaw), 0)
		end
		if cam and shakeAmount > 0.01 then
			local t = os.clock()
			local a = shakeAmount * 2.2
			cam.CFrame = cam.CFrame * CFrame.Angles(rad(math.noise(t * 18, 1) * a), rad(math.noise(t * 18, 2) * a), rad(math.noise(t * 18, 3) * a))
			shakeAmount *= math.exp(-dt * 3.5)
		end
		if triggerDown and held.gun and currentMode() == "Auto" then
			fire()
		end
		render(dt)
		hudTick()
	end)
	RunService.Heartbeat:Connect(stepBullets)

	player.CharacterAdded:Connect(function()
		aiming, triggerDown, aim = false, false, 0
		recoilPitch, recoilYaw = 0, 0
		table.clear(ackMap)
		table.clear(pendingHits)
	end)
end

return WeaponController
