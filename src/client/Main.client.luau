--!strict
-- Client entry point.

local Controllers = script.Parent:WaitForChild("Controllers")

require(Controllers.HUD).start()
require(Controllers.Effects).start()
require(Controllers.Movement).start()
require(Controllers.UseAnimations).start()
require(Controllers.InventoryUI).start()
