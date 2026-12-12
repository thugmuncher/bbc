--!strict
-- Client entry point.

local StarterGui = game:GetService("StarterGui")

-- Our own HUD replaces Roblox's health bar and tool backpack.
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Health, false)
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
end)

local Controllers = script.Parent:WaitForChild("Controllers")

require(Controllers.HUD).start()
require(Controllers.Effects).start()
require(Controllers.Movement).start()
require(Controllers.Stance).start()
require(Controllers.CharacterPoser).start()
require(Controllers.UseAnimations).start()
require(Controllers.DeathScreen).start()
require(Controllers.InventoryUI).start()
require(Controllers.WeaponController).start()
require(Controllers.ThirdPersonWeapons).start()
require(Controllers.AttachmentUI).start()
require(Controllers.TacticalLights).start()
require(Controllers.NightVision).start()
require(Controllers.Hotbar).start()
