-- InterruptPlates: enemy interrupt cooldowns on nameplates.
-- Client 1.12.1 / Lua 5.0.
-- With SuperWoW: casts come from UNIT_CASTEVENT and cooldowns are keyed by
-- GUID (plate:GetName(1)), so same-named mobs are tracked separately.
-- Without SuperWoW: falls back to parsing the combat log, keyed by name.

local IP = {}
InterruptPlates = IP

-- name = { base cooldown (s), icon, default profiles, group }
-- default profiles: "m" = on for the melee profile, "c" = on for caster.
-- groups: 1 interrupts, 2 stuns / incapacitates, 3 defensives and utility.
-- Durations: OctoWoW base values, or the max-talent value where a talent
-- shortens it (checked against octowow.st/talents, 2026-11-20): Earth Shock
-- (Reverberation), Grounding Totem (Enhancing Totems), Frost Nova (Imp. Frost
-- Nova), Hammer of Justice (Imp. HoJ), Hand of Protection (Guardian's Favor),
-- Vanish / Blind (Elusiveness), Intercept (Battlefield Mobility). Assuming the
-- shorter cooldown errs on the safe side: "ready" too early, never too late.
-- Edit them in the panel (/iplates) or with /iplates cd <spell> <seconds>.
IP.GROUPS = { "Interrupts", "Stuns and CC", "Defensives and utility" }
IP.SPELLS = {
  ["Kick"]                   = { 10,  "Ability_Kick", "mc", 1 },
  ["Pummel"]                 = { 10,  "INV_Gauntlets_04", "mc", 1 },
  ["Shield Bash"]            = { 12,  "Ability_Warrior_ShieldBash", "mc", 1 },
  ["Counterspell"]           = { 24,  "Spell_Frost_IceShock", "mc", 1 },
  ["Earth Shock"]            = { 5,   "Spell_Nature_EarthShock", "mc", 1 },
  ["Silence"]                = { 45,  "Spell_Shadow_ImpPhaseShift", "mc", 1 },
  ["Spell Lock"]             = { 24,  "Spell_Shadow_MindRot", "mc", 1 },
  ["Feral Charge"]           = { 15,  "Ability_Hunter_Pet_Bear", "mc", 1 },

  ["Hammer of Justice"]      = { 45,  "Spell_Holy_SealOfMight", "c", 2 },
  ["Kidney Shot"]            = { 20,  "Ability_Rogue_KidneyShot", "c", 2 },
  ["Gouge"]                  = { 10,  "Ability_Gouge", "", 2 },
  ["Bash"]                   = { 60,  "Ability_Druid_Bash", "", 2 },
  ["War Stomp"]              = { 120, "Ability_WarStomp", "", 2 },
  ["Concussive Blow"]        = { 45,  "Ability_ThunderBolt", "", 2 },
  ["Psychic Scream"]         = { 30,  "Spell_Shadow_PsychicScream", "mc", 2 },
  ["Death Coil"]             = { 120, "Spell_Shadow_DeathCoil", "mc", 2 },
  ["Howl of Terror"]         = { 40,  "Spell_Shadow_DeathScream", "c", 2 },
  ["Intimidating Shout"]     = { 180, "Ability_GolemThunderClap", "mc", 2 },
  ["Scatter Shot"]           = { 30,  "Ability_GolemStormBolt", "", 2 },
  ["Blind"]                  = { 210, "Spell_Shadow_MindSteal", "c", 2 },

  ["Blink"]                  = { 15,  "Spell_Arcane_Blink", "m", 3 },
  ["Frost Nova"]             = { 21,  "Spell_Frost_FrostNova", "m", 3 },
  ["Cone of Cold"]           = { 10,  "Spell_Frost_Glacier", "", 3 },
  ["Ice Block"]              = { 300, "Spell_Frost_Frost", "mc", 3 },
  ["Divine Shield"]          = { 300, "Spell_Holy_DivineIntervention", "mc", 3 },
  ["Hand of Protection"]     = { 180, "Spell_Holy_SealOfProtection", "mc", 3 },
  ["Hand of Freedom"]        = { 20,  "Spell_Holy_SealOfValor", "m", 3 },
  ["Evasion"]                = { 300, "Spell_Shadow_ShadowWard", "m", 3 },
  ["Vanish"]                 = { 210, "Ability_Vanish", "mc", 3 },
  ["Sprint"]                 = { 300, "Ability_Rogue_Sprint", "c", 3 },
  ["Will of the Forsaken"]   = { 120, "Spell_Shadow_RaiseDead", "mc", 3 },
  ["Escape Artist"]          = { 60,  "Ability_Rogue_Trip", "", 3 },
  ["Berserker Rage"]         = { 30,  "Spell_Nature_AncestralGuardian", "mc", 3 },
  ["Intercept"]              = { 20,  "Ability_Rogue_Sprint", "c", 3 },
  ["Grounding Totem"]        = { 13,  "Spell_Nature_GroundingTotem", "mc", 3 },
  ["Deterrence"]             = { 300, "Ability_Whirlwind", "m", 3 },
  ["Barkskin"]               = { 60,  "Spell_Nature_StoneClawTotem", "", 3 },
}

-- other names the same spell may show up under
IP.ALIAS = {
  ["Blessing of Protection"] = "Hand of Protection",
  ["Blessing of Freedom"] = "Hand of Freedom",
}

IP.EVENTS = {
  "CHAT_MSG_SPELL_HOSTILEPLAYER_DAMAGE",
  "CHAT_MSG_SPELL_HOSTILEPLAYER_BUFF",
  "CHAT_MSG_SPELL_CREATURE_VS_SELF_DAMAGE",
  "CHAT_MSG_SPELL_CREATURE_VS_PARTY_DAMAGE",
  "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_DAMAGE",
  "CHAT_MSG_SPELL_CREATURE_VS_CREATURE_BUFF",
  "CHAT_MSG_SPELL_CREATURE_VS_SELF_BUFF",
  "CHAT_MSG_SPELL_PARTY_DAMAGE",
  "CHAT_MSG_SPELL_FRIENDLYPLAYER_DAMAGE",
  "CHAT_MSG_SPELL_PET_DAMAGE",
}

IP.MAX_ICONS = 6
IP.READY_LINGER = 20    -- seconds a "ready again" icon stays on the plate
IP.LOG_MAX = 5000
IP.LOG_TRIM = 200       -- log may grow this far past LOG_MAX before a trim
IP.BORDER = "Interface\\Tooltips\\Nameplate-Border"

IP.cds = {}             -- cds[key][spell] = expiry; key = GUID or name
IP.plates = {}          -- plates[frame] = { name = FontString, box = Frame, icons = {} }
IP.notplate = {}
IP.numChildren = 0
IP.elapsed = 0

---------------------------------------------------------------- settings

function IP.Defaults()
  if type(InterruptPlatesDB) ~= "table" then InterruptPlatesDB = {} end
  local db = InterruptPlatesDB
  if type(db.cd) ~= "table" then db.cd = {} end
  if type(db.profiles) ~= "table" then db.profiles = {} end
  if type(db.profiles.melee) ~= "table" then db.profiles.melee = {} end
  if type(db.profiles.caster) ~= "table" then db.profiles.caster = {} end
  if type(db.enabled) == "table" then
    -- 0.3.x had one list: keep those choices in the melee profile
    for k, v in pairs(db.enabled) do db.profiles.melee[k] = v end
    db.enabled = nil
  end
  for old, new in pairs(IP.ALIAS) do
    if db.cd[old] then db.cd[new], db.cd[old] = db.cd[old], nil end
    for _, prof in pairs(db.profiles) do
      if prof[old] ~= nil then prof[new], prof[old] = prof[old], nil end
    end
  end
  if type(InterruptPlatesChar) ~= "table" then InterruptPlatesChar = {} end
  if not InterruptPlatesChar.profile then InterruptPlatesChar.profile = "auto" end
  if not db.v then
    -- 0.3.0: smaller icons, sitting right on the debuff row
    db.size, db.y, db.x, db.match, db.v = 18, 1, 0, true, 3
  end
  if db.ready == nil then db.ready = true end
  if db.log == nil then db.log = false end
  if type(InterruptPlatesLog) ~= "table" then InterruptPlatesLog = {} end
  IP.db = db
  IP.superwow = (SpellInfo and CombatLogAdd) and true or false
  if IP.superwow then
    local _, g = UnitExists("player")
    IP.playerGUID = g
  end
  IP.Print("v" .. (GetAddOnMetadata and GetAddOnMetadata("InterruptPlates", "Version") or "?") ..
    " loaded, " .. (IP.superwow and "SuperWoW mode" or "combat-log mode") .. ", " .. IP.Profile() ..
    " profile. /iplates for options.")
end

-- Profiles: "melee" / "caster", each with its own on/off list. The active
-- one is per character (auto from class unless overridden in the panel).
IP.CASTERS = { MAGE = 1, WARLOCK = 1, PRIEST = 1, SHAMAN = 1, DRUID = 1 }

function IP.Profile()
  local p = InterruptPlatesChar and InterruptPlatesChar.profile
  if p == "melee" or p == "caster" then return p end
  local _, cls = UnitClass("player")
  return (cls and IP.CASTERS[cls]) and "caster" or "melee"
end

function IP.EnabledIn(prof, spell)
  local v = IP.db.profiles[prof][spell]
  if v ~= nil then return v end
  return string.find(IP.SPELLS[spell][3], prof == "caster" and "c" or "m", 1, true) ~= nil
end

function IP.SetEnabled(prof, spell, on)
  IP.db.profiles[prof][spell] = on
end

function IP.Enabled(spell)
  return IP.EnabledIn(IP.Profile(), spell)
end

function IP.Duration(spell)
  return IP.db.cd[spell] or IP.SPELLS[spell][1]
end

function IP.Print(msg)
  DEFAULT_CHAT_FRAME:AddMessage("|cff66ccffInterruptPlates|r: " .. msg)
end

function IP.Log(line)
  if not IP.db or not IP.db.log then return end
  local L = InterruptPlatesLog
  table.insert(L, string.format("%.2f %s", GetTime(), line))
  local n = table.getn(L)
  if n > IP.LOG_MAX + IP.LOG_TRIM then
    -- drop the oldest lines in one pass, keeping the file chronological
    local drop = n - IP.LOG_MAX
    for i = 1, IP.LOG_MAX do L[i] = L[i + drop] end
    for i = IP.LOG_MAX + 1, n do L[i] = nil end
    -- Lua 5.0 caches table sizes set by table.insert: reset it
    if table.setn then table.setn(L, IP.LOG_MAX) end
  end
end

---------------------------------------------------------------- parsing

-- Finds needle as a whole phrase (next char is end, space, '.' or ',').
function IP.FindPhrase(msg, needle)
  local init = 1
  while true do
    local s, e = string.find(msg, needle, init, true)
    if not s then return nil end
    local nc = string.sub(msg, e + 1, e + 1)
    if nc == "" or nc == " " or nc == "." or nc == "," then return s end
    init = e + 1
  end
end

-- Returns the caster of spell in msg, or nil. Handles
--   "X's Kick hits Y for 12."  "X's Kick was parried by Y."
--   "You absorb X's Kick."     "X casts Counterspell on Y."
--   "X performs Kick on Y."
-- "Your Kick ..." (self) never matches.
function IP.FindCaster(msg, spell)
  local s = IP.FindPhrase(msg, "'s " .. spell)
  local c
  if s then
    c = string.sub(msg, 1, s - 1)
    c = string.gsub(c, "^.* absorbs? ", "")
  else
    s = IP.FindPhrase(msg, " casts " .. spell) or IP.FindPhrase(msg, " performs " .. spell)
    if s then c = string.sub(msg, 1, s - 1) end
  end
  if not c or c == "" or c == "You" or c == "you" then return nil end
  return c
end

function IP.ParseName(msg, ev, name, spell)
  if string.find(msg, name, 1, true) and IP.Enabled(spell) then
    local caster = IP.FindCaster(msg, name)
    if caster then
      IP.Start(caster, spell)
      IP.Log("HIT " .. caster .. " | " .. spell .. " | " .. (ev or "") .. " | " .. msg)
      return true
    end
    IP.Log("MISS " .. (ev or "") .. " | " .. msg)
  end
end

function IP.Parse(msg, ev)
  if not msg then return end
  for spell in pairs(IP.SPELLS) do
    if IP.ParseName(msg, ev, spell, spell) then return end
  end
  for name, spell in pairs(IP.ALIAS) do
    if IP.ParseName(msg, ev, name, spell) then return end
  end
end

function IP.Start(caster, spell)
  if not IP.cds[caster] then IP.cds[caster] = {} end
  IP.cds[caster][spell] = GetTime() + IP.Duration(spell)
end

---------------------------------------------------------------- nameplates

function IP.IsPlate(f)
  -- BlizzNameplatesPlus moves the plate's regions into a wrapper frame, so
  -- trust its own registry first.
  if BNP and BNP.plates and BNP.plates[f] then return true end
  if not f.GetObjectType or f:GetObjectType() ~= "Button" then return nil end
  local r = f:GetRegions()
  if r and r.GetTexture and r:GetTexture() == IP.BORDER then return true end
  -- fallback for plate addons that re-texture the border: an unnamed
  -- button with a status bar child and a font string region
  local child = f:GetChildren()
  if not (child and child.GetObjectType and child:GetObjectType() == "StatusBar") then return nil end
  return IP.NameRegion(f) ~= nil
end

function IP.NameRegion(f)
  local regions = { f:GetRegions() }
  for i = 1, table.getn(regions) do
    local r = regions[i]
    if r and r.GetObjectType and r:GetObjectType() == "FontString" then return r end
  end
end

function IP.SetupPlate(f)
  if not IP.db or IP.plates[f] then return end
  IP.notplate[f] = nil
  -- BNP keeps a reference to the native name (plate.name) after reparenting
  local nm = f.name
  if not (nm and nm.GetObjectType and nm:GetObjectType() == "FontString") then
    nm = IP.NameRegion(f)
  end
  local p = { name = nm, icons = {} }
  p.box = CreateFrame("Frame", nil, f)
  p.box:SetWidth(1)
  p.box:SetHeight(1)
  IP.plates[f] = p
  IP.AnchorBox(f, p)
end

-- Icon size: BNP's debuff size when "match" is on and BNP is loaded.
function IP.Size()
  if IP.db.match and BNP_DB and tonumber(BNP_DB.iconSize) then return tonumber(BNP_DB.iconSize) end
  return IP.db.size
end

-- A BNP aura row sits above the bar when its anchor point starts with BOTTOM.
function IP.IsTopRow(c)
  local point = c.BNPAnchorPoint
  if not point and c.GetPoint then point = c:GetPoint(1) end
  return point and string.find(point, "^BOTTOM") and true or false
end

-- Returns the frame to sit on, its point to attach to ("TOP"/"BOTTOM") and
-- the horizontal suffix ("", "LEFT", "RIGHT") matching the debuff row.
function IP.AnchorTarget(f)
  local a, c = f.BNPAuraContainer, f.BNPCCContainer
  local best, bestTop
  if a and a:IsVisible() and IP.IsTopRow(a) then best, bestTop = a, a:GetTop() end
  if c and c:IsVisible() and IP.IsTopRow(c) then
    local t = c:GetTop()
    if not best or (t and bestTop and t > bestTop) then best, bestTop = c, t end
  end
  local h = ""
  if best then
    -- right above the highest visible debuff / CC row
    local pt = best.BNPAnchorPoint or best:GetPoint(1) or ""
    if string.find(pt, "LEFT$") then h = "LEFT" elseif string.find(pt, "RIGHT$") then h = "RIGHT" end
    return best, "TOP", h
  end
  if a and IP.IsTopRow(a) then
    -- no debuffs right now: take the debuff row's place
    local pt = a.BNPAnchorPoint or a:GetPoint(1) or ""
    if string.find(pt, "LEFT$") then h = "LEFT" elseif string.find(pt, "RIGHT$") then h = "RIGHT" end
    return a, "BOTTOM", h
  end
  return f.BNPScaleWrapper or f, "TOP", ""
end

function IP.AnchorBox(f, p)
  local box = IP.db and p.box
  if not box then return end
  -- parent to BNP's wrapper so our icons get the same scale as its debuffs
  local parent = f.BNPScaleWrapper or f
  if p.parent ~= parent then
    box:SetParent(parent)
    p.parent = parent
    p.af = nil
  end
  local lvl = parent:GetFrameLevel() + 10
  if box:GetFrameLevel() < lvl then box:SetFrameLevel(lvl) end

  local target, rel, h = IP.AnchorTarget(f)
  local x, y, size = IP.db.x, IP.db.y, IP.Size()
  if p.af == target and p.ar == rel and p.ah == h and p.ax == x and p.ay == y and p.as == size then return end
  p.af, p.ar, p.ah, p.ax, p.ay, p.as = target, rel, h, x, y, size
  box:ClearAllPoints()
  box:SetPoint("BOTTOM" .. h, target, rel .. h, x, y)
  box:SetHeight(size)
  for i = 1, table.getn(p.icons) do IP.LayoutIcon(p, i) end
end

function IP.LayoutIcon(p, i)
  local ic = p.icons[i]
  local s = IP.Size()
  ic:SetWidth(s)
  ic:SetHeight(s)
  ic:ClearAllPoints()
  ic:SetPoint("LEFT", p.box, "LEFT", (i - 1) * (s + 2), 0)
  ic.text:SetFont("Fonts\\FRIZQT__.TTF", math.max(8, math.floor(s * 0.6)), "OUTLINE")
end

function IP.GetIcon(p, i)
  local ic = p.icons[i]
  if ic then return ic end
  ic = CreateFrame("Frame", nil, p.box)
  ic.tex = ic:CreateTexture(nil, "ARTWORK")
  ic.tex:SetAllPoints(ic)
  ic.tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  ic.text = ic:CreateFontString(nil, "OVERLAY")
  ic.text:SetPoint("CENTER", ic, "CENTER", 0, 0)
  p.icons[i] = ic
  IP.LayoutIcon(p, i)
  return ic
end

-- GetName(1) gives a token; UnitExists(token) turns it into the canonical
-- GUID (same form as UnitExists("target") and UNIT_CASTEVENT), as BNP does.
function IP.Canon(token)
  if not token or token == "" then return nil end
  local ok, exists, guid = pcall(UnitExists, token)
  if ok and exists and guid then return guid end
  return token
end

function IP.PlateKey(f, p)
  if IP.superwow then
    local ok, token = pcall(f.GetName, f, 1)
    if ok and token and token ~= "" then return IP.Canon(token) end
  end
  return p.name and p.name:GetText()
end

function IP.UnitKey(unit)
  if IP.superwow then
    local _, guid = UnitExists(unit)
    if guid then return guid end
  end
  return UnitName(unit)
end

-- spell id -> tracked spell name (aliases resolved), or false if untracked.
-- Filled on first sight of each id, so SpellInfo runs once per id.
IP.spellCache = {}

function IP.OnCastEvent()
  -- arg1 caster GUID, arg2 target GUID, arg3 type, arg4 spell id
  if arg3 ~= "CAST" or not arg1 or not arg4 or arg1 == IP.playerGUID then return end
  local spell = IP.spellCache[arg4]
  if spell == nil then
    local name = SpellInfo(arg4)
    name = name and (IP.ALIAS[name] or name)
    spell = (name and IP.SPELLS[name]) and name or false
    IP.spellCache[arg4] = spell
  end
  -- on/off stays outside the cache: profile and panel changes apply at once
  if not spell or not IP.Enabled(spell) then return end
  IP.Start(IP.Canon(arg1), spell)
  IP.Log("CAST " .. arg1 .. " | " .. spell .. " | id " .. tostring(arg4))
end

IP.order = {}

-- interrupts first, then stuns, then defensives; alphabetical inside a group
function IP.SortSpells(a, b)
  local ga, gb = IP.SPELLS[a][4], IP.SPELLS[b][4]
  if ga ~= gb then return ga < gb end
  return a < b
end

-- dimmed with a countdown while on cooldown, bright and empty when ready
function IP.PaintIcon(ic, left)
  if left > 0 then
    ic.tex:SetVertexColor(0.45, 0.45, 0.45)
    if left >= 60 then
      ic.text:SetText(math.ceil(left / 60) .. "m")
    elseif left >= 10 then
      ic.text:SetText(math.floor(left + 0.5))
    else
      ic.text:SetText(string.format("%.1f", left))
    end
    if left < 3 then ic.text:SetTextColor(1, 0.3, 0.3) else ic.text:SetTextColor(1, 1, 1) end
  else
    ic.tex:SetVertexColor(1, 1, 1)
    ic.text:SetText("")
  end
end

function IP.UpdatePlate(f, p, now)
  IP.AnchorBox(f, p)
  local name = IP.PlateKey(f, p)
  local list = name and IP.cds[name]
  local n = 0
  if list then
    local order = IP.order
    for i = table.getn(order), 1, -1 do table.remove(order, i) end
    for spell, expiry in pairs(list) do
      local left = expiry - now
      if left <= -IP.READY_LINGER or (left <= 0 and not IP.db.ready) or not IP.Enabled(spell) then
        list[spell] = nil
      else
        table.insert(order, spell)
      end
    end
    table.sort(order, IP.SortSpells)
    for i = 1, math.min(table.getn(order), IP.MAX_ICONS) do
      local spell = order[i]
      local left = list[spell] - now
      n = n + 1
      local ic = IP.GetIcon(p, n)
      ic.tex:SetTexture("Interface\\Icons\\" .. IP.SPELLS[spell][2])
      IP.PaintIcon(ic, left)
      ic:Show()
    end
    if not next(list) then IP.cds[name] = nil end
  end
  for i = n + 1, table.getn(p.icons) do p.icons[i]:Hide() end
  p.box:SetWidth(math.max(1, n * (IP.Size() + 2) - 2))
end

-- With BlizzNameplatesPlus, plates arrive through its OnInit hook (see the
-- bottom of this file) and one sweep of BNP.plates at load; no WorldFrame scan.
function IP.SweepBNP()
  if not (BNP and BNP.plates) then return end
  for f in pairs(BNP.plates) do
    if not IP.plates[f] then IP.SetupPlate(f) end
  end
end

function IP.ScanPlates()
  if IP.bnpHooked then return end
  local num = WorldFrame:GetNumChildren()
  if num == IP.numChildren then return end
  IP.numChildren = num
  local kids = { WorldFrame:GetChildren() }
  for i = 1, table.getn(kids) do
    local f = kids[i]
    if not IP.plates[f] and not IP.notplate[f] then
      if IP.IsPlate(f) then IP.SetupPlate(f) else IP.notplate[f] = true end
    end
  end
  -- plates BNP registered that an earlier scan rejected
  if BNP and BNP.plates then
    for f in pairs(BNP.plates) do
      if not IP.plates[f] then IP.SetupPlate(f) end
    end
  end
end

function IP.OnUpdate()
  IP.elapsed = IP.elapsed + arg1
  if IP.elapsed < 0.1 then return end
  IP.elapsed = 0
  IP.ScanPlates()
  local now = GetTime()
  for f, p in pairs(IP.plates) do
    if f:IsVisible() then IP.UpdatePlate(f, p, now) end
  end
end

---------------------------------------------------------------- slash

function IP.FindSpell(name)
  name = string.lower(name or "")
  for spell in pairs(IP.SPELLS) do
    if string.lower(spell) == name then return spell end
  end
end

function IP.Relayout()
  for f, p in pairs(IP.plates) do
    p.af = nil
    IP.AnchorBox(f, p)
  end
end

function IP.Slash(msg)
  msg = msg or ""
  local _, _, cmd, rest = string.find(msg, "^%s*(%S*)%s*(.-)%s*$")
  cmd = string.lower(cmd or "")
  if cmd == "list" then
    for spell, info in pairs(IP.SPELLS) do
      IP.Print(string.format("%s: %ss %s", spell, IP.Duration(spell),
        IP.Enabled(spell) and "|cff00ff00on|r" or "|cffff4444off|r"))
    end
  elseif cmd == "on" or cmd == "off" then
    local spell = IP.FindSpell(rest)
    if not spell then return IP.Print("unknown spell '" .. rest .. "' (see /ip list)") end
    IP.SetEnabled(IP.Profile(), spell, cmd == "on")
    IP.Print(spell .. " " .. cmd .. " (" .. IP.Profile() .. " profile)")
  elseif cmd == "cd" then
    local _, _, name, sec = string.find(rest, "^(.-)%s+(%d+%.?%d*)$")
    local spell = IP.FindSpell(name)
    if not spell then return IP.Print("usage: /ip cd <spell> <seconds>") end
    IP.db.cd[spell] = tonumber(sec)
    IP.Print(spell .. " cooldown set to " .. sec .. "s")
  elseif cmd == "size" or cmd == "y" or cmd == "x" then
    local v = tonumber(rest)
    if not v then return IP.Print("usage: /iplates " .. cmd .. " <number>") end
    IP.db[cmd] = v
    if cmd == "size" then IP.db.match = false end
    IP.Relayout()
    IP.Print(cmd .. " = " .. v)
  elseif cmd == "ready" then
    IP.db.ready = not IP.db.ready
    IP.Print("show ready icons: " .. (IP.db.ready and "on" or "off"))
  elseif cmd == "log" then
    IP.db.log = not IP.db.log
    IP.Print("logging: " .. (IP.db.log and "on" or "off") .. " (written on /reload)")
  elseif cmd == "test" then
    local name = UnitExists("target") and IP.UnitKey("target")
    if not name then return IP.Print("target a unit with a visible nameplate first") end
    IP.Start(name, "Kick")
    IP.Start(name, "Counterspell")
    IP.Start(name, "Blink")
    IP.cds[name]["Pummel"] = GetTime() + 2
    IP.Print("test cooldowns put on " .. UnitName("target"))
  elseif cmd == "status" then
    local n, vis, bnp = 0, 0, 0
    for f in pairs(IP.plates) do
      n = n + 1
      if f:IsVisible() then vis = vis + 1 end
    end
    if BNP and BNP.plates then
      for f in pairs(BNP.plates) do bnp = bnp + 1 end
    end
    local tk = UnitExists("target") and IP.UnitKey("target")
    local onplate = "no"
    for f, p in pairs(IP.plates) do
      if f:IsVisible() and tk and IP.PlateKey(f, p) == tk then onplate = "yes" end
    end
    IP.Print("mode: " .. (IP.superwow and "SuperWoW (GUID)" or "combat log (name)") ..
      " | plates: " .. n .. " (" .. vis .. " visible) | WorldFrame children: " ..
      WorldFrame:GetNumChildren() .. " | target plate found: " .. onplate ..
      " | plate source: " .. (IP.bnpHooked and "BNP hook" or "WorldFrame scan"))
    if BNP and BNP.plates then
      IP.Print("plates: InterruptPlates " .. n .. " / BNP " .. bnp ..
        (n < bnp and " |cffff4444(missing " .. (bnp - n) .. ")|r" or ""))
    end
    IP.Print("target key: " .. tostring(tk))
    local shown = 0
    for f, p in pairs(IP.plates) do
      if f:IsVisible() and shown < 3 then
        shown = shown + 1
        local ok, raw = pcall(f.GetName, f, 1)
        IP.Print("plate: raw=" .. tostring(raw) .. " key=" .. tostring(IP.PlateKey(f, p)) ..
          " name=" .. tostring(p.name and p.name:GetText()))
      end
    end
  elseif cmd == "clear" then
    IP.cds = {}
    IP.Print("cleared")
  elseif cmd == "" or cmd == "config" then
    IP.ToggleConfig()
  else
    IP.Print("/iplates (or /ip): opens the settings panel. Also: list | on <spell> | off <spell> | cd <spell> <sec> | size <px> | x <px> | y <px> | ready | log | test | status | clear")
  end
end

---------------------------------------------------------------- events

IP.frame = CreateFrame("Frame", "InterruptPlatesFrame")
IP.frame:RegisterEvent("VARIABLES_LOADED")

IP.frame:SetScript("OnEvent", function()
  if event == "VARIABLES_LOADED" then
    IP.Defaults()
    if IP.bnpHooked then IP.SweepBNP() end
    if IP.superwow then
      IP.frame:RegisterEvent("UNIT_CASTEVENT")
    else
      IP.frame:RegisterEvent("CHAT_MSG_COMBAT_HOSTILE_DEATH")
      for i = 1, table.getn(IP.EVENTS) do
        pcall(IP.frame.RegisterEvent, IP.frame, IP.EVENTS[i])
      end
    end
    IP.frame:SetScript("OnUpdate", IP.OnUpdate)
  elseif event == "UNIT_CASTEVENT" then
    IP.OnCastEvent()
  elseif event == "CHAT_MSG_COMBAT_HOSTILE_DEATH" then
    local _, _, who = string.find(arg1 or "", "^(.+) dies%.$")
    if who then IP.cds[who] = nil end
  elseif IP.db then
    IP.Parse(arg1, event)
  end
end)

if BNP and BNP.plates and BNP.libnameplate and BNP.libnameplate.OnInit then
  table.insert(BNP.libnameplate.OnInit, function(plate) IP.SetupPlate(plate) end)
  IP.bnpHooked = true
end

SLASH_INTERRUPTPLATES1 = "/ip"
SLASH_INTERRUPTPLATES2 = "/iplates"
SLASH_INTERRUPTPLATES3 = "/interruptplates"
SlashCmdList["INTERRUPTPLATES"] = IP.Slash
