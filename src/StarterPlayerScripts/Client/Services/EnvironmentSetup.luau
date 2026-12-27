--!strict
-- Configures the Roblox Client for a 100% 2D Landscape GUI game.
-- Disables default CoreGui, locks Landscape orientation, parks Camera, and creates the 5 ScreenGui layers.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local StarterGui = game:GetService("StarterGui")
local Workspace = game:GetService("Workspace")

local Theme = require(ReplicatedStorage.Shared.Config.Theme)

export type GuiLayers = {
	StageLayer: ScreenGui,
	ScreenUILayer: ScreenGui,
	ModalLayer: ScreenGui,
	OverlayLayer: ScreenGui,
	TransitionLayer: ScreenGui,
}

local EnvironmentSetup = {}

local function disableCoreGui()
	for _ = 1, 10 do
		local ok = pcall(function()
			StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.All, false)
		end)
		if ok then
			break
		end
		task.wait(0.1)
	end
end

local function lockCameraToVoid()
	local camera = Workspace.CurrentCamera
	if camera then
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = CFrame.new(0, 10000, 0)
	end
end

local function createLayer(playerGui: PlayerGui, name: string, displayOrder: number): ScreenGui
	local existing = playerGui:FindFirstChild(name)
	if existing and existing:IsA("ScreenGui") then
		existing:Destroy()
	end

	local gui = Instance.new("ScreenGui")
	gui.Name = name
	gui.DisplayOrder = displayOrder
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui
	return gui
end

function EnvironmentSetup.init(): GuiLayers
	local localPlayer = Players.LocalPlayer
	local playerGui = localPlayer:WaitForChild("PlayerGui") :: PlayerGui

	-- Force Landscape-only on mobile devices per Design Contract
	playerGui.ScreenOrientation = Enum.ScreenOrientation.LandscapeSensor

	task.spawn(disableCoreGui)
	lockCameraToVoid()

	local layers: GuiLayers = {
		StageLayer = createLayer(playerGui, "StageLayer", Theme.DisplayOrder.StageLayer),
		ScreenUILayer = createLayer(playerGui, "ScreenUILayer", Theme.DisplayOrder.ScreenUILayer),
		ModalLayer = createLayer(playerGui, "ModalLayer", Theme.DisplayOrder.ModalLayer),
		OverlayLayer = createLayer(playerGui, "OverlayLayer", Theme.DisplayOrder.OverlayLayer),
		TransitionLayer = createLayer(playerGui, "TransitionLayer", Theme.DisplayOrder.TransitionLayer),
	}

	return layers
end

return EnvironmentSetup
