-- InterruptPlates settings panel (/iplates). Lua 5.0 / 1.12 templates.
-- Layout: header, live preview, appearance, spell tabs, footer buttons.

local IP = InterruptPlates
local C = { widgets = {}, rows = {}, tabs = {}, ptabs = {}, group = 1 }
IP.cfg = C

C.W, C.H = 460, 650
C.GOLD = { 0.8, 0.65, 0.3 }

---------------------------------------------------------------- helpers

function C.Header(text, y)
  local fs = C.frame:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  fs:SetPoint("TOPLEFT", C.frame, "TOPLEFT", 18, y)
  fs:SetText(text)
  local line = C.frame:CreateTexture(nil, "ARTWORK")
  line:SetTexture(C.GOLD[1], C.GOLD[2], C.GOLD[3], 0.35)
  line:SetHeight(1)
  line:SetPoint("LEFT", fs, "RIGHT", 8, 0)
  line:SetPoint("RIGHT", C.frame, "RIGHT", -18, 0)
  return fs
end

function C.Slider(name, label, minv, maxv, x, y, get, set)
  local s = CreateFrame("Slider", name, C.frame, "OptionsSliderTemplate")
  s:SetWidth(190)
  s:SetHeight(16)
  s:SetPoint("TOPLEFT", C.frame, "TOPLEFT", x, y)
  s:SetMinMaxValues(minv, maxv)
  s:SetValueStep(1)
  getglobal(name .. "Low"):SetText(minv)
  getglobal(name .. "High"):SetText(maxv)
  s.kind, s.label, s.get, s.set = "slider", label, get, set
  s:SetScript("OnValueChanged", function()
    local v = math.floor(this:GetValue() + 0.5)
    getglobal(this:GetName() .. "Text"):SetText(this.label .. ": " .. v)
    if not C.loading then
      this.set(v)
      C.Changed()
    end
  end)
  table.insert(C.widgets, s)
  return s
end

function C.Check(name, label, x, y, get, set, parent)
  local c = CreateFrame("CheckButton", name, parent or C.frame, "OptionsCheckButtonTemplate")
  c:SetWidth(22)
  c:SetHeight(22)
  c:SetPoint("TOPLEFT", parent or C.frame, "TOPLEFT", x, y)
  getglobal(name .. "Text"):SetText(label or "")
  c.kind, c.get, c.set = "check", get, set
  c:SetScript("OnClick", function()
    this.set(this:GetChecked() and true or false)
    C.Changed()
  end)
  table.insert(C.widgets, c)
  return c
end

function C.Button(text, x, width, onclick)
  local b = CreateFrame("Button", nil, C.frame, "UIPanelButtonTemplate")
  b:SetWidth(width)
  b:SetHeight(22)
  b:SetPoint("BOTTOMLEFT", C.frame, "BOTTOMLEFT", x, 14)
  b:SetText(text)
  b:SetScript("OnClick", onclick)
  return b
end

function C.Icon(parent, size)
  local t = parent:CreateTexture(nil, "ARTWORK")
  t:SetWidth(size)
  t:SetHeight(size)
  t:SetTexCoord(0.07, 0.93, 0.07, 0.93)
  return t
end

---------------------------------------------------------------- refresh

function C.Refresh()
  if not C.frame then return end
  C.loading = true
  for i = 1, table.getn(C.widgets) do
    local w = C.widgets[i]
    if w.kind == "slider" then
      local v = w.get()
      w:SetValue(v)
      getglobal(w:GetName() .. "Text"):SetText(w.label .. ": " .. v)
    else
      w:SetChecked(w.get() and 1 or nil)
    end
  end
  for i = 1, table.getn(C.rows) do
    local r = C.rows[i]
    r.edit:SetText(IP.Duration(r.spell))
    local on = IP.EnabledIn(C.prof, r.spell) and 1 or 0.5
    r.name:SetTextColor(on, on, on)
  end
  C.loading = false
  C.UpdatePreview()
end

function C.Changed()
  IP.Relayout()
  C.Refresh()
end

---------------------------------------------------------------- preview

-- A fake nameplate drawn in the panel: debuff row, interrupt row above it.
function C.BuildPreview(y)
  local pv = CreateFrame("Frame", nil, C.frame)
  C.preview = pv
  pv:SetWidth(C.W - 36)
  pv:SetHeight(104)
  pv:SetPoint("TOPLEFT", C.frame, "TOPLEFT", 18, y)
  pv:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 12,
    insets = { left = 3, right = 3, top = 3, bottom = 3 } })
  pv:SetBackdropColor(0.12, 0.17, 0.12, 1)
  pv:SetBackdropBorderColor(0.4, 0.4, 0.4, 1)

  local lbl = pv:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  lbl:SetPoint("TOPLEFT", pv, "TOPLEFT", 8, -7)
  lbl:SetText("Preview")

  local bar = CreateFrame("StatusBar", nil, pv)
  bar:SetWidth(120)
  bar:SetHeight(9)
  bar:SetPoint("BOTTOM", pv, "BOTTOM", 0, 14)
  bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
  bar:SetStatusBarColor(0.8, 0.1, 0.1)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0.7)

  local name = pv:CreateFontString(nil, "ARTWORK", "GameFontNormal")
  name:SetPoint("BOTTOM", bar, "TOP", 0, 3)
  name:SetTextColor(1, 0.2, 0.2)
  name:SetText("Rogueguy")

  -- debuff row (BNP-like, two icons) sits on the name
  local deb = CreateFrame("Frame", nil, pv)
  deb:SetPoint("BOTTOM", name, "TOP", 0, 2)
  deb:SetHeight(18)
  deb:SetWidth(38)
  C.debuffs = { C.Icon(deb, 18), C.Icon(deb, 18) }
  C.debuffs[1]:SetTexture("Interface\\Icons\\Ability_Gouge")
  C.debuffs[2]:SetTexture("Interface\\Icons\\Ability_ShockWave")
  C.debuffs[1]:SetPoint("LEFT", deb, "LEFT", 0, 0)
  C.debuffs[2]:SetPoint("LEFT", deb, "LEFT", 20, 0)
  C.debuffRow = deb

  -- interrupt row: a fake plate record so IP.LayoutIcon / IP.PaintIcon draw it
  local box = CreateFrame("Frame", nil, pv)
  box:SetHeight(18)
  C.pplate = { box = box, icons = {} }
  C.sample = { { "Kick", 7 }, { "Gouge", 0 }, { "Blink", 12 }, { "Ice Block", 140 } }
end

function C.UpdatePreview()
  if not C.preview then return end
  local size = IP.Size()
  local deb = C.debuffRow
  deb:SetHeight(size)
  deb:SetWidth(size * 2 + 2)
  for i = 1, 2 do
    C.debuffs[i]:SetWidth(size)
    C.debuffs[i]:SetHeight(size)
    C.debuffs[i]:ClearAllPoints()
    C.debuffs[i]:SetPoint("LEFT", deb, "LEFT", (i - 1) * (size + 2), 0)
  end
  local p = C.pplate
  local n = 0
  for i = 1, table.getn(C.sample) do
    local spell, left = C.sample[i][1], C.sample[i][2]
    if IP.EnabledIn(C.prof, spell) and (left > 0 or IP.db.ready) then
      n = n + 1
      local ic = IP.GetIcon(p, n)
      IP.LayoutIcon(p, n)
      ic.tex:SetTexture("Interface\\Icons\\" .. IP.SPELLS[spell][2])
      IP.PaintIcon(ic, left)
      ic:Show()
    end
  end
  for i = n + 1, table.getn(p.icons) do p.icons[i]:Hide() end
  p.box:ClearAllPoints()
  p.box:SetPoint("BOTTOM", deb, "TOP", IP.db.x, IP.db.y)
  p.box:SetHeight(size)
  p.box:SetWidth(math.max(1, n * (size + 2) - 2))
end

---------------------------------------------------------------- spell list

function C.Row(i, spell)
  local name = "InterruptPlatesCfgRow" .. i
  local r = CreateFrame("Frame", name, C.frame)
  r:SetWidth(205)
  r:SetHeight(20)
  r.spell = spell
  r.check = C.Check(name .. "Check", nil, 0, 0,
    function() return IP.EnabledIn(C.prof, spell) end,
    function(v) IP.SetEnabled(C.prof, spell, v) end, r)
  local ic = C.Icon(r, 16)
  ic:SetTexture("Interface\\Icons\\" .. IP.SPELLS[spell][2])
  ic:SetPoint("LEFT", r, "LEFT", 24, 0)
  r.name = r:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
  r.name:SetPoint("LEFT", ic, "RIGHT", 5, 0)
  r.name:SetWidth(112)
  r.name:SetJustifyH("LEFT")
  r.name:SetText(spell)

  local e = CreateFrame("EditBox", name .. "Cd", r, "InputBoxTemplate")
  e:SetWidth(30)
  e:SetHeight(16)
  e:SetPoint("LEFT", r, "LEFT", 162, 0)
  e:SetAutoFocus(false)
  e:SetNumeric(true)
  e:SetMaxLetters(4)
  e:SetFontObject(GameFontHighlightSmall)
  e.spell = spell
  e:SetScript("OnEnterPressed", function() C.ApplyCd(this); this:ClearFocus() end)
  e:SetScript("OnEditFocusLost", function() C.ApplyCd(this) end)
  e:SetScript("OnEscapePressed", function() this:ClearFocus() end)
  r.edit = e
  local s = r:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  s:SetPoint("LEFT", e, "RIGHT", 3, 0)
  s:SetText("s")
  return r
end

function C.ApplyCd(e)
  if C.loading then return end
  local v = tonumber(e:GetText())
  if v and v > 0 then
    if v == IP.SPELLS[e.spell][1] then IP.db.cd[e.spell] = nil else IP.db.cd[e.spell] = v end
  end
  e:SetText(IP.Duration(e.spell))
end

function C.ShowGroup(g)
  C.group = g
  local idx = 0
  for i = 1, table.getn(C.rows) do
    local r = C.rows[i]
    if IP.SPELLS[r.spell][4] == g then
      local col = math.mod(idx, 2)
      local row = math.floor(idx / 2)
      r:ClearAllPoints()
      r:SetPoint("TOPLEFT", C.frame, "TOPLEFT", 22 + col * 215, C.listY - row * 21)
      r:Show()
      idx = idx + 1
    else
      r:Hide()
    end
  end
  for i = 1, table.getn(C.tabs) do
    if i == g then C.tabs[i]:LockHighlight() else C.tabs[i]:UnlockHighlight() end
  end
end

C.PROFILES = { "melee", "caster" }
C.PNAMES = { melee = "Melee", caster = "Caster" }

function C.ShowProfile(prof)
  C.prof = prof
  for i = 1, 2 do
    local t = C.ptabs[i]
    if C.PROFILES[i] == prof then t:LockHighlight() else t:UnlockHighlight() end
    getglobal(t:GetName() .. "Text"):SetText(C.PNAMES[C.PROFILES[i]] ..
      (C.PROFILES[i] == IP.Profile() and " (this character)" or ""))
  end
  C.Refresh()
end

-- this character's profile: auto -> melee -> caster -> auto
function C.CycleCharProfile()
  local order = { auto = "melee", melee = "caster", caster = "auto" }
  InterruptPlatesChar.profile = order[InterruptPlatesChar.profile] or "auto"
  C.UpdateCharButton()
  C.ShowProfile(IP.Profile())
end

function C.UpdateCharButton()
  local p = InterruptPlatesChar.profile
  C.charBtn:SetText(p == "auto" and ("Auto: " .. C.PNAMES[IP.Profile()]) or C.PNAMES[p])
end

function C.SetGroup(g, on)
  for spell, info in pairs(IP.SPELLS) do
    if info[4] == g then IP.SetEnabled(C.prof, spell, on) end
  end
  C.Changed()
end

---------------------------------------------------------------- build

function C.Build()
  local f = CreateFrame("Frame", "InterruptPlatesConfig", UIParent)
  C.frame = f
  f:SetWidth(C.W)
  f:SetHeight(C.H)
  f:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
  f:SetFrameStrata("DIALOG")
  f:SetBackdrop({ bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
    edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border", tile = true, tileSize = 16, edgeSize = 16,
    insets = { left = 4, right = 4, top = 4, bottom = 4 } })
  f:SetBackdropColor(0.06, 0.06, 0.06, 0.96)
  f:SetBackdropBorderColor(C.GOLD[1], C.GOLD[2], C.GOLD[3], 1)
  f:EnableMouse(true)
  f:SetMovable(true)
  f:SetClampedToScreen(true)
  f:RegisterForDrag("LeftButton")
  f:SetScript("OnDragStart", function() this:StartMoving() end)
  f:SetScript("OnDragStop", function() this:StopMovingOrSizing() end)
  f:SetScript("OnShow", function() C.UpdateCharButton(); C.ShowProfile(C.prof or IP.Profile()) end)
  table.insert(UISpecialFrames, "InterruptPlatesConfig")

  -- header
  local title = f:CreateFontString(nil, "ARTWORK", "GameFontNormalLarge")
  title:SetPoint("TOPLEFT", f, "TOPLEFT", 18, -14)
  title:SetText("InterruptPlates")
  local sub = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  sub:SetPoint("LEFT", title, "RIGHT", 10, -1)
  sub:SetText("v" .. (GetAddOnMetadata("InterruptPlates", "Version") or "?") .. "  -  " ..
    (IP.superwow and "SuperWoW mode" or "combat-log mode"))
  local close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
  close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -2, -2)

  C.BuildPreview(-40)

  -- appearance
  local db = IP.db
  C.Header("Appearance", -156)
  C.Check("InterruptPlatesCfgMatch", "Match debuff icon size", 20, -174,
    function() return db.match end,
    function(v) db.match = v end)
  C.Check("InterruptPlatesCfgReady", "Show when ready (20s)", 235, -174,
    function() return db.ready end,
    function(v) db.ready = v end)
  C.Slider("InterruptPlatesCfgSize", "Icon size", 10, 40, 24, -218,
    function() return IP.Size() end,
    function(v) db.size = v; db.match = false end)
  C.Slider("InterruptPlatesCfgY", "Gap above debuffs", -10, 30, 240, -218,
    function() return db.y end,
    function(v) db.y = v end)
  C.Slider("InterruptPlatesCfgX", "Horizontal offset", -60, 60, 24, -260,
    function() return db.x end,
    function(v) db.x = v end)
  C.Check("InterruptPlatesCfgLog", "Debug log", 235, -254,
    function() return db.log end,
    function(v) db.log = v end)

  -- spells: profile tabs, then group tabs, two columns
  C.Header("Tracked spells", -292)
  for i = 1, 2 do
    local b = CreateFrame("Button", "InterruptPlatesCfgProf" .. i, f, "UIPanelButtonTemplate")
    b:SetWidth(150)
    b:SetHeight(22)
    b.prof = C.PROFILES[i]
    b:SetScript("OnClick", function() C.ShowProfile(this.prof) end)
    if i == 1 then b:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -310) else b:SetPoint("LEFT", C.ptabs[1], "RIGHT", 4, 0) end
    C.ptabs[i] = b
  end
  local cl = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  cl:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -339)
  cl:SetText("Profile used by this character:")
  C.charBtn = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  C.charBtn:SetWidth(110)
  C.charBtn:SetHeight(18)
  C.charBtn:SetPoint("LEFT", cl, "RIGHT", 6, 0)
  C.charBtn:SetScript("OnClick", C.CycleCharProfile)

  for g = 1, table.getn(IP.GROUPS) do
    local b = CreateFrame("Button", "InterruptPlatesCfgTab" .. g, f, "UIPanelButtonTemplate")
    b:SetWidth(g == 3 and 150 or 120)
    b:SetHeight(20)
    b:SetText(IP.GROUPS[g])
    b.group = g
    b:SetScript("OnClick", function() C.ShowGroup(this.group) end)
    if g == 1 then
      b:SetPoint("TOPLEFT", f, "TOPLEFT", 20, -358)
    else
      b:SetPoint("LEFT", C.tabs[g - 1], "RIGHT", 4, 0)
    end
    C.tabs[g] = b
  end
  local hint = f:CreateFontString(nil, "ARTWORK", "GameFontDisableSmall")
  hint:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -384)
  hint:SetText("Tick to track. Cooldown in seconds, Enter to save.")
  local all = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  all:SetWidth(44) all:SetHeight(18)
  all:SetPoint("TOPRIGHT", f, "TOPRIGHT", -70, -381)
  all:SetText("All")
  all:SetScript("OnClick", function() C.SetGroup(C.group, true) end)
  local none = CreateFrame("Button", nil, f, "UIPanelButtonTemplate")
  none:SetWidth(48) none:SetHeight(18)
  none:SetPoint("LEFT", all, "RIGHT", 4, 0)
  none:SetText("None")
  none:SetScript("OnClick", function() C.SetGroup(C.group, false) end)

  C.listY = -402
  local names = {}
  for spell in pairs(IP.SPELLS) do table.insert(names, spell) end
  table.sort(names, IP.SortSpells)
  for i = 1, table.getn(names) do
    table.insert(C.rows, C.Row(i, names[i]))
  end

  -- footer
  C.Button("Test on target", 18, 120, function() IP.Slash("test") end)
  C.Button("Reset layout", 142, 110, function()
    db.size, db.y, db.x, db.match = 18, 1, 0, true
    C.Changed()
  end)
  C.Button("Close", C.W - 98, 80, function() C.frame:Hide() end)

  C.prof = IP.Profile()
  C.ShowGroup(1)
  C.UpdateCharButton()
  f:Hide()
end

function IP.ToggleConfig()
  if not IP.db then return end
  if not C.frame then C.Build() end
  if C.frame:IsShown() then C.frame:Hide() else C.frame:Show() end
end
