-- Letak sebagai Script dalam ServerScriptService (GAME SENDIRI, guna Roblox Studio)
-- Perlu ada:
--   ServerStorage.Knife (Tool), ServerStorage.Gun (Tool)
--   ServerStorage.Maps.<NamaMap> (Model, ada Part bernama "Spawn"), contoh: Milbase
--   Trap: Part yang diberi Tag "Trap"
-- Command: /murd me | /sheriff me | /map Milbase | /autogun on | /antitrap on

local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local TextChatService = game:GetService("TextChatService")
local CollectionService = game:GetService("CollectionService")

local ADMINS = { [game.CreatorId] = true } -- tambah UserId lain: [123456] = true
-- Kalau game milik Group, letak UserId anda di atas.

local function alive(plr)
	local char = plr.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	return hum ~= nil and hum.Health > 0
end

local function findTool(plr, name)
	local bp = plr:FindFirstChildOfClass("Backpack")
	return (plr.Character and plr.Character:FindFirstChild(name)) or (bp and bp:FindFirstChild(name))
end

local function removeTool(plr, name)
	local tool = findTool(plr, name)
	if tool then tool:Destroy() end
end

local function giveTool(plr, name)
	local template = ServerStorage:FindFirstChild(name)
	local bp = plr:FindFirstChildOfClass("Backpack")
	if not (template and bp) or findTool(plr, name) then return end
	local tool = template:Clone()
	tool.CanBeDropped = false
	tool.Parent = bp
end

local function setRole(plr, toolName)
	for _, other in Players:GetPlayers() do
		removeTool(other, toolName) -- satu role, satu orang
	end
	removeTool(plr, toolName == "Knife" and "Gun" or "Knife")
	if toolName == "Gun" then
		local drop = workspace:FindFirstChild("GunDrop")
		if drop then drop:Destroy() end
	end
	giveTool(plr, toolName)
end

---------------- GUN DROP + AUTO GRAB ----------------
local function canTakeGun(plr)
	return alive(plr) and not findTool(plr, "Knife")
end

local function dropGun(cf, victim)
	for _, plr in Players:GetPlayers() do
		if plr ~= victim and plr:GetAttribute("AutoGun") and canTakeGun(plr) then
			giveTool(plr, "Gun")
			return
		end
	end

	local drop = Instance.new("Part")
	drop.Name, drop.Size, drop.CFrame = "GunDrop", Vector3.new(2, 1, 2), cf
	drop.Color, drop.Material = Color3.fromRGB(0, 120, 255), Enum.Material.Neon
	drop.Anchored, drop.CanCollide = true, false
	drop.Parent = workspace

	local taken = false
	drop.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if taken or not plr or not canTakeGun(plr) then return end
		taken = true
		giveTool(plr, "Gun")
		drop:Destroy()
	end)
end

---------------- MAP ----------------
local function loadMap(name)
	local maps = ServerStorage:FindFirstChild("Maps")
	if not maps then return end
	for _, map in maps:GetChildren() do
		if map.Name:lower() == name:lower() then
			for _, objName in { "CurrentMap", "GunDrop" } do
				local old = workspace:FindFirstChild(objName)
				if old then old:Destroy() end
			end
			local clone = map:Clone()
			clone.Name = "CurrentMap"
			clone.Parent = workspace

			local spawns = {}
			for _, obj in clone:GetDescendants() do
				if obj:IsA("BasePart") and obj.Name == "Spawn" then table.insert(spawns, obj) end
			end
			if #spawns == 0 then return end
			for _, plr in Players:GetPlayers() do
				if alive(plr) then
					plr.Character:PivotTo(spawns[math.random(#spawns)].CFrame + Vector3.new(0, 4, 0))
				end
			end
			return
		end
	end
	warn("Map tak jumpa: " .. name)
end

---------------- TRAP ----------------
local function setupTrap(trap)
	trap.Touched:Connect(function(hit)
		local plr = Players:GetPlayerFromCharacter(hit.Parent)
		if not plr or plr:GetAttribute("AntiTrap") or plr:GetAttribute("Trapped") then return end
		local hum = hit.Parent:FindFirstChildOfClass("Humanoid")
		if not hum or findTool(plr, "Knife") then return end
		local speed = hum.WalkSpeed
		plr:SetAttribute("Trapped", true)
		hum.WalkSpeed = 0
		task.delay(3, function()
			hum.WalkSpeed = speed
			plr:SetAttribute("Trapped", nil)
		end)
	end)
end
CollectionService:GetInstanceAddedSignal("Trap"):Connect(setupTrap)
for _, trap in CollectionService:GetTagged("Trap") do setupTrap(trap) end

---------------- COMMANDS (admin sahaja) ----------------
local function command(alias, run)
	local cmd = Instance.new("TextChatCommand")
	cmd.Name = "Cmd_" .. alias
	cmd.PrimaryAlias = "/" .. alias
	cmd.Triggered:Connect(function(source, message)
		local plr = Players:GetPlayerByUserId(source.UserId)
		if not plr or not ADMINS[plr.UserId] then return end
		run(plr, (message:match("^%S+%s+(.-)%s*$") or "me"))
	end)
	cmd.Parent = TextChatService
end

local function target(plr, arg)
	if arg:lower() == "me" then return plr end
	for _, p in Players:GetPlayers() do
		if p.Name:lower():sub(1, #arg) == arg:lower() then return p end
	end
	return nil
end

command("murd", function(plr, arg)
	local t = target(plr, arg)
	if t then setRole(t, "Knife") end
end)
command("sheriff", function(plr, arg)
	local t = target(plr, arg)
	if t then setRole(t, "Gun") end
end)
command("map", function(_, arg) loadMap(arg) end)
command("autogun", function(plr, arg) plr:SetAttribute("AutoGun", arg:lower() ~= "off") end)
command("antitrap", function(plr, arg) plr:SetAttribute("AntiTrap", arg:lower() ~= "off") end)

---------------- PLAYER ----------------
local function onPlayer(plr)
	local function onCharacter(char)
		plr:SetAttribute("Trapped", nil)
		local hum = char:WaitForChild("Humanoid")
		hum.Died:Connect(function()
			local root = char:FindFirstChild("HumanoidRootPart")
			if root and findTool(plr, "Gun") then
				removeTool(plr, "Gun")
				dropGun(CFrame.new(root.Position - Vector3.new(0, 2, 0)), plr)
			end
		end)
	end
	plr.CharacterAdded:Connect(onCharacter)
	if plr.Character then task.spawn(onCharacter, plr.Character) end
end
Players.PlayerAdded:Connect(onPlayer)
for _, p in Players:GetPlayers() do task.spawn(onPlayer, p) end
