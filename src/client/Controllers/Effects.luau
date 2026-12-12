--!strict
-- Screen effects for the player's condition:
--   Sick      -> pulsing blur + sickly green tint
--   Infected  -> stronger blur, darker
--   Toxic air -> green haze
--   Cold      -> desaturated blue
--   Low HP / bleeding -> red vignette pulse
--   Getting hit -> red flash and a camera flinch, both scaled by how hard
--                  the hit was, kicked away from where it came from

local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Remotes = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Remotes"))

local player = Players.LocalPlayer
local Effects = {}

local blur = Instance.new("BlurEffect")
blur.Name = "ConditionBlur"
blur.Size = 0
blur.Parent = Lighting

local grade = Instance.new("ColorCorrectionEffect")
grade.Name = "ConditionGrade"
grade.Parent = Lighting

-- Vignette made of 4 gradient edges (no image assets needed).
local gui = Instance.new("ScreenGui")
gui.Name = "Vignette"
gui.IgnoreGuiInset = true
gui.ResetOnSpawn = false
gui.DisplayOrder = 1
gui.Parent = player:WaitForChild("PlayerGui")

local edges: { Frame } = {}
local function edge(rotation: number, size: UDim2, pos: UDim2, anchor: Vector2)
	local f = Instance.new("Frame")
	f.BackgroundColor3 = Color3.fromRGB(140, 0, 0)
	f.BorderSizePixel = 0
	f.Size = size
	f.Position = pos
	f.AnchorPoint = anchor
	f.BackgroundTransparency = 1
	local g = Instance.new("UIGradient")
	g.Rotation = rotation
	g.Transparency = NumberSequence.new(0, 1)
	g.Parent = f
	f.Parent = gui
	table.insert(edges, f)
end
edge(0, UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(0, 0), Vector2.new(0, 0)) -- left
edge(180, UDim2.new(0.25, 0, 1, 0), UDim2.fromScale(1, 0), Vector2.new(1, 0)) -- right
edge(90, UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 0), Vector2.new(0, 0)) -- top
edge(270, UDim2.new(1, 0, 0.25, 0), UDim2.fromScale(0, 1), Vector2.new(0, 1)) -- bottom

local flash = Instance.new("Frame")
flash.Name = "HitFlash"
flash.BackgroundColor3 = Color3.fromRGB(170, 10, 0)
flash.BorderSizePixel = 0
flash.Size = UDim2.fromScale(1, 1)
flash.BackgroundTransparency = 1
flash.Parent = gui

local function lerp(a: number, b: number, t: number): number
	return a + (b - a) * t
end

---------------------------------------------------------------------------
-- Hit reaction
---------------------------------------------------------------------------

local hit = 0 -- 0..1, decays: drives the flash, vignette and blur
-- flinch is a damped spring per axis (pitch, yaw, roll), in degrees
local fAng = Vector3.zero
local fVel = Vector3.zero
local lastFrom: Vector3? = nil
local lastFromAt = 0

local function onHurt(amount: number)
	-- a 35 hp hit is a full-strength punch; bleeding ticks barely register
	local punch = math.clamp(amount / 35, 0, 1)
	if amount < 1 then
		hit = math.max(hit, 0.12)
		return
	end
	punch = math.max(punch, 0.12)
	hit = math.min(1, math.max(hit, punch) + punch * 0.3)
	-- head snaps up and away from the attacker
	local side = (math.random() - 0.5) * 0.6
	local cam = workspace.CurrentCamera
	if lastFrom and os.clock() - lastFromAt < 0.3 and cam then
		local to = lastFrom - cam.CFrame.Position
		local right = cam.CFrame.RightVector:Dot(to.Unit)
		side = -math.sign(right) * (0.4 + 0.6 * math.abs(right))
	end
	local strength = 50 + 200 * punch -- deg/s: peaks around 2 degrees (light) to 9 (heavy)
	fVel += Vector3.new(strength * (0.7 + math.random() * 0.3), strength * side * 0.8, strength * side * 0.9)
end

local function watchCharacter(character: Model)
	local humanoid = character:WaitForChild("Humanoid", 10) :: Humanoid?
	if not humanoid then
		return
	end
	local last = humanoid.Health
	humanoid.HealthChanged:Connect(function(h)
		if h < last and h > 0 then
			onHurt(last - h)
		elseif h <= 0 and last > 0 then
			onHurt(last) -- killing blow still lands
		end
		last = h
	end)
	hit, fAng, fVel = 0, Vector3.zero, Vector3.zero
end

function Effects.start()
	player.CharacterAdded:Connect(watchCharacter)
	if player.Character then
		task.spawn(watchCharacter, player.Character)
	end
	Remotes.WeaponEvent.OnClientEvent:Connect(function(msg)
		if typeof(msg) == "table" and msg.kind == "Damaged" and typeof(msg.from) == "Vector3" then
			lastFrom = msg.from
			lastFromAt = os.clock()
		end
	end)
	-- the flinch is applied after the weapon camera (Camera + 3) and lights (+4)
	RunService:BindToRenderStep("HitFlinch", Enum.RenderPriority.Camera.Value + 5, function(dt)
		dt = math.min(dt, 1 / 20)
		-- stiff spring, a bit under-damped: a sharp snap and a short settle
		local acc = -fAng * 260 - fVel * 22
		fVel += acc * dt
		fAng += fVel * dt
		local cam = workspace.CurrentCamera
		if cam and fAng.Magnitude > 0.01 then
			cam.CFrame = cam.CFrame * CFrame.Angles(math.rad(fAng.X), math.rad(fAng.Y), math.rad(fAng.Z))
		end
	end)
	local blurNow, satNow, tintNow = 0, 0, Color3.new(1, 1, 1)
	local vigNow = 0
	RunService.RenderStepped:Connect(function(dt: number)
		local t = os.clock()
		local sick = player:GetAttribute("Sick") == true
		local infected = player:GetAttribute("Infected") == true
		local toxic = player:GetAttribute("InToxic") == true and player:GetAttribute("GasMask") ~= true
		local cold = player:GetAttribute("Cold") == true
		local bleeding = player:GetAttribute("Bleeding") == true
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		local hp = humanoid and humanoid.Health or 100

		local blurTarget = 0
		local satTarget = 0
		local tint = Color3.new(1, 1, 1)
		if sick then
			blurTarget = 3 + 3 * (0.5 + 0.5 * math.sin(t * 1.7))
			tint = Color3.fromRGB(225, 245, 205)
			satTarget = -0.15
		end
		if infected then
			blurTarget = 6 + 4 * (0.5 + 0.5 * math.sin(t * 2.3))
			tint = Color3.fromRGB(205, 230, 185)
			satTarget = -0.3
		end
		if toxic then
			tint = tint:Lerp(Color3.fromRGB(200, 255, 150), 0.6)
		end
		if cold then
			satTarget -= 0.25
			tint = tint:Lerp(Color3.fromRGB(210, 225, 255), 0.5)
		end

		local k = math.min(1, dt * 3)
		blurNow = lerp(blurNow, blurTarget, k)
		satNow = lerp(satNow, satTarget, k)
		tintNow = tintNow:Lerp(tint, k)
		hit *= math.exp(-dt * 3.2)
		blur.Size = blurNow + hit * 7
		flash.BackgroundTransparency = 1 - hit * 0.32
		grade.Saturation = satNow
		grade.TintColor = tintNow

		local vig = 0
		if hp < 40 then
			vig = (1 - hp / 40) * 0.7
		end
		if bleeding then
			vig = math.max(vig, 0.25 + 0.2 * math.max(0, math.sin(t * 4)))
		end
		vigNow = lerp(vigNow, vig, math.min(1, dt * 6))
		local edgeAlpha = math.min(0.9, vigNow + hit * 0.75)
		for _, e in edges do
			e.BackgroundTransparency = 1 - edgeAlpha
		end
	end)
end

return Effects
