local addon = Phonkstorm

local frame = CreateFrame("Frame")
local spellIds = {}
local spellNames = {}
local buffNames = {}
local pollElapsed = 0
local POLL_INTERVAL = 0.25
local INITIAL_GRACE_SECONDS = 2.5
local BUFF_GONE_DEBOUNCE_SECONDS = 0.4

local function configured()
	if #addon.SOUNDS == 0 then
		return false
	end
	local hasSpell, hasBuff = false, false
	for _, id in ipairs(addon.SPELL_ID) do
		if id and id > 0 then
			hasSpell = true
			break
		end
	end
	for _, id in ipairs(addon.BUFF_ID) do
		if id and id > 0 then
			hasBuff = true
			break
		end
	end
	return hasSpell and hasBuff
end

local function cacheNames()
	spellIds = {}
	spellNames = {}
	buffNames = {}
	for _, id in ipairs(addon.SPELL_ID) do
		if id and id > 0 then
			spellIds[id] = true
			local name = GetSpellInfo(id)
			if name then
				spellNames[name] = true
			end
		end
	end
	for _, id in ipairs(addon.BUFF_ID) do
		if id and id > 0 then
			local name = GetSpellInfo(id)
			if name then
				buffNames[name] = true
			end
		end
	end
end

local function castMatches(unit, castName, castLineId, castSpellId)
	if unit ~= "player" then
		return false
	end
	local id = castSpellId or castLineId
	if id and spellIds[id] then
		return true
	end
	return castName and spellNames[castName]
end

function addon:hasBuff()
	for i = 1, 40 do
		local name = UnitBuff("player", i)
		if not name then
			return false
		end
		if buffNames[name] then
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
