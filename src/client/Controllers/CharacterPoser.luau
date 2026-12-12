--!strict
-- Procedural full-body poses for every character on this client:
--   Crouch (idle + crouch-walk), Prone (idle + crawl), Lean (upper body tilt).
-- Reads the Stance / Lean character attributes the server sets.
--
-- Poses blend smoothly between states. R15 rigs get the full set; R6 rigs only
-- lean (set the game's avatar type to R15).
--
-- If Config.StanceAnimations has real animation ids, your own character plays
-- those instead (they replicate to everyone) and the procedural legs are off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local M = Config.Movement
local CharacterPoser = {}

local rad = math.rad
local ID = CFrame.identity

type Rig = {
	character: Model,
	hrp: BasePart,
	joints: { [string]: Motor6D },
	current: { [string]: CFrame },
	phase: number,
	active: boolean,
}

local rigs: { [Model]: Rig } = {}

local JOINTS: { [string]: { string } } = {
	Root = { "LowerTorso", "Root" },
	Waist = { "UpperTorso", "Waist" },
	Neck = { "Head", "Neck" },
	RightHip = { "RightUpperLeg", "RightHip" },
	RightKnee = { "RightLowerLeg", "RightKnee" },
	RightAnkle = { "RightFoot", "RightAnkle" },
	LeftHip = { "LeftUpperLeg", "LeftHip" },
	LeftKnee = { "LeftLowerLeg", "LeftKnee" },
	LeftAnkle = { "LeftFoot", "LeftAnkle" },
	RightShoulder = { "RightUpperArm", "RightShoulder" },
	RightElbow = { "RightLowerArm", "RightElbow" },
	LeftShoulder = { "LeftUpperArm", "LeftShoulder" },
	LeftElbow = { "LeftLowerArm", "LeftElbow" },
	-- R6
	R6Root = { "HumanoidRootPart", "RootJoint" },
}

local function hasReal(name: string): boolean
	local id = (Config.StanceAnimations :: any)[name]
	return typeof(id) == "string" and id ~= ""
end
local REAL_LEGS = hasReal("CrouchIdle") or hasReal("ProneIdle")

local function armsBusy(character: Model): boolean
	-- item use and (later) held weapons pose the arms themselves
	return character:GetAttribute("UseAnim") ~= nil or character:GetAttribute("Weapon") ~= nil
end

-- Builds the target pose for every joint we control. Missing = identity.
local function targetPose(rig: Rig, stance: string, lean: number, speed: number): { [string]: CFrame }
	local t: { [string]: CFrame } = {}
	local leanRoll = -lean * rad(M.LeanAngle)
	local busy = armsBusy(rig.character)

	if rig.joints.R6Root then
		-- R6: only the lean (whole torso roll)
		t.R6Root = CFrame.Angles(0, leanRoll, 0)
		return t
	end

	if stance == "Crouch" and not REAL_LEGS then
		local walk = math.clamp(speed / M.CrouchSpeed, 0, 1)
		local s = math.sin(rig.phase)
		local function leg(side: string, sign: number)
			local hip = rad(70 + 22 * sign * s * walk)
			local knee = -rad(110 + 18 * math.max(0, -sign * math.cos(rig.phase)) * walk)
			t[side .. "Hip"] = CFrame.Angles(hip, 0, 0)
			t[side .. "Knee"] = CFrame.Angles(knee, 0, 0)
			t[side .. "Ankle"] = CFrame.Angles(-(hip + knee), 0, 0) -- keep the foot flat
		end
		leg("Right", 1)
		leg("Left", -1)
		t.Waist = CFrame.Angles(-rad(14), 0, 0) * CFrame.Angles(0, 0, leanRoll)
	elseif stance == "Prone" and not REAL_LEGS then
		local crawl = math.clamp(speed / M.ProneSpeed, 0, 1)
		local s = math.sin(rig.phase)
		-- lie face down, head forward, belly on the ground
		t.Root = CFrame.new(0, -0.5, 0) * CFrame.Angles(-math.pi / 2, 0, 0)
		t.Neck = CFrame.Angles(rad(70), 0, 0) -- look forward, not at the dirt
		t.Waist = CFrame.Angles(0, 0, 0)
		local function leg(side: string, sign: number)
			t[side .. "Hip"] = CFrame.Angles(rad(8 * sign * s * crawl), 0, rad(-6 * sign))
			t[side .. "Knee"] = CFrame.Angles(-rad(10 + 30 * math.max(0, sign * s) * crawl), 0, 0)
			t[side .. "Ankle"] = CFrame.Angles(-rad(70), 0, 0)
		end
		leg("Right", 1)
		leg("Left", -1)
		if not busy then
			-- arms forward on the ground, pulling while crawling
			local function arm(side: string, sign: number)
				t[side .. "Shoulder"] = CFrame.Angles(rad(150 + 18 * sign * s * crawl), 0, rad(sign * 12))
				t[side .. "Elbow"] = CFrame.Angles(rad(35 + 25 * math.max(0, -sign * s) * crawl), 0, 0)
			end
			arm("Right", 1)
			arm("Left", -1)
		end
	elseif lean ~= 0 then
		t.Waist = CFrame.Angles(0, 0, leanRoll)
	end
	return t
end

local function makeRig(character: Model): Rig?
	local hrp = character:FindFirstChild("HumanoidRootPart") :: BasePart?
	if not hrp then
		return nil
	end
	local joints: { [string]: Motor6D } = {}
	for key, path in JOINTS do
		local part = character:FindFirstChild(path[1])
		local m = part and part:FindFirstChild(path[2])
		if m and m:IsA("Motor6D") then
			joints[key] = m
		end
	end
	if character:FindFirstChild("UpperTorso") then
		joints.R6Root = nil :: any
	end
	return { character = character, hrp = hrp, joints = joints, current = {}, phase = 0, active = false }
end

local function step(dt: number)
	local k = 1 - math.exp(-dt * 12) -- smooth blend factor
	for character, rig in rigs do
		if not character.Parent then
			rigs[character] = nil
			continue
		end
		local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
		local lean = (character:GetAttribute("Lean") :: number?) or 0
		local vel = rig.hrp.AssemblyLinearVelocity
		local speed = Vector3.new(vel.X, 0, vel.Z).Magnitude
		rig.phase += dt * speed * (if stance == "Prone" then 2.2 else 1.1)

		local wants = stance ~= "Stand" or lean ~= 0
		if not wants and not rig.active then
			continue
		end
		local target = targetPose(rig, stance, lean, speed)
		local settled = true
		for key, joint in rig.joints do
			local goal = target[key]
			local cur = rig.current[key]
			if goal or cur then
				cur = (cur or ID):Lerp(goal or ID, k)
				rig.current[key] = cur
				joint.Transform = cur
				local _, angle = cur:ToAxisAngle()
				if goal or cur.Position.Magnitude > 0.01 or math.abs(angle) > 0.01 then
					settled = false
				end
			end
		end
		rig.active = wants or not settled
		if not rig.active then
			-- fully back to normal: hand the joints back to the Animator
			for key, joint in rig.joints do
				if rig.current[key] then
					joint.Transform = ID
				end
			end
			table.clear(rig.current)
		end
	end
end

---------------------------------------------------------------------------
-- Optional real animations for your own character
---------------------------------------------------------------------------

local realTrack: AnimationTrack? = nil
local realName: string? = nil

local function updateReal()
	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	local animator = humanoid and humanoid:FindFirstChildOfClass("Animator")
	if not character or not humanoid or not animator then
		return
	end
	local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
	local moving = humanoid.MoveDirection.Magnitude > 0.1
	local name: string? = nil
	if stance == "Crouch" then
		name = if moving then "CrouchWalk" else "CrouchIdle"
	elseif stance == "Prone" then
		name = if moving then "ProneCrawl" else "ProneIdle"
	end
	if name and not hasReal(name) then
		name = nil
	end
	if name == realName then
		return
	end
	if realTrack then
		realTrack:Stop(0.2)
		realTrack = nil
	end
	realName = name
	if name then
		local anim = Instance.new("Animation")
		anim.AnimationId = (Config.StanceAnimations :: any)[name]
		local track = animator:LoadAnimation(anim)
		track.Priority = Enum.AnimationPriority.Movement
		track.Looped = true
		track:Play(0.2)
		realTrack = track
	end
end

---------------------------------------------------------------------------

local function watch(p: Player)
	local function add(character: Model)
		character:WaitForChild("HumanoidRootPart", 10)
		character:WaitForChild("Humanoid", 10)
		local rig = makeRig(character)
		if rig then
			rigs[character] = rig
		end
	end
	p.CharacterAdded:Connect(add)
	if p.Character then
		task.spawn(add, p.Character)
	end
end

function CharacterPoser.start()
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	-- Stepped runs after the Animator, so these override walk/idle animations.
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
		if REAL_LEGS then
			updateReal()
		end
	end)
end

return CharacterPoser
