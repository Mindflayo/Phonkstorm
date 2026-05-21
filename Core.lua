local addon = Phonkstorm

local frame = CreateFrame("Frame")
local buffName
local spellName
local pollElapsed = 0
local POLL_INTERVAL = 0.25
local INITIAL_GRACE_SECONDS = 2.5
local BUFF_GONE_DEBOUNCE_SECONDS = 0.4

local function configured()
	return addon.SPELL_ID > 0 and addon.BUFF_ID > 0 and #addon.SOUNDS > 0
end

local function cacheNames()
	spellName = GetSpellInfo(addon.SPELL_ID)
	buffName = GetSpellInfo(addon.BUFF_ID)
end

local function castMatches(unit, castName, castLineId, castSpellId)
	if unit ~= "player" then
		return false
	end
	local id = castSpellId or castLineId
	if id and id == addon.SPELL_ID then
		return true
	end
	return castName and spellName and castName == spellName
end

function addon:hasBuff()
	if not buffName then
		return false
	end
	for i = 1, 40 do
		local name = UnitBuff("player", i)
		if not name then
			return false
		end
		if name == buffName then
			return true
		end
	end
	return false
end

function addon:play()
	if not configured() then
		return
	end
	local path = addon.SOUND_FOLDER .. addon.SOUNDS[math.random(#addon.SOUNDS)]
	self.isPlaying = true
	self.buffSeen = false
	self.buffGoneSince = nil
	self.sessionStart = GetTime()
	StopMusic()
	if not PlayMusic(path) then
		PlaySoundFile(path, "Music")
	end
end

function addon:stop()
	if not self.isPlaying then
		return
	end
	StopMusic()
	self.isPlaying = false
	self.buffSeen = false
	self.buffGoneSince = nil
	self.sessionStart = nil
end

function addon:checkBuff()
	if not self.isPlaying then
		return
	end
	local elapsed = GetTime() - (self.sessionStart or GetTime())
	if self:hasBuff() then
		self.buffSeen = true
		self.buffGoneSince = nil
		return
	end
	if elapsed < INITIAL_GRACE_SECONDS or not self.buffSeen then
		return
	end
	local now = GetTime()
	if not self.buffGoneSince then
		self.buffGoneSince = now
		return
	end
	if now - self.buffGoneSince >= BUFF_GONE_DEBOUNCE_SECONDS then
		self:stop()
	end
end

frame:SetScript("OnEvent", function(_, event, ...)
	if event == "PLAYER_LOGIN" then
		addon.isPlaying = false
		cacheNames()
	elseif event == "PLAYER_ENTERING_WORLD" then
		addon:stop()
		cacheNames()
	elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
		if castMatches(...) then
			addon:play()
		end
	elseif event == "UNIT_AURA" then
		local unit = ...
		if unit == "player" and addon.isPlaying then
			addon:checkBuff()
		end
	end
end)

frame:SetScript("OnUpdate", function(_, elapsed)
	if not addon.isPlaying then
		return
	end
	pollElapsed = pollElapsed + elapsed
	if pollElapsed >= POLL_INTERVAL then
		pollElapsed = 0
		addon:checkBuff()
	end
end)

frame:RegisterEvent("PLAYER_LOGIN")
frame:RegisterEvent("PLAYER_ENTERING_WORLD")
frame:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
frame:RegisterEvent("UNIT_AURA")
