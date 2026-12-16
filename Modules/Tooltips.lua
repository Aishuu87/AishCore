-- Modules/Tooltips.lua : Infobulles. Habillage des infobulles de Blizzard (fond, bordure, police, barre de vie,
-- position), infos ajoutees (unites, objets, sorts) et visibilite selon le combat, globale ou par type.
-- Regles anti-taint (Midnight, secret values) : cf. docs/TOOLTIPS.md.
--   - aucune fonction de Blizzard remplacee : hooksecurefunc / HookScript / TooltipDataProcessor seulement ;
--   - aucun champ ecrit sur leurs cadres : etat dans des tables a cles faibles ;
--   - infobulle masquee = garee dans un cadre cache (SetParent), jamais Hide() ni alpha : elle reste "affichee"
--     pour le jeu (rafraichie par son chemin securise), la reveler = la rendre a son parent ;
--   - toute valeur lue (textes des lignes, noms, GUID...) peut etre secrete : testee avant usage, sinon ignoree.
local addonName, ns = ...

ns.Modules = ns.Modules or {}
local TT = {}
ns.Modules.Tooltips = TT
local L = ns.L

local WHITE = "Interface\\Buttons\\WHITE8x8"
local function Cfg() return ns.GetCfg("tooltips") or {} end
local function On() return Cfg().enabled == true end
TT.Cfg = Cfg

local function Sec(v) return ns.IsSecret(v) end
-- Booleen sur : nil si secret (un test sur un booleen secret plante)
local function B(v) if Sec(v) then return nil end return v end
local function Forbidden(f) return f and f.IsForbidden and f:IsForbidden() end

local function Hex(r, g, b)
  return string.format("|cff%02x%02x%02x", math.floor(r * 255 + 0.5), math.floor(g * 255 + 0.5), math.floor(b * 255 + 0.5))
end

-- Couleur d'accent (Couleurs thematiques : cercle de puissance)
local function Accent()
  local C = ns.Modules and ns.Modules.Colors
  local t = C and C.Get and C.Get("powercircle")
  if t and t[1] then return t[1], t[2], t[3] end
  return 1, 0.76, 0.25
end

local function ClassRGB(classFile)
  local cc = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
  if cc then return cc.r, cc.g, cc.b end
end

-------------------------------------------------------------------------------------------------------------------
-- Types d'infobulles (visibilite avancee)
-------------------------------------------------------------------------------------------------------------------
TT.KINDS = { "unit", "hud", "aura", "spell", "item", "map" }

-- Cadres racines de Blizzard par type (noms globaux, resolus a la demande : certains sont charges plus tard)
local ROOTS = {
  aura  = { "BuffFrame", "DebuffFrame", "TemporaryEnchantFrame", "BuffIconCooldownViewer", "BuffBarCooldownViewer" },
  hud   = { "EssentialCooldownViewer", "UtilityCooldownViewer", "PlayerPowerBarAlt", "UIWidgetPowerBarContainerFrame",
            "EncounterBar", "PlayerCastingBarFrame" },
  spell = { "MainActionBar", "MainMenuBar", "MultiBarBottomLeft", "MultiBarBottomRight", "MultiBarRight", "MultiBarLeft",
            "MultiBar5", "MultiBar6", "MultiBar7", "StanceBar", "StanceBarFrame", "PetActionBar", "PetActionBarFrame",
            "PossessActionBar", "PossessBarFrame", "ExtraActionBarFrame", "ZoneAbilityFrame", "OverrideActionBar",
            "MainMenuBarVehicleLeaveButton", "PlayerSpellsFrame", "SpellBookFrame", "ProfessionsBookFrame",
            "ObjectiveTrackerFrame", "QuestWatchFrame", "MacroFrame" },
  item  = { "ContainerFrameCombinedBags", "ContainerFrame1", "ContainerFrame2", "ContainerFrame3", "ContainerFrame4",
            "ContainerFrame5", "ContainerFrame6", "ContainerFrame7", "ContainerFrame8", "ContainerFrame9",
            "ContainerFrame10", "ContainerFrame11", "ContainerFrame12", "ContainerFrame13", "BankFrame", "BankPanel",
            "AccountBankPanel", "CharacterFrame", "LootFrame", "GroupLootContainer", "GroupLootFrame1", "GroupLootFrame2",
            "GroupLootFrame3", "GroupLootFrame4", "GroupLootHistoryFrame", "MerchantFrame", "BagsBar", "MainMenuBarBackpackButton",
            "TradeFrame", "MailFrame", "OpenMailFrame", "SendMailFrame", "AuctionHouseFrame", "GuildBankFrame" },
  map   = { "Minimap", "MinimapCluster", "WorldMapFrame", "BattlefieldMapFrame", "MinimapBackdrop" },
}
local known = setmetatable({}, { __mode = "k" })   -- cadre -> type (racines de Blizzard, cadres d'AishCore)
local unresolved = {}
for kind, names in pairs(ROOTS) do for _, n in ipairs(names) do unresolved[n] = kind end end
local nextResolve = 0
local function ResolveRoots()
  local now = GetTime()
  if now < nextResolve or not next(unresolved) then return end
  nextResolve = now + 2
  for n, kind in pairs(unresolved) do
    local f = _G[n]
    if type(f) == "table" and f.GetObjectType then
      known[f] = kind
      unresolved[n] = nil
    end
  end
end

-- Cadre d'AishCore (ou d'un autre module) dont les infobulles sont d'un type donne. Appele par le module juste
-- apres son GameTooltip:SetOwner(self, ...) : le cadre est retenu et l'infobulle en cours reclassee.
function ns.TooltipKind(frame, kind)
  if not frame then return end
  known[frame] = kind
  if TT._SetKind then TT._SetKind(frame, kind) end
end

-- Type d'apres les ancetres du proprietaire (nil : inconnu)
local function OwnerKind(owner)
  ResolveRoots()
  local panel = ns.SettingsPanel or _G.AishCoreSettingsPanel
  if panel and not known[panel] then known[panel] = "gui" end
  local f, depth = owner, 0
  while f and depth < 16 do
    if Forbidden(f) then return nil end
    local k = known[f]
    if k then return k end
    if f == UIParent or f == WorldFrame then return nil end
    if not f.GetParent then return nil end
    local ok, p = pcall(f.GetParent, f)
    if not ok then return nil end
    f, depth = p, depth + 1
  end
end

-- Bouton d'action d'un autre addon (Bartender, Dominos, ElvUI : LibActionButton) : sorts
local function IsActionButton(owner)
  if not owner or Forbidden(owner) or type(owner) ~= "table" then return false end
  local ok, r = pcall(function()
    return type(rawget(owner, "action")) == "number" or rawget(owner, "_state_type") ~= nil
  end)
  return ok and r or false
end

local TYPE_KIND
local function TypeKind(t)
  if t == nil or Sec(t) then return nil end
  if not TYPE_KIND then
    TYPE_KIND = {}
    local E = Enum and Enum.TooltipDataType or {}
    local map = {
      unit = { "Unit", "Corpse" },
      aura = { "UnitAura", "Totem" },
      spell = { "Spell", "Macro", "PetAction", "Flyout", "Mount", "EnhancedConduit", "AzeriteEssence" },
      item = { "Item", "Object", "Currency", "Toy", "BattlePet", "CompanionPet", "EquipmentSet", "RecipeRankInfo" },
      map = { "MinimapMouseover", "Quest", "QuestPartyProgress" },
    }
    for kind, names in pairs(map) do
      for _, n in ipairs(names) do if E[n] ~= nil then TYPE_KIND[E[n]] = kind end end
    end
  end
  return TYPE_KIND[t]
end

-------------------------------------------------------------------------------------------------------------------
-- Visibilite : l'infobulle masquee est garee dans un cadre cache (cf. en-tete)
-------------------------------------------------------------------------------------------------------------------
local host = CreateFrame("Frame", nil, UIParent)
host:Hide()
local cur = { kind = nil, ownerKind = nil }
local parked = false
local origParent
local SHOPPING = {}

local function PeekHeld()
  local k = Cfg().peekKey
  if k == "shift" then return IsShiftKeyDown() end
  if k == "ctrl" then return IsControlKeyDown() end
  if k == "alt" then return IsAltKeyDown() end
  return false
end

local function ModeFor(kind)
  local c = Cfg()
  if kind == "gui" then return "always" end
  if c.visAdvanced then
    if not kind then return "always" end   -- type inconnu : jamais masque en mode avance
    return (c.vis and c.vis[kind]) or "always"
  end
  return c.visMode or "always"
end

local function Suppressed()
  if not On() then return false end
  local m = ModeFor(cur.kind)
  if m == "always" or PeekHeld() then return false end
  local combat = InCombatLockdown() or (B(UnitAffectingCombat("player")) and true or false)
  if m == "ooc" then return combat end
  if m == "combat" then return not combat end
  return false
end
TT.Suppressed = Suppressed

local function ParkShopping(on)
  for _, s in ipairs(SHOPPING) do
    if on then
      if s:IsShown() and s:GetParent() ~= host then s:SetParent(host) end
    elseif s:GetParent() == host then
      s:SetParent(UIParent)
      s:SetFrameStrata("TOOLTIP")
    end
  end
end

local function Park(tt)
  if parked then ParkShopping(true); return end
  parked = true
  origParent = tt:GetParent()
  if origParent == host then origParent = nil end
  tt:SetParent(host)
  ParkShopping(true)
end

local function Unpark(tt)
  if not parked then return end
  parked = false
  tt:SetParent(origParent or UIParent)
  -- SetParent peut baisser la strate ; l'infobulle doit rester au-dessus de tout
  tt:SetFrameStrata("TOOLTIP")
  ParkShopping(false)
end

-- Infobulle redessinee (Modules/TooltipPanel.lua) : la vraie reste affichee, transparente, sous le panneau
local function Panel() return ns.TooltipPanel end

-- Delai de grace du panneau (unite du monde quittee) : infobulle de Blizzard garee le temps du delai (cf. TooltipPanel)
TT.Park, TT.Unpark = Park, Unpark
local function ApplyVis()
  local tt = GameTooltip
  if Suppressed() or TT.graceHold then Park(tt) else Unpark(tt) end
  local P = Panel()
  if P then P.Sync() end
end
TT.ApplyVis = ApplyVis

function TT._SetKind(frame, kind)
  if not On() then return end
  local ok, owner = pcall(GameTooltip.GetOwner, GameTooltip)
  if ok and owner == frame then
    cur.kind, cur.ownerKind = kind, kind
    ApplyVis()
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Habillage : fond 9 parties (textures des Extra Barres), bordure, police, barre de vie
-------------------------------------------------------------------------------------------------------------------
local skins = setmetatable({}, { __mode = "k" })   -- infobulle -> { bg = { 9 textures }, border = cadre }
local skinHooked = setmetatable({}, { __mode = "k" })   -- infobulles habillees (OnShow accroche)
local contentColor = setmetatable({}, { __mode = "k" })   -- infobulle -> { r, g, b } (qualite / classe)
local BG_UV = { 0, 0, 0, 0 }

local function BgDef(key)
  local EB = ns.Modules and ns.Modules.ExtraBars
  for _, d in ipairs(EB and EB.BG_TEXTURES or {}) do if d.value == key then return d end end
  return { file = WHITE, cut = 0.25 }
end

-- Couches du fond 9 parties (coeur plein + 9 textures + 2e couche grunge), sans bordure
local function NewBg(host)
  local s = { bg = {}, bg2 = {} }
  -- Coeur plein sous les textures grunge (leurs bandes de bord ont des trous, etires sur toute la longueur)
  s.core = host:CreateTexture(nil, "BACKGROUND", nil, -8)
  s.core:SetTexture(WHITE)
  for k = 1, 9 do s.bg[k] = host:CreateTexture(nil, "BACKGROUND", nil, -7) end
  -- 2e couche des fonds grunge : leur bande de bord monte lentement en opacite (45 % a 4 px du bord, 86 % a 10 px),
  -- doublee elle est pleine des ~10 px ; seul le liseré exterieur reste irregulier
  for k = 1, 9 do
    s.bg2[k] = host:CreateTexture(nil, "BACKGROUND", nil, -7)
    s.bg2[k]:SetAllPoints(s.bg[k])
  end
  return s
end
TT.NewBg = NewBg

local function BuildSkin(tt)
  local s = NewBg(tt)
  s.border = CreateFrame("Frame", nil, tt, "BackdropTemplate")
  s.border:EnableMouse(false)
  skins[tt] = s
  return s
end

local function BorderColor(tt, c)
  local cc = c.borderByContent ~= false and contentColor[tt]
  if cc then return cc[1], cc[2], cc[3], 1 end
  if c.borderMode == "themed" then
    local r, g, b = Accent()
    return r, g, b, (c.borderColor and c.borderColor[4]) or 1
  elseif c.borderMode == "class" then
    local _, cf = UnitClass("player")
    local r, g, b = ClassRGB(cf)
    if r then return r, g, b, 1 end
  end
  local bc = c.borderColor or { 0, 0, 0, 1 }
  return bc[1], bc[2], bc[3], bc[4] or 1
end

local function SkinBorder(tt, s, c)
  local bs = c.borderSize or 0
  if bs <= 0 then s.border:Hide(); return end
  local pad = s.out or c.bgPad or 0
  s.border:ClearAllPoints()
  s.border:SetPoint("TOPLEFT", tt, "TOPLEFT", -pad, pad)
  s.border:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", pad, -pad)
  s.border:SetFrameLevel(tt:GetFrameLevel() + 4)
  if s.bs ~= bs then
    if ns.SetPixelBackdrop then ns.SetPixelBackdrop(s.border, bs)
    else s.border:SetBackdrop({ edgeFile = WHITE, edgeSize = bs }) end
    s.bs = bs
  end
  s.border:SetBackdropBorderColor(BorderColor(tt, c))
  s.border:Show()
end

-- Peint un fond (texture key, couleur col, bord edge, marge pad) autour de host ; s = couches de NewBg.
-- Renvoie le debord exterieur (fonds flous / grunge)
local function PaintBg(s, host, key, col, edge, pad0)
  local def = BgDef(key)
  local e, pad, cut = math.max(1, edge or 8), pad0 or 0, def.cut or 0.25
  -- Fonds flous : le fondu n'occupe qu'une petite part du coin, il faut un bord plus large pour qu'il se voie ;
  -- il deborde de l'infobulle pour ne pas passer sous le texte. Grunge : idem, plus discret.
  key = key or "solid"
  local soft, rough = key == "soft" or key == "grungeSoft", key == "grunge" or key == "grungeSoft"
  if soft then e = e + 16 elseif rough then e = e + 8 end
  if soft then pad = pad + math.floor(e * 0.4) elseif rough then pad = pad + math.floor(e * 0.25) end
  s.out = pad
  BG_UV[1], BG_UV[2], BG_UV[3], BG_UV[4] = 0, cut, 1 - cut, 1
  col = col or { 0, 0, 0, 0.9 }
  -- Grunge : deux couches superposees (+ coeur plein) -> opacites cumulees. Chaque couche recoit l'alpha qui, double,
  -- donne l'opacite reglee ; le coeur ne s'ajoute que pres de l'opaque (sinon centre plus sombre, cassure visible)
  local A = col[4] or 1
  local la, ca = A, A
  if rough then
    la = (A >= 1) and 1 or (1 - math.sqrt(1 - A))
    ca = (A <= 0.9) and 0 or A * (A - 0.9) / 0.1
  end
  local P = s.bg
  for k = 1, 9 do
    local t = P[k]
    t:SetTexture(def.file)
    local row, cl = math.floor((k - 1) / 3) + 1, (k - 1) % 3 + 1
    t:SetTexCoord(BG_UV[cl], BG_UV[cl + 1], BG_UV[row], BG_UV[row + 1])
    t:SetVertexColor(col[1], col[2], col[3], la)
    t:ClearAllPoints()
    t:Show()
  end
  -- Coins de taille fixe, bords et centre tendus entre eux : aucune mesure de l'infobulle
  P[1]:SetPoint("TOPLEFT", host, "TOPLEFT", -pad, pad);           P[1]:SetSize(e, e)
  P[3]:SetPoint("TOPRIGHT", host, "TOPRIGHT", pad, pad);          P[3]:SetSize(e, e)
  P[7]:SetPoint("BOTTOMLEFT", host, "BOTTOMLEFT", -pad, -pad);    P[7]:SetSize(e, e)
  P[9]:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", pad, -pad);   P[9]:SetSize(e, e)
  P[2]:SetPoint("TOPLEFT", P[1], "TOPRIGHT");    P[2]:SetPoint("BOTTOMRIGHT", P[3], "BOTTOMLEFT")
  P[4]:SetPoint("TOPLEFT", P[1], "BOTTOMLEFT");  P[4]:SetPoint("BOTTOMRIGHT", P[7], "TOPRIGHT")
  P[6]:SetPoint("TOPLEFT", P[3], "BOTTOMLEFT");  P[6]:SetPoint("BOTTOMRIGHT", P[9], "TOPRIGHT")
  P[8]:SetPoint("TOPLEFT", P[7], "TOPRIGHT");    P[8]:SetPoint("BOTTOMRIGHT", P[9], "BOTTOMLEFT")
  P[5]:SetPoint("TOPLEFT", P[1], "BOTTOMRIGHT"); P[5]:SetPoint("BOTTOMRIGHT", P[9], "TOPLEFT")
  for k = 1, 9 do
    local t2 = s.bg2[k]
    if rough then
      t2:SetTexture(def.file)
      t2:SetTexCoord(P[k]:GetTexCoord())
      t2:SetVertexColor(col[1], col[2], col[3], la)
      t2:Show()
    else
      t2:Hide()
    end
  end
  if rough then
    local inset = pad - math.floor(e * (soft and 0.75 or 0.6))
    s.core:ClearAllPoints()
    s.core:SetPoint("TOPLEFT", host, "TOPLEFT", -inset, inset)
    s.core:SetPoint("BOTTOMRIGHT", host, "BOTTOMRIGHT", inset, -inset)
    s.core:SetVertexColor(col[1], col[2], col[3], ca)
    s.core:SetShown(ca > 0)
  else
    s.core:Hide()
  end
  return pad
end
TT.PaintBg = PaintBg

local function SkinImpl(tt)
  local ok, w = pcall(tt.GetWidth, tt)
  if not ok or Sec(w) then return end
  local s = skins[tt]
  if not On() then
    if s then
      for _, t in ipairs(s.bg) do t:Hide() end
      for _, t in ipairs(s.bg2) do t:Hide() end
      s.core:Hide()
      s.border:Hide()
      if tt.NineSlice then tt.NineSlice:SetAlpha(1) end
    end
    return
  end
  if tt.IsEmbedded then return end
  s = s or BuildSkin(tt)
  local c = Cfg()
  if tt.NineSlice then tt.NineSlice:SetAlpha(0) end
  PaintBg(s, tt, c.bgTexture, c.bgColor or { 0, 0, 0, 0.9 }, c.bgEdge or 8, c.bgPad or 0)
  SkinBorder(tt, s, c)
end

function TT.Skin(tt)
  if not tt or Forbidden(tt) then return end
  pcall(SkinImpl, tt)
end

-- Debug (/aishtip) : etat de l'habillage d'une infobulle
function TT.SkinState(tt)
  local s = skins[tt]
  local okW, w = pcall(tt.GetWidth, tt)
  local ns9 = tt.NineSlice
  local okA, na = pcall(function() return ns9 and ns9:GetAlpha() end)
  return string.format("module=%s largeur=%s habillage=%s fond=%s NineSlice=%s alpha=%s hooke=%s",
    tostring(On()), okW and (Sec(w) and "secret" or tostring(math.floor(w))) or "erreur",
    tostring(s ~= nil), tostring(s and s.bg[5]:IsShown()), tostring(ns9 ~= nil),
    okA and (Sec(na) and "secret" or tostring(na)) or "erreur", tostring(skinHooked[tt] == true))
end

-- Couleur de bordure liee au contenu (qualite d'objet, classe / reaction), effacee a chaque nouvelle infobulle
local function SetContentColor(tt, r, g, b)
  if r then contentColor[tt] = { r, g, b } else contentColor[tt] = nil end
  local s = skins[tt]
  if s and On() and s.border:IsShown() then s.border:SetBackdropBorderColor(BorderColor(tt, Cfg())) end
end
TT.SetContentColor = SetContentColor

-- Polices : objets partages par toutes les infobulles (GameTooltipHeaderText, GameTooltipText, GameTooltipTextSmall).
-- Valeurs d'origine relevees une fois, rendues quand le module est coupe.
local FONT_OBJS = { header = "GameTooltipHeaderText", text = "GameTooltipText", small = "GameTooltipTextSmall" }
local FIELD_PRE = { header = "hdr", text = "txt", small = "sml" }   -- cles du mode avance (hdrFont, txtColor...)
local fontOrig
local function ApplyFonts()
  if not fontOrig then
    fontOrig = {}
    for k, n in pairs(FONT_OBJS) do
      local fo = _G[n]
      if fo and fo.GetFont then
        local f, s, fl = fo:GetFont()
        local sx, sy = fo:GetShadowOffset()
        local sr, sg, sb, sa = fo:GetShadowColor()
        fontOrig[k] = { f, s, fl, sx, sy, sr, sg, sb, sa }
      end
    end
  end
  local c = Cfg()
  for k, n in pairs(FONT_OBJS) do
    local fo, o = _G[n], fontOrig[k]
    if fo and o then
      if On() then
        local size = (k == "header" and c.headerSize) or (k == "small" and c.smallSize) or c.textSize or 12
        local pre = FIELD_PRE[k]
        local adv = c.textAdvanced == true
        local outline = (adv and c[pre .. "Outline"]) or c.outline
        local face = (adv and c[pre .. "Font"]) or c.font or ns.FONT_FALLBACK
        local flags = (outline and outline ~= "NONE") and outline or ""
        local font = ns.SafeFontPath and ns.SafeFontPath(face) or face
        if not pcall(fo.SetFont, fo, font, size, flags) then fo:SetFont(ns.FONT_FALLBACK, size, flags) end
        if c.shadow ~= false then
          fo:SetShadowOffset(1, -1); fo:SetShadowColor(0, 0, 0, 0.9)
        else
          fo:SetShadowOffset(0, 0)
        end
      elseif TT._fontsApplied then
        fo:SetFont(o[1], o[2], o[3] or "")
        fo:SetShadowOffset(o[4] or 0, o[5] or 0)
        fo:SetShadowColor(o[6] or 0, o[7] or 0, o[8] or 0, o[9] or 0)
      end
    end
  end
  TT._fontsApplied = On()
end

-- Barre de vie de GameTooltip (et celle de l'apercu) : texture, hauteur, place, fond. Ancres d'origine relevees
-- une fois et rendues quand le module est coupe.
local barOrig
local barBg = setmetatable({}, { __mode = "k" })
function TT.StyleBar(bar, owner)
  if not bar then return end
  local c = Cfg()
  if bar == GameTooltipStatusBar and not barOrig then
    barOrig = { h = bar:GetHeight(), pts = {} }
    for i = 1, bar:GetNumPoints() do barOrig.pts[i] = { bar:GetPoint(i) } end
  end
  if not On() then
    if bar == GameTooltipStatusBar and barOrig and TT._barStyled then
      bar:ClearAllPoints()
      for _, p in ipairs(barOrig.pts) do bar:SetPoint(unpack(p)) end
      bar:SetHeight(barOrig.h)
      bar:SetStatusBarTexture(ns.Media.fallbackBar)
      bar:SetAlpha(1)
      if barBg[bar] then barBg[bar]:Hide() end
      TT._barStyled = false
    end
    return
  end
  TT._barStyled = true
  local tex = ns.ResolveBarTexFromKey and ns.ResolveBarTexFromKey(c.healthTexture) or ns.Media.fallbackBar
  bar:SetStatusBarTexture(tex)
  local h = c.healthHeight or 5
  bar:SetHeight(h)
  bar:ClearAllPoints()
  local pad = c.bgPad or 0
  if c.healthPos == "below" then
    bar:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", -pad, -pad - 2)
    bar:SetPoint("TOPRIGHT", owner, "BOTTOMRIGHT", pad, -pad - 2)
  else
    local inset = math.max(1, c.borderSize or 1) + 1
    bar:SetPoint("BOTTOMLEFT", owner, "BOTTOMLEFT", inset - pad, inset - pad)
    bar:SetPoint("BOTTOMRIGHT", owner, "BOTTOMRIGHT", pad - inset, inset - pad)
  end
  local bg = barBg[bar]
  if not bg then
    bg = bar:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetAllPoints()
    barBg[bar] = bg
  end
  bg:SetColorTexture(0, 0, 0, 0.5)
  bg:Show()
  bar:SetAlpha(c.showHealthBar == false and 0 or 1)
end

-------------------------------------------------------------------------------------------------------------------
-- Infos ajoutees
-------------------------------------------------------------------------------------------------------------------
local previews = setmetatable({}, { __mode = "k" })   -- infobulles d'apercu du GUI : decorees comme GameTooltip
function TT.RegisterPreview(tt) previews[tt] = true end
local function Decorated(tt) return tt == GameTooltip or previews[tt] end

local function Line(tt, i, side)
  local n = tt:GetName()
  return n and _G[n .. "Text" .. (side or "Left") .. i]
end
local function LineText(tt, i)
  local fs = Line(tt, i)
  local t = fs and fs:GetText()
  if t == nil or Sec(t) then return nil end
  return t
end
local function NumLines(tt)
  local n = tt.NumLines and tt:NumLines() or 0
  if Sec(n) then return 0 end
  return n
end
local function HasLine(tt, label)
  for i = 1, NumLines(tt) do
    local t = LineText(tt, i)
    if t and t:find(label, 1, true) == 1 then return true end
  end
  return false
end
-- Ligne libelle / valeur, sans doublon (un rafraichissement peut rejouer le post-traitement)
local LBL = { 0.62, 0.62, 0.62 }
TT.LBL = LBL
local function AddPair(tt, label, value, r, g, b)
  if HasLine(tt, label) then return false end
  tt:AddDoubleLine(label, value, LBL[1], LBL[2], LBL[3], r or 1, g or 1, b or 1)
  return true
end

local function ShowIDs()
  local m = Cfg().showIDs
  return m == "always" or (m == "shift" and IsShiftKeyDown()) or (m == "ctrl" and IsControlKeyDown())
    or (m == "alt" and IsAltKeyDown())
end
TT.ShowIDs = ShowIDs

-- Nombre possede : "3" ou "5 (Sacs 3)" ; nil si aucun
function TT.ItemCountText(id)
  local Count = (C_Item and C_Item.GetItemCount) or GetItemCount
  if not Count then return end
  local okB, bags = pcall(Count, id)
  local okT, total = pcall(Count, id, true, false, true, true)
  if okB and okT and bags and total and not Sec(bags) and not Sec(total) and total > 0 then
    return total > bags and string.format("%d (%s %d)", total, L["TOOLTIP_BAGS"], bags) or tostring(total)
  end
end

-- Unite de l'infobulle : jeton fiable (GetUnit, sinon mouseover / jeton du GUID s'ils designent le meme GUID)
local function TipUnit(tt, data)
  local guid = data and data.guid
  if Sec(guid) then guid = nil end
  local ok, _, u = pcall(tt.GetUnit, tt)
  if ok and u and not Sec(u) and B(UnitExists(u)) then
    local g = UnitGUID(u)
    if g and not Sec(g) and (not guid or g == guid) then return u, g end
  end
  if guid and B(UnitExists("mouseover")) then
    local g = UnitGUID("mouseover")
    if g and not Sec(g) and g == guid then return "mouseover", guid end
  end
  if guid and UnitTokenFromGUID then
    local t = UnitTokenFromGUID(guid)
    if t and not Sec(t) and B(UnitExists(t)) then return t, guid end
  end
  return nil, guid
end

local function IdentitySecret(unit)
  if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
    local s = C_Secrets.ShouldUnitIdentityBeSecret(unit)
    if Sec(s) or s == true then return true end
  end
  return false
end

-- Inspection (specialisation, niveau d'objet) : une demande toutes les 2 s au plus, hors combat ; cache 2 min
local inspCache, inspPending, inspLast = {}, nil, 0
local inspEv = CreateFrame("Frame")
-- Talent heroique (Retail) : arbre secondaire actif de la configuration ("|A:icone|a Nom") ; inspection : config
-- INSPECT_TRAIT_CONFIG_ID, valable entre INSPECT_READY et ClearInspectPlayer
local function HeroText(configID, subTreeID)
  if not (configID and subTreeID and C_Traits and C_Traits.GetSubTreeInfo) then return nil end
  local ok, info = pcall(C_Traits.GetSubTreeInfo, configID, subTreeID)
  if not ok or type(info) ~= "table" or not info.name or Sec(info.name) then return nil end
  local ic = info.iconElementID
  if type(ic) == "string" and not Sec(ic) and ic ~= "" then return "|A:" .. ic .. ":14:14|a " .. info.name end
  return info.name
end
local function PlayerHero()
  local CT = C_ClassTalents
  if not (CT and CT.GetActiveHeroTalentSpec and CT.GetActiveConfigID) then return nil end
  local ok, sub = pcall(CT.GetActiveHeroTalentSpec)
  local ok2, cfg = pcall(CT.GetActiveConfigID)
  if ok and ok2 and sub and not Sec(sub) then return HeroText(cfg, sub) end
end
TT.PlayerHero = PlayerHero
local function InspectHero(unit)
  local CT = C_ClassTalents
  local cfg = Constants and Constants.TraitConsts and Constants.TraitConsts.INSPECT_TRAIT_CONFIG_ID
  if not (cfg and CT and CT.GetHeroTalentSpecsForClassSpec and GetInspectSpecialization) then return nil end
  local sid = GetInspectSpecialization(unit)
  if not sid or Sec(sid) or sid <= 0 then return nil end
  local ok, subs = pcall(CT.GetHeroTalentSpecsForClassSpec, cfg, sid)
  if not ok or type(subs) ~= "table" then return nil end
  for _, sub in ipairs(subs) do
    local okI, info = pcall(C_Traits.GetSubTreeInfo, cfg, sub)
    if okI and type(info) == "table" and info.isActive == true then return HeroText(cfg, sub) end
  end
end
local function InspectInfo(unit, guid)
  if B(UnitIsUnit(unit, "player")) then
    local spec = ns.GetSpecialization and ns.GetSpecialization() or (GetSpecialization and GetSpecialization())
    local specName = spec and ns.GetSpecializationInfo and select(2, ns.GetSpecializationInfo(spec))
    local _, eq = GetAverageItemLevel and GetAverageItemLevel()
    return specName, eq and eq > 0 and math.floor(eq) or nil, PlayerHero()
  end
  local e = inspCache[guid]
  if e and GetTime() - e.t < 120 then return e.spec, e.ilvl, e.hero end
  if not InCombatLockdown() and CanInspect and B(CanInspect(unit)) and not (InspectFrame and InspectFrame:IsShown())
     and GetTime() - inspLast > 2 and NotifyInspect then
    inspLast, inspPending = GetTime(), guid
    inspEv:RegisterEvent("INSPECT_READY")
    NotifyInspect(unit)
  end
  if e then return e.spec, e.ilvl, e.hero end
end

local function AddInspectLines(tt, unit, guid, classFile)
  local spec, ilvl, hero = InspectInfo(unit, guid)
  local added = false
  if spec and not Sec(spec) then
    local r, g, b = ClassRGB(classFile)
    added = AddPair(tt, L["TOOLTIP_SPEC"], spec, r, g, b) or added
  end
  if hero and not Sec(hero) then
    local r, g, b = ClassRGB(classFile)
    added = AddPair(tt, L["TOOLTIP_HERO"], hero, r, g, b) or added
  end
  if ilvl and not Sec(ilvl) then added = AddPair(tt, L["TOOLTIP_ILVL"], tostring(ilvl)) or added end
  return added
end

inspEv:SetScript("OnEvent", function(self, _, guid)
  if Sec(guid) or guid ~= inspPending then return end
  inspPending = nil
  self:UnregisterEvent("INSPECT_READY")
  local unit
  for _, u in ipairs({ "mouseover", "target", "focus" }) do
    local g = B(UnitExists(u)) and UnitGUID(u)
    if g and not Sec(g) and g == guid then unit = u; break end
  end
  if not unit and UnitTokenFromGUID then
    local t = UnitTokenFromGUID(guid)
    if t and not Sec(t) then unit = t end
  end
  if not unit then return end
  local specName, ilvl
  local sid = GetInspectSpecialization and GetInspectSpecialization(unit)
  if sid and not Sec(sid) and sid > 0 and GetSpecializationInfoByID then specName = select(2, GetSpecializationInfoByID(sid)) end
  local v = C_PaperDollInfo and C_PaperDollInfo.GetInspectItemLevel and C_PaperDollInfo.GetInspectItemLevel(unit)
  if v and not Sec(v) and v > 0 then ilvl = math.floor(v) end
  inspCache[guid] = { spec = specName, ilvl = ilvl, hero = InspectHero(unit), t = GetTime() }
  if not (InspectFrame and InspectFrame:IsShown()) and ClearInspectPlayer then ClearInspectPlayer() end
  -- Infobulle toujours sur ce joueur : lignes ajoutees
  if On() and Cfg().showInspect ~= false and GameTooltip:IsShown() then
    local ok, _, u = pcall(GameTooltip.GetUnit, GameTooltip)
    if ok and u and not Sec(u) then
      local g = UnitGUID(u)
      if g and not Sec(g) and g == guid then
        local _, cf = UnitClass(u)
        if AddInspectLines(GameTooltip, u, guid, not Sec(cf) and cf or nil) then pcall(GameTooltip.Show, GameTooltip) end
      end
    end
  end
end)

-- Monture d'un joueur (aura connue du journal des montures), hors combat seulement
local function MountName(unit)
  if InCombatLockdown() or not (C_MountJournal and C_MountJournal.GetMountFromSpell and C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
  for i = 1, 40 do
    local a = C_UnitAuras.GetAuraDataByIndex(unit, i, "HELPFUL")
    if not a then return end
    local sid = a.spellId
    if sid and not Sec(sid) then
      local mid = C_MountJournal.GetMountFromSpell(sid)
      if mid and not Sec(mid) then
        local name, _, icon, _, _, _, _, _, _, _, collected = C_MountJournal.GetMountInfoByID(mid)
        if name and not Sec(name) then return name, collected, icon, mid end
      end
    end
  end
end

local function ColorLevelLine(tt, unit, idx, classFile, className)
  local fs = Line(tt, idx)
  local text = LineText(tt, idx)
  if not (fs and text) then return end
  local c = Cfg()
  local lvl = UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit)
  if c.levelColor ~= false and lvl and not Sec(lvl) then
    local col = (lvl > 0 and (GetCreatureDifficultyColor or GetQuestDifficultyColor) and (GetCreatureDifficultyColor or GetQuestDifficultyColor)(lvl))
      or { r = 1, g = 0.1, b = 0.1 }
    local key = lvl > 0 and tostring(lvl) or "??"
    local s, e = text:find(key, 1, true)
    if s and not text:find("|c", 1, true) then
      text = text:sub(1, s - 1) .. Hex(col.r, col.g, col.b) .. key .. "|r" .. text:sub(e + 1)
    end
  end
  if c.classColorNames ~= false and classFile and className and not Sec(className) then
    local r, g, b = ClassRGB(classFile)
    local s, e = text:find(className, 1, true)
    if r and s then text = text:sub(1, s - 1) .. Hex(r, g, b) .. className .. "|r" .. text:sub(e + 1) end
  end
  fs:SetText(text)
end

local function DecorateUnit(tt, data)
  local c = Cfg()
  local unit, guid = TipUnit(tt, data)
  SetContentColor(tt, nil)
  if not unit or IdentitySecret(unit) then return end
  local isPlayer = B(UnitIsPlayer(unit))
  local line1 = Line(tt, 1)
  local n = NumLines(tt)
  local classFile, className
  local r, g, b
  if isPlayer then
    local cn, cf = UnitClass(unit)
    if not Sec(cf) then classFile, className = cf, cn end
    r, g, b = ClassRGB(classFile)
  else
    local react = UnitReaction(unit, "player")
    if B(UnitIsTapDenied(unit)) then r, g, b = 0.6, 0.6, 0.6
    elseif react and not Sec(react) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[react] then
      local fc = FACTION_BAR_COLORS[react]; r, g, b = fc.r, fc.g, fc.b
    end
  end
  -- Nom : titre, royaume, absent / occupe
  if isPlayer and line1 then
    local name, realm = UnitName(unit)
    if name and not Sec(name) and not Sec(realm) then
      local base = name
      if c.hideTitles == false and UnitPVPName then
        local p = UnitPVPName(unit)
        if p and not Sec(p) and p ~= "" then base = p end
      end
      if realm and realm ~= "" then
        if c.realm == "show" then base = base .. "-" .. realm
        elseif c.realm ~= "hide" then base = base .. " (*)" end
      end
      if c.afkTag ~= false then
        local tag = (B(UnitIsAFK(unit)) and CHAT_FLAG_AFK) or (B(UnitIsDND(unit)) and CHAT_FLAG_DND)
        if tag then base = base .. " |cff909090" .. tag .. "|r" end
      end
      line1:SetText(base)
    end
  end
  if c.classColorNames ~= false and line1 and r then line1:SetTextColor(r, g, b) end
  if r and c.borderByContent ~= false then SetContentColor(tt, r, g, b) end
  local bar = tt == GameTooltip and GameTooltipStatusBar or (previews[tt] and tt._aishBar)
  if bar and c.healthClassColor ~= false and r then bar:SetStatusBarColor(r, g, b) end

  -- Lignes de Blizzard : guilde, niveau, PvP, faction
  local gName, gRank
  if isPlayer and GetGuildInfo then
    local a, bR = GetGuildInfo(unit)
    if a and not Sec(a) and not Sec(bR) then gName, gRank = a, bR end
  end
  local levelDone = false
  for i = 2, n do
    local t = LineText(tt, i)
    local fs = Line(tt, i)
    if t and fs then
      if gName and t:find(gName, 1, true) then
        if c.guildRank ~= false and gRank and not t:find(" [" .. gRank .. "]", 1, true) then
          fs:SetText(t .. " [" .. gRank .. "]")
        end
        local mine = B(UnitIsInMyGuild and UnitIsInMyGuild(unit))
        local gc = (mine and c.guildColorMine) or c.guildColor
        if gc then fs:SetTextColor(gc[1], gc[2], gc[3]) end
        gName = nil
      elseif not levelDone and LEVEL and t:find(LEVEL, 1, true) then
        levelDone = true
        ColorLevelLine(tt, unit, i, classFile, className)
      elseif (c.hidePvP ~= false and t == PVP) or (c.hideFaction ~= false and (t == FACTION_ALLIANCE or t == FACTION_HORDE)) then
        fs:SetText("")
      end
    end
  end

  -- Lignes ajoutees
  if c.showRole ~= false and UnitGroupRolesAssigned then
    local role = UnitGroupRolesAssigned(unit)
    if role and not Sec(role) and role ~= "NONE" and _G[role] then AddPair(tt, L["TOOLTIP_ROLE"], _G[role]) end
  end
  if isPlayer and c.showInspect ~= false and guid then AddInspectLines(tt, unit, guid, classFile) end
  if isPlayer and c.showMythic ~= false and C_PlayerInfo and C_PlayerInfo.GetPlayerMythicPlusRatingSummary then
    local info = C_PlayerInfo.GetPlayerMythicPlusRatingSummary(unit)
    local score = info and info.currentSeasonScore
    if score and not Sec(score) and score > 0 then
      local sc = C_ChallengeMode and C_ChallengeMode.GetDungeonScoreRarityColor and C_ChallengeMode.GetDungeonScoreRarityColor(score)
      AddPair(tt, L["TOOLTIP_MPLUS"], tostring(score), sc and sc.r, sc and sc.g, sc and sc.b)
    end
  end
  if isPlayer and c.showMount then
    local mName, collected, mIcon, mid = MountName(unit)
    if mName then
      -- Icone et rarete (part des joueurs qui la possedent) : reprises par le panneau (TP.MountText)
      TT.lastMount = { name = mName, icon = mIcon, collected = collected, rarity = ns.MountRarity and ns.MountRarity[mid] }
      local icon = collected and " |TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" or " |TInterface\\RaidFrame\\ReadyCheck-NotReady:0|t"
      AddPair(tt, L["TOOLTIP_MOUNT"], mName .. icon)
    end
  end
  if c.showTarget ~= false then
    local tu = unit .. "target"
    if B(UnitExists(tu)) and not IdentitySecret(tu) then
      if B(UnitIsUnit(tu, "player")) then
        AddPair(tt, L["TOOLTIP_TARGET"], L["TOOLTIP_TARGET_YOU"], 1, 0.25, 0.25)
      else
        local tn = UnitName(tu)
        if tn and not Sec(tn) then
          local tr, tg, tb = 1, 1, 1
          if B(UnitIsPlayer(tu)) then
            local _, tcf = UnitClass(tu)
            if not Sec(tcf) then tr, tg, tb = ClassRGB(tcf) end
          else
            local react = UnitReaction(tu, "player")
            local fc = react and not Sec(react) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[react]
            if fc then tr, tg, tb = fc.r, fc.g, fc.b end
          end
          AddPair(tt, L["TOOLTIP_TARGET"], tn, tr or 1, tg or 1, tb or 1)
        end
      end
    end
  end
  if not isPlayer and guid and ShowIDs() then
    local kind, _, _, _, _, npcID = strsplit("-", guid)
    if (kind == "Creature" or kind == "Vehicle") and npcID then AddPair(tt, L["TOOLTIP_NPC_ID"], npcID) end
  end
end

local function DecorateItem(tt, data)
  local c = Cfg()
  local id = data and data.id
  if id == nil or Sec(id) or type(id) ~= "number" then SetContentColor(tt, nil); return end
  -- Bordure : couleur de qualite
  local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
  if q == nil and GetItemInfo then q = select(3, GetItemInfo(id)) end
  if q and not Sec(q) and q >= 2 then
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    if qc then SetContentColor(tt, qc.r, qc.g, qc.b) else SetContentColor(tt, nil) end
  else
    SetContentColor(tt, nil)
  end
  -- Infobulle redessinee : nombre et ID ajoutes par le panneau lui-meme
  local P = Panel()
  if P and P.Wants(tt, data) then return end
  if c.itemCount ~= false then
    local v = TT.ItemCountText(id)
    if v then AddPair(tt, L["TOOLTIP_ITEM_COUNT"], v) end
  end
  if ShowIDs() then AddPair(tt, L["TOOLTIP_ITEM_ID"], tostring(id)) end
end

local function DecorateSpell(tt, data)
  local c = Cfg()
  SetContentColor(tt, nil)
  if c.spellTitleThemed then
    local l1 = Line(tt, 1)
    if l1 then l1:SetTextColor(Accent()) end
  end
  local id = data and data.id
  if ShowIDs() and id and not Sec(id) and type(id) == "number" then AddPair(tt, L["TOOLTIP_SPELL_ID"], tostring(id)) end
end

-------------------------------------------------------------------------------------------------------------------
-- Ornements : icone de l'objet / du sort a gauche de l'infobulle, lueur en degrade en haut (qualite, ecole de
-- magie, difficulte de l'unite). Couleur du texte (mode avance) : seules les lignes blanches sont recolorees, les
-- couleurs de Blizzard (qualite, bonus, prerequis...) restent.
-------------------------------------------------------------------------------------------------------------------
local E = Enum and Enum.TooltipDataType or {}
local icons = setmetatable({}, { __mode = "k" })
local glows = setmetatable({}, { __mode = "k" })

local function SetIcon(tt, tex)
  local c = Cfg()
  local f = icons[tt]
  if not tex or Sec(tex) or not On() or not c.showIcon then
    if f then f:Hide() end
    return
  end
  if not f then
    f = CreateFrame("Frame", nil, tt, "BackdropTemplate")
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icons[tt] = f
  end
  local size = c.iconSize or 36
  local out = skins[tt] and skins[tt].out or 0
  local bs = math.max(1, c.borderSize or 1)
  f:SetSize(size, size)
  f:ClearAllPoints()
  f:SetPoint("TOPRIGHT", tt, "TOPLEFT", -(out + 4), out)
  f.tex:ClearAllPoints()
  f.tex:SetPoint("TOPLEFT", bs, -bs)
  f.tex:SetPoint("BOTTOMRIGHT", -bs, bs)
  if f.bs ~= bs then
    if ns.SetPixelBackdrop then ns.SetPixelBackdrop(f, bs, WHITE) else f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = bs }) end
    f.bs = bs
  end
  f:SetBackdropColor(0, 0, 0, 0.8)
  f:SetBackdropBorderColor(BorderColor(tt, c))
  f.tex:SetTexture(tex)
  f:Show()
end

-- Type de lueur : nette (aplat), adoucie (bords en fondu), grunge (fondu irregulier) ; auto = selon le fond
local GLOW_FILES = { soft = "ExtraBarSoft.tga", grunge = "ExtraBarGrungeSoft.tga" }
local GLOW_AUTO = { soft = "soft", grungeSoft = "grunge", grunge = "grunge" }
function TT.GlowFile(style)
  style = style or "auto"
  if style == "auto" then style = GLOW_AUTO[Cfg().bgTexture or "solid"] or "hard" end
  local f = GLOW_FILES[style]
  return f and ("Interface\\AddOns\\AishCore\\Media\\UI\\" .. f) or nil
end

local function SetGlow(tt, r, g, b)
  local c = Cfg()
  local t = glows[tt]
  if not r or not On() or not c.showGlow then
    if t then t:Hide() end
    return
  end
  if not t then
    t = tt:CreateTexture(nil, "BACKGROUND", nil, -6)
    glows[tt] = t
  end
  local file = TT.GlowFile(c.glowStyle)
  t:SetTexture(file or WHITE)
  local inset = file and 2 or (c.borderSize or 1)
  t:ClearAllPoints()
  t:SetPoint("TOPLEFT", tt, "TOPLEFT", inset, -inset)
  t:SetPoint("TOPRIGHT", tt, "TOPRIGHT", -inset, -inset)
  t:SetHeight(c.glowHeight or 40)
  local a = c.glowAlpha or 0.3
  -- VERTICAL : 1re couleur en bas, 2e en haut
  if CreateColor and not pcall(t.SetGradient, t, "VERTICAL", CreateColor(r, g, b, 0), CreateColor(r, g, b, a)) then
    pcall(t.SetGradientAlpha, t, "VERTICAL", r, g, b, 0, r, g, b, a)
  end
  t:Show()
end

local function ClearOrnaments(tt)
  if icons[tt] then icons[tt]:Hide() end
  if glows[tt] then glows[tt]:Hide() end
end

local function SpellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
  return GetSpellTexture and GetSpellTexture(id)
end
local function ItemIcon(id)
  if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
  return GetItemIcon and GetItemIcon(id)
end
-- Couleur de l'ecole de magie (degrades des barres de cast) : 1re couleur du degrade
local function SchoolRGB(id)
  local CB = ns.Modules and ns.Modules.CastBar
  local gr = CB and CB.SchoolGradient and CB.SchoolGradient(id)
  if type(gr) ~= "string" then return end
  local hex = strsplit(":", gr)
  if not hex or #hex < 6 then return end
  return (tonumber(hex:sub(1, 2), 16) or 255) / 255, (tonumber(hex:sub(3, 4), 16) or 255) / 255,
    (tonumber(hex:sub(5, 6), 16) or 255) / 255
end
local function DifficultyRGB(lvl)
  local f = GetCreatureDifficultyColor or GetQuestDifficultyColor
  local col = f and f((lvl and lvl > 0) and lvl or 999)
  if col then return col.r, col.g, col.b end
end
local function QualityRGB(id)
  local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
  if q == nil and GetItemInfo then q = select(3, GetItemInfo(id)) end
  local qc = q and not Sec(q) and q >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
  if qc then return qc.r, qc.g, qc.b end
end

local function Ornaments(tt, t, data)
  ClearOrnaments(tt)
  local c = Cfg()
  if not (c.showIcon or c.showGlow) then return end
  local id = data and data.id
  if Sec(id) or type(id) ~= "number" then id = nil end
  if t == E.Item and id then
    SetIcon(tt, ItemIcon(id))
    SetGlow(tt, QualityRGB(id))
  elseif (t == E.Spell or t == E.UnitAura) and id then
    SetIcon(tt, SpellIcon(id))
    SetGlow(tt, SchoolRGB(id))
  elseif t == E.Unit and c.showGlow then
    local unit = TipUnit(tt, data)
    if unit and not IdentitySecret(unit) then
      local lvl = UnitEffectiveLevel and UnitEffectiveLevel(unit) or UnitLevel(unit)
      if lvl and not Sec(lvl) then SetGlow(tt, DifficultyRGB(lvl)) end
    end
  end
end
TT.SetIcon, TT.SetGlow, TT.SchoolRGB = SetIcon, SetGlow, SchoolRGB

local function FieldColor(fs, c)
  local ok, fo = pcall(fs.GetFontObject, fs)
  local col = (ok and fo == GameTooltipHeaderText and c.hdrColor) or (ok and fo == GameTooltipTextSmall and c.smlColor) or c.txtColor
  return col
end
local function RecolorFS(fs, c)
  if not fs then return end
  local ok, r, g, b = pcall(fs.GetTextColor, fs)
  if not ok or not r or Sec(r) or Sec(g) or Sec(b) then return end
  if r > 0.98 and g > 0.98 and b > 0.98 then
    local col = FieldColor(fs, c)
    if col then fs:SetTextColor(col[1], col[2], col[3]) end
  end
end
TT.RecolorFS = RecolorFS
local function RecolorTip(tt)
  local c = Cfg()
  if not On() or c.textAdvanced ~= true then return end
  for i = 1, NumLines(tt) do
    RecolorFS(Line(tt, i), c)
    RecolorFS(Line(tt, i, "Right"), c)
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Hooks (poses une fois, a la premiere activation ; sans effet module coupe)
-------------------------------------------------------------------------------------------------------------------
local function PostCall(tt, data)
  if not On() or Forbidden(tt) then return end
  local t = data and data.type
  if Sec(t) then t = nil end
  local before = NumLines(tt)
  if Decorated(tt) then
    if t == E.Unit then pcall(DecorateUnit, tt, data)
    elseif t == E.Item then pcall(DecorateItem, tt, data)
    elseif t == E.Spell or t == E.Macro then pcall(DecorateSpell, tt, data)
    else SetContentColor(tt, nil) end
  end
  if skinHooked[tt] then
    pcall(Ornaments, tt, t, data)
    pcall(RecolorTip, tt)
  end
  local P = Panel()
  if P then
    P.Queue(tt, data)   -- dessin a la prochaine image ; releve l'infobulle si elle n'est pas pour le panneau
  end
  if tt == GameTooltip then
    if not cur.ownerKind then
      cur.kind = TypeKind(t)
      if cur.kind ~= "unit" then
        local okO, owner = pcall(tt.GetOwner, tt)
        if okO and IsActionButton(owner) then cur.kind = "spell" end
      end
    end
    ApplyVis()
  end
  if NumLines(tt) > before then pcall(tt.Show, tt) end
end

local function OnSetOwner(tt, owner)
  TT.graceHold = nil   -- nouvelle infobulle (unite survolee de nouveau) : fin du delai de grace
  local P = Panel()
  if P then P.Reset(tt) end
  if parked then Unpark(tt) end
  if not On() then return end
  cur.ownerKind = OwnerKind(owner)
  cur.kind = cur.ownerKind
  if not cur.kind and IsActionButton(owner) then cur.kind = "spell" end
  ApplyVis()
end

-- Position : curseur ou point fixe (les infobulles "par defaut" de Blizzard seulement)
local function OnDefaultAnchor(tt, parent)
  if tt ~= GameTooltip or not On() or Forbidden(tt) then return end
  local c = Cfg()
  if c.anchor == "cursor" then
    if not parent or Forbidden(parent) then return end
    pcall(tt.SetOwner, tt, parent, c.cursorSide or "ANCHOR_CURSOR_RIGHT", c.cursorX or 0, c.cursorY or 0)
    -- panneau replace dans la meme image (SetOwner ne passe pas par le hook de SetPoint)
    local P = Panel()
    if P and P.Replace then pcall(P.Replace, tt) end
  elseif c.anchor == "fixed" then
    local p = c.fixedPoint or "BOTTOMRIGHT"
    tt:ClearAllPoints()
    tt:SetPoint(p, UIParent, p, c.fixedX or 0, c.fixedY or 0)
  end
end

local SKINNED = { "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2", "ItemRefTooltip", "ItemRefShoppingTooltip1",
  "ItemRefShoppingTooltip2", "FriendsTooltip", "GameSmallHeaderTooltip", "QuickKeybindTooltip", "LibDBIconTooltip",
  "SettingsTooltip",
  -- Mascottes de combat (cage, lien de chat) : cadres propres du jeu, pas GameTooltip
  "BattlePetTooltip", "FloatingBattlePetTooltip", "FloatingPetBattleAbilityTooltip" }
  -- pas EmbeddedItemTooltip : il s'affiche DANS une autre infobulle
local function HookSkin(tt)
  if not tt or skinHooked[tt] or Forbidden(tt) then return end
  skinHooked[tt] = true
  tt:HookScript("OnShow", function(self)
    if On() then TT.Skin(self); pcall(RecolorTip, self) end
  end)
  pcall(tt.HookScript, tt, "OnTooltipCleared", ClearOrnaments)
  tt:HookScript("OnHide", ClearOrnaments)
end
TT.HookSkin = HookSkin

local hooked = false
local function InstallHooks()
  if hooked then return end
  hooked = true
  for _, n in ipairs(SKINNED) do HookSkin(_G[n]) end
  SHOPPING = { ShoppingTooltip1, ShoppingTooltip2 }
  for _, s in ipairs(SHOPPING) do
    s:HookScript("OnShow", function(self) if parked and self:GetParent() ~= host then self:SetParent(host) end end)
  end
  hooksecurefunc(GameTooltip, "SetOwner", OnSetOwner)
  if GameTooltip_SetDefaultAnchor then hooksecurefunc("GameTooltip_SetDefaultAnchor", OnDefaultAnchor) end
  GameTooltip:HookScript("OnShow", function() if On() then ApplyVis() end end)
  GameTooltip:HookScript("OnTooltipCleared", function(self) contentColor[self] = nil end)
  -- Blizzard repose le style de fond (NineSlice) a chaque infobulle : notre habillage reapplique a l'image suivante
  -- (appel possible depuis du code securise : rien de synchrone ici)
  if SharedTooltip_SetBackdropStyle then
    hooksecurefunc("SharedTooltip_SetBackdropStyle", function(tt)
      if On() and skinHooked[tt] then C_Timer.After(0, function() TT.Skin(tt) end) end
    end)
  end
  if GameTooltipStatusBar then
    hooksecurefunc(GameTooltipStatusBar, "Show", function(bar)
      if On() and Cfg().showHealthBar == false then bar:SetAlpha(0) end
    end)
  end
  if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
    local seen = {}
    for _, v in pairs(Enum.TooltipDataType) do
      if not seen[v] then seen[v] = true; TooltipDataProcessor.AddTooltipPostCall(v, PostCall) end
    end
  else
    -- Client sans TooltipDataProcessor : scripts historiques
    GameTooltip:HookScript("OnTooltipSetUnit", function(tt) PostCall(tt, { type = E.Unit }) end)
    GameTooltip:HookScript("OnTooltipSetItem", function(tt)
      local _, link = tt:GetItem()
      local id = link and not Sec(link) and tonumber(link:match("item:(%d+)"))
      PostCall(tt, { type = E.Item, id = id })
    end)
    GameTooltip:HookScript("OnTooltipSetSpell", function(tt)
      local _, id = tt:GetSpell()
      PostCall(tt, { type = E.Spell, id = id })
    end)
  end
  -- Passage en / hors combat infobulle ouverte : masquee si la regle le demande (jamais revelee : contenu peut-etre
  -- perime ; la prochaine infobulle repart de SetOwner). Touche de revelation : rendue / regaree a la volee.
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_REGEN_DISABLED")
  ev:RegisterEvent("PLAYER_REGEN_ENABLED")
  ev:RegisterEvent("MODIFIER_STATE_CHANGED")
  ev:SetScript("OnEvent", function(_, event)
    if not On() or not GameTooltip:IsShown() then return end
    if event == "MODIFIER_STATE_CHANGED" then
      if Cfg().peekKey and Cfg().peekKey ~= "none" then ApplyVis() end
    elseif Suppressed() then
      Park(GameTooltip)
      if Panel() then Panel().Sync() end
    end
  end)
end

-- Infobulle des boutons d'aura du moteur (AuraButtonTooltip, Midnight : barres d'auras d'EllesmereUI...) : copie
-- protegee de GameTooltip, aucun hook possible. Seul point d'entree : AuraContainerInbound.SetTooltipBackdrop
-- (une backdrop : fond uni + bordure ; ni texture 9 parties, ni police). Fond = couleur du module, bordure idem.
local auraStyled = false
local function SyncAuraTooltip()
  local inb = _G.AuraContainerInbound
  if not inb then return end
  if On() and inb.SetTooltipBackdrop and CreateColor then
    local c = Cfg()
    local col = c.bgColor or { 0, 0, 0, 0.9 }
    local info = {
      backdropInfo = { bgFile = WHITE, insets = { left = 0, right = 0, top = 0, bottom = 0 } },
      centerColor = CreateColor(col[1], col[2], col[3], col[4] or 1),
    }
    local bs = c.borderSize or 0
    if bs > 0 then
      local px = (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()) or 1
      local edge = bs * px
      info.backdropInfo.edgeFile = WHITE
      info.backdropInfo.edgeSize = edge
      info.backdropInfo.insets = { left = edge, right = edge, top = edge, bottom = edge }
      local r, g, b, a = BorderColor(nil, c)
      info.borderColor = CreateColor(r, g, b, a)
    end
    if pcall(inb.SetTooltipBackdrop, info) then auraStyled = true end
  elseif auraStyled and inb.ResetTooltipStyle then
    pcall(inb.ResetTooltipStyle)
    auraStyled = false
  end
end
TT.SyncAuraTooltip = SyncAuraTooltip

function TT.ApplySettings()
  if On() then InstallHooks() end
  SyncAuraTooltip()
  local c = Cfg()
  local lc = (c.textAdvanced and c.lblColor) or { 0.62, 0.62, 0.62 }
  LBL[1], LBL[2], LBL[3] = lc[1], lc[2], lc[3]
  ApplyFonts()
  if GameTooltipStatusBar then TT.StyleBar(GameTooltipStatusBar, GameTooltip) end
  local scale = On() and (Cfg().scale or 1) or 1
  for _, n in ipairs({ "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
    local tt = _G[n]
    if tt and (On() or TT._scaled) then pcall(tt.SetScale, tt, scale) end
  end
  TT._scaled = On()
  for tt in pairs(skins) do TT.Skin(tt) end
  for tt in pairs(previews) do TT.Skin(tt) end
  local P = Panel()
  if P then P.Refresh() end
  if On() then
    if GameTooltip:IsShown() then ApplyVis() end
  elseif parked then
    Unpark(GameTooltip)
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Apercu du GUI : trois fausses infobulles (unite = le joueur, sort, objet epique) construites ici, avec les memes
-- polices (objets partages), le meme habillage (TT.Skin) et la meme barre de vie (TT.StyleBar) que les vraies.
-- Redessinees a chaque reglage : aucun passage par GameTooltip, rien de garde ni de cache.
-------------------------------------------------------------------------------------------------------------------
local PV_PAD, PV_GAP, PV_WRAP = 10, 2, 210
local GOLD = { 1, 0.82, 0 }

local function NewCard(parent)
  local ok, F = pcall(CreateFrame, "Frame", nil, parent, "TooltipBackdropTemplate")
  if not ok or not F then F = CreateFrame("Frame", nil, parent) end
  F.rows = {}
  -- Repli "Blizzard" (module coupe) si le gabarit n'a pas de NineSlice sur ce client
  if not F.NineSlice then
    F.plain = CreateFrame("Frame", nil, F, "BackdropTemplate")
    F.plain:SetAllPoints()
    F.plain:SetFrameLevel(F:GetFrameLevel())
    F.plain:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
    F.plain:SetBackdropColor(0, 0, 0, 0.85)
    F.plain:SetBackdropBorderColor(0.6, 0.6, 0.6, 1)
  end
  return F
end

-- lines = { { gauche, r, g, b, droite, rr, rg, rb, wrap = bool }, ... } ; ligne 1 = titre
local function FillCard(F, lines)
  local y, w = PV_PAD, 0
  for i, ln in ipairs(lines) do
    local r = F.rows[i]
    if not r then
      r = { L = F:CreateFontString(nil, "ARTWORK"), R = F:CreateFontString(nil, "ARTWORK") }
      F.rows[i] = r
    end
    r.L:SetFontObject(i == 1 and GameTooltipHeaderText or GameTooltipText)
    r.R:SetFontObject(GameTooltipText)
    r.L:SetJustifyH("LEFT")
    r.L:SetWordWrap(ln.wrap and true or false)
    r.L:SetWidth(ln.wrap and PV_WRAP or 0)
    r.L:SetText(ln[1] or "")
    r.L:SetTextColor(ln[2] or 1, ln[3] or 1, ln[4] or 1)
    r.L:ClearAllPoints()
    r.L:SetPoint("TOPLEFT", F, "TOPLEFT", PV_PAD, -y)
    r.L:Show()
    local lw = ln.wrap and PV_WRAP or r.L:GetStringWidth()
    if ln[5] then
      r.R:SetText(ln[5])
      r.R:SetTextColor(ln[6] or 1, ln[7] or 1, ln[8] or 1)
      r.R:ClearAllPoints()
      r.R:SetPoint("TOPRIGHT", F, "TOPRIGHT", -PV_PAD, -y)
      r.R:Show()
      lw = lw + 24 + r.R:GetStringWidth()
    else
      r.R:Hide()
    end
    if lw > w then w = lw end
    y = y + math.max(r.L:GetStringHeight(), ln[5] and r.R:GetStringHeight() or 0) + PV_GAP
  end
  for i = #lines + 1, #F.rows do F.rows[i].L:Hide(); F.rows[i].R:Hide() end
  F:SetSize(math.floor(w + 2 * PV_PAD + 0.5), math.floor(y - PV_GAP + PV_PAD + 0.5))
end

local function UnitLines(c, on)
  local lines = {}
  local name = UnitName("player") or "Aishuu"
  local realm = GetRealmName and GetRealmName() or "Hyjal"
  local cn, cf = UnitClass("player")
  local cr, cg, cb = ClassRGB(cf)
  if not on then cr, cg, cb = 1, 1, 1 end
  -- Nom : traite comme un joueur d'un autre royaume, pour montrer le reglage du royaume
  local base = name
  if on and c.hideTitles == false and UnitPVPName then
    local p = UnitPVPName("player")
    if p and not Sec(p) and p ~= "" then base = p end
  end
  if not on or c.realm == "show" then base = base .. "-" .. realm
  elseif c.realm ~= "hide" then base = base .. " (*)" end
  if on and c.afkTag ~= false then base = base .. " |cff909090" .. (CHAT_FLAG_AFK or "<AFK>") .. "|r" end
  local useClass = on and c.classColorNames ~= false
  lines[1] = { base, useClass and cr or 1, useClass and cg or 1, useClass and cb or 1 }
  -- Guilde (la sienne, sinon un exemple) : couleur "Ma guilde"
  local gName, gRank = GetGuildInfo("player")
  if not gName or Sec(gName) then gName, gRank = L["TOOLTIP_PREVIEW_GUILD"], L["TOOLTIP_PREVIEW_RANK"] end
  local gText = "<" .. gName .. ">"
  if on and c.guildRank ~= false and gRank and not Sec(gRank) then gText = gText .. " [" .. gRank .. "]" end
  local gc = on and c.guildColorMine or { 1, 1, 1 }
  lines[#lines + 1] = { gText, gc[1], gc[2], gc[3] }
  -- Niveau, race, classe
  local lvl = UnitLevel("player") or 80
  local lvlText = tostring(lvl)
  if on and c.levelColor ~= false then
    local f = GetCreatureDifficultyColor or GetQuestDifficultyColor
    local col = f and f(lvl)
    if col then lvlText = Hex(col.r, col.g, col.b) .. lvlText .. "|r" end
  end
  local cnText = cn or ""
  if useClass and cr then cnText = Hex(cr, cg, cb) .. cnText .. "|r" end
  lines[#lines + 1] = { (LEVEL or "Level") .. " " .. lvlText .. " " .. (UnitRace("player") or "") .. " " .. cnText
    .. " (" .. (PLAYER or "Player") .. ")" }
  if not (on and c.hideFaction ~= false) then
    local fac = UnitFactionGroup("player")
    lines[#lines + 1] = { fac == "Horde" and FACTION_HORDE or FACTION_ALLIANCE }
  end
  if not (on and c.hidePvP ~= false) then lines[#lines + 1] = { PVP or "PvP" } end
  if not on then return lines end
  -- Lignes ajoutees
  local LR, LG, LB = LBL[1], LBL[2], LBL[3]
  if c.showRole ~= false then
    local spec = ns.GetSpecialization and ns.GetSpecialization()
    local role = spec and ns.GetSpecializationRole and ns.GetSpecializationRole(spec)
    lines[#lines + 1] = { L["TOOLTIP_ROLE"], LR, LG, LB, _G[role or "DAMAGER"] or "DPS" }
  end
  if c.showInspect ~= false then
    local spec = ns.GetSpecialization and ns.GetSpecialization()
    local sName = spec and ns.GetSpecializationInfo and select(2, ns.GetSpecializationInfo(spec))
    if sName then lines[#lines + 1] = { L["TOOLTIP_SPEC"], LR, LG, LB, sName, cr, cg, cb } end
    local _, eq = GetAverageItemLevel and GetAverageItemLevel()
    lines[#lines + 1] = { L["TOOLTIP_ILVL"], LR, LG, LB, tostring(eq and eq > 0 and math.floor(eq) or 639) }
  end
  if c.showMythic ~= false and C_PlayerInfo and C_PlayerInfo.GetPlayerMythicPlusRatingSummary then
    local info = C_PlayerInfo.GetPlayerMythicPlusRatingSummary("player")
    local score = info and info.currentSeasonScore
    if not score or Sec(score) or score <= 0 then score = 2450 end
    local sc = C_ChallengeMode and C_ChallengeMode.GetDungeonScoreRarityColor and C_ChallengeMode.GetDungeonScoreRarityColor(score)
    lines[#lines + 1] = { L["TOOLTIP_MPLUS"], LR, LG, LB, tostring(score), sc and sc.r or 1, sc and sc.g or 0.5, sc and sc.b or 0 }
  end
  if c.showMount then
    local mName = MountName("player")
    lines[#lines + 1] = { L["TOOLTIP_MOUNT"], LR, LG, LB, (mName or L["TOOLTIP_PREVIEW_MOUNT"]) .. " |TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" }
  end
  if c.showTarget ~= false then
    lines[#lines + 1] = { L["TOOLTIP_TARGET"], LR, LG, LB, L["TOOLTIP_TARGET_YOU"], 1, 0.25, 0.25 }
  end
  return lines, cr, cg, cb
end

local PV_SPELL = 133   -- Boule de feu : ecole visible (lueur)
local function SpellLines(c, on)
  local id = PV_SPELL
  local name, desc
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(id)
    name = info and info.name
  elseif GetSpellInfo then
    name = GetSpellInfo(id)
  end
  desc = (C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(id)) or (GetSpellDescription and GetSpellDescription(id))
  if not desc or desc == "" or Sec(desc) then desc = L["TOOLTIP_PREVIEW_SPELL_DESC"] end
  local tr, tg, tb = 1, 1, 1
  if on and c.spellTitleThemed then tr, tg, tb = Accent() end
  local cast = SPELL_CAST_TIME_SEC and string.format(SPELL_CAST_TIME_SEC, 2.5) or "2.5 sec cast"
  local lines = {
    { name or L["TOOLTIP_PREVIEW_SPELL"], tr, tg, tb },
    { cast, 1, 1, 1, SPELL_RANGE and string.format(SPELL_RANGE, 40) or "40 yd range" },
    { desc, GOLD[1], GOLD[2], GOLD[3], wrap = true },
  }
  if on and c.showIDs ~= "never" then lines[#lines + 1] = { L["TOOLTIP_SPELL_ID"], LBL[1], LBL[2], LBL[3], tostring(id) } end
  return lines
end

local function ItemLines(c, on)
  local q = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[4]
  local qr, qg, qb = q and q.r or 0.64, q and q.g or 0.21, q and q.b or 0.93
  local sub = C_Item and C_Item.GetItemSubClassInfo and C_Item.GetItemSubClassInfo(2, 7)
  local lines = {
    { L["TOOLTIP_PREVIEW_ITEM"], qr, qg, qb },
    { ITEM_LEVEL and string.format(ITEM_LEVEL, 639) or "Item Level 639", GOLD[1], GOLD[2], GOLD[3] },
    { ITEM_BIND_ON_PICKUP or "Binds when picked up" },
    { INVTYPE_WEAPONMAINHAND or "Main Hand", 1, 1, 1, sub or "Sword" },
    { "+1 024 " .. (SPELL_STAT1_NAME or "Strength") },
  }
  if on and c.itemCount ~= false then
    lines[#lines + 1] = { L["TOOLTIP_ITEM_COUNT"], LBL[1], LBL[2], LBL[3], string.format("2 (%s 1)", L["TOOLTIP_BAGS"]) }
  end
  if on and c.showIDs ~= "never" then lines[#lines + 1] = { L["TOOLTIP_ITEM_ID"], LBL[1], LBL[2], LBL[3], "212395" } end
  return lines, qr, qg, qb
end

-- Types de l'apercu (selecteur du GUI) : type du concepteur + sous-type. Equipement : une arme et une armure
-- d'ensemble cote a cote. Sans le concepteur pour ce type : fausse infobulle Blizzard habillee.
TT.PREVIEW_TYPES = {
  { key = "gear",   kind = "item",  sub = "gear",   label = "TTD_SUB_GEAR" },
  { key = "misc",   kind = "item",  sub = "misc",   label = "TTD_SUB_MISC" },
  { key = "recipe", kind = "item",  sub = "recipe", label = "TTD_SUB_RECIPE" },
  { key = "spell",  kind = "spell", sub = "spell",  label = "TTD_SUB_SPELL" },
  { key = "talent", kind = "spell", sub = "talent", label = "TTD_SUB_TALENT" },
  { key = "player", kind = "unit",  sub = "pve",    label = "TOOLTIP_PV_PLAYER" },
  { key = "npc",    kind = "unit",  sub = "npc",    label = "TTD_SUB_NPC" },
  { key = "mount",  kind = "mount",                 label = "TOOLTIP_PV_MOUNT", need = "C_MountJournal" },
  { key = "toy",    kind = "toy",                   label = "TOOLTIP_PV_TOY", need = "C_ToyBox" },
  { key = "pet",    kind = "pet",                   label = "TOOLTIP_PV_PET", need = "C_PetJournal" },
  { key = "petAbility", kind = "petAbility",        label = "TOOLTIP_PV_PETABILITY", need = "C_PetBattles" },
}
function TT.PreviewTypes()
  local out = {}
  for _, t in ipairs(TT.PREVIEW_TYPES) do
    if not t.need or _G[t.need] then out[#out + 1] = t end
  end
  return out
end
TT.pvSel = "gear"

-- Lignes d'une fausse infobulle d'apres un modele du concepteur (gauche / droite, couleurs du jeu)
local function ModelLines(model)
  local out = {}
  for _, ln in ipairs(model and model.lines or {}) do
    if not ln.bar and ln.l then
      local lc, rc = ln.lc or { 1, 1, 1 }, ln.rc or { 1, 1, 1 }
      local e = { ln.l, lc[1], lc[2], lc[3] }
      if ln.r then e[5], e[6], e[7], e[8] = ln.r, rc[1], rc[2], rc[3] end
      if not ln.r and #ln.l > 48 then e.wrap = true end
      out[#out + 1] = e
    end
  end
  return out
end

function TT.CreatePreview(parent)
  local P = CreateFrame("Frame", nil, parent)
  -- Contenu mis a l'echelle pour tenir dans le cadre (infobulles hautes : equipement, ensembles)
  local inner = CreateFrame("Frame", nil, P)
  inner:SetPoint("TOPLEFT", P, "TOPLEFT", 0, 0)
  inner:SetSize(1, 1)
  local cards = { NewCard(inner), NewCard(inner) }
  local bar = CreateFrame("StatusBar", nil, inner)
  bar:SetMinMaxValues(0, 1)
  bar:SetValue(0.72)
  local barDefBg = bar:CreateTexture(nil, "BACKGROUND", nil, -8)
  barDefBg:SetAllPoints()
  barDefBg:SetColorTexture(0, 0, 0, 0.5)
  P.cards = cards
  P.design = {}

  function P:SetType(key)
    TT.pvSel = key
    self:Refresh()
  end

  function P:Refresh()
    local c = Cfg()
    local on = On()
    local TPm = ns.TooltipPanel
    local entry
    for _, t in ipairs(TT.PreviewTypes()) do if t.key == TT.pvSel then entry = t end end
    entry = entry or TT.PreviewTypes()[1]
    local kind = entry.kind
    local designed = on and TPm and TPm.Enabled(kind)
    -- Modeles : equipement = arme + armure d'ensemble
    local models = {}
    if TPm then
      local ok, m = pcall(TPm.PreviewModel, kind, false, entry.sub)
      if ok and m then models[1] = m end
      if entry.key == "gear" and TPm.PV and TPm.PV.armor then
        local ok2, m2 = pcall(TPm.PV.armor)
        if ok2 and m2 then models[2] = m2 end
      end
    end
    local scale = on and c.scale or 1
    local shown, unitCard = {}, nil
    local uR, uG, uB
    for i = 1, 2 do
      local card, D, model = cards[i], self.design[i], models[i]
      card:Hide()
      if D then D:Hide() end
      if model or (i == 1 and not TPm) then
        if designed and model then
          if not D then
            D = TPm.NewPanel(inner)
            D:SetClampedToScreen(false)
            self.design[i] = D
          end
          D:SetFrameStrata(self:GetFrameStrata())
          D:SetFrameLevel(self:GetFrameLevel() + 2)
          local okR, err = pcall(TPm.Render, D, model, TPm.Template(kind))
          if not okR then geterrorhandler()(err) end
          D:Show()
          shown[#shown + 1] = D
        else
          -- Fausse infobulle habillee : lignes du module pour le joueur, le sort et l'arme ; sinon celles du modele
          local lines, r, g, b
          if entry.key == "player" then
            lines, r, g, b = UnitLines(c, on)
            uR, uG, uB = r, g, b
            unitCard = card
          elseif entry.key == "spell" then
            lines = SpellLines(c, on)
          elseif entry.key == "gear" and i == 1 then
            lines, r, g, b = ItemLines(c, on)
          else
            lines = ModelLines(model)
            if kind == "unit" then unitCard = card end
          end
          FillCard(card, lines)
          card:SetScale(scale)
          if card.plain then card.plain:SetShown(not on) end
          local q = model and model.quality
          local qc = q and q >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
          if not r and qc then r, g, b = qc.r, qc.g, qc.b end
          contentColor[card] = (on and r) and { r, g, b } or nil
          TT.Skin(card)
          if on and c.textAdvanced then
            for _, row in ipairs(card.rows) do RecolorFS(row.L, c); RecolorFS(row.R, c) end
          end
          -- Ornements : icone et lueur (qualite, ecole, difficulte)
          if entry.key == "player" then
            SetIcon(card, nil)
            SetGlow(card, DifficultyRGB(UnitLevel("player")))
          else
            SetIcon(card, model and model.icon or nil)
            local a = model and model.accent
            if a then SetGlow(card, a[1], a[2], a[3]) else SetGlow(card, nil) end
          end
          card:Show()
          shown[#shown + 1] = card
        end
      end
    end
    -- Disposition : cote a cote, ecart elargi par l'icone a gauche des fausses infobulles
    local iconW = (on and c.showIcon) and ((c.iconSize or 36) + 10) or 0
    local gap = 28 + iconW
    local x, totalH = iconW, 0
    for _, f in ipairs(shown) do
      local s = f:GetScale()
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", inner, "TOPLEFT", x / s, -2 / s)
      x = x + f:GetWidth() * s + gap
      local h = f:GetHeight() * s + 2 + (f == unitCard and 14 or 0)
      if h > totalH then totalH = h end
    end
    local totalW = math.max(1, x - gap)
    local aw, ah = self:GetWidth(), self:GetHeight()
    local fit = 1
    if aw and aw > 0 and ah and ah > 0 then fit = math.min(1, aw / totalW, ah / math.max(1, totalH)) end
    inner:SetScale(fit)
    inner:ClearAllPoints()
    inner:SetPoint("TOPLEFT", self, "TOPLEFT", math.max(0, (aw - totalW * fit) / 2) / fit, 0)
    -- Barre de vie : sous la fausse infobulle d'unite seulement
    if unitCard then
      if on then
        TT.StyleBar(bar, unitCard)
        barDefBg:Hide()
        if c.healthClassColor ~= false and uR then bar:SetStatusBarColor(uR, uG, uB) else bar:SetStatusBarColor(0, 1, 0) end
        bar:SetShown(c.showHealthBar ~= false)
      else
        if barBg[bar] then barBg[bar]:Hide() end
        bar:SetAlpha(1)
        bar:SetStatusBarTexture(ns.Media.fallbackBar)
        bar:SetStatusBarColor(0, 1, 0)
        bar:SetHeight(8)
        bar:ClearAllPoints()
        bar:SetPoint("TOPLEFT", unitCard, "BOTTOMLEFT", 2, -1)
        bar:SetPoint("TOPRIGHT", unitCard, "BOTTOMRIGHT", -2, -1)
        barDefBg:Show()
        bar:Show()
      end
    else
      bar:Hide()
    end
  end
  P:SetScript("OnShow", function(self) self:Refresh() end)
  P:SetScript("OnSizeChanged", function(self) if self:IsVisible() then self:Refresh() end end)
  return P
end

-------------------------------------------------------------------------------------------------------------------
-- Evenements
-------------------------------------------------------------------------------------------------------------------
-- DialogueUI : ses recompenses de quete passent par sa propre infobulle, hors de nos panneaux. Son reglage
-- "Use Blizzard Tooltip" (lu a son chargement) les rend a GameTooltip, que nos panneaux redessinent. Force tant que le
-- module est actif, valeur du joueur rendue a la deconnexion (ses reglages ne sont jamais modifies durablement).
do
  local saved
  local dui = CreateFrame("Frame")
  dui:RegisterEvent("ADDON_LOADED")
  dui:RegisterEvent("PLAYER_LOGOUT")
  dui:SetScript("OnEvent", function(_, event, name)
    local db = _G.DialogueUI_DB
    if event == "ADDON_LOADED" then
      if name ~= "DialogueUI" then return end
      if type(db) ~= "table" or not On() then return end
      if saved == nil then saved = db.UseBlizzardTooltip == true end
      db.UseBlizzardTooltip = true
    elseif saved ~= nil and type(db) == "table" then
      db.UseBlizzardTooltip = saved
    end
  end)
end

local initEv = CreateFrame("Frame")
initEv:RegisterEvent("PLAYER_LOGIN")
initEv:SetScript("OnEvent", function(self)
  self:UnregisterAllEvents()
  TT.ApplySettings()
  -- Apres les addons qui habillent aussi l'infobulle des auras a la connexion (EllesmereUI)
  C_Timer.After(3, SyncAuraTooltip)
end)
