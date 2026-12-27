--!strict
-- Lightweight Client Audio Service respecting BGM / SFX volumes from PlayerSettings.
-- Sound IDs default to "" until pixel chiptune/SFX assets are uploaded.

local SoundService = game:GetService("SoundService")

export type SfxName = "click" | "confirm" | "unlock" | "error" | "start_run"

local SFX_IDS: { [SfxName]: string } = {
	click = "",
	confirm = "",
	unlock = "",
	error = "",
	start_run = "",
}

local AudioService = {
	_bgmVolume = 0.7,
	_sfxVolume = 0.8,
	_bgmSound = nil :: Sound?,
}

function AudioService.setVolumes(bgmVolume: number, sfxVolume: number)
	AudioService._bgmVolume = math.clamp(bgmVolume, 0, 1)
	AudioService._sfxVolume = math.clamp(sfxVolume, 0, 1)
	if AudioService._bgmSound then
		AudioService._bgmSound.Volume = AudioService._bgmVolume
	end
end

function AudioService.playSfx(name: SfxName)
	local id = SFX_IDS[name]
	if not id or id == "" or AudioService._sfxVolume <= 0 then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = id
	sound.Volume = AudioService._sfxVolume
	sound.Parent = SoundService
	sound.Ended:Once(function()
		sound:Destroy()
	end)
	sound:Play()
end

return AudioService
