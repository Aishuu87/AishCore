-- Modules/PlayerAuras.lua : buffs et debuffs du joueur (remplace BuffFrame / DebuffFrame de Blizzard).
-- Rendu natif (AuraContainer, unit="player"), comme Modules/TargetAuras.lua : combat-safe, auras secretes comprises.
-- Barres : les deux zones de base ("buffs", "debuffs") et des barres custom ("c<n>", type buffs ou debuffs) filtrees
-- par liste de sorts et / ou categories de Blizzard. Tous les filtres sont poses a la declaration des groupes d'auras
-- et appliques par le moteur (jamais de lecture d'aura en Lua). Mode test et apercu du GUI : fausses auras en Lua.
-- Calage au pixel : tailles, ecarts, positions et decalages des textes arrondis a des pixels physiques entiers.
-- Page : UI/PlayerAurasPage.lua.
local addonName, ns = ...

ns.Modules = ns.Modules or {}
local PA = {}
ns.Modules.PlayerAuras = PA

local BASE = { "buffs", "debuffs" }
local DARK = 14 / 255
local FONT_DEFAULT = ns.FONT_FALLBACK
local DEBUFF_TYPE_COLORS = {
  Magic   = { 0.20, 0.60, 1.00 },
  Curse   = { 0.60, 0.00, 1.00 },
  Disease = { 0.60, 0.40, 0.00 },
  Poison  = { 0.00, 0.60, 0.00 },
  none    = { 0.80, 0.00, 0.00 },
}
-- Categories de Blizzard proposees aux barres custom (jetons du filtre natif)
PA.CATEGORIES = {
  buffs = {
    { token = "BIG_DEFENSIVE",      label = "PA_CAT_BIG_DEFENSIVE" },
    { token = "EXTERNAL_DEFENSIVE", label = "PA_CAT_EXTERNAL_DEFENSIVE" },
    { token = "CANCELABLE",         label = "PA_CAT_CANCELABLE" },
  },
  debuffs = {
    { token = "CROWD_CONTROL",           label = "PA_CAT_CROWD_CONTROL" },
    { token = "RAID_PLAYER_DISPELLABLE", label = "PA_CAT_DISPELLABLE" },
    { token = "RAID",                    label = "PA_CAT_RAID" },
  },
}
-- Reglages propres a une barre custom (le reste vient des defauts de son type, Defaults.playerAuras.<type>)
local CUSTOM_DEFAULTS = {
  enabled = true, screenPoint = "CENTER", x = 0, y = 160,
  iconSize = 36, maxAuras = 8, numRows = 1, maxTotal = 8, growDirection = "RIGHT", growUpward = false,
  removeFromMain = true, maxDurationSec = 0, showEnchants = false,
}
PA.MAX_CUSTOM = 10

-- Configuration ------------------------------------------------------------------------------------------------------
local function Root()
  ns.DB.playerAuras = ns.DB.playerAuras or {}
  return ns.DB.playerAuras
end
local function RV(key)
  local r = ns.DB and ns.DB.playerAuras
  local v = r and r[key]
  if v == nil then
    local d = ns.Defaults and ns.Defaults.playerAuras
    v = d and d[key]
  end
  return v
end
local function IsBase(id) return id == "buffs" or id == "debuffs" end
local function CustomTable(id)
  local r = ns.DB and ns.DB.playerAuras
  return r and r.custom and r.custom[id]
end
local function Kind(id)
  if IsBase(id) then return id end
  local t = CustomTable(id)
  return (t and t.kind == "debuffs") and "debuffs" or "buffs"
end
PA.Kind = Kind
PA.IsBase = IsBase
local function Exists(id)
  return IsBase(id) or CustomTable(id) ~= nil
end
PA.Exists = Exists

local function V(id, key)
  local t
  if IsBase(id) then
    local r = ns.DB and ns.DB.playerAuras
    t = r and r[id]
  else
    t = CustomTable(id)
  end
  local v = t and t[key]
  if v == nil and not IsBase(id) then v = CUSTOM_DEFAULTS[key] end
  if v == nil then
    local d = ns.Defaults and ns.Defaults.playerAuras and ns.Defaults.playerAuras[Kind(id)]
    v = d and d[key]
  end
  return v
end
PA.V = V
-- Table d'ecriture d'une barre (creee au besoin pour les zones de base)
local function WBar(id)
  local r = Root()
  if IsBase(id) then
    r[id] = r[id] or {}
    return r[id]
  end
  return CustomTable(id)
end
PA.WBar = WBar
-- Vue d'une barre : lecture DB puis defauts, toujours a jour (rien n'est stocke dans la vue)
local views = {}
local function Grp(id)
  local v = views[id]
  if not v then
    v = setmetatable({}, { __index = function(_, k) return V(id, k) end })
    views[id] = v
  end
  return v
end
PA.Grp = Grp

local function Enabled() return RV("enabled") == true end

-- Ordre des barres : zones de base puis barres custom (ordre de creation)
local function CustomIds()
  local r = ns.DB and ns.DB.playerAuras
  local out = {}
  for _, id in ipairs(r and r.customOrder or {}) do
    if CustomTable(id) then out[#out + 1] = id end
  end
  return out
end
PA.CustomIds = CustomIds
local function AllIds()
  local out = { "buffs", "debuffs" }
  for _, id in ipairs(CustomIds()) do out[#out + 1] = id end
  return out
end
PA.AllIds = AllIds

function PA.BarName(id)
  if id == "buffs" then return ns.L["PA_BUFFS"] end
  if id == "debuffs" then return ns.L["PA_DEBUFFS"] end
  local t = CustomTable(id)
  return (t and t.name and t.name ~= "") and t.name or ns.L["PA_CUSTOM_BAR"]
end

-- Pixel perfect -------------------------------------------------------------------------------------------------------
-- Taille d'un pixel physique dans le repere d'UIParent (les rangees y sont posees a l'echelle 1)
local function PX()
  return (ns.PixelUnit and ns.PixelUnit(UIParent)) or 1
end
local function Snap(v, px)
  px = px or PX()
  return math.floor((v or 0) / px + 0.5) * px
end
local function SnapMin(v, px)
  px = px or PX()
  return math.max(px, Snap(v, px))
end

-- Geometrie : nombre max effectif = min(max total, par rangee x rangees) ; tailles calees au pixel
local function Geometry(grp)
  local px = PX()
  local size    = SnapMin(grp.iconSize or 30, px)
  local spacing = Snap(grp.iconSpacing or 4, px)
  local rowGap  = Snap(grp.rowSpacing or 14, px)
  local perRow  = math.max(1, grp.maxAuras or 12)
  local rows    = math.max(1, grp.numRows or 1)
  local maxTot  = math.max(1, grp.maxTotal or perRow * rows)
  local eff     = math.min(maxTot, perRow * rows)
  local usedRows = math.max(1, math.ceil(eff / perRow))
  local cols    = math.min(perRow, eff)
  return {
    px = px, size = size, spacing = spacing, rowGap = rowGap, perRow = perRow, eff = eff,
    w = math.max(px, cols * (size + spacing) - spacing),
    h = math.max(px, usedRows * (size + rowGap) - rowGap),
  }
end

-- growDirection / growUpward -> coin de depart du flow layout natif
local function FlowParams(growDirection, growUpward)
  local growLeft = growDirection == "LEFT"
  local anchor
  if growUpward then
    anchor = growLeft and "BOTTOMRIGHT" or "BOTTOMLEFT"
  else
    anchor = growLeft and "TOPRIGHT" or "TOPLEFT"
  end
  return anchor, growLeft and -1 or 1, growUpward and 1 or -1
end

-- Style commun (fausses icones et boutons natifs) -----------------------------------------------------------------
-- Ancrage d'une region, refait seulement si la valeur change (cle) : en instance, un ancrage qui touche le bouton
-- natif peut etre refuse ; un ancrage inchange ne fait aucun appel, le reste du style passe quand meme.
-- pts = { { point, rel, relPoint, x, y }, ... }. Renvoie false si refuse (style reporte, cf. Deferred).
local function Anchor(region, key, pts)
  if region._aishAnc == key then return true end
  local ok = pcall(function()
    region:ClearAllPoints()
    for _, p in ipairs(pts) do region:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
  end)
  if ok then region._aishAnc = key end
  return ok
end

-- Format du texte de duree : "10", "2m", "2h", "2d" (sans espace), arrondi au-dessus comme les buffs de Blizzard.
-- Boutons natifs : formateur evalue par le moteur (duree secrete en combat) ; fausses icones : meme regle en Lua.
local HOURS_AT, DAYS_AT = 5401, 129601
local durationFormatter
local function DurationFormatter()
  if durationFormatter ~= nil then return durationFormatter or nil end
  durationFormatter = false
  local SU, E = C_StringUtil, Enum
  if SU and SU.CreateNumericRuleFormatter and E and E.NumericRuleFormatRounding then
    local Up = E.NumericRuleFormatRounding.Up
    local f = SU.CreateNumericRuleFormatter()
    if pcall(f.SetBreakpoints, f, {
      { threshold = 0, format = "%d", step = 1, rounding = Up },
      { threshold = 90, format = "%dm", step = 60, rounding = Up, components = { { div = 60 } } },
      { threshold = HOURS_AT, format = "%dh", step = 3600, rounding = Up, components = { { div = 3600 } } },
      { threshold = DAYS_AT, format = "%dd", step = 86400, rounding = Up, components = { { div = 86400 } } },
    }) then durationFormatter = f end
  end
  if not durationFormatter and SU and SU.CreateSecondsFormatter and E and E.SecondsFormatterInterval
     and C_CurveUtil and C_CurveUtil.CreateCurve then
    -- Repli : unites d'une lettre, espaces retires
    pcall(function()
      local curve = C_CurveUtil.CreateCurve()
      curve:AddPoint(61, E.SecondsFormatterInterval.Minutes)
      curve:AddPoint(3601, E.SecondsFormatterInterval.Hours)
      curve:AddPoint(86401, E.SecondsFormatterInterval.Days)
      local f = SU.CreateSecondsFormatter()
      f:SetDefaultAbbreviation(E.SecondsFormatterAbbreviation.OneLetter)
      f:SetMinInterval(E.SecondsFormatterInterval.Seconds)
      f:SetMaxIntervalCurve(curve)
      f:SetDesiredUnitCount(1)
      if f.SetStripIntervalWhitespace and E.SecondsFormatterIntervalWhitespace then
        f:SetStripIntervalWhitespace(E.SecondsFormatterIntervalWhitespace.Strip)
      end
      durationFormatter = f
    end)
  end
  return durationFormatter or nil
end
local function FormatRemaining(s)
  if s >= DAYS_AT then return math.ceil(s / 86400) .. "d" end
  if s >= HOURS_AT then return math.ceil(s / 3600) .. "h" end
  if s >= 90 then return math.ceil(s / 60) .. "m" end
  return tostring(math.max(0, math.ceil(s)))
end

-- Texte de duree (FontString propre, contour au choix dont SLUG)
local function StyleDuration(fs, slug, host, grp, px)
  ns.ApplyTextOutlineStyle(fs, slug, grp.durationFont or FONT_DEFAULT,
    math.floor((grp.durationFontSize or 10) + 0.5), grp.durationOutlineStyle or "OUTLINE")
  local c = grp.durationColor or { 1, 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  fs:SetJustifyH("CENTER")
  local anc, rel = grp.durationAnchor or "TOP", grp.durationRelPoint or "BOTTOM"
  local ox, oy = Snap(grp.durationOffX or 0, px), Snap(grp.durationOffY or -2, px)
  return Anchor(fs, anc .. rel .. ox .. "," .. oy, { { anc, host, rel, ox, oy } })
end

local function ZoomCoords(grp)
  local z = math.max(0, math.min(0.4, grp.iconZoom or 0.08))
  return z, 1 - z, z, 1 - z
end

-- Bordure : epaisseur en pixels physiques (1 = un pixel net), texture calee sur la grille
local function PlaceBorder(tex, host, grp, px)
  local off = math.max(0, math.floor((grp.borderSize or 1) + 0.5)) * px
  if tex.SetSnapToPixelGrid then pcall(tex.SetSnapToPixelGrid, tex, false); pcall(tex.SetTexelSnappingBias, tex, 0) end
  local ok = Anchor(tex, "b" .. off, { { "TOPLEFT", host, "TOPLEFT", -off, off },
                                       { "BOTTOMRIGHT", host, "BOTTOMRIGHT", off, -off } })
  return off > 0, ok
end

local function StyleBorder(tex, host, grp, colored, dispelName, px)
  local has, ok = PlaceBorder(tex, host, grp, px)
  if grp.showBorder == false or not has then tex:Hide(); return ok end
  if colored then
    local c = DEBUFF_TYPE_COLORS[dispelName or "none"] or DEBUFF_TYPE_COLORS.none
    tex:SetVertexColor(c[1], c[2], c[3], 1)
  else
    local c = grp.borderColor or { 0, 0, 0, 1 }
    tex:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
  end
  tex:Show()
  return ok
end

local function StyleCount(fs, slug, host, grp, px)
  ns.ApplyTextOutlineStyle(fs, slug, grp.countFont or FONT_DEFAULT,
    math.floor((grp.countFontSize or 11) + 0.5), grp.countOutlineStyle)
  local c = grp.countColor or { 1, 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
  local anc, rel = grp.countAnchor or "BOTTOMRIGHT", grp.countRelPoint or "BOTTOMRIGHT"
  local ox, oy = Snap(grp.countOffX or -1, px), Snap(grp.countOffY or 1, px)
  return Anchor(fs, anc .. rel .. ox .. "," .. oy, { { anc, host, rel, ox, oy } })
end

-- Icones de l'apercu / du mode test (Lua, jamais de vraie aura) ----------------------------------------------------
-- Compte a rebours des fausses icones (Lua : rien de secret), un seul ticker pour toutes
local fakeTicking = {}
local fakeTicker = CreateFrame("Frame")
fakeTicker:Hide()
local fakeElapsed = 0
fakeTicker:SetScript("OnUpdate", function(self, e)
  fakeElapsed = fakeElapsed + e
  if fakeElapsed < 0.2 then return end
  fakeElapsed = 0
  local now, any = GetTime(), false
  for icon in pairs(fakeTicking) do
    if icon:IsShown() and icon._exp then
      any = true
      local left = icon._exp - now
      if left <= 0 then
        icon._exp = now + icon._dur   -- boucle : l'apercu ne se vide pas
        icon.cooldown:SetCooldown(now, icon._dur)
        left = icon._dur
      end
      icon.dur:SetText(FormatRemaining(left))
    else
      fakeTicking[icon] = nil
    end
  end
  if not any then self:Hide() end
end)

local function CreateFakeIcon(parent)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(30, 30)
  f.bg = f:CreateTexture(nil, "BACKGROUND")
  f.bg:SetAllPoints()
  f.bg:SetColorTexture(DARK, DARK, DARK, 0.85)
  f.border = f:CreateTexture(nil, "BACKGROUND", nil, -1)
  f.border:SetColorTexture(1, 1, 1, 1)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetAllPoints()
  f.cooldown = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
  f.cooldown:SetAllPoints(f)
  f.cooldown:SetDrawEdge(false)
  f.cooldown:SetHideCountdownNumbers(true)
  local raised = CreateFrame("Frame", nil, f)
  raised:SetAllPoints()
  raised:SetFrameLevel(f.cooldown:GetFrameLevel() + 1)
  f.dur = raised:CreateFontString(nil, "OVERLAY")
  f.durSlug = ns.CreateSlugRing(raised, f.dur)
  f.count = raised:CreateFontString(nil, "OVERLAY")
  f.countSlug = ns.CreateSlugRing(raised, f.count)
  ns.ApplyTextOutlineStyle(f.count, f.countSlug, FONT_DEFAULT, 10, nil)
  f.count:SetJustifyH("RIGHT")
  f:Hide()
  return f
end

local function ApplyFake(icon, a, grp, isDebuff, geo)
  local px = (ns.PixelUnit and ns.PixelUnit(icon)) or geo.px
  icon:SetSize(geo.size, geo.size)
  local tex = a.icon
  if a.spellId and C_Spell and C_Spell.GetSpellTexture then
    local ok, t = pcall(C_Spell.GetSpellTexture, a.spellId)
    if ok and t then tex = t end
  end
  icon.icon:SetTexture(tex or 134400)
  icon.icon:SetTexCoord(ZoomCoords(grp))
  StyleBorder(icon.border, icon, grp, isDebuff and grp.dispelColors ~= false, a.dispelName, px)
  icon.count:SetText((a.applications or 0) > 1 and a.applications or "")
  StyleCount(icon.count, icon.countSlug, icon, grp, px)
  StyleDuration(icon.dur, icon.durSlug, icon, grp, px)
  local cd = icon.cooldown
  cd:SetReverse(grp.reverseSwipe == true)
  cd:SetDrawSwipe(grp.showSwipe ~= false)
  cd:SetSwipeColor(0, 0, 0, 0.7)
  if a.duration > 0 then
    local start = GetTime() - (a.duration - a.remaining)
    cd:SetCooldown(start, a.duration)
    icon._dur, icon._exp = a.duration, start + a.duration
    icon.dur:SetText(FormatRemaining(a.remaining))
    icon.dur:SetShown(grp.showDuration ~= false)
    fakeTicking[icon] = true
    fakeTicker:Show()
  else
    cd:Clear()
    icon._exp = nil
    icon.dur:SetText("")
    icon.dur:Hide()
  end
  icon:Show()
end

-- Fausses auras : sorts courants (icone lue sur le client, repli sur l'icone fixe)
local FAKE_BUFFS = {
  { spellId = 1459,  icon = 135932, duration = 3600, remaining = 3100 },
  { spellId = 21562, icon = 135987, duration = 3600, remaining = 2400 },
  { spellId = 1126,  icon = 136078, duration = 3600, remaining = 1750 },
  { spellId = 6673,  icon = 132333, duration = 3600, remaining = 900 },
  { spellId = 10060, icon = 135939, duration = 20,   remaining = 14 },
  { spellId = 17,    icon = 135940, duration = 15,   remaining = 9, applications = 3 },
  { spellId = 139,   icon = 135953, duration = 15,   remaining = 6 },
  { spellId = 19705, icon = 136000, duration = 3600, remaining = 2700 },
}
local FAKE_DEBUFFS = {
  { spellId = 589,   icon = 136207, duration = 16, remaining = 11, dispelName = "Magic" },
  { spellId = 980,   icon = 136139, duration = 18, remaining = 8,  dispelName = "Curse" },
  { spellId = 2818,  icon = 132290, duration = 12, remaining = 5,  dispelName = "Poison", applications = 4 },
  { spellId = 55095, icon = 237522, duration = 24, remaining = 17, dispelName = "Disease" },
  { spellId = 772,   icon = 132155, duration = 15, remaining = 10 },
  { spellId = 57723, icon = 136090, duration = 600, remaining = 420 },
}

-- Barre custom avec liste de sorts : ses fausses auras montrent ses propres sorts
local function FakeList(id)
  local isDebuff = Kind(id) == "debuffs"
  local base = isDebuff and FAKE_DEBUFFS or FAKE_BUFFS
  local spells = not IsBase(id) and V(id, "spells")
  if type(spells) ~= "table" or #spells == 0 then return base end
  local out = {}
  for i, sid in ipairs(spells) do
    local b = base[(i - 1) % #base + 1]
    out[i] = { spellId = sid, icon = 134400, duration = b.duration, remaining = b.remaining,
               applications = b.applications, dispelName = b.dispelName }
  end
  return out
end

local function FillFake(pool, parent, count, id)
  local grp, isDebuff = Grp(id), Kind(id) == "debuffs"
  local geo = Geometry(grp)
  local list = FakeList(id)
  for i = #pool + 1, count do pool[i] = CreateFakeIcon(parent) end
  local anchor, hDir, vDir = FlowParams(grp.growDirection, grp.growUpward == true)
  for i = 1, count do
    local icon = pool[i]
    ApplyFake(icon, list[(i - 1) % #list + 1], grp, isDebuff, geo)
    local r = math.floor((i - 1) / geo.perRow)
    local c = (i - 1) - r * geo.perRow
    icon:ClearAllPoints()
    icon:SetPoint(anchor, parent, anchor, hDir * c * (geo.size + geo.spacing), vDir * r * (geo.size + geo.rowGap))
  end
  for i = count + 1, #pool do pool[i]:Hide() end
end

-- Rendu natif -------------------------------------------------------------------------------------------------------
local SORTMETHOD    = _G.AuraContainerSortMethod
local SORTDIRECTION = _G.AuraContainerSortDirection
local BORDER_STYLE  = _G.AuraButtonBorderStyle

local function SortParams(sortMode, reverseSort)
  if not SORTMETHOD then return nil, nil end
  local method
  if sortMode == "shortFirst" or sortMode == "longFirst" then
    method = SORTMETHOD.Expiration
  elseif sortMode == "alpha" then
    method = SORTMETHOD.Name
  elseif sortMode == "playerFirst" then
    method = SORTMETHOD.UnitFrameDebuff or SORTMETHOD.Default
  else -- index : ordre Blizzard
    method = SORTMETHOD.AuraInstanceIDOnly or SORTMETHOD.Default
  end
  local reverse = (sortMode == "longFirst") ~= (reverseSort == true)
  return method, SORTDIRECTION and (reverse and SORTDIRECTION.Reverse or SORTDIRECTION.Normal)
end

-- Etat par barre : row, container, pool, groups = {[cle] = true}, active = {[cle] = true}, ench, fake, mover, anchor
local S = {}
local frame, eventFrame
local CreateMover   -- plus bas

local function CanAccess(btn)
  local ok, can = pcall(function() return btn.CanBeAccessedInContext and btn:CanBeAccessedInContext() end)
  return ok and can
end

-- Cree une fois par bouton (initializeFrame) : icone, bordures, cooldown, textes. Tout est ancre sur `host`, un
-- cadre de l'addon colle au bouton : les reglages suivants ne touchent plus le bouton natif (refuse en instance).
local function CreateNativeWidgets(btn, isDebuff)
  local host = CreateFrame("Frame", nil, btn)
  host:SetAllPoints(btn)
  btn._aishHost = host

  local icon = btn:CreateTexture(nil, "ARTWORK")
  icon:SetAllPoints(host)
  icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  btn:SetIcon(icon)   -- texture posee par Blizzard
  btn._aishIcon = icon

  local border = btn:CreateTexture(nil, "BACKGROUND")
  border:SetColorTexture(1, 1, 1, 1)
  btn._aishBorder = border

  -- Bordure des debuffs : couleur du type de dissipation posee par Blizzard (dispelName secret en combat)
  local dispel = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
  dispel:SetColorTexture(1, 1, 1, 1)
  btn._aishDispel = dispel
  if isDebuff and BORDER_STYLE and BORDER_STYLE.Color then
    pcall(btn.SetAuraBorder, btn, dispel, {
      style = BORDER_STYLE.Color, showWhenHarmful = true, showWhenHelpful = false, showWithoutDispelType = true,
    })
  end

  local bg = btn:CreateTexture(nil, "BACKGROUND", nil, -2)
  bg:SetAllPoints(host)
  bg:SetColorTexture(DARK, DARK, DARK, 1)

  local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
  cd:SetAllPoints(host)
  cd:SetDrawEdge(false)
  btn:SetDurationCooldown(cd)
  btn._aishCD = cd

  -- Textes au-dessus du balayage
  local raised = CreateFrame("Frame", nil, btn)
  raised:SetAllPoints(host)
  raised:SetFrameLevel(cd:GetFrameLevel() + 1)

  -- Duree : texte du moteur avec notre format ; sans l'API, repli sur le compte a rebours du widget Cooldown
  local dur = raised:CreateFontString(nil, "OVERLAY")
  btn._aishDurSlug = ns.CreateSlugRing(raised, dur)
  ns.ApplyTextOutlineStyle(dur, btn._aishDurSlug, FONT_DEFAULT, 10, "OUTLINE")
  btn._aishDur = dur
  local fmt = DurationFormatter()
  local okDur = btn.SetDurationText
    and ((fmt and pcall(btn.SetDurationText, btn, dur, { textFormatter = fmt }))
         or pcall(btn.SetDurationText, btn, dur, {}))
  btn._aishDurNative = okDur and true or false
  cd:SetHideCountdownNumbers(okDur and true or false)
  if not okDur then dur:Hide() end

  -- Police posee AVANT SetApplicationCount ("Font not set" sinon)
  local cnt = raised:CreateFontString(nil, "OVERLAY", nil, 7)
  btn._aishCountSlug = ns.CreateSlugRing(raised, cnt)
  ns.ApplyTextOutlineStyle(cnt, btn._aishCountSlug, FONT_DEFAULT, 11, nil)
  cnt:SetJustifyH("RIGHT")
  btn:SetApplicationCount(cnt, {})
  btn._aishCount = cnt
end

-- Repli sans texte de duree natif : compte a rebours du widget Cooldown (format du jeu)
local function StyleCooldownText(cd, host, grp, px)
  local font  = grp.durationFont or FONT_DEFAULT
  local fsize = math.floor((grp.durationFontSize or 10) + 0.5)
  local color = grp.durationColor or { 1, 1, 1, 1 }
  local anc, rel = grp.durationAnchor or "TOP", grp.durationRelPoint or "BOTTOM"
  local ox, oy = Snap(grp.durationOffX or 0, px), Snap(grp.durationOffY or -2, px)
  for i = 1, cd:GetNumRegions() do
    local r = select(i, cd:GetRegions())
    if r and r:IsObjectType("FontString") then
      pcall(r.SetFont, r, font, fsize, "OUTLINE")
      pcall(r.SetTextColor, r, color[1], color[2], color[3], color[4] or 1)
      Anchor(r, anc .. rel .. ox .. "," .. oy, { { anc, host, rel, ox, oy } })
    end
  end
end

-- Style courant sur un bouton deja cree (initializeFrame n'est appele qu'une fois par bouton).
-- Renvoie false si une partie a ete refusee (contexte restreint) : reprise a la levee des restrictions.
local function StyleNative(btn, id)
  local host = btn._aishHost
  if not host then return true end
  local grp, isDebuff = Grp(id), Kind(id) == "debuffs"
  local px = PX()
  local done = true
  local function Try(fn, ...)
    local ok, res = pcall(fn, ...)
    if not ok or res == false then done = false end
  end
  -- Taille du bouton : posee par l'addon (le flow layout ne dimensionne pas les boutons), refaite si elle change
  local size = Geometry(grp).size
  if btn._aishSize ~= size then
    if pcall(btn.SetSize, btn, size, size) then btn._aishSize = size else done = false end
  end
  if btn._aishIcon then Try(btn._aishIcon.SetTexCoord, btn._aishIcon, ZoomCoords(grp)) end
  local colored = isDebuff and grp.dispelColors ~= false
  if btn._aishBorder then
    Try(function()
      local ok = StyleBorder(btn._aishBorder, host, grp, false, nil, px)
      if colored then btn._aishBorder:Hide() end
      return ok
    end)
  end
  if btn._aishDispel then
    Try(function()
      local has, ok = PlaceBorder(btn._aishDispel, host, grp, px)
      btn._aishDispel:SetAlpha((colored and has and grp.showBorder ~= false) and 1 or 0)
      return ok
    end)
  end
  local cd = btn._aishCD
  if cd then
    Try(cd.SetReverse, cd, grp.reverseSwipe == true)
    Try(cd.SetDrawSwipe, cd, grp.showSwipe ~= false)
    Try(cd.SetSwipeColor, cd, 0, 0, 0, 0.7)
  end
  if btn._aishDurNative then
    Try(StyleDuration, btn._aishDur, btn._aishDurSlug, host, grp, px)
    Try(btn._aishDur.SetShown, btn._aishDur, grp.showDuration ~= false)
  elseif cd then
    Try(cd.SetHideCountdownNumbers, cd, grp.showDuration == false)
    Try(StyleCooldownText, cd, host, grp, px)
  end
  if btn._aishCount then Try(StyleCount, btn._aishCount, btn._aishCountSlug, host, grp, px) end
  -- Reglages du bouton lui-meme : seulement quand il est accessible
  if CanAccess(btn) then
    pcall(btn.SetMouseMotionEnabled, btn, grp.showTooltips ~= false)
    local cancel = not isDebuff and grp.rightClickCancel ~= false
    if cancel and btn.SetCancelAuraButtons then pcall(btn.SetCancelAuraButtons, btn, "RightButtonUp") end
    pcall(btn.SetMouseClickEnabled, btn, cancel)
    btn._aishMouseKey = tostring(grp.showTooltips) .. tostring(cancel)
  else
    local cancel = not isDebuff and grp.rightClickCancel ~= false
    if btn._aishMouseKey ~= tostring(grp.showTooltips) .. tostring(cancel) then done = false end
  end
  btn._aishRefused = not done or nil
  return done
end

local function InitButton(id)
  return function(btn)
    if pcall(CreateNativeWidgets, btn, Kind(id) == "debuffs") then
      local pool = S[id].pool
      pool[#pool + 1] = btn
    end
    if StyleNative(btn, id) == false then S[id].deferred = true end
  end
end

-- Etat (rangee + poignee) d'une barre, cree au premier besoin
local function State(id)
  local st = S[id]
  if st then return st end
  st = { pool = {}, groups = {}, active = {}, fake = {}, alpha = 1 }
  S[id] = st
  local name = (id == "buffs" and "AishCorePlayerBuffs") or (id == "debuffs" and "AishCorePlayerDebuffs")
    or ("AishCorePlayerAuraBar_" .. id)
  st.row = CreateFrame("Frame", name, UIParent)
  st.row:SetFrameStrata("LOW")
  st.row:SetClampedToScreen(true)
  st.row:SetSize(30, 30)
  st.row:Hide()
  CreateMover(id)
  return st
end

local function EnsureContainer(id)
  local st = State(id)
  if st.container then return st.container end
  if st.failed then return nil end
  if InCombatLockdown() then return nil end
  if C_AddOns and C_AddOns.IsAddOnLoaded and not C_AddOns.IsAddOnLoaded("Blizzard_AuraContainer") then
    pcall(C_AddOns.LoadAddOn, "Blizzard_AuraContainer")
  end
  local ok, c = pcall(CreateFrame, "AuraContainer", nil, st.row, "CustomAuraContainerTemplate")
  if not ok or not c then st.failed = true; return nil end
  st.container = c
  c:SetSize(8, 8)   -- redimensionne par le flow layout
  -- Ordre requis : SetEnabled / SetUnit / Show avant AddAuraGroup
  pcall(c.SetEnabled, c, true)
  pcall(c.SetUnit, c, "player")
  c:Show()
  return c
end

local function SetGroupCap(c, key, cap)
  if c.SetAuraGroupEnabled and cap > 0 then pcall(c.SetAuraGroupEnabled, c, key, true) end
  pcall(c.SetAuraGroupMaxFrameCount, c, key, cap)
  if c.SetAuraGroupEnabled and cap <= 0 then pcall(c.SetAuraGroupEnabled, c, key, false) end
end

-- Sorts d'une barre custom : IDs saisis + variantes de meme nom (Data/SpellHomonyms.lua, ex. talent -> buff)
local function SpellSet(id)
  local set = {}
  local list = V(id, "spells")
  if type(list) ~= "table" then return set end
  local hom = ns.SpellHomonyms or {}
  for _, sid in ipairs(list) do
    sid = tonumber(sid)
    if sid then
      set[sid] = true
      for _, v in ipairs(hom[sid] or {}) do set[v] = true end
    end
  end
  return set
end
local function SetSig(set)
  local ids = {}
  for sid in pairs(set) do ids[#ids + 1] = sid end
  table.sort(ids)
  return table.concat(ids, ",")
end
local function CatsOf(id)
  local out = {}
  local cats = V(id, "cats")
  if type(cats) ~= "table" then return out end
  for _, c in ipairs(PA.CATEGORIES[Kind(id)]) do
    if cats[c.token] then out[#out + 1] = c.token end
  end
  return out
end

-- Groupes d'auras d'une barre : { key, filter, cand }. Cle = signature complete (filtre et candidats sont figes a la
-- declaration du groupe) : un reglage qui change declare un nouveau groupe, l'ancien est coupe.
local function GroupSpecs(id)
  local grp = Grp(id)
  local kind = Kind(id)
  local base = kind == "debuffs" and "HARMFUL" or "HELPFUL"
  local mine = grp.onlyPlayer and "|PLAYER" or ""
  local maxDur
  local sec = not IsBase(id) and tonumber(grp.maxDurationSec) or 0
  if sec and sec > 0 then
    maxDur = sec                 -- regle native : exclut aussi les permanentes
  elseif grp.hidePermanent then
    maxDur = math.huge           -- n'exclut que les auras sans duree
  end
  local specs = {}
  local function Add(tag, filter, cand)
    if maxDur then cand.maxDuration = maxDur end
    specs[#specs + 1] = { key = "aishPA_" .. id .. "|" .. tag .. "|" .. filter .. "|" .. tostring(maxDur or 0),
                          filter = filter, cand = cand }
  end
  if IsBase(id) then
    -- Zone de base : moins ce qu'affichent les barres custom du meme type ("Retirer de la barre principale")
    local exclude, negs = {}, {}
    for _, cid in ipairs(CustomIds()) do
      if Kind(cid) == kind and V(cid, "enabled") ~= false and V(cid, "removeFromMain") ~= false then
        for sid in pairs(SpellSet(cid)) do exclude[sid] = true end
        for _, tok in ipairs(CatsOf(cid)) do negs[tok] = true end
      end
    end
    local negList = {}
    for tok in pairs(negs) do negList[#negList + 1] = "!" .. tok end
    table.sort(negList)
    local filter = base .. mine .. (#negList > 0 and ("|" .. table.concat(negList, "|")) or "")
    local cand = {}
    local sig = SetSig(exclude)
    if sig ~= "" then cand.excludeSpellIDs = exclude end
    Add("main#" .. sig, filter, cand)
  else
    local set = SpellSet(id)
    local sig = SetSig(set)
    local cats = CatsOf(id)
    if sig ~= "" then Add("spells#" .. sig, base .. mine, { includeSpellIDs = set }) end
    for _, tok in ipairs(cats) do Add("cat", base .. mine .. "|" .. tok, {}) end
    -- Sans sort ni categorie : tout le type (comme la zone de base)
    if sig == "" and #cats == 0 then Add("all", base .. mine, {}) end
  end
  return specs
end

-- Enchantements d'arme temporaires (huiles, pierres, impregnations) : source native du conteneur des buffs de base.
-- Declaration definitive (aucun retrait possible cote addon) : decocher prend effet au /reload.
local ENCH_SLOTS = { "MainHand", "OffHand", "Ranged" }
local function DeclareEnchants(c, id, layout)
  local st = S[id]
  local slotEnum = _G.AuraContainerItemEnchantmentSlot
  if not (slotEnum and c.AddItemEnchantment) then return end
  if not st.ench then
    st.ench = true
    for _, name in ipairs(ENCH_SLOTS) do
      local slot = slotEnum[name]
      if slot ~= nil then
        pcall(c.AddItemEnchantment, c, slot, {
          initializeFrame = function(btn) btn._aishEnchant = true; InitButton(id)(btn) end, hidePermanent = true })
      end
    end
  end
  local l = CopyTable(layout)
  local placement = _G.CustomAuraContainerItemEnchantmentPlacement
  if placement then l.placement = placement.BeforeAuraGroups end
  if c.SetItemEnchantmentLayout then pcall(c.SetItemEnchantmentLayout, c, l) end
  local sm = _G.AuraContainerItemEnchantmentSortMethod
  if sm and c.SetItemEnchantmentSortMethod and SORTDIRECTION then
    pcall(c.SetItemEnchantmentSortMethod, c, sm.Slot, SORTDIRECTION.Reverse)
  end
end

local function ConfigureNative(id)
  local st, grp = State(id), Grp(id)
  local c = EnsureContainer(id)
  if not c then return end
  local geo = Geometry(grp)
  local sortMethod, sortDirection = SortParams(grp.sortMode, grp.reverseSort)
  local anchor, hDir, vDir = FlowParams(grp.growDirection, grp.growUpward == true)
  local cap = (grp.enabled ~= false) and geo.eff or 0
  local want = {}
  local gen = "|g" .. (st.gen or 0)   -- generation : groupes redeclares quand un restyle est refuse (plus bas)
  for i, spec in ipairs(GroupSpecs(id)) do
    spec.key = spec.key .. gen
    local layout = {
      elementSpacing = geo.spacing, lineSpacing = geo.rowGap,
      elementWidth = geo.size, elementHeight = geo.size,
      groupSpacing = 0, groupLineSpacing = geo.rowGap, layoutIndex = i,
    }
    if not st.groups[spec.key] then
      local ok = pcall(c.AddAuraGroup, c, spec.key, spec.filter, {
        maxFrameCount = geo.eff, candidateFilters = spec.cand,
        sortMethod = sortMethod, sortDirection = sortDirection,
        layout = layout, initializeFrame = InitButton(id),
      })
      if ok then st.groups[spec.key] = true end
    else
      pcall(c.SetAuraGroupSortMethod, c, spec.key, sortMethod, sortDirection)
      pcall(c.SetAuraGroupLayout, c, spec.key, layout)
    end
    want[spec.key] = true
    if i == 1 and id == "buffs" and not ns.IsForever and (grp.showEnchants ~= false or st.ench) then
      -- Forever : impregnations invisibles pour le conteneur natif, la frame d'enchantements de Blizzard reste
      pcall(DeclareEnchants, c, id, layout)
    end
  end
  for k in pairs(st.groups) do SetGroupCap(c, k, want[k] and cap or 0) end
  st.active = want

  pcall(c.SetFlowLayoutAnchorPoint, c, anchor)
  pcall(c.SetFlowLayoutAxis, c, 0)   -- 0 = horizontal
  pcall(c.SetFlowLayoutGrowthDirection, c, hDir, vDir)
  pcall(c.SetFlowLayoutMaximumLineSize, c, (geo.size + geo.spacing) * geo.perRow - geo.spacing + geo.px / 2)
  if st.cAnchor ~= anchor then
    if pcall(function() c:ClearAllPoints(); c:SetPoint(anchor, st.row, anchor, 0, 0) end) then st.cAnchor = anchor end
  end
  st.deferred = nil
  for _, btn in ipairs(st.pool) do
    if StyleNative(btn, id) == false then st.deferred = true end
  end
  -- Boutons qui refusent leurs reglages (contexte restreint, ex. en instance) : nouveaux groupes declares peu apres
  -- le dernier reglage ; leurs boutons sont styles a leur creation (initializeFrame), les anciens groupes coupes.
  if st.deferred then
    st.regenToken = (st.regenToken or 0) + 1
    local token = st.regenToken
    C_Timer.After(0.6, function()
      if st.regenToken ~= token or st.dead or not st.deferred or InCombatLockdown() then return end
      st.gen = (st.gen or 0) + 1
      local keep = {}
      for _, btn in ipairs(st.pool) do
        if btn._aishEnchant then keep[#keep + 1] = btn end   -- enchantements : jamais redeclares
      end
      st.pool = keep
      st.deferred = nil
      ConfigureNative(id)
    end)
  end
end

-- Barre supprimee : le conteneur ne peut pas etre detruit, tous ses groupes sont coupes et il est masque
local function Retire(id)
  local st = S[id]
  if not st then return end
  if st.container then
    for k in pairs(st.groups) do SetGroupCap(st.container, k, 0) end
    pcall(st.container.Hide, st.container)
  end
  st.row:Hide()
  if st.mover then st.mover:Hide() end
  for _, icon in ipairs(st.fake) do icon:Hide() end
  st.dead = true
end

-- Cadres Blizzard : masques tant que le module affiche les auras (Hide + re-Hide sur Show, sans taint) --------------
local blizzHooked, blizzHidden = false, false
local function OwnsDisplay()
  if not (Enabled() and RV("hideBlizzard") ~= false) then return false end
  -- Jamais sans rendu natif : le joueur perdrait ses buffs
  return (S.buffs and S.buffs.container ~= nil) or (S.debuffs and S.debuffs.container ~= nil)
end
-- Forever : TemporaryEnchantFrame reste affiche (les impregnations n'y passent pas par le conteneur natif)
local function BlizzFrames()
  return _G.BuffFrame, _G.DebuffFrame
end
local function SyncBlizzard()
  if OwnsDisplay() then
    blizzHidden = true
    for _, f in ipairs({ BlizzFrames() }) do if f then f:Hide() end end
    if not blizzHooked then
      blizzHooked = true
      for _, f in ipairs({ BlizzFrames() }) do
        if f then
          hooksecurefunc(f, "Show", function(self) if OwnsDisplay() then self:Hide() end end)
          hooksecurefunc(f, "SetShown", function(self, shown) if shown and OwnsDisplay() then self:Hide() end end)
        end
      end
    end
  elseif blizzHidden then
    blizzHidden = false
    for _, f in ipairs({ BlizzFrames() }) do if f then f:Show() end end
  end
end

-- Position : decalage du coin de depart (FlowParams) par rapport a un point de l'ecran (9 points) ------------------
local function CornerXY(l, r, t, b, p)
  local x = p:find("LEFT") and l or (p:find("RIGHT") and r) or (l + r) / 2
  local y = p:find("TOP") and t or (p:find("BOTTOM") and b) or (t + b) / 2
  return x, y
end
local function OffsetsFromRow(row, point, screenPoint)
  local l, r, t, b = row:GetLeft(), row:GetRight(), row:GetTop(), row:GetBottom()
  if not (l and r and t and b) then return nil end
  local k = row:GetEffectiveScale() / UIParent:GetEffectiveScale()
  local rx, ry = CornerXY(l * k, r * k, t * k, b * k, point)
  local ux, uy = CornerXY(0, UIParent:GetWidth(), UIParent:GetHeight(), 0, screenPoint or point)
  return math.floor(rx - ux + 0.5), math.floor(ry - uy + 0.5)
end

local testMode = false
local moveMode = false   -- bouton "Deplacer les auras" : poignees sans fausses auras
-- Barre en cours d'edition dans le GUI : ses fausses auras a l'ecran (les vraies ne suivent les reglages qu'au /reload)
local editId
local pendingApply = false

local function ShouldShowRow(id)
  if not Enabled() or not Exists(id) then return false end
  if V(id, "enabled") == false then return false end
  if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then return false end
  return true
end

-- Poignee de deplacement : mode test ou deplacement, sur la page des auras du joueur seulement (ns.DragGuard)
CreateMover = function(id)
  local st = S[id]
  local m = CreateFrame("Frame", nil, st.row)
  m:SetAllPoints(st.row)
  -- Au-dessus des boutons natifs (qui captent la souris pour leurs infobulles) : strate propre a la poignee
  m:SetFrameStrata("HIGH")
  if m.SetFixedFrameStrata then m:SetFixedFrameStrata(true) end
  m:SetFrameLevel(50)
  m:EnableMouse(true)
  m:RegisterForDrag("LeftButton")
  local fill = m:CreateTexture(nil, "BACKGROUND")
  fill:SetAllPoints()
  m._fill = fill
  local edges = {}
  for i = 1, 4 do edges[i] = m:CreateTexture(nil, "BORDER") end
  edges[1]:SetPoint("TOPLEFT"); edges[1]:SetPoint("TOPRIGHT")
  edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT")
  edges[3]:SetPoint("TOPLEFT"); edges[3]:SetPoint("BOTTOMLEFT")
  edges[4]:SetPoint("TOPRIGHT"); edges[4]:SetPoint("BOTTOMRIGHT")
  m._edges = edges
  local lbl = m:CreateFontString(nil, "OVERLAY")
  lbl:SetFont(FONT_DEFAULT, 11, "OUTLINE")
  lbl:SetPoint("BOTTOM", m, "TOP", 0, 3)
  m._lbl = lbl
  m:Hide()
  m:SetScript("OnDragStart", function()
    if InCombatLockdown() or not moveMode then return end
    st.row:SetMovable(true)
    pcall(st.row.SetDontSavePosition, st.row, true)
    m._dragging = true
    st.row:StartMoving()
  end)
  m:SetScript("OnDragStop", function()
    if not m._dragging then return end
    m._dragging = false
    st.row:StopMovingOrSizing()
    local x, y = OffsetsFromRow(st.row, st.anchor or "TOPRIGHT", V(id, "screenPoint"))
    local w = WBar(id)
    if x and w then w.x, w.y = x, y end
    PA.ApplySettings()
    if ns.PlayerAurasPagePosChanged then ns.PlayerAurasPagePosChanged() end
  end)
  if ns.Nudge then ns.Nudge.Attach(m, st.row, "playerAuras") end
  st.mover = m
end

local function StyleMover(id)
  local st = S[id]
  local m = st and st.mover
  if not m then return end
  local r, gg, b = ns.HitboxColor()
  local px = PX()
  m._fill:SetColorTexture(r, gg, b, 0.12)
  for i, e in ipairs(m._edges) do
    e:SetColorTexture(r, gg, b, 0.9)
    if i <= 2 then e:SetHeight(px) else e:SetWidth(px) end
  end
  m._lbl:SetText(PA.BarName(id))
  m:EnableMouse(moveMode)   -- mode test seul : cadre visible, souris laissee aux icones
  m:SetShown(not st.dead and (testMode or moveMode) and ShouldShowRow(id))
end

-- Mode test : fausses auras jusqu'au nombre max, rendu natif masque
local function RefreshTest(id)
  local st = S[id]
  if not st then return end
  local on = not st.dead and (testMode or editId == id) and ShouldShowRow(id)
  if st.container then pcall(st.container.SetShown, st.container, not on) end
  if on then
    FillFake(st.fake, st.row, Geometry(Grp(id)).eff, id)
  else
    for _, icon in ipairs(st.fake) do icon:Hide() end
  end
  StyleMover(id)
end

local function ApplyBar(id)
  local st, grp = State(id), Grp(id)
  st.dead = nil
  local geo = Geometry(grp)
  local anchor = FlowParams(grp.growDirection, grp.growUpward == true)
  st.anchor = anchor
  st.row:ClearAllPoints()
  st.row:SetSize(geo.w, geo.h)
  st.row:SetPoint(anchor, UIParent, grp.screenPoint or anchor, Snap(grp.x or 0, geo.px), Snap(grp.y or 0, geo.px))
  st.row:SetShown(ShouldShowRow(id))
  ConfigureNative(id)
  RefreshTest(id)
end

-- Fondu : opacite hors combat / en combat, 100 % au survol, propre a chaque barre ------------------------------------
local FADE_SPEED = 8
local fader = CreateFrame("Frame")
fader:Hide()
local function RowHovered(row)
  if not row:IsVisible() then return false end
  local ok, over = pcall(row.IsMouseOver, row)
  if not ok or (issecretvalue and issecretvalue(over)) then return false end
  return over and true or false
end
local function TargetAlpha(id, row)
  if testMode or moveMode or editId == id or V(id, "fadeEnabled") ~= true then return 1 end
  if V(id, "fadeHover") ~= false and RowHovered(row) then return 1 end
  if InCombatLockdown() then return V(id, "fadeCombatAlpha") or 1 end
  return V(id, "fadeOocAlpha") or 0.3
end
fader:SetScript("OnUpdate", function(_, elapsed)
  local k = 1 - math.exp(-FADE_SPEED * math.min(elapsed, 0.1))
  for id, st in pairs(S) do
    if not st.dead and Exists(id) then
      local target = TargetAlpha(id, st.row)
      local a = st.alpha + (target - st.alpha) * k
      if math.abs(target - a) < 0.005 then a = target end
      st.alpha = a
      st.row:SetAlpha(a)
    end
  end
end)
local function SyncFade()
  local any = false
  for id, st in pairs(S) do
    if Enabled() and not st.dead and Exists(id) and V(id, "fadeEnabled") == true then
      any = true
    else
      st.alpha = 1
      st.row:SetAlpha(1)
    end
  end
  fader:SetShown(any)
end

-- API ------------------------------------------------------------------------------------------------------------------
function PA.Create()
  if frame then return frame end
  frame = true
  for _, id in ipairs(BASE) do State(id) end
  eventFrame = CreateFrame("Frame")
  eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
  eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
  -- Levee des restrictions d'auras (fin de combat, de rencontre, changement de zone) : styles reportes repris
  eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
  eventFrame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
  pcall(eventFrame.RegisterEvent, eventFrame, "ENCOUNTER_END")
  pcall(eventFrame.RegisterEvent, eventFrame, "PET_BATTLE_OPENING_START")
  pcall(eventFrame.RegisterEvent, eventFrame, "PET_BATTLE_CLOSE")
  eventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
      if editId then PA.SetEditPreview(nil) end
      if testMode then PA.SetTest(false) end
      if moveMode then PA.SetMoveMode(false) end
    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_ENTERING_WORLD"
        or event == "ZONE_CHANGED_NEW_AREA" or event == "ENCOUNTER_END" then
      if event == "PLAYER_REGEN_ENABLED" and pendingApply then pendingApply = false; PA.ApplySettings(); return end
      for id, st in pairs(S) do
        if st.deferred and not st.dead then
          st.deferred = nil
          -- Seulement les boutons refuses : tout le pool etait refait a chaque sortie de combat
          for _, btn in ipairs(st.pool) do
            if btn._aishRefused and StyleNative(btn, id) == false then st.deferred = true end
          end
        end
      end
    else
      PA.UpdateVisibility()
    end
  end)
  return frame
end
PA.Init = PA.Create

function PA.UpdateVisibility()
  if not frame then return end
  for id, st in pairs(S) do
    if not st.dead then
      local show = ShouldShowRow(id)
      if st.row:IsShown() ~= show then pcall(st.row.SetShown, st.row, show) end
    end
  end
end

function PA.ApplySettings()
  if not frame then return end
  -- Barres supprimees (ou absentes du profil) : conteneur coupe
  for id in pairs(S) do
    if not Exists(id) and not S[id].dead then Retire(id) end
  end
  if not Enabled() then
    testMode, moveMode = false, false
    for _, st in pairs(S) do
      st.row:Hide()
      if st.container then for k in pairs(st.active) do SetGroupCap(st.container, k, 0) end end
      for _, icon in ipairs(st.fake) do icon:Hide() end
      if st.mover then st.mover:Hide() end
    end
    SyncBlizzard()
    SyncFade()
    if ns.PlayerAurasTestChanged then ns.PlayerAurasTestChanged() end
    return
  end
  local ids = AllIds()
  if InCombatLockdown() then
    for _, id in ipairs(ids) do
      if not (S[id] and S[id].container) then pendingApply = true end   -- conteneurs crees hors combat
    end
  end
  for _, id in ipairs(ids) do ApplyBar(id) end
  SyncBlizzard()
  SyncFade()
end

function PA.SetTest(on)
  on = on and true or false
  if on and (InCombatLockdown() or not Enabled()) then on = false end
  testMode = on
  if frame then for id in pairs(S) do RefreshTest(id) end end
  if ns.PlayerAurasTestChanged then ns.PlayerAurasTestChanged() end
end
function PA.IsTest() return testMode end

-- Apercu d'edition : fausses auras de la barre modifiee (nil = aucune)
function PA.SetEditPreview(id)
  if id and (InCombatLockdown() or not Enabled()) then id = nil end
  if editId == id then return end
  local old = editId
  editId = id
  if old and S[old] then RefreshTest(old) end
  if id and S[id] then RefreshTest(id) end
end

function PA.SetMoveMode(on)
  on = on and true or false
  if on and (InCombatLockdown() or not Enabled()) then on = false end
  moveMode = on
  if frame then for id in pairs(S) do StyleMover(id) end end
  if ns.PlayerAurasTestChanged then ns.PlayerAurasTestChanged() end
end
function PA.IsMoveMode() return moveMode end

function PA.GetRow(id) return S[id] and not S[id].dead and S[id].row or nil end
-- i-eme barre custom (survol a l'ecran, UI/ModuleHoverOverlay.lua)
function PA.CustomIdAt(i) return CustomIds()[i] end

-- Barres custom ---------------------------------------------------------------------------------------------------------
function PA.AddCustom(kind)
  local r = Root()
  r.custom = r.custom or {}
  r.customOrder = r.customOrder or {}
  if #CustomIds() >= PA.MAX_CUSTOM then return nil end
  r.nextCustomId = (r.nextCustomId or 0) + 1
  local id = "c" .. r.nextCustomId
  local n = #CustomIds() + 1
  r.custom[id] = {
    kind = kind == "debuffs" and "debuffs" or "buffs",
    name = (kind == "debuffs" and ns.L["PA_DEBUFFS"] or ns.L["PA_BUFFS"]) .. " " .. n,
    spells = {}, cats = {},
    y = CUSTOM_DEFAULTS.y - (n - 1) * 50,
  }
  r.customOrder[#r.customOrder + 1] = id
  PA.ApplySettings()
  return id
end

function PA.DeleteCustom(id)
  if IsBase(id) then return end
  local r = Root()
  if r.custom then r.custom[id] = nil end
  for i = #(r.customOrder or {}), 1, -1 do
    if r.customOrder[i] == id then table.remove(r.customOrder, i) end
  end
  Retire(id)
  PA.ApplySettings()
end

-- Nom ou ID saisi -> spellID (hors combat, depuis le GUI)
function PA.ResolveSpell(text)
  text = (text or ""):match("^%s*(.-)%s*$")
  if text == "" then return nil end
  local id = tonumber(text:match("spell:(%d+)") or text:match("^(%d+)$"))
  if id then
    local ok = C_Spell and C_Spell.DoesSpellExist and C_Spell.DoesSpellExist(id)
    return (ok or not C_Spell or not C_Spell.DoesSpellExist) and id or nil
  end
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, info = pcall(C_Spell.GetSpellInfo, text)
    if ok and info and info.spellID then return info.spellID end
  elseif GetSpellInfo then
    local _, _, _, _, _, _, sid = GetSpellInfo(text)
    return sid
  end
  return nil
end

-- Changement de direction depuis le GUI : X / Y recalcules pour le nouveau coin de depart, la rangee garde sa place
function PA.ConvertAnchor(id, growDirection, growUpward)
  local st = S[id]
  if not (st and st.row:IsShown() and st.row:GetLeft()) then return end
  local x, y = OffsetsFromRow(st.row, (FlowParams(growDirection, growUpward == true)), V(id, "screenPoint"))
  local w = WBar(id)
  if x and w then w.x, w.y = x, y end
end

-- Nouveau point d'ancrage a l'ecran : X / Y recalcules, la rangee garde sa place
function PA.ConvertScreenPoint(id, screenPoint)
  local st = S[id]
  if not (st and st.row:IsShown() and st.row:GetLeft()) then return end
  local x, y = OffsetsFromRow(st.row, st.anchor or "TOPRIGHT", screenPoint)
  local w = WBar(id)
  if x and w then w.x, w.y = x, y end
end

-- Apercu du GUI : la barre choisie dans le menu, en fausses auras ------------------------------------------------------
local PREVIEW_FILL = 20
function PA.CreatePreview(parent)
  local p = CreateFrame("Frame", nil, parent)
  p.row = CreateFrame("Frame", nil, p)
  p.row:SetPoint("CENTER")
  p.pool = {}
  return p
end

function PA.StylePreview(p, id)
  local grp = Grp(id)
  local geo = Geometry(grp)
  local count = math.min(geo.eff, PREVIEW_FILL)
  local cols = math.min(count, geo.perRow)
  local rows = math.max(1, math.ceil(count / geo.perRow))
  local w = math.max(1, cols * (geo.size + geo.spacing) - geo.spacing)
  local h = math.max(1, rows * (geo.size + geo.rowGap) - geo.rowGap)
  p:SetSize(w, h)
  p.row:SetSize(w, h)
  FillFake(p.pool, p.row, count, id)
  p.row:SetAlpha(grp.enabled == false and 0.35 or 1)
end

-- Textes d'une fausse icone (zones cliquables de l'apercu) : compte a rebours du widget Cooldown, stacks
function PA.PreviewTexts(icon)
  return icon.dur, icon.count
end
