--!strict
-- Server Entry Point (Script in ServerScriptService/Server/Main).
-- Turns off 3D characters (contract 3.1), loads and saves profiles, and answers the client's requests.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Services = script.Parent.Services
local GameServer = require(Services.GameServer)
local ProfileService = require(Services.ProfileService)

Players.CharacterAutoLoads = false

ProfileService.onLockLost = function(player: Player)
	player:Kick("เกมนี้เปิดอยู่ที่อื่นแล้ว / This game is already open somewhere else")
end

local function onPlayerRemoving(player: Player)
	GameServer.forget(player)
	ProfileService.release(player)
end

Players.PlayerAdded:Connect(ProfileService.load)
Players.PlayerRemoving:Connect(onPlayerRemoving)
for _, player in ipairs(Players:GetPlayers()) do
	task.spawn(ProfileService.load, player)
end

local remotes = Instance.new("Folder")
remotes.Name = "Remotes"
local request = Instance.new("RemoteFunction")
request.Name = "GameRequest"
request.OnServerInvoke = GameServer.handle
request.Parent = remotes
remotes.Parent = ReplicatedStorage

game:BindToClose(ProfileService.releaseAll)

while true do
	task.wait(1)
	ProfileService.update()
end
