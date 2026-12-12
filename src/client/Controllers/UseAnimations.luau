--!strict
-- Item use animations (wrapping a rag, eating, drinking, pills, medkit).
--
-- * First person: a pair of arms in front of the camera ("viewmodel") acts it
--   out, since your own body is hidden in first person.
-- * Third person (what other players see): the character's arm joints are
--   posed every frame, and the item appears in their hand.
--
-- Driven by character attributes the server sets while an item is in use:
--   UseAnim ("Wrap" | "Eat" | "Drink" | "Pills" | "Medkit"), UseItem, UseDuration.
--
-- If Config.UseAnimations has a real animation id for a kind, that animation
-- is played on your character instead of the procedural third-person pose
-- (it replicates to everyone automatically). The viewmodel always stays.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local ItemDefs = require(Shared.ItemDefs)

local player = Players.LocalPlayer
local UseAnimations = {}

local TAU = math.pi * 2

local function lerpV(a: Vector3, b: Vector3, t: number): Vector3
	return a + (b - a) * t
end

local function smooth(t: number): number
	t = math.clamp(t, 0, 1)
	return t * t * (3 - 2 * t)
end

-- 0 -> 1 -> 0 over the use: ease in during the first `edge` part, out during the last.
local function envelope(p: number, edge: number): number
	return smooth(p / edge) * smooth((1 - p) / edge)
end

local function itemColor(id: string?): Color3
	local def = id and ItemDefs.get(id)
	return def and def.color or Color3.new(0.8, 0.8, 0.8)
end

local function newPart(name: string, size: Vector3, color: Color3, parent: Instance): Part
	local p = Instance.new("Part")
	p.Name = name
	p.Size = size
	p.Color = color
	p.Material = Enum.Material.SmoothPlastic
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.CanTouch = false
	p.CastShadow = false
	p.Parent = parent
	return p
end

---------------------------------------------------------------------------
-- First-person viewmodel
---------------------------------------------------------------------------

local vm = Instance.new("Model")
vm.Name = "UseViewmodel"
local rightArm = newPart("RightArm", Vector3.new(0.3, 0.3, 1), Color3.new(1, 0.8, 0.6), vm)
local leftArm = newPart("LeftArm", Vector3.new(0.3, 0.3, 1), Color3.new(1, 0.8, 0.6), vm)
local rightHand = newPart("RightHand", Vector3.new(0.34, 0.3, 0.3), Color3.new(1, 0.8, 0.6), vm)
local leftHand = newPart("LeftHand", Vector3.new(0.34, 0.3, 0.3), Color3.new(1, 0.8, 0.6), vm)
local heldItem = newPart("Item", Vector3.new(0.2, 0.2, 0.2), Color3.new(1, 1, 1), vm)
local band = newPart("Band", Vector3.new(0.1, 0.36, 0.36), Color3.new(1, 1, 1), vm)
band.Shape = Enum.PartType.Cylinder

local function placeArm(arm: BasePart, hand: BasePart, cam: CFrame, elbow: Vector3, handPos: Vector3)
	local e, h = cam:PointToWorldSpace(elbow), cam:PointToWorldSpace(handPos)
	local len = (h - e).Magnitude
	arm.Size = Vector3.new(0.28, 0.28, len)
	arm.CFrame = CFrame.lookAt((e + h) / 2, h)
	hand.CFrame = CFrame.lookAt(h, h + (h - e).Unit)
end

type Pose = {
	rElbow: Vector3,
	rHand: Vector3,
	lElbow: Vector3?, -- nil = left arm hidden
	lHand: Vector3?,
	item: CFrame?, -- camera-space CFrame of the held item, nil = in right hand
	bandAt: Vector3?, -- wrap: band position on the left forearm
	bandLen: number?,
}

-- t = seconds since start, p = progress 0..1
local POSES: { [string]: (t: number, p: number) -> Pose } = {}

POSES.Wrap = function(t, p)
	local k = envelope(p, 0.15)
	local lHand = lerpV(Vector3.new(-0.6, -1.4, -1.2), Vector3.new(-0.05, -0.55, -1.7), k)
	local lElbow = lerpV(Vector3.new(-0.9, -1.8, -0.8), Vector3.new(-0.95, -0.9, -1.3), k)
	-- right hand circles the left forearm, wrapping
	local c = lerpV(lHand, lElbow, 0.35)
	local axis = (lElbow - lHand).Unit
	local side = axis:Cross(Vector3.new(0, 0, 1)).Unit
	local up = axis:Cross(side).Unit
	local a = t * TAU * 1.6
	local circle = c + (side * math.cos(a) + up * math.sin(a)) * 0.28
	local rHand = lerpV(Vector3.new(0.7, -1.4, -1.2), circle, k)
	return {
		rElbow = lerpV(Vector3.new(1, -1.8, -0.8), Vector3.new(0.85, -1.05, -1.1), k),
		rHand = rHand,
		lElbow = lElbow,
		lHand = lHand,
		bandAt = c,
		bandLen = 0.08 + 0.42 * smooth(p / 0.85),
	}
end

local function toMouth(s: number, tilt: number): Pose
	local rest, mouth = Vector3.new(0.55, -0.85, -1.5), Vector3.new(0.12, -0.32, -0.85)
	local hand = lerpV(rest, mouth, s)
	return {
		rElbow = lerpV(Vector3.new(1.0, -1.5, -0.9), Vector3.new(0.75, -1.0, -0.8), s),
		rHand = hand,
		item = CFrame.new(hand + Vector3.new(-0.05, 0.12, -0.05)) * CFrame.Angles(tilt, 0, 0.3),
	}
end

POSES.Eat = function(t, p)
	local k = envelope(p, 0.12)
	local bite = 0.6 + 0.4 * (0.5 - 0.5 * math.cos(t * TAU * 0.9))
	return toMouth(k * bite, 0)
end

POSES.Drink = function(_t, p)
	local k = envelope(p, 0.2)
	return toMouth(k, k * 1.1) -- bottle tips up while drinking
end

POSES.Pills = function(_t, p)
	local k = smooth(p / 0.35) * smooth((1 - p) / 0.3)
	return toMouth(k, 0)
end

POSES.Medkit = function(t, p)
	local k = envelope(p, 0.12)
	local kit = lerpV(Vector3.new(0, -1.4, -1.3), Vector3.new(-0.1, -0.8, -1.5), k)
	local a = t * TAU * 1.2
	local work = kit + Vector3.new(0.2 + 0.12 * math.cos(a), 0.25 + 0.06 * math.sin(a * 2), 0.05 * math.sin(a))
	return {
		rElbow = Vector3.new(0.95, -1.4, -0.9),
		rHand = work,
		lElbow = Vector3.new(-0.9, -1.4, -0.9),
		lHand = kit + Vector3.new(-0.25, -0.05, 0.05),
		item = CFrame.new(kit) * CFrame.Angles(0.25, 0, 0),
	}
end

local localStart = 0
local localKind: string? = nil

local function skinColor(): Color3
	local character = player.Character
	local arm = character and (character:FindFirstChild("RightHand") or character:FindFirstChild("Right Arm"))
	if arm and arm:IsA("BasePart") then
		return arm.Color
	end
	return Color3.fromRGB(234, 184, 146)
end

local function sleeveColor(): Color3
	local character = player.Character
	local arm = character and (character:FindFirstChild("RightUpperArm") or character:FindFirstChild("Right Arm"))
	if arm and arm:IsA("BasePart") then
		return arm.Color
	end
	return Color3.fromRGB(80, 80, 80)
end

local function updateViewmodel()
	local character = player.Character
	local kind = character and character:GetAttribute("UseAnim") :: string?
	local cam = workspace.CurrentCamera
	if not kind or not cam or not POSES[kind] then
		vm.Parent = nil
		localKind = nil
		return
	end
	if kind ~= localKind then
		localKind = kind
		localStart = os.clock()
		local id = (character :: Model):GetAttribute("UseItem") :: string?
		local def = id and ItemDefs.get(id)
		heldItem.Color = itemColor(id)
		band.Color = itemColor(id)
		local size = def and def.size or { w = 1, h = 1 }
		heldItem.Size = if kind == "Medkit"
			then Vector3.new(0.9, 0.35, 0.6)
			elseif kind == "Drink" then Vector3.new(0.22, 0.6, 0.22)
			else Vector3.new(0.16 * size.w + 0.06, 0.18, 0.16 * size.h + 0.06)
		local skin, sleeve = skinColor(), sleeveColor()
		rightHand.Color, leftHand.Color = skin, skin
		rightArm.Color, leftArm.Color = sleeve, sleeve
	end
	local duration = ((character :: Model):GetAttribute("UseDuration") :: number?) or 1
	local t = os.clock() - localStart
	local p = math.clamp(t / duration, 0, 1)
	local pose = POSES[kind](t, p)
	local camCF = cam.CFrame

	vm.Parent = cam
	placeArm(rightArm, rightHand, camCF, pose.rElbow, pose.rHand)
	local showLeft = pose.lElbow ~= nil and pose.lHand ~= nil
	leftArm.Transparency = showLeft and 0 or 1
	leftHand.Transparency = showLeft and 0 or 1
	if showLeft then
		placeArm(leftArm, leftHand, camCF, pose.lElbow :: Vector3, pose.lHand :: Vector3)
	end

	if pose.item then
		heldItem.CFrame = camCF * pose.item
	else
		heldItem.CFrame = rightHand.CFrame * CFrame.new(0, 0.12, -0.1)
	end
	heldItem.Transparency = 0

	if pose.bandAt and pose.lElbow and pose.lHand then
		local axis = camCF:VectorToWorldSpace(((pose.lElbow :: Vector3) - (pose.lHand :: Vector3)).Unit)
		local pos = camCF:PointToWorldSpace(pose.bandAt)
		band.Size = Vector3.new(pose.bandLen or 0.1, 0.34, 0.34)
		-- cylinders run along X: point X along the forearm
		band.CFrame = CFrame.lookAt(pos, pos + axis) * CFrame.Angles(0, math.pi / 2, 0)
		band.Transparency = 0
		heldItem.Size = Vector3.new(0.16, 0.16, 0.16) -- the roll gets used up
	else
		band.Transparency = 1
	end
end

---------------------------------------------------------------------------
-- Third person (all characters, mostly seen by other players)
---------------------------------------------------------------------------

type Joints = {
	rShoulder: Motor6D?,
	rElbow: Motor6D?,
	lShoulder: Motor6D?,
	lElbow: Motor6D?,
	r6: boolean,
	hand: BasePart?,
}

type Tracked = { joints: Joints, start: number, kind: string, prop: BasePart? }
local tracked: { [Model]: Tracked } = {}
local realTracks: { [Model]: AnimationTrack } = {}

local function findJoints(character: Model): Joints
	local function motor(partName: string, jointName: string): Motor6D?
		local part = character:FindFirstChild(partName)
		local m = part and part:FindFirstChild(jointName)
		return if m and m:IsA("Motor6D") then m else nil
	end
	if character:FindFirstChild("RightUpperArm") then
		return {
			rShoulder = motor("RightUpperArm", "RightShoulder"),
			rElbow = motor("RightLowerArm", "RightElbow"),
			lShoulder = motor("LeftUpperArm", "LeftShoulder"),
			lElbow = motor("LeftLowerArm", "LeftElbow"),
			r6 = false,
			hand = character:FindFirstChild("RightHand") :: BasePart?,
		}
	end
	return {
		rShoulder = motor("Torso", "Right Shoulder"),
		lShoulder = motor("Torso", "Left Shoulder"),
		r6 = true,
		hand = character:FindFirstChild("Right Arm") :: BasePart?,
	}
end

-- Angles in radians. pitch > 0 swings the arm forward/up, yaw > 0 swings it
-- across the body, bend > 0 bends the elbow.
local function setArm(j: Joints, right: boolean, pitch: number, yaw: number, bend: number)
	local shoulder = if right then j.rShoulder else j.lShoulder
	local elbow = if right then j.rElbow else j.lElbow
	if not shoulder then
		return
	end
	if j.r6 then
		-- R6 shoulders hinge around their own Z axis; fold the elbow into the swing.
		local swing = pitch + bend * 0.5
		shoulder.Transform = CFrame.Angles(0, 0, if right then swing else -swing)
	else
		local side = if right then 1 else -1
		shoulder.Transform = CFrame.Angles(pitch, yaw * side, 0)
		if elbow then
			elbow.Transform = CFrame.Angles(bend, 0, 0)
		end
	end
end

local THIRD: { [string]: (j: Joints, t: number, p: number) -> () } = {}

THIRD.Wrap = function(j, t, p)
	local k = envelope(p, 0.15)
	setArm(j, false, math.rad(75) * k, math.rad(35) * k, math.rad(25) * k)
	local wiggle = math.sin(t * TAU * 1.6)
	setArm(j, true, math.rad(70 + 10 * wiggle) * k, math.rad(35 + 15 * wiggle) * k, math.rad(55) * k)
end

local function mouth(j: Joints, s: number)
	setArm(j, true, math.rad(80) * s, math.rad(25) * s, math.rad(115) * s)
end

THIRD.Eat = function(j, t, p)
	mouth(j, envelope(p, 0.12) * (0.6 + 0.4 * (0.5 - 0.5 * math.cos(t * TAU * 0.9))))
end
THIRD.Drink = function(j, _t, p)
	mouth(j, envelope(p, 0.2))
end
THIRD.Pills = function(j, _t, p)
	mouth(j, smooth(p / 0.35) * smooth((1 - p) / 0.3))
end
THIRD.Medkit = function(j, t, p)
	local k = envelope(p, 0.12)
	setArm(j, false, math.rad(55) * k, math.rad(20) * k, math.rad(40) * k)
	setArm(j, true, math.rad(55 + 10 * math.sin(t * TAU * 1.2)) * k, math.rad(25) * k, math.rad(45) * k)
end

local function startTracking(character: Model, kind: string)
	local id = character:GetAttribute("UseItem") :: string?
	local j = findJoints(character)
	local prop: BasePart? = nil
	if j.hand and character ~= player.Character then
		-- local-only prop in their hand so you can see what they're using
		local part = Instance.new("Part")
		part.Name = "UseProp"
		part.Size = if kind == "Medkit" then Vector3.new(0.8, 0.3, 0.55) else Vector3.new(0.3, 0.45, 0.3)
		part.Color = itemColor(id)
		part.Material = Enum.Material.SmoothPlastic
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.Massless = true
		part.CFrame = (j.hand :: BasePart).CFrame * CFrame.new(0, -(j.hand :: BasePart).Size.Y / 2, 0)
		local weld = Instance.new("WeldConstraint")
		weld.Part0 = j.hand
		weld.Part1 = part
		weld.Parent = part
		part.Parent = character
		prop = part
	end
	tracked[character] = { joints = j, start = os.clock(), kind = kind, prop = prop }
end

local function stopTracking(character: Model)
	local tr = tracked[character]
	if tr and tr.prop then
		tr.prop:Destroy()
	end
	tracked[character] = nil
end

-- Real animation for your own character, if an id is configured.
local function playReal(character: Model, kind: string): boolean
	local id = (Config.UseAnimations :: any)[kind]
	if typeof(id) ~= "string" or id == "" then
		return false
	end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		return false
	end
	local anim = Instance.new("Animation")
	anim.AnimationId = id
	local track = animator:LoadAnimation(anim)
	track.Priority = Enum.AnimationPriority.Action
	track:Play(0.15)
	realTracks[character] = track
	return true
end

local function stopReal(character: Model)
	local track = realTracks[character]
	if track then
		track:Stop(0.2)
		realTracks[character] = nil
	end
end

local function hasRealAnim(kind: string): boolean
	local id = (Config.UseAnimations :: any)[kind]
	return typeof(id) == "string" and id ~= ""
end

local function watchCharacter(character: Model)
	local function changed()
		local kind = character:GetAttribute("UseAnim") :: string?
		stopTracking(character)
		if character == player.Character then
			stopReal(character)
		end
		if kind then
			if hasRealAnim(kind) then
				if character == player.Character then
					playReal(character, kind)
				end
			elseif THIRD[kind] then
				startTracking(character, kind)
			end
		end
	end
	character:GetAttributeChangedSignal("UseAnim"):Connect(changed)
	character.Destroying:Connect(function()
		stopTracking(character)
		realTracks[character] = nil
	end)
	if character:GetAttribute("UseAnim") then
		changed()
	end
end

local function watchPlayer(p: Player)
	p.CharacterAdded:Connect(watchCharacter)
	if p.Character then
		watchCharacter(p.Character)
	end
end

function UseAnimations.start()
	for _, p in Players:GetPlayers() do
		watchPlayer(p)
	end
	Players.PlayerAdded:Connect(watchPlayer)

	-- Stepped runs after the Animator, so these poses override walk/idle arms.
	RunService.Stepped:Connect(function()
		for character, tr in tracked do
			if not character.Parent then
				tracked[character] = nil
				continue
			end
			local duration = (character:GetAttribute("UseDuration") :: number?) or 1
			local t = os.clock() - tr.start
			THIRD[tr.kind](tr.joints, t, math.clamp(t / duration, 0, 1))
		end
	end)
	RunService.RenderStepped:Connect(updateViewmodel)
end

return UseAnimations
