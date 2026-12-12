--!strict
-- Procedural full-body animation for every character on this client:
--   Standing: realistic walk / run gait (stride, knee lift, hip twist,
--   counter-swinging arms, run lean, bob), idle breathing, in-air pose.
--   Crouch (idle + crouch-walk), Prone (idle + crawl), Lean (upper body tilt).
--   Zombies use the same system with a shambling gait (model attribute
--   Gait = "Zombie" or "Mega"); see CharacterPoser.add().
-- Reads the Stance / Lean character attributes the server sets.
--
-- Poses blend smoothly between states. R15 rigs get the full set; R6 rigs only
-- lean (set the game's avatar type to R15).
--
-- If Config.StanceAnimations has real animation ids, your own character plays
-- those instead (they replicate to everyone) and the procedural legs are off.

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local player = Players.LocalPlayer
local M = Config.Movement
local CharacterPoser = {}

local rad = math.rad
local ID = CFrame.identity

local standing: (rig: any, t: { [string]: CFrame }, speed: number, leanRoll: number, busy: boolean) -> ()

type Rig = {
	character: Model,
	hrp: BasePart,
	humanoid: Humanoid?,
	joints: { [string]: Motor6D },
	current: { [string]: CFrame },
	phase: number,
	active: boolean,
	t: number, -- seconds alive (idle breathing)
	air: number, -- 0..1 blend into the in-air pose
	speed: number, -- smoothed ground speed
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

local function lerp(a: number, b: number, k: number): number
	return a + (b - a) * k
end

-- Standing locomotion. Phase runs one full stride (two steps) per 2*pi.
standing = function(rig: Rig, t: { [string]: CFrame }, speed: number, leanRoll: number, busy: boolean)
	local gait = (rig.character:GetAttribute("Gait") :: string?) or "Human"
	local zombie, mega = gait == "Zombie", gait == "Mega"
	local walkSpeed = if zombie then 5 elseif mega then 8 else M.WalkSpeed
	local runSpeed = if zombie then 16 elseif mega then 18 else M.SprintSpeed
	local run = math.clamp((speed - walkSpeed) / math.max(runSpeed - walkSpeed, 1), 0, 1)
	local move = math.clamp(speed / 3.5, 0, 1)
	local ph = rig.phase
	local s, c = math.sin(ph), math.cos(ph)
	local time = rig.t

	-- whole body: forward lean, bob (low on each foot strike), pelvis twist
	local lean = rad(lerp(2, 11, run)) * move
	local bobAmp = lerp(0.045, 0.1, run) * move
	local twist = rad(lerp(7, 5, run)) * move * s
	local hipDrop = rad(2.5) * move * c
	if zombie then
		lean = rad(10 + 10 * run) * math.max(move, 0.4)
		twist *= 1.6
		hipDrop *= 2
	elseif mega then
		lean = rad(16 + 6 * run)
		bobAmp = lerp(0.12, 0.22, run) * move
	end
	local breathe = math.sin(time * 1.7) * (1 - move)
	t.Root = CFrame.new(0, bobAmp * math.cos(2 * ph) - (if mega then 0.25 else 0), 0)
		* CFrame.Angles(-lean, twist, hipDrop + rad(0.8) * math.sin(time * 0.45) * (1 - move))

	-- legs
	local stride = rad(lerp(26, 46, run)) * move
	if zombie then
		stride *= 0.8
	end
	local function leg(side: string, sign: number)
		local ls, lc = sign * s, sign * c
		local amp = stride
		if zombie and sign < 0 then
			amp *= 0.6 -- dragging limp
		end
		local hip = amp * ls + lean
		local swing = math.max(0, lc) ^ 1.3 -- leg travelling forward: knee lifts
		local knee = -(rad(lerp(6, 18, run)) * move + rad(lerp(38, 98, run)) * swing * move)
		if mega then
			knee -= rad(22)
			hip += rad(14)
		end
		local toeOff = rad(14 + 10 * run) * math.max(0, -ls) * move
		t[side .. "Hip"] = CFrame.Angles(hip, 0, rad(sign * -1.5))
		t[side .. "Knee"] = CFrame.Angles(knee, 0, 0)
		t[side .. "Ankle"] = CFrame.Angles(-(hip + knee) * 0.75 - toeOff + lean, 0, 0)
	end
	leg("Right", 1)
	leg("Left", -1)

	-- upper body counter-rotates so the shoulders stay square (fully when
	-- holding a gun, so the weapon doesn't wave around)
	local counter = if busy then -twist else -twist * 1.6
	t.Waist = CFrame.Angles(rad(1.2) * breathe - (if run > 0 and not busy then rad(4) * run else 0), counter, leanRoll)
	t.Neck = CFrame.Angles(lean * 0.8 + (if zombie then -rad(14) else 0), -(twist + counter) * 0.6,
		if zombie then rad(10) * math.sin(time * 0.9) else 0)

	-- arms swing opposite the legs; running pumps with bent elbows
	if not busy then
		local function arm(side: string, sign: number)
			local fwd = -sign * s -- right arm forward with the left leg
			local shoulder, elbow, out
			if zombie then
				shoulder = rad(78 + 6 * math.sin(time * 2.1 + sign) + 18 * fwd * run)
				elbow = rad(12 + 8 * math.sin(time * 1.7 + sign))
				out = rad(sign * -6)
			elseif mega then
				shoulder = rad(-8 + 26 * fwd * move)
				elbow = rad(18)
				out = rad(sign * 16)
			else
				shoulder = rad(lerp(22, 58, run)) * fwd * move + rad(1.5) * breathe
				elbow = rad(lerp(10, 82, run)) * move + rad(14) * math.max(0, fwd) * move * (1 - run) + rad(4)
				out = rad(sign * (3 + 2 * run))
			end
			t[side .. "Shoulder"] = CFrame.Angles(shoulder, 0, out)
			t[side .. "Elbow"] = CFrame.Angles(elbow, 0, 0)
		end
		arm("Right", 1)
		arm("Left", -1)
	end

	-- in the air: knees tucked, arms out a little
	local a = rig.air
	if a > 0.01 then
		local function mix(key: string, goal: CFrame)
			t[key] = (t[key] or ID):Lerp(goal, a)
		end
		mix("RightHip", CFrame.Angles(rad(28), 0, 0))
		mix("RightKnee", CFrame.Angles(-rad(40), 0, 0))
		mix("LeftHip", CFrame.Angles(rad(8), 0, 0))
		mix("LeftKnee", CFrame.Angles(-rad(20), 0, 0))
		if not busy then
			mix("RightShoulder", CFrame.Angles(rad(15), 0, rad(22)))
			mix("LeftShoulder", CFrame.Angles(rad(15), 0, -rad(22)))
		end
	end

	-- Zombie attacks: the server stamps the start time (server clock) in an
	-- attribute; everyone plays the same pose from it.
	if zombie or mega then
		local now = workspace:GetServerTimeNow()
		local function since(name: string): number
			local at = rig.character:GetAttribute(name) :: number?
			return if at then now - at else math.huge
		end
		local function ease(x: number): number
			x = math.clamp(x, 0, 1)
			return x * x * (3 - 2 * x)
		end
		-- one-armed swipe: raise (0.2s), slash down and across (0.12s), recover
		local sw = since("AttackAt")
		if sw < 0.7 then
			local side = if (rig.character:GetAttribute("AttackSide") :: number? or 1) > 0 then "Right" else "Left"
			local sign = if side == "Right" then 1 else -1
			local up = ease(sw / 0.2)
			local down = ease((sw - 0.2) / 0.12)
			local back = ease((sw - 0.4) / 0.3)
			local shoulder = lerp(lerp(rad(80), rad(165), up), rad(35), down)
			local across = lerp(0, rad(-sign * 35), down)
			local w = 1 - back
			t[side .. "Shoulder"] = (t[side .. "Shoulder"] or ID):Lerp(CFrame.Angles(shoulder, across, rad(sign * -10)), w)
			t[side .. "Elbow"] = (t[side .. "Elbow"] or ID):Lerp(CFrame.Angles(lerp(rad(50), rad(5), down), 0, 0), w)
			t.Waist = (t.Waist or ID) * CFrame.Angles(0, lerp(rad(sign * 18), rad(-sign * 22), down) * w, 0)
		end
		-- mega: rock throw. Dig in and lift overhead (1.0s), hurl, follow through.
		local th = since("ThrowAt")
		if th < 1.6 then
			local lift = ease(th / 1.0)
			local hurl = ease((th - 1.0) / 0.15)
			local back = ease((th - 1.25) / 0.35)
			local w = 1 - back
			local arms = lerp(lerp(rad(-10), rad(200), lift), rad(60), hurl)
			for _, side in { "Right", "Left" } do
				local sign = if side == "Right" then 1 else -1
				t[side .. "Shoulder"] = (t[side .. "Shoulder"] or ID):Lerp(CFrame.Angles(arms, 0, rad(sign * 12)), w)
				t[side .. "Elbow"] = (t[side .. "Elbow"] or ID):Lerp(CFrame.Angles(lerp(rad(70), rad(10), hurl), 0, 0), w)
			end
			t.Waist = (t.Waist or ID):Lerp(CFrame.Angles(lerp(lerp(rad(-20), rad(18), lift), rad(-35), hurl), 0, 0), w)
		end
		-- mega: two-handed ground slam
		local sl = since("SlamAt")
		if sl < 1.1 then
			local lift = ease(sl / 0.45)
			local smash = ease((sl - 0.45) / 0.12)
			local back = ease((sl - 0.75) / 0.35)
			local w = 1 - back
			local arms = lerp(lerp(rad(-8), rad(190), lift), rad(40), smash)
			for _, side in { "Right", "Left" } do
				local sign = if side == "Right" then 1 else -1
				t[side .. "Shoulder"] = (t[side .. "Shoulder"] or ID):Lerp(CFrame.Angles(arms, 0, rad(sign * 8)), w)
				t[side .. "Elbow"] = (t[side .. "Elbow"] or ID):Lerp(CFrame.Angles(rad(15), 0, 0), w)
			end
			t.Waist = (t.Waist or ID):Lerp(CFrame.Angles(lerp(rad(12), rad(-40), smash), 0, 0), w)
			t.Root = (t.Root or ID) * CFrame.new(0, -0.6 * smash * w, 0)
		end
	end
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
	elseif not rig.joints.R6Root then
		standing(rig, t, speed, leanRoll, busy)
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
	return {
		character = character,
		hrp = hrp,
		humanoid = character:FindFirstChildOfClass("Humanoid"),
		joints = joints,
		current = {},
		phase = 0,
		active = false,
		t = 0,
		air = 0,
		speed = 0,
	}
end

local CULL = 260 -- studs: characters further away aren't animated

local function step(dt: number)
	local cam = workspace.CurrentCamera
	local camPos = if cam then cam.CFrame.Position else Vector3.zero
	for character, rig in rigs do
		if not character.Parent then
			rigs[character] = nil
			continue
		end
		if (rig.hrp.Position - camPos).Magnitude > CULL then
			continue
		end
		local stance = (character:GetAttribute("Stance") :: string?) or "Stand"
		local lean = (character:GetAttribute("Lean") :: number?) or 0
		local vel = rig.hrp.AssemblyLinearVelocity
		local flat = Vector3.new(vel.X, 0, vel.Z)
		rig.speed += (flat.Magnitude - rig.speed) * (1 - math.exp(-dt * 10))
		local speed = rig.speed
		rig.t += dt
		local humanoid = rig.humanoid
		local dead = humanoid ~= nil and humanoid.Health <= 0
		local inAir = humanoid ~= nil and humanoid.FloorMaterial == Enum.Material.Air
		rig.air += ((if inAir then 1 else 0) - rig.air) * (1 - math.exp(-dt * 8))
		if stance == "Stand" then
			-- radians per stud travelled: longer strides when running; walking
			-- backwards plays the cycle in reverse
			local look = rig.hrp.CFrame.LookVector
			local dir = if flat:Dot(Vector3.new(look.X, 0, look.Z)) < -0.3 * flat.Magnitude then -1 else 1
			local run = math.clamp((speed - M.WalkSpeed) / (M.SprintSpeed - M.WalkSpeed), 0, 1)
			rig.phase += dt * speed * (0.62 - 0.14 * run) * dir * (if inAir then 0.2 else 1)
		else
			rig.phase += dt * speed * (if stance == "Prone" then 2.2 else 1.1)
		end
		local k = 1 - math.exp(-dt * (if stance == "Stand" then 22 else 12))

		local wants = not dead and (stance ~= "Stand" or lean ~= 0 or not rig.joints.R6Root)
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

-- Animate any rig (zombies, mega zombies) with this system.
function CharacterPoser.add(model: Model)
	if rigs[model] then
		return
	end
	local rig = makeRig(model)
	if rig then
		rig.phase = math.random() * math.pi * 2
		rigs[model] = rig
	end
end

function CharacterPoser.start()
	for _, p in Players:GetPlayers() do
		watch(p)
	end
	Players.PlayerAdded:Connect(watch)
	-- zombies (tagged by the server)
	local function zombie(inst: Instance)
		if inst:IsA("Model") then
			task.spawn(function()
				if inst:WaitForChild("HumanoidRootPart", 10) then
					CharacterPoser.add(inst)
				end
			end)
		end
	end
	for _, z in CollectionService:GetTagged("Zombie") do
		zombie(z)
	end
	CollectionService:GetInstanceAddedSignal("Zombie"):Connect(zombie)
	-- Stepped runs after the Animator, so these override walk/idle animations.
	RunService.Stepped:Connect(function(_, dt)
		step(dt)
		if REAL_LEGS then
			updateReal()
		end
	end)
end

return CharacterPoser
