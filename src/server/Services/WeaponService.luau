--!strict
-- Server side of guns and melee. The client simulates bullets (so hits feel
-- instant) and reports them; the server owns ammo, fire rate, reloads and
-- damage, and sanity-checks every reported hit.
--
-- Character attributes (read by every client to show the gun in your hands):
--   Weapon     = "Primary" | "Secondary" | nil
--   WeaponId   = item id
--   WeaponKit  = "Optic=ACOG;Grip=VerticalGrip;Muzzle=;Mag=1"
--   Aiming     = bool

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Shared = ReplicatedStorage:WaitForChild("Shared")
local WeaponDefs = require(Shared.WeaponDefs)
local InventoryGrid = require(Shared.InventoryGrid)
local Remotes = require(Shared.Remotes)

local Services = script.Parent
local PlayerData = require(Services.PlayerData)
local InventoryService = require(Services.InventoryService)
local SurvivalService = require(Services.SurvivalService)
local Armor = require(Services.Armor)

type Item = InventoryGrid.Item

local WeaponService = {}

-- Set by ZombieService: a gunshot made noise at `pos` heard up to `range`.
WeaponService.onNoise = nil :: ((pos: Vector3, range: number, player: Player) -> ())?
-- Set by ZombieService: a player hit a non-player character (zombie, dummy).
WeaponService.onHitNpc = nil :: ((model: Model, attacker: Player) -> ())?

type Shot = { t: number, origin: Vector3, dir: Vector3, pellets: number, hitsLeft: number, weaponId: string, gun: WeaponDefs.Gun }
type State = {
	slot: string?,
	uid: string?,
	readyAt: number, -- can't fire before the weapon is drawn / reloaded
	lastShot: number,
	reloading: boolean,
	reloadToken: number,
	shots: { [number]: Shot },
	nextShotId: number,
}

local states: { [Player]: State } = {}

local function state(player: Player): State
	local st = states[player]
	if not st then
		st = { readyAt = 0, lastShot = 0, reloading = false, reloadToken = 0, shots = {}, nextShotId = 0 }
		states[player] = st
	end
	return st
end

local function heldItem(player: Player): (Item?, any?)
	local data = PlayerData.get(player)
	local st = states[player]
	if not data or not st or not st.slot then
		return nil, nil
	end
	local item = data.equipment[st.slot]
	if not item or item.uid ~= st.uid then
		return nil, data
	end
	return item, data
end

local function kitOf(item: Item): { [string]: string? }
	local kit: { [string]: string? } = {}
	for _, slot in WeaponDefs.AttachSlots do
		local a = item.attachments and item.attachments[slot]
		kit[slot] = a and a.id or nil
	end
	return kit
end

local function kitString(item: Item): string
	local kit = kitOf(item)
	local hasMag = item.attachments ~= nil and item.attachments.Mag ~= nil
	return string.format("Optic=%s;Grip=%s;Muzzle=%s;Tactical=%s;Mag=%s", kit.Optic or "", kit.Grip or "",
		kit.Muzzle or "", kit.Tactical or "", if hasMag then "1" else "")
end

-- Laser / light modes the held gun's tactical attachment can do, in L-press order.
local function tacticalModes(item: Item?): { string }
	local a = item and item.attachments and item.attachments.Tactical
	local def = a and WeaponDefs.Attachments[a.id]
	if not def then
		return {}
	end
	if def.laser and def.light then
		return { "Light", "Laser", "Both" }
	elseif def.laser then
		return { "Laser" }
	elseif def.light then
		return { "Light" }
	end
	return {}
end

local function publish(player: Player)
	local character = player.Character
	if not character then
		return
	end
	local item = heldItem(player)
	local st = state(player)
	if item then
		character:SetAttribute("Weapon", st.slot)
		character:SetAttribute("WeaponId", item.id)
		character:SetAttribute("WeaponKit", kitString(item))
		local mode = character:GetAttribute("GunLight") :: string?
		if mode and not table.find(tacticalModes(item), mode) then
			character:SetAttribute("GunLight", nil)
		end
	else
		character:SetAttribute("GunLight", nil)
		character:SetAttribute("Weapon", nil)
		character:SetAttribute("WeaponId", nil)
		character:SetAttribute("WeaponKit", nil)
		character:SetAttribute("Aiming", nil)
	end
end

local function effectiveGun(item: Item): WeaponDefs.Gun?
	return WeaponDefs.effective(item.id, kitOf(item))
end

local function roundsIn(item: Item): number
	if item.attachments and item.attachments.Mag then
		return item.attachments.Mag.rounds or 0
	end
	return item.rounds or 0
end

---------------------------------------------------------------------------
-- Equip
---------------------------------------------------------------------------

function WeaponService.equip(player: Player, slot: string?)
	local st = state(player)
	local data = PlayerData.get(player)
	st.reloading = false
	st.reloadToken += 1
	if not data or not slot or (slot ~= "Primary" and slot ~= "Secondary") or st.slot == slot then
		st.slot, st.uid = nil, nil
		publish(player)
		return
	end
	local item = data.equipment[slot]
	local def = item and WeaponDefs.weapon(item.id)
	if not item or not def then
		st.slot, st.uid = nil, nil
		publish(player)
		return
	end
	st.slot, st.uid = slot, item.uid
	local draw = def.draw
	if def.kind == "Gun" then
		local g = effectiveGun(item)
		draw = g and g.draw or draw
	end
	st.readyAt = os.clock() + draw
	publish(player)
end

-- Called after any inventory change: holster if the held weapon moved.
function WeaponService.refresh(player: Player)
	local st = states[player]
	if not st or not st.slot then
		return
	end
	local item = heldItem(player)
	if not item then
		st.slot, st.uid = nil, nil
	end
	publish(player)
end

---------------------------------------------------------------------------
-- Damage
---------------------------------------------------------------------------

local HEAD = { Head = true }
local BODY = { UpperTorso = true, LowerTorso = true, Torso = true, HumanoidRootPart = true }

local function damageCharacter(attacker: Player, model: Model, partName: string, base: number, headMult: number, limbMult: number, kind: string): (boolean, boolean)
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	if not humanoid or humanoid.Health <= 0 then
		return false, false
	end
	local target = Players:GetPlayerFromCharacter(model)
	if target == attacker then
		return false, false
	end
	local area = if HEAD[partName] then "Head" elseif BODY[partName] then "Body" else "Limb"
	local dmg = base * (if area == "Head" then headMult elseif area == "Limb" then limbMult else 1)
	dmg = Armor.apply(target, area, dmg, kind)
	if target then
		SurvivalService.damage(target, dmg, kind)
		local hrp = attacker.Character and attacker.Character:FindFirstChild("HumanoidRootPart") :: BasePart?
		Remotes.WeaponEvent:FireClient(target, { kind = "Damaged", from = hrp and hrp.Position or nil })
	else
		humanoid:TakeDamage(dmg) -- logout bodies, NPCs
		if WeaponService.onHitNpc then
			WeaponService.onHitNpc(model, attacker)
		end
	end
	return true, humanoid.Health <= 0
end

---------------------------------------------------------------------------
-- Actions
---------------------------------------------------------------------------

local actions = {}

function actions.Equip(player: Player, req: any)
	WeaponService.equip(player, if typeof(req.slot) == "string" then req.slot else nil)
end

function actions.Aim(player: Player, req: any)
	local character = player.Character
	if character and heldItem(player) then
		character:SetAttribute("Aiming", req.on == true)
	end
end

-- Tactical: L cycles the gun's laser / light (off -> modes -> off).
function actions.Tactical(player: Player, _req: any)
	local character = player.Character
	local modes = tacticalModes((heldItem(player)))
	if not character or #modes == 0 then
		return
	end
	local cur = character:GetAttribute("GunLight") :: string?
	local i = if cur then table.find(modes, cur) else 0
	character:SetAttribute("GunLight", modes[(i or 0) + 1]) -- past the last = nil (off)
end

function actions.FireMode(player: Player, _req: any)
	local item = heldItem(player)
	local gun = item and WeaponDefs.Guns[item.id]
	if not item or not gun or #gun.modes < 2 then
		return
	end
	local i = table.find(gun.modes, item.mode or gun.modes[1]) or 1
	item.mode = gun.modes[i % #gun.modes + 1]
	InventoryService.sendState(player)
end

-- Fire { origin, dir, t } -> returns shot id to the client via ShotAck
function actions.Fire(player: Player, req: any)
	local item = heldItem(player)
	local st = state(player)
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not item or not head or typeof(req.origin) ~= "Vector3" or typeof(req.dir) ~= "Vector3" then
		return
	end
	local gun = effectiveGun(item)
	if not gun then
		return
	end
	local now = os.clock()
	local interval = 60 / gun.rpm
	if st.reloading and gun.internal and (item.rounds or 0) > 0 then
		-- shooting interrupts a shell-by-shell reload
		st.reloadToken += 1
		st.reloading = false
		Remotes.WeaponEvent:FireClient(player, { kind = "ReloadDone" })
	end
	if now < st.readyAt or now - st.lastShot < interval * 0.75 or st.reloading then
		return
	end
	if (req.origin - head.Position).Magnitude > 8 or req.dir.Magnitude < 0.5 then
		return
	end
	-- take a round
	if item.attachments and item.attachments.Mag then
		local mag = item.attachments.Mag
		if (mag.rounds or 0) <= 0 then
			return
		end
		mag.rounds = (mag.rounds :: number) - 1
	elseif gun.internal then
		if (item.rounds or 0) <= 0 then
			return
		end
		item.rounds = (item.rounds :: number) - 1
	else
		return -- magazine gun with no magazine
	end
	st.lastShot = now
	st.nextShotId += 1
	local id = st.nextShotId
	st.shots[id] = {
		t = now,
		origin = req.origin,
		dir = req.dir.Unit,
		pellets = gun.pellets,
		hitsLeft = gun.pellets,
		weaponId = item.id,
		gun = gun,
	}
	-- forget old shots
	for sid, shot in st.shots do
		if now - shot.t > 4 then
			st.shots[sid] = nil
		end
	end
	local kit = kitOf(item)
	local muzzle = kit.Muzzle and WeaponDefs.Attachments[kit.Muzzle]
	-- everyone else sees the tracer, flash and hears it (within sound range)
	for _, other in Players:GetPlayers() do
		if other ~= player then
			Remotes.WeaponEvent:FireClient(other, {
				kind = "Shot",
				shooter = character,
				origin = req.origin,
				dir = req.dir.Unit,
				speed = gun.speed,
				pellets = gun.pellets,
				spread = gun.spreadAds,
				suppressed = muzzle ~= nil and muzzle.hideFlash == true,
				soundRange = gun.soundRange,
				weaponId = item.id,
			})
		end
	end
	Remotes.WeaponEvent:FireClient(player, { kind = "ShotAck", clientId = req.clientId, shotId = id, rounds = roundsIn(item) })
	if WeaponService.onNoise then
		WeaponService.onNoise(req.origin, gun.soundRange, player)
	end
end

local hitParams = RaycastParams.new()
hitParams.FilterType = Enum.RaycastFilterType.Exclude

-- Hit { shotId, part, pos }
function actions.Hit(player: Player, req: any)
	local st = states[player]
	if not st or typeof(req.shotId) ~= "number" or typeof(req.part) ~= "Instance" or typeof(req.pos) ~= "Vector3" then
		return
	end
	local shot = st.shots[req.shotId]
	if not shot or shot.hitsLeft <= 0 then
		return
	end
	local part = req.part :: Instance
	if not part:IsA("BasePart") then
		return
	end
	local model = part:FindFirstAncestorOfClass("Model")
	while model and not model:FindFirstChildOfClass("Humanoid") and model.Parent ~= workspace do
		model = model:FindFirstAncestorOfClass("Model")
	end
	if not model or not model:FindFirstChildOfClass("Humanoid") then
		return
	end
	-- sanity checks: close to the part, within range, roughly along the shot
	local pos = req.pos :: Vector3
	if (pos - part.Position).Magnitude > part.Size.Magnitude / 2 + 4 then
		return
	end
	local toHit = pos - shot.origin
	local dist = toHit.Magnitude
	local gun = shot.gun
	if dist > gun.range + 10 then
		return
	end
	local t = dist / gun.speed
	local dropAngle = math.deg(math.atan2(0.5 * WeaponDefs.BulletGravity * t * t, math.max(dist, 1)))
	local angle = math.deg(math.acos(math.clamp(shot.dir:Dot(toHit.Unit), -1, 1)))
	if angle > math.max(gun.spreadHip, gun.spreadAds) + dropAngle + 4 then
		return
	end
	-- the world (not characters) must not block the path
	local ignore: { Instance } = { workspace:FindFirstChild("GroundItems") or model }
	for _, p in Players:GetPlayers() do
		if p.Character then
			table.insert(ignore, p.Character)
		end
	end
	table.insert(ignore, model)
	hitParams.FilterDescendantsInstances = ignore
	local blocked = workspace:Raycast(shot.origin, toHit * 0.97, hitParams)
	if blocked and blocked.Instance.CanCollide and blocked.Instance.Transparency < 0.9 then
		return
	end

	shot.hitsLeft -= 1
	local falloff = 1
	if dist > gun.falloffStart then
		local k = math.clamp((dist - gun.falloffStart) / math.max(gun.range - gun.falloffStart, 1), 0, 1)
		falloff = 1 - (1 - gun.falloffMin) * k
	end
	local hit, killed = damageCharacter(player, model, part.Name, gun.damage * falloff, gun.headMult, gun.limbMult, "Gun")
	if hit then
		Remotes.WeaponEvent:FireClient(player, { kind = "HitConfirm", head = part.Name == "Head", killed = killed })
	end
end

-- Melee { part } : the client says what it swung at; the server checks reach.
function actions.Melee(player: Player, req: any)
	local item = heldItem(player)
	local st = state(player)
	local def = item and WeaponDefs.Melee[item.id]
	local character = player.Character
	local head = character and character:FindFirstChild("Head") :: BasePart?
	if not item or not def or not head then
		return
	end
	local now = os.clock()
	if now < st.readyAt or now - st.lastShot < def.cooldown * 0.8 then
		return
	end
	st.lastShot = now
	if typeof(req.part) ~= "Instance" or not (req.part :: Instance):IsA("BasePart") then
		return -- a miss still uses the swing
	end
	local part = req.part :: BasePart
	if (part.Position - head.Position).Magnitude > def.range + 2.5 then
		return
	end
	local model = part:FindFirstAncestorOfClass("Model")
	if model and model:FindFirstChildOfClass("Humanoid") then
		local hit, killed = damageCharacter(player, model, part.Name, def.damage, def.headMult, 1, "Melee")
		if hit then
			Remotes.WeaponEvent:FireClient(player, { kind = "HitConfirm", head = part.Name == "Head", killed = killed })
		end
	end
end

-- Reload: magazine guns swap in your fullest compatible magazine; tube guns
-- load shells one at a time until full (firing interrupts).
function actions.Reload(player: Player, _req: any)
	local item, data = heldItem(player)
	local st = state(player)
	local gunDef = item and WeaponDefs.Guns[item.id]
	if not item or not data or not gunDef or st.reloading then
		return
	end
	local gun = effectiveGun(item) :: WeaponDefs.Gun
	st.reloadToken += 1
	local token = st.reloadToken

	if gunDef.internal then
		if (item.rounds or 0) >= gunDef.internal then
			return
		end
		st.reloading = true
		Remotes.WeaponEvent:FireClient(player, { kind = "Reload", duration = gun.reload, tube = true })
		task.spawn(function()
			while st.reloadToken == token and (item.rounds or 0) < gunDef.internal do
				task.wait(gun.reload)
				if st.reloadToken ~= token or heldItem(player) ~= item then
					break
				end
				-- take one shell from the inventory
				local took = false
				for _, cid in InventoryService.AUTO_ORDER do
					local list = InventoryService.getContainer(data, cid)
					if list then
						for _, it in list do
							if it.id == gunDef.ammo and it.amount > 0 then
								it.amount -= 1
								if it.amount <= 0 then
									InventoryService.removeFrom(data, it, cid, list)
								end
								took = true
								break
							end
						end
					end
					if took then
						break
					end
				end
				if not took then
					break
				end
				item.rounds = (item.rounds or 0) + 1
				Remotes.WeaponEvent:FireClient(player, { kind = "Rounds", rounds = item.rounds })
			end
			if st.reloadToken == token then
				st.reloading = false
				Remotes.WeaponEvent:FireClient(player, { kind = "ReloadDone" })
				InventoryService.sendState(player)
			end
		end)
		return
	end

	-- find the fullest magazine of the right type in the inventory
	local best: Item?, bestWhere: string?, bestList: { Item }? = nil, nil, nil
	for _, cid in InventoryService.AUTO_ORDER do
		local list = InventoryService.getContainer(data, cid)
		if list then
			for _, it in list do
				if it.id == gunDef.mag and (it.rounds or 0) > 0 and (not best or (it.rounds or 0) > (best.rounds or 0)) then
					best, bestWhere, bestList = it, cid, list
				end
			end
		end
	end
	local current = item.attachments and item.attachments.Mag
	if not best or (current and (current.rounds or 0) >= (best.rounds or 0)) then
		InventoryService.notify(player, "No loaded magazines")
		return
	end
	st.reloading = true
	Remotes.WeaponEvent:FireClient(player, { kind = "Reload", duration = gun.reload })
	task.delay(gun.reload, function()
		if st.reloadToken ~= token or heldItem(player) ~= item then
			st.reloading = false
			return
		end
		st.reloading = false
		-- the new magazine must still be where we found it
		if not bestList or not table.find(bestList, best :: Item) then
			return
		end
		InventoryService.removeFrom(data, best :: Item, bestWhere :: string, bestList)
		item.attachments = item.attachments or {}
		local old = (item.attachments :: any).Mag
		;(item.attachments :: any).Mag = best
		if old then
			InventoryService.giveOrDrop(player, data, old)
		end
		Remotes.WeaponEvent:FireClient(player, { kind = "ReloadDone", rounds = roundsIn(item) })
		InventoryService.sendState(player)
		publish(player)
	end)
end

-- Attach { weapon = "Primary", uid } puts an inventory attachment / magazine on the gun.
function actions.Attach(player: Player, req: any)
	local data = PlayerData.get(player)
	if not data or typeof(req.weapon) ~= "string" or typeof(req.uid) ~= "string" then
		return
	end
	local gunItem = data.equipment[req.weapon]
	local gunDef = gunItem and WeaponDefs.Guns[gunItem.id]
	local part, where, list = InventoryService.findItem(data, req.uid)
	if not gunItem or not gunDef or not part or not where or not list then
		return
	end
	local slot: string
	if WeaponDefs.Mags[part.id] then
		if gunDef.mag ~= part.id then
			return
		end
		slot = "Mag"
	elseif WeaponDefs.allows(gunItem.id, part.id) then
		slot = WeaponDefs.Attachments[part.id].slot
	else
		InventoryService.notify(player, "Doesn't fit this gun")
		return
	end
	InventoryService.removeFrom(data, part, where, list)
	gunItem.attachments = gunItem.attachments or {}
	local old = (gunItem.attachments :: any)[slot]
	;(gunItem.attachments :: any)[slot] = part
	if old then
		InventoryService.giveOrDrop(player, data, old)
	end
	InventoryService.sendState(player)
	publish(player)
	Remotes.WeaponEvent:FireClient(player, { kind = "Attached", slot = slot })
end

-- Detach { weapon, slot }
function actions.Detach(player: Player, req: any)
	local data = PlayerData.get(player)
	if not data or typeof(req.weapon) ~= "string" or typeof(req.slot) ~= "string" then
		return
	end
	local gunItem = data.equipment[req.weapon]
	local att = gunItem and gunItem.attachments and (gunItem.attachments :: any)[req.slot]
	if not gunItem or not att then
		return
	end
	(gunItem.attachments :: any)[req.slot] = nil
	InventoryService.giveOrDrop(player, data, att)
	InventoryService.sendState(player)
	publish(player)
end

---------------------------------------------------------------------------

local budget: { [Player]: { n: number, t: number } } = {}

function WeaponService.start()
	Remotes.WeaponAction.OnServerEvent:Connect(function(player, req)
		if typeof(req) ~= "table" or typeof(req.type) ~= "string" then
			return
		end
		local now = os.clock()
		local b = budget[player]
		if not b or now - b.t > 1 then
			budget[player] = { n = 0, t = now }
		end
		local cur = budget[player] :: { n: number, t: number }
		cur.n += 1
		if cur.n > 60 then
			return -- guns fire at most ~10/s, hits up to 8 pellets each
		end
		local humanoid = player.Character and player.Character:FindFirstChildOfClass("Humanoid")
		if not humanoid or humanoid.Health <= 0 then
			return
		end
		local fn = actions[req.type]
		if fn then
			fn(player, req)
		end
	end)
	Players.PlayerRemoving:Connect(function(player)
		states[player] = nil
		budget[player] = nil
	end)
	-- When the inventory changes, holster if the held weapon left its slot.
	InventoryService.onChanged(WeaponService.refresh)
end

-- New character: nothing in hand.
function WeaponService.reset(player: Player)
	local st = state(player)
	st.slot, st.uid, st.reloading = nil, nil, false
	st.reloadToken += 1
end

return WeaponService
