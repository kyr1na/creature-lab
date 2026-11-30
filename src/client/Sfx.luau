-- Sfx: plays the sounds listed in Config.Sounds on this client only.
-- Sfx.play("Hit", 1.2) plays the Hit sound slightly higher pitched.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local SoundService = game:GetService("SoundService")
local Debris = game:GetService("Debris")

local Config = require(ReplicatedStorage:WaitForChild("Shared"):WaitForChild("Config"))

local Sfx = {}

function Sfx.play(name: string, pitch: number?, volumeScale: number?)
	local def = Config.Sounds[name]
	if not def then
		return
	end
	local sound = Instance.new("Sound")
	sound.SoundId = def.id
	sound.Volume = def.volume * (volumeScale or 1)
	sound.PlaybackSpeed = pitch or 1
	sound.Parent = SoundService
	sound:Play()
	Debris:AddItem(sound, 6)
end

return Sfx
