--!strict
-- Thrown grenades. The server throws a real physics grenade from your head
-- along your aim, it bounces around, and goes off after the fuse: damage
-- falls off with distance and is blocked by walls; armour helps a little.
-- The bang is heard by zombies a long way off.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Debris = game:GetService("Debris")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local Config = require(Shared.Config)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local SurvivalService = require(Services.SurvivalService)
local Armor = require(Services.Armor)
local ZombieService = require(Services.ZombieService)

local G = Config.Grenade
local Explosives = {}

local lastThrow: { [Player]: number } = {}

local params = RaycastParams.new()
params.FilterType = Enum.RaycastFilterType.Exclude

local function makeGrenade(): BasePart
	local body = Instance.new("Part")
	body.Name = "Grenade"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(0.55, 0.55, 0.55)
	body.Color = Color3.fromRGB(78, 86, 58)
	body.Material = Enum.Material.Metal
	body.CustomPhysicalProperties = PhysicalProperties.new(2.5, 0.6, 0.25, 1, 1)
	body.CanQuery = false
	local spoon = Instance.new("Part")
	spoon.Size = Vector3.new(0.12, 0.45, 0.1)
	spoon.Color = Color3.fromRGB(60, 62, 58)
	spoon.Material = Enum.Material.Metal
	spoon.CanCollide = false
	spoon.CanQuery = false
	spoon.Massless = true
	spoon.CFrame = body.CFrame * CFrame.new(0.22, 0.15, 0)
	local w = Instance.new("WeldConstraint")
	w.Part0 = body
	w.Part1 = spoon
	w.Parent = spoon
	spoon.Parent = body
	return body
end

local function explode(pos: Vector3, thrower: Player?)
	local boom = Instance.new("Explosion")
	boom.Position = pos
	boom.BlastRadius = G.Radius * 0.5
	boom.BlastPressure = 0 -- visual only; damage is ours
	boom.DestroyJointRadiusPercent = 0
	boom.Parent = workspace

	local ignore: { Instance } = {}
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	local zf = workspace:FindFirstChild("Zombies")
	if zf then
		table.insert(ignore, zf)
	end
	local gi = workspace:FindFirstChild("GroundItems")
	if gi then
		table.insert(ignore, gi)
	end
	params.FilterDescendantsInstances = ignore
	local origin = pos + Vector3.new(0, 0.6, 0)

	local function amountAt(target: Vector3): number
		local d = (target - pos).Magnitude
		if d >= G.Radius then
			return 0
		end
		local hit = workspace:Raycast(origin, target - origin, params)
		if hit and hit.Instance.CanCollide and hit.Instance.Transparency < 0.8 then
			return 0 -- behind cover
		end
		return G.Damage * (1 - d / G.Radius) ^ 1.3
	end

	for _, p in Players:GetPlayers() do
		local c = p.Character
		local hrp = c and c:FindFirstChild("HumanoidRootPart") :: BasePart?
		local hum = c and c:FindFirstChildOfClass("Humanoid")
		if hrp and hum and hum.Health > 0 then
			local dmg = amountAt(hrp.Position)
			if dmg > 0 then
				dmg = Armor.apply(p, "Body", dmg, "Explosion")
				SurvivalService.damage(p, dmg, "Explosion")
				Remotes.WeaponEvent:FireClient(p, { kind = "Damaged", from = pos })
			end
		end
	end
	if zf then
		for _, model in zf:GetChildren() do
			if model:IsA("Model") then
				local hrp = model:FindFirstChild("HumanoidRootPart") :: BasePart?
				local hum = model:FindFirstChildOfClass("Humanoid")
				if hrp and hum and hum.Health > 0 then
					local dmg = amountAt(hrp.Position)
					if dmg > 0 then
						hum:TakeDamage(dmg * (if model:GetAttribute("Gait") == "Mega" then 2.5 else 1))
						if thrower then
							ZombieService.aggro(model, thrower)
						end
					end
				end
			end
		end
	end
	-- everyone nearby feels it; zombies far away hear it
	for _, p in Players:GetPlayers() do
		local hrp = p.Character and p.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		if hrp then
			local d = (hrp.Position - pos).Magnitude
			if d < G.Radius * 3 then
				Remotes.WeaponEvent:FireClient(p, { kind = "Shake", amount = 1.2 * (1 - d / (G.Radius * 3)) })
			end
		end
	end
	ZombieService.noise(pos, G.NoiseRange, thrower)
end

-- Throw a grenade from this player's head along `dir`. Returns false if they
-- can't right now (the caller consumes the item only on true).
function Explosives.throw(player: Player, dir: Vector3): boolean
	local now = os.clock()
	if lastThrow[player] and now - lastThrow[player] < G.Cooldown then
		return false
	end
	local head = player.Character and player.Character:FindFirstChild("Head") :: BasePart?
	if not head then
		return false
	end
	lastThrow[player] = now
	dir = dir.Unit
	local g = makeGrenade()
	g.CFrame = CFrame.new(head.Position + dir * 1.6 + Vector3.new(0, 0.2, 0))
	g.AssemblyLinearVelocity = dir * G.ThrowSpeed + Vector3.new(0, 12, 0)
	g.AssemblyAngularVelocity = Vector3.new(math.random() * 10, math.random() * 10, 0)
	g.Parent = workspace
	pcall(function()
		g:SetNetworkOwner(nil)
	end)
	task.delay(G.Fuse, function()
		local at = g.Position
		g:Destroy()
		explode(at, if player.Parent then player else nil)
	end)
	Debris:AddItem(g, G.Fuse + 1)
	return true
end

Players.PlayerRemoving:Connect(function(p)
	lastThrow[p] = nil
end)

return Explosives
