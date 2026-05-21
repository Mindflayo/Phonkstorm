local addonName = ...
local addon = Phonkstorm

local frame = CreateFrame("Frame")
local buffName
local pollElapsed = 0
local POLL_INTERVAL = 0.25
-- Do not stop for this long after cast (buff often lands after SUCCEEDED).
local INITIAL_GRACE_SECONDS = 2.5
-- Require buff to be gone this long before stopping (avoids aura flicker).
local BUFF_GONE_DEBOUNCE_SECONDS = 0.4
local spellName

local function Print(msg)
	DEFAULT_CHAT_FRAME:AddMessage("|cff9966ffPhonkstorm:|r " .. tostring(msg))
end

local function IsConfigured()
	return addon.SPELL_ID and addon.SPELL_ID > 0
		and addon.BUFF_ID and addon.BUFF_ID > 0
		and addon.SOUNDS and #addon.SOUNDS > 0
end

local function CacheSpellAndBuffNames()
	spellName = GetSpellInfo(addon.SPELL_ID)
	buffName = GetSpellInfo(addon.BUFF_ID)
end

local function CastMatches(unit, castName, castLineId, castSpellId)
	if unit ~= "player" then
		return false
	end
	local id = castSpellId or castLineId
	if id and id == addon.SPELL_ID then
		return true
	end
	if castName and spellName and castName == spellName then
		return true
	end
	return false
end

function addon:PlayerHasBuff()
	if not buffName then
		return false
	end
	local i = 1
	while true do
		local name = UnitBuff("player", i)
		if not name then
			return false
		end
		if name == buffName then
			return true
		end
		i = i + 1
	end
end

function addon:BeginSession()
	self.buffSeen = false
	self.buffGoneSince = nil
	self.sessionStart = GetTime()
end

function addon:PlayRandom()
	if not IsConfigured() then
		return
	end
	local file = addon.SOUNDS[math.random(#addon.SOUNDS)]
	local path = addon.SOUND_FOLDER .. file
	self:BeginSession()
	self.isPlaying = true
	StopMusic()
	local played = PlayMusic(path)
	if not played then
		PlaySoundFile(path, "Music")
	end
end

function addon:StopPlayback()
	if not self.isPlaying then
		return
	end
	StopMusic()
	self.isPlaying = false
	self.buffSeen = false
	self.buffGoneSince = nil
	self.sessionStart = nil
end

function addon:OnSpellcastSucceeded(unit, castName, castRank, castLineId, castSpellId)
	if not CastMatches(unit, castName, castLineId, castSpellId) then
		return
	end
	self:PlayRandom()
end

function addon:CheckBuffSession()
	if not self.isPlaying then
		return
	end
	local elapsed = GetTime() - (self.sessionStart or GetTime())
	if self:PlayerHasBuff() then
		self.buffSeen = true
		self.buffGoneSince = nil
		return
	end
	-- Buff not on player: never stop during initial grace (wait for buff to apply).
	if elapsed < INITIAL_GRACE_SECONDS then
		return
	end
	-- Keep playing until we have seen the buff at least once.
	if not self.buffSeen then
		return
	end
	local now = GetTime()
	if not self.buffGoneSince then
		self.buffGoneSince = now
		return
	end
	if now - self.buffGoneSince >= BUFF_GONE_DEBOUNCE_SECONDS then
		self:StopPlayback()
	end
end

function addon:OnAuraChanged(unit)
	if unit ~= "player" or not self.isPlaying then
		return
	end
	self:CheckBuffSession()
end

function addon:OnUpdate(elapsed)
	if not self.isPlaying then
		return
	end
	pollElapsed = pollElapsed + elapsed
	if pollElapsed < POLL_INTERVAL then
		return
	end
	pollElapsed = 0
	self:CheckBuffSession()
end

frame:SetScript("OnEvent", function(self, event, ...)
	if event == "PLAYER_LOGIN" then
		addon.isPlaying = false
		CacheSpellAndBuffNames()
		if not IsConfigured() then
			Print("Set SPELL_ID, BUFF_ID, and SOUNDS in Config.lua, then /reload.")
		elseif not buffName then
			Print("BUFF_ID " .. tostring(addon.BUFF_ID) .. " is invalid.")
		else
			Print("Loaded. Cast: " .. (spellName or addon.SPELL_ID) .. " | Stop when buff ends: " .. (buffName or addon.BUFF_ID))
		end
	elseif event == "PLAYER_ENTERING_WORLD" then
		addon:StopPlayback()
		CacheSpellAndBuffNames()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		addon:OnSpellcastSucceeded(...)
	elseif event == "UNIT_AURA" then
		addon:OnAuraChanged(...)
	end
end)

frame:SetScript("OnUpdate", function(self, elapsed)
	addon:OnUpdate(elapsed)
end)

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
frame:RegisterEvent("UNIT_AURA")

SLASH_PHONKSTORM1 = "/phonkstorm"
SLASH_PHONKSTORM2 = "/ps"
SlashCmdList["PHONKSTORM"] = function(msg)
	msg = string.lower(strtrim(msg or ""))
	if msg == "stop" then
		addon:StopPlayback()
		Print("Playback stopped.")
	elseif msg == "test" then
		if not IsConfigured() then
			Print("Configure Config.lua first.")
		else
			addon:PlayRandom()
			Print("Playing random track (use /phonkstorm stop to cancel).")
		end
	elseif msg == "status" then
		Print("Playing: " .. (addon.isPlaying and "yes" or "no"))
		Print("Buff present: " .. (addon:PlayerHasBuff() and "yes" or "no"))
		Print("Buff seen this session: " .. (addon.buffSeen and "yes" or "no"))
		if addon.isPlaying and addon.sessionStart then
			Print("Session: " .. string.format("%.1fs", GetTime() - addon.sessionStart))
		end
		Print("Sounds: " .. tostring(#addon.SOUNDS))
	else
		Print("Commands: /phonkstorm test | stop | status")
	end
end
