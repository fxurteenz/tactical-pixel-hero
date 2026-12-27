--!strict
-- Server Entry Point (Script in ServerScriptService/Server/Main).
-- Enforces Architecture Contract §3.1: Disable 3D Roblox character spawning for 100% 2D GUI game.

local Players = game:GetService("Players")

Players.CharacterAutoLoads = false
