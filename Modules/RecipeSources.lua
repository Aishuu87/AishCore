-- Modules/RecipeSources.lua : fenetre des metiers (Forever). Filtre "Recettes non connues" ajoute au menu Filtrer :
-- les recettes non apprises du metier ouvert s'affichent en grise sous les connues, avec la competence requise
-- ("Elixir de la Mangouste - 280"). Fiche de droite d'une recette non apprise : zone, puis vendeur / mob, avec au
-- survol un panneau (taux de drop, prix, reputation) et au clic un marqueur sur la carte.
-- Donnees : Data/RecipeSources.lua (generate_recipe_sources.py, wago.tools + pfQuest).
-- Aucune fonction de Blizzard remplacee : la variante Camelot force SetShowUnlearned(false) et retire l'option du
-- menu ; les recettes (connues du client, cf. GetAllRecipeIDs) sont inserees dans le data provider de la liste en
-- post-hook de CraftingPage:Init, et seulement quand le filtre est actif.
-- Reglage : ns.DB.comfort.unlearnedRecipes (etat du filtre).
local addonName, ns = ...

ns.Modules = ns.Modules or {}
local RS = {}
ns.Modules.RecipeSources = RS

local L = ns.L or {}
local WHITE = "Interface\\Buttons\\WHITE8x8"
local GOLD = { 1, 0.78, 0.25 }
-- Groupe "Learned" de la liste (EnumUtil.MakeEnum de Blizzard_Professions.lua : Favorite, Learned, ...)
local GROUP_LEARNED = 2

local function DB() return ns.RecipeSources end

local function Enabled()
  return ns.IsForever and DB() ~= nil and ns.QoLEnabled()
end

-- Mode manette : filtre coupe. La case ajoutee au menu Filtrer et les recettes inserees dans la liste
-- taintent le FrameControlsManager (cf. ns.IsGamepadUI) -> focus d'interface bloque, /reload force.
local function FilterOn()
  local c = ns.GetCfg("comfort") or {}
  return Enabled() and c.unlearnedRecipes == true and not ns.IsGamepadUI()
end

local LOC_INDEX = ({ frFR = 2, deDE = 3 })[GetLocale()] or 1

-- ── Donnees ───────────────────────────────────────────────────────────────────────────────────────────
-- R[sort] = { competence, prix, factionID, rang, V, U, O, nV, nU, nO } (cf. en-tete du fichier de donnees)
local function Recipe(spellID) return DB() and DB().R[spellID] end

local function ZoneInfo(area)
  local z = area and DB().Z[area]
  if not z then return nil, 0 end
  local map = z[1] or 0
  local name
  if map > 0 and C_Map and C_Map.GetMapInfo then
    local mi = C_Map.GetMapInfo(map)
    name = mi and mi.name
  end
  return name or z[1 + LOC_INDEX] or z[2], map
end

-- Entite (PNJ ou objet) -> { name, zone, map, x, y, lvl, fac }
local function Entity(kind, id)
  local e = (kind == "O" and DB().O or DB().U)[id]
  if not e then return nil end
  local zoneName, map = ZoneInfo(e[4])
  return { id = id, kind = kind, name = e[LOC_INDEX] or e[1], zone = zoneName, map = map, x = e[5], y = e[6],
    lvl = e[7], fac = e[8] }
end

local function PlayerFac()
  local f = UnitFactionGroup and UnitFactionGroup("player")
  return f == "Alliance" and "A" or f == "Horde" and "H" or nil
end

-- Vendeur accessible a la faction du joueur (pfQuest : "A", "H", "AH" ; vide = inconnu)
local function FriendlyVendor(fac)
  local me = PlayerFac()
  return not (me and fac and fac ~= "" and not fac:find(me, 1, true))
end

-- Rang du maitre de profession d'apres le palier jaune de la recette (le client n'a pas la competence requise)
local RANK_MAX = { 90, 165, 240, 9999 }
local function RankIndex(yellow)
  for i, m in ipairs(RANK_MAX) do
    if yellow <= m then return i end
  end
  return 4
end
local RANK_DEFAULT = { "Apprentice", "Journeyman", "Expert", "Artisan" }
local function RankLabel(i) return L["RECIPES_RANK_" .. i] or RANK_DEFAULT[i] or "?" end

-- "Ville (Zone)" ou "Zone"
local function Place(sub, zone)
  local z = ZoneInfo(zone)
  local c = sub and sub > 0 and ZoneInfo(sub)
  if c and z and c ~= z then return c .. " (" .. z .. ")" end
  return c or z
end

-- Vendeurs a Faveurs marchandes : camp a l'ouest de la Croisee (Tarides) / aux Trois-Chemins (Les Carmines).
-- Positions absentes des sources du script : { uiMapID, x, y } releves sur method.gg, par nom anglais (MV)
local MF_POS = {
  ["Gor'mak"]            = { 1413, 49.8, 29.6 },
  ["Pawani"]             = { 1413, 49.6, 29.6 },
  ["Apothecary Durelle"] = { 1413, 49.8, 29.6 },
  ["Jim'bek"]            = { 1413, 49.6, 29.6 },
  ["Fizzlefuse"]         = { 1413, 49.8, 29.6 },
  ["Beneris"]            = { 1413, 49.6, 29.8 },
  ["Aza'bek"]            = { 1413, 49.6, 29.4 },
  ["Nina Surefire"]      = { 1433, 10.8, 72.6 },
  ["Mivin Shadowweave"]  = { 1433, 10.0, 72.8 },
  ["Alynsia"]            = { 1433, 11.2, 71.4 },
  ["Fritz Fizzle"]       = { 1433, 10.4, 74.6 },
  ["Daniel Stitchsong"]  = { 1433, 10.0, 72.6 },
  ["Stondry Darkhammer"] = { 1433, 10.4, 74.6 },
  ["Kalsey Sanden"]      = { 1433, 10.8, 72.6 },
}

local function FavorSources(rid)
  local m = DB().MF[rid]
  local vs = m and DB().MV[m[3]]
  if not vs then return nil end
  local list = {}
  for _, v in ipairs(vs) do
    if FriendlyVendor(v[3]) then   -- vendeurs de l'autre camp : jamais affiches
      local p = MF_POS[v[1]] or {}
      list[#list + 1] = { name = v[1], zone = ZoneInfo(v[2]), map = p[1] or 0, x = p[2], y = p[3],
        src = "MF", fac = v[3], cost = m[1], rank = m[2] }
    end
  end
  return list[1] and list or nil
end

-- Maitres de profession qui enseignent la recette (rang suffisant), ceux du camp du joueur en tete
local function TrainerSources(rid)
  local t = DB().T[rid]
  local tr = t and DB().TR[t[2]]
  if not tr then return nil end
  local need = RankIndex(t[1])
  local list = {}
  for _, e in ipairs(tr) do
    if e[1] >= need and FriendlyVendor(e[10]) then   -- maitres de l'autre camp : inutiles
      list[#list + 1] = { name = e[1 + LOC_INDEX] or e[2], zone = Place(e[5], e[6]), map = e[7], x = e[8], y = e[9],
        src = "T", fac = e[10], rank = e[1], need = need }
    end
  end
  table.sort(list, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    return a.name < b.name
  end)
  return list, need
end

-- Recettes absentes de pfQuest (nouvelles de Forever) : sources lues sur playfulls (P). PNJ reconnu dans pfQuest :
-- son entite (nom traduit, position) ; sinon nom anglais et zone seulement. Vendeur de son camp, butin, quete, reputation.
local function PageSources(rid)
  local p = DB().P and DB().P[rid]
  if not p then return nil end
  local vend, drops, rest = {}, {}, {}
  for _, s in ipairs(p) do
    local kind, uid, name, zone, extra = s[1], s[2], s[3], s[4], s[5]
    local e = uid and uid > 0 and Entity("U", uid) or nil
    if not e then e = { name = name, map = 0 } end
    if not e.zone or e.zone == "" then e.zone = ZoneInfo(zone) end
    if kind == "V" then
      e.src = "V"
      if extra and extra ~= "" then e.fac = extra end
      if FriendlyVendor(e.fac) then vend[#vend + 1] = e end   -- vendeurs de l'autre camp : jamais affiches
    elseif kind == "D" then
      e.src, e.chance = "U", extra
      drops[#drops + 1] = e
    elseif kind == "Q" then
      e.src, e.name = "Q", L["RECIPES_SRC_QUEST"] or "Quest"
      rest[#rest + 1] = e
    elseif kind == "R" then
      e.src = "R"
      rest[#rest + 1] = e
    end
  end
  table.sort(drops, function(a, b) return (a.chance or 0) > (b.chance or 0) end)
  local list = {}
  for _, t in ipairs({ vend, drops, rest }) do
    for _, e in ipairs(t) do list[#list + 1] = e end
  end
  return list[1] and list or nil
end

-- Sources d'une recette, la principale en tete : vendeur de sa faction, sinon le meilleur taux de drop
local function Sources(rec, rid)
  local list = {}
  local V, U, O = rec[5], rec[6], rec[7]
  local hostile = 0
  if V then
    for i = 1, #V, 2 do
      local e = Entity("U", V[i])
      if e then
        e.src, e.stock = "V", V[i + 1]
        -- Vendeurs de l'autre camp : jamais affiches
        if FriendlyVendor(e.fac) then list[#list + 1] = e else hostile = hostile + 1 end
      end
    end
  end
  for _, pair in ipairs({ { U, "U" }, { O, "O" } }) do
    local t, kind = pair[1], pair[2]
    if t then
      for i = 1, #t, 2 do
        local e = Entity(kind, t[i])
        if e then
          e.src, e.chance = kind, t[i + 1]
          -- Mob de donjon / raid : pfQuest n'a pas sa position, l'instance vient de playfulls
          local inst = rid and DB().I[rid]
          if not e.zone and inst then e.zone, e.inst, e.raid = ZoneInfo(inst[1]), true, inst[2] == 1 end
          list[#list + 1] = e
        end
      end
    end
  end
  return list, math.max(#list, (rec[8] or 0) - hostile + (rec[9] or 0) + (rec[10] or 0))
end

-- ── Textes ────────────────────────────────────────────────────────────────────────────────────────────
local function Money(c)
  if not c or c <= 0 then return nil end
  if GetCoinTextureString then return GetCoinTextureString(c) end
  return GetMoneyString and GetMoneyString(c) or tostring(c)
end

local function Chance(p)
  if not p or p <= 0 then return "?" end
  if p >= 10 then return string.format("%d %%", math.floor(p + 0.5)) end
  if p >= 1 then return (string.format("%.1f", p):gsub("%.0$", "")) .. " %" end
  return (string.format("%.2f", p):gsub("0+$", ""):gsub("%.$", "")) .. " %"
end

local function FactionName(id)
  if C_Reputation and C_Reputation.GetFactionDataByID then
    local d = C_Reputation.GetFactionDataByID(id)
    if d and d.name then return d.name end
  end
  if GetFactionInfoByID then
    local n = GetFactionInfoByID(id)
    if n then return n end
  end
  -- Faction pas encore decouverte par le personnage : nom embarque (Data/RecipeSources.lua)
  local f = DB().F and DB().F[id]
  if f then return f[LOC_INDEX] ~= "" and f[LOC_INDEX] or f[1] end
  return "#" .. id
end

local function RepText(rec)
  if not rec[3] or rec[3] == 0 then return nil end
  local standing = _G["FACTION_STANDING_LABEL" .. ((rec[4] or 0) + 1)] or tostring(rec[4])
  return string.format(L["RECIPES_REP"] or "Requires %s with %s", standing, FactionName(rec[3]))
end

local function CurrencyIcon()
  local id = DB().MFC
  local ci = id and id > 0 and C_CurrencyInfo and C_CurrencyInfo.GetCurrencyInfo and C_CurrencyInfo.GetCurrencyInfo(id)
  return ci and ci.iconFileID and ("|T" .. ci.iconFileID .. ":0|t") or ""
end

local function SourceLabel(e)
  if e.src == "Q" then return L["RECIPES_SRC_QUEST"] or "Quest" end
  if e.src == "R" then return L["RECIPES_SRC_REP"] or "Reputation" end
  if e.src == "V" then return L["RECIPES_SRC_VENDOR"] or "Vendor" end
  if e.src == "MF" then return L["RECIPES_SRC_MF"] or "Merchant's Favor vendor" end
  if e.src == "T" then return L["RECIPES_SRC_TRAINER"] or "Profession trainer" end
  if e.src == "O" then return L["RECIPES_SRC_OBJECT"] or "Found in" end
  return L["RECIPES_SRC_DROP"] or "Drop"
end

-- ── Marqueur sur la carte ─────────────────────────────────────────────────────────────────────────────
local function SetWaypoint(e)
  if not (e and e.map and e.map > 0 and e.x and e.x > 0) then
    local msg = e and e.inst and (L["RECIPES_NO_WAYPOINT"] or "Inside an instance: no map marker")
      or (L["RECIPES_NO_POSITION"] or "Position unknown: no map marker")
    UIErrorsFrame:AddMessage(msg, 1, 0.3, 0.3)
    return
  end
  local x, y = e.x / 100, e.y / 100
  local done
  if C_Map and C_Map.SetUserWaypoint and UiMapPoint and UiMapPoint.CreateFromCoordinates
    and (not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(e.map)) then
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(e.map, x, y))
    if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    done = true
  end
  local tt = _G.TomTom
  if tt and tt.AddWaypoint then
    pcall(tt.AddWaypoint, tt, e.map, x, y, { title = e.name, from = "AishCore" })
    done = true
  end
  if done then
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    UIErrorsFrame:AddMessage(string.format(L["RECIPES_WAYPOINT_SET"] or "Map marker placed: %s", e.name), 1, 0.82, 0.2)
  end
end

-- ── Panneau d'informations (meme style et animation que Modules/CraftableReagents.lua) ─────────────────
local PAD, ROW_H = 10, 18
local STAGGER, ROW_DUR, SLIDE = 0.045, 0.22, 14
local panel, panelOwner, curFont

local function Font() return curFont or ns.FONT_FALLBACK or STANDARD_TEXT_FONT end

local function EaseOut(t) t = 1 - t; return 1 - t * t * t end

local function NewText(parent, size)
  local fs = parent:CreateFontString(nil, "OVERLAY")
  fs:SetFont(Font(), size, "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 1)
  fs:SetJustifyH("LEFT")
  return fs
end

local function EnsurePanel()
  if panel then return panel end
  panel = CreateFrame("Frame", "AishCoreRecipeSourcePanel", UIParent, "BackdropTemplate")
  panel:SetFrameStrata("TOOLTIP")
  panel:SetClampedToScreen(true)
  panel:EnableMouse(false)
  panel:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 1 })
  panel:SetBackdropColor(0.04, 0.04, 0.05, 0.94)
  panel:SetBackdropBorderColor(GOLD[1] * 0.55, GOLD[2] * 0.55, GOLD[3] * 0.55, 1)
  -- Lisere dore a gauche, cote ligne survolee
  local edge = panel:CreateTexture(nil, "BORDER")
  edge:SetTexture(WHITE)
  edge:SetPoint("TOPLEFT", 1, -1)
  edge:SetPoint("BOTTOMLEFT", 1, 1)
  edge:SetWidth(2)
  edge:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.9)
  panel.title = NewText(panel, 13)
  panel.title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
  panel.title:SetPoint("TOPLEFT", PAD + 4, -PAD)
  panel.sub = NewText(panel, 11)
  panel.sub:SetTextColor(0.75, 0.75, 0.75)
  panel.sub:SetPoint("TOPLEFT", panel.title, "BOTTOMLEFT", 0, -3)
  panel.sep = panel:CreateTexture(nil, "ARTWORK")
  panel.sep:SetTexture(WHITE)
  panel.sep:SetHeight(1)
  panel.sep:SetVertexColor(1, 1, 1, 0.12)
  panel.hint = NewText(panel, 9)
  panel.hint:SetTextColor(0.38, 0.38, 0.38)
  panel.rows = {}
  panel.head = CreateFrame("Button", nil, panel)
  panel.head:SetPoint("TOPLEFT", PAD + 4, -PAD + 3)
  panel.head:SetPoint("RIGHT", -PAD, 0)
  panel.head:SetHeight(13 + 3 + 11 + 6)
  panel:Hide()
  return panel
end

local function HasMarker(e) return e and e.map and e.map > 0 and e.x and e.x > 0 end

-- Ligne / en-tete cliquable du panneau epingle : clic droit = marqueur sur `self.entry`
local function HotEnter(self)
  self.hl:Show()
  if ns.ShowCursorBadge then ns.ShowCursorBadge(self, "track") end
end
local function HotLeave(self)
  self.hl:Hide()
  if ns.HideCursorBadge then ns.HideCursorBadge(self) end
end
local function HotClick(self, button)
  if button == "RightButton" and self.entry then SetWaypoint(self.entry) end
end
local function MakeHot(b)
  b:RegisterForClicks("RightButtonUp")
  b.hl = b:CreateTexture(nil, "BACKGROUND")
  b.hl:SetTexture(WHITE)
  b.hl:SetVertexColor(GOLD[1], GOLD[2], GOLD[3], 0.12)
  b.hl:SetPoint("TOPLEFT", -4, 0)
  b.hl:SetPoint("BOTTOMRIGHT", 4, 0)
  b.hl:Hide()
  b:SetScript("OnEnter", HotEnter)
  b:SetScript("OnLeave", HotLeave)
  b:SetScript("OnClick", HotClick)
  b:EnableMouse(false)
end

local function Row(i)
  local r = panel.rows[i]
  if r then return r end
  r = CreateFrame("Button", nil, panel)
  r:SetHeight(ROW_H)
  r.left = NewText(r, 12)
  r.left:SetPoint("LEFT", 0, 0)
  r.right = NewText(r, 12)
  r.right:SetJustifyH("RIGHT")
  r.right:SetPoint("RIGHT", 0, 0)
  MakeHot(r)
  panel.rows[i] = r
  return r
end

-- Lignes du panneau : { left, right, color } ; separateur avant la 1re ligne marquee `sep`
local function SourceLines(rec, main, list, total)
  local lines = {}
  if rec[1] and rec[1] > 0 then lines[#lines + 1] = { L["RECIPES_SKILL_SHORT"] or "Required skill", tostring(rec[1]) } end
  if main.src == "MF" then
    lines[#lines + 1] = { L["RECIPES_PRICE"] or "Price", main.cost .. " " .. CurrencyIcon() }
    if main.rank and main.rank > 0 then
      local standing = _G["FACTION_STANDING_LABEL" .. (main.rank + 1)] or tostring(main.rank)
      lines[#lines + 1] = { string.format(L["RECIPES_REP"] or "Requires %s with %s", standing, FactionName(DB().MFF)),
        nil, { 1, 0.55, 0.3 } }
    end
  elseif main.src == "Q" or main.src == "R" then
    local rep = RepText(rec)
    if rep then lines[#lines + 1] = { rep, nil, { 1, 0.55, 0.3 } } end
  elseif main.src == "T" then
    -- Tous les maitres du camp du joueur : "Nom - Ville (Zone)", rang a droite
    for _, e in ipairs(list) do
      lines[#lines + 1] = { e.name .. "|cff8a8a8a - " .. (e.zone or "") .. "|r", RankLabel(e.rank), e = e }
    end
    return lines
  elseif main.src == "V" then
    local price = Money(rec[2])
    if price then lines[#lines + 1] = { L["RECIPES_PRICE"] or "Price", price } end
    local rep = RepText(rec)
    if rep then lines[#lines + 1] = { rep, nil, { 1, 0.55, 0.3 } } end
    if main.stock and main.stock > 0 then
      lines[#lines + 1] = { L["RECIPES_LIMITED"] or "Limited stock", nil, { 0.9, 0.9, 0.5 } }
    end
  else
    lines[#lines + 1] = { L["RECIPES_DROP_CHANCE"] or "Drop chance", Chance(main.chance) }
    local rep = RepText(rec)
    if rep then lines[#lines + 1] = { rep, nil, { 1, 0.55, 0.3 } } end
  end
  -- Autres sources
  local shown = 0
  for _, e in ipairs(list) do
    if e ~= main and shown < 6 then
      shown = shown + 1
      local left, right
      if e.src == "T" then
        left, right = e.name .. "|cff8a8a8a - " .. (e.zone or "") .. "|r", RankLabel(e.rank)
      elseif e.src == "V" or e.src == "MF" or e.src == "Q" or e.src == "R" then
        left, right = e.name, e.zone or ""
      else
        left, right = e.name .. "|cff8a8a8a  " .. (e.zone or "") .. "|r", Chance(e.chance)
      end
      local col = e.hostile and { 0.6, 0.35, 0.35 } or { 0.85, 0.85, 0.85 }
      lines[#lines + 1] = { left, right, col, e = e,
        sep = shown == 1, head = shown == 1 and (L["RECIPES_OTHER_SOURCES"] or "Also:") or nil }
    end
  end
  local rest = total - 1 - shown
  if rest > 0 then
    lines[#lines + 1] = { string.format(L["RECIPES_MORE"] or "+%d more", rest), nil, { 0.55, 0.55, 0.55 } }
  end
  return lines
end

function RS._Step(t)
  local n = panel._n or 0
  local hintDelay = n * STAGGER
  panel:SetAlpha(EaseOut(math.min(1, t / 0.12)))
  for i = 1, n do
    local row = panel.rows[i]
    local e = EaseOut(math.max(0, math.min(1, (t - (i - 1) * STAGGER) / ROW_DUR)))
    row:SetAlpha(e)
    row:ClearAllPoints()
    row:SetPoint("TOPLEFT", PAD + 4 + SLIDE * (1 - e), row._y)
  end
  panel.hint:SetAlpha(EaseOut(math.max(0, math.min(1, (t - hintDelay) / ROW_DUR))))
  return t >= hintDelay + ROW_DUR
end

local function PanelOnUpdate(self, elapsed)
  self._t = (self._t or 0) + elapsed
  if RS._Step(self._t) then self:SetScript("OnUpdate", nil) end
end

-- Panneau epingle (clic gauche sur la source) : reste ouvert, ses lignes se survolent, clic droit = marqueur
local pinned
local outside = CreateFrame("Frame")

-- `still` : reconstruit sans rejouer l'animation (bascule epingle / libre)
local function ShowPanel(owner, d, still)
  EnsurePanel()
  if not panel.head.hl then MakeHot(panel.head) end
  local rec, main, list, total = d.rec, d.main, d.list, d.total
  panelOwner = owner
  panel._d = d
  local f = Font()
  panel.title:SetFont(f, 13, "")
  panel.sub:SetFont(f, 11, "")
  panel.hint:SetFont(f, 9, "")
  local sub
  if main.src == "T" then
    panel.title:SetText(L["RECIPES_SRC_TRAINER"] or "Profession trainer")
    sub = (L["RECIPES_RANK_NEED"] or "Required rank") .. " : " .. RankLabel(main.need)
  else
    panel.title:SetText(main.name)
    sub = SourceLabel(main)
    if main.lvl and main.lvl ~= "" then sub = sub .. "  ·  " .. string.format(L["RECIPES_LEVEL"] or "Level %s", main.lvl) end
  end
  panel.sub:SetText(sub)
  -- En-tete : marqueur de la source principale (hors maitres, listes ligne par ligne)
  local headEntry = main.src ~= "T" and HasMarker(main) and main or nil
  panel.head.entry = headEntry
  panel.head:EnableMouse(pinned and headEntry and true or false)
  panel.head.hl:Hide()
  local headW = math.max(panel.title:GetStringWidth(), panel.sub:GetStringWidth())
  local y = -(PAD + 13 + 3 + 11 + 8)
  panel.sep:ClearAllPoints()
  panel.sep:SetPoint("TOPLEFT", PAD + 4, y)
  panel.sep:SetPoint("TOPRIGHT", -PAD, y)
  y = y - 6
  local lines = SourceLines(rec, main, list, total)
  local n, leftW, rightW = 0, 0, 0
  local function Hot(r, e)
    r.entry = HasMarker(e) and e or nil
    r:EnableMouse(pinned and r.entry and true or false)
    r.hl:Hide()
  end
  for _, ln in ipairs(lines) do
    if ln.head then
      n = n + 1
      local r = Row(n)
      r.left:SetFont(f, 11, ""); r.right:SetFont(f, 11, "")
      r.left:SetText(ln.head); r.left:SetTextColor(0.55, 0.55, 0.55)
      r.right:SetText("")
      Hot(r, nil)
      y = y - 4
      r._y = y
      y = y - ROW_H
      leftW = math.max(leftW, r.left:GetStringWidth())
    end
    n = n + 1
    local r = Row(n)
    r.left:SetFont(f, 12, ""); r.right:SetFont(f, 12, "")
    r.left:SetText(ln[1]); r.right:SetText(ln[2] or "")
    local c = ln[3] or { 0.85, 0.85, 0.85 }
    r.left:SetTextColor(c[1], c[2], c[3])
    r.right:SetTextColor(1, 1, 1)
    Hot(r, ln.e)
    r._y = y
    y = y - ROW_H
    leftW = math.max(leftW, r.left:GetStringWidth())
    rightW = math.max(rightW, r.right:GetStringWidth())
  end
  for i = n + 1, #panel.rows do panel.rows[i]:Hide() end
  local rowW = leftW + (rightW > 0 and (24 + rightW) or 0)
  panel.hint:SetText(pinned and (L["RECIPES_HINT_PINNED"] or "Right-click a line: map marker") or "")
  local hintW = pinned and panel.hint:GetStringWidth() or 0
  local w = math.max(headW, rowW, hintW) + PAD * 2 + 4
  panel:SetWidth(math.ceil(w))
  for i = 1, n do
    panel.rows[i]:SetWidth(rowW)
    panel.rows[i]:Show()
  end
  panel.hint:ClearAllPoints()
  if pinned then
    y = y - 4
    panel.hint:SetPoint("TOPLEFT", PAD + 4, y)
    y = y - 12
  else
    panel.hint:SetPoint("TOPLEFT", PAD + 4, y)
  end
  panel:SetHeight(math.ceil(-y + PAD - 2))
  panel._n = n
  panel:EnableMouse(pinned and true or false)
  panel:ClearAllPoints()
  panel:SetPoint("TOPLEFT", owner, "BOTTOMLEFT", -4, -6)
  if still then
    panel:SetScript("OnUpdate", nil)
    RS._Step(10)
    panel:Show()
    return
  end
  panel._t = 0
  panel:SetAlpha(0)
  RS._Step(0)
  panel:Show()
  panel:SetScript("OnUpdate", PanelOnUpdate)
end

local function SetPinned(on)
  on = on and true or false
  if pinned == on then return end
  pinned = on
  if on then
    pcall(outside.RegisterEvent, outside, "GLOBAL_MOUSE_DOWN")
  else
    outside:UnregisterAllEvents()
  end
end

local function HidePanel(owner)
  if panel and (owner == nil or panelOwner == owner) then
    SetPinned(false)
    panel:SetScript("OnUpdate", nil)
    panel:Hide()
    panelOwner = nil
  end
end

-- Clic hors du panneau epingle (et hors de la source) : ferme
outside:SetScript("OnEvent", function()
  if not (panel and panel:IsShown()) then SetPinned(false); return end
  if panel:IsMouseOver() or (panelOwner and panelOwner:IsMouseOver()) then return end
  local owner = panelOwner
  HidePanel()
  if owner and owner.Unhover then owner:Unhover() end
end)

-- ── Fiche de droite : zone + source sous le nom ───────────────────────────────────────────────────────
local block

local function EnsureBlock(form)
  if block then return block end
  block = CreateFrame("Frame", nil, form)
  block:SetSize(10, 30)
  block.zone = NewText(block, 11)
  block.zone:SetPoint("TOPLEFT", 0, 0)
  block.zone:SetTextColor(0.62, 0.62, 0.62)
  block.zoneIcon = block:CreateTexture(nil, "ARTWORK")
  block.zoneIcon:SetSize(14, 14)
  block.zoneIcon:SetPoint("TOPLEFT", 0, 1)
  block.zoneIcon:Hide()
  local src = CreateFrame("Button", nil, block)
  src:SetHeight(14)
  src:SetPoint("TOPLEFT", block.zone, "BOTTOMLEFT", 0, -2)
  src:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  src.text = NewText(src, 12)
  src.text:SetPoint("LEFT", 0, 0)
  src.icon = src:CreateTexture(nil, "ARTWORK")
  src.icon:SetSize(14, 14)
  src.icon:SetPoint("LEFT", 0, 0)
  src.icon:Hide()
  src.line = src:CreateTexture(nil, "ARTWORK")
  src.line:SetTexture(WHITE)
  src.line:SetHeight(1)
  src.line:SetPoint("TOPLEFT", src.text, "BOTTOMLEFT", 0, -1)
  src.line:SetPoint("TOPRIGHT", src.text, "BOTTOMRIGHT", 0, -1)
  src.line:Hide()
  function src:Unhover()
    self.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    self.line:Hide()
  end
  src:SetScript("OnEnter", function(self)
    local d = self.data
    if not d then return end
    self.text:SetTextColor(1, 1, 1)
    self.line:SetVertexColor(1, 1, 1, 0.5)
    self.line:Show()
    if not (pinned and panelOwner == self) then ShowPanel(self, d) end
    if ns.ShowCursorBadge and HasMarker(d.main) then ns.ShowCursorBadge(self, "track") end
  end)
  src:SetScript("OnLeave", function(self)
    if pinned and panelOwner == self then return end   -- liste epinglee : la source reste soulignee
    self:Unhover()
    HidePanel(self)
  end)
  src:SetScript("OnClick", function(self, button)
    local d = self.data
    if not d then return end
    if button == "RightButton" then
      SetWaypoint(d.main)
    else
      -- Clic gauche : epingle / libere la liste, pour marquer une autre source
      SetPinned(not (pinned and panelOwner == self))
      PlaySound(pinned and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
      ShowPanel(self, d, true)
    end
  end)
  src:SetScript("OnHide", function(self) HidePanel(self) end)
  block.src = src
  return block
end

-- Texte de source du jeu (repli sans donnees pfQuest) : codes couleur et icones retires
local function GameSourceText(recipeID)
  local T = C_TradeSkillUI
  local t = T.GetRecipeSourceText and T.GetRecipeSourceText(recipeID)
  if type(t) ~= "string" or t == "" then return nil end
  t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|n", "\n")
  t = t:gsub("^%s+", ""):gsub("%s+$", "")
  return t ~= "" and t or nil
end

-- Sources d'une recette, calculees une fois (faction et langue ne changent pas en cours de session)
local srcCache = {}
local function CachedSources(rid, rec)
  local c = srcCache[rid]
  if not c then
    local list, total = {}, 0
    if rec then list, total = Sources(rec, rid) end
    if not list[1] then list = FavorSources(rid) or PageSources(rid) or TrainerSources(rid) or {}; total = #list end
    rec = rec or { 0, 0, 0, 0 }
    c = { list = list, total = total, data = list[1] and { rec = rec, main = list[1], list = list, total = total } }
    srcCache[rid] = c
  end
  return c
end

local function DecorateForm(form, recipeInfo)
  if block then block:Hide() end
  if not (Enabled() and form and recipeInfo and not recipeInfo.learned) then return end
  local rid = recipeInfo.recipeID
  local rec = Recipe(rid)
  local c = CachedSources(rid, rec)
  local main = c.list[1]
  local lines
  if not main then
    -- Aucune source connue : texte du jeu, competence, reputation
    lines = {}
    local gameText = GameSourceText(rid)
    if gameText then lines[#lines + 1] = gameText end
    local skill = rec and rec[1] or 0
    if skill > 0 then lines[#lines + 1] = string.format(L["RECIPES_SKILL"] or "Requires skill %d", skill) end
    local rep = rec and RepText(rec)
    if rep then lines[#lines + 1] = rep end
    if #lines == 1 and skill > 0 then
      table.insert(lines, 1, L["RECIPES_UNKNOWN_SOURCE"] or "Recipe to find (source unknown)")
    end
    if #lines == 0 then return end
  end
  -- Sous "Requiert : ..." (outils, station) quand Blizzard l'affiche, sinon sous le nom. Dans le premier cas la
  -- place manque avant le temps de recharge : source sur une seule ligne, "Nom (Zone)"
  local tools = form.RequiredTools
  local hasTools = tools and tools:IsShown() and (tools:GetText() or "") ~= ""
  local anchor = hasTools and tools or form.OutputText
  local b = EnsureBlock(form)
  if b:GetParent() ~= form then b:SetParent(form) end
  b:SetFrameLevel(form:GetFrameLevel() + 10)
  curFont = form.OutputText and form.OutputText:GetFont() or nil
  local f = Font()
  b.zone:SetFont(f, 11, "")
  b.src.text:SetFont(f, 12, "")
  b.zone:SetWidth(300)
  b.zone:SetWordWrap(true)
  b.zoneIcon:Hide()
  b.zone:ClearAllPoints()
  b.zone:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
  if main then
    b.src:ClearAllPoints()
    if main.src == "T" then
      -- Formateur : "Maitre de profession - Artisan" seul ; la liste des maitres vient au survol
      b.zone:SetText("")
      b.src:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
      b.src.text:SetText(string.format(L["RECIPES_TRAINER"] or "Profession trainer - %s", RankLabel(main.need)))
    elseif hasTools then
      b.zone:SetText("")
      b.src:SetPoint("TOPLEFT", b, "TOPLEFT", 0, 0)
      b.src.text:SetText(main.zone and (main.name .. "  |cff9e9e9e(" .. main.zone .. ")|r") or main.name)
    else
      -- Donjon / raid : icone avant le nom de l'instance
      if main.inst then
        b.zoneIcon:SetAtlas(main.raid and "questlog-questtypeicon-raid" or "questlog-questtypeicon-dungeon")
        b.zoneIcon:Show()
        b.zone:ClearAllPoints()
        b.zone:SetPoint("LEFT", b.zoneIcon, "RIGHT", 3, 0)
      end
      b.zone:SetText(main.zone or "")
      b.src:SetPoint("TOPLEFT", b, "TOPLEFT", 0, -16)
      b.src.text:SetText(main.name)
    end
    -- Mob a tuer : epee (Crosshair_Attack_48 tournee d'un quart de tour, pointe vers la droite) avant son nom
    local si = b.src.icon
    b.src.text:ClearAllPoints()
    local iconW = 0
    if main.src == "U" then
      si:SetAtlas("Crosshair_Attack_48")
      si:SetRotation(-math.pi / 2)
      si:Show()
      b.src.text:SetPoint("LEFT", si, "RIGHT", 3, 0)
      iconW = 17
    else
      si:Hide()
      b.src.text:SetPoint("LEFT", 0, 0)
    end
    b.src.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    -- Largeur bornee au bord droit de la fiche : texte trop long tronque ("...") plutot que de deborder
    b.src.text:SetWordWrap(false)
    b.src.text:SetWidth(0)
    local left, right = anchor:GetLeft(), form:GetRight()
    local maxW = (left and right) and (right - left - 16 - iconW) or 260
    local textW = math.min(b.src.text:GetStringWidth(), maxW)
    b.src.text:SetWidth(math.max(20, textW))
    b.src:SetWidth(math.max(20, iconW + textW))
    b.src.data = c.data
    b.src:Show()
  else
    b.zone:SetText(table.concat(lines, "\n"))
    b.src.data = nil
    b.src:Hide()
  end
  -- Le bouton "Recette non apprise" de Blizzard occupe la meme place : masque, son texte est repris ci-dessus
  if form.RecipeSourceButton then form.RecipeSourceButton:Hide() end
  b:ClearAllPoints()
  b:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -4)
  b:SetWidth(300)
  b:Show()
end

-- ── Liste : recettes non apprises inserees dans le data provider ──────────────────────────────────────
local function ProfessionID(page)
  local pi = page and page.professionInfo
  return pi and pi.professionID
end

local function SearchText(page)
  local sb = page and page.RecipeList and page.RecipeList.SearchBox
  local t = sb and sb.GetText and sb:GetText()
  return (t and t ~= "") and t:lower() or nil
end

local function SkillOf(recipeID)
  local rec = Recipe(recipeID)
  return rec and rec[1] or 0
end

-- Recettes non apprises du metier ouvert : lues une fois (Init est rappele a chaque mise a jour de la liste,
-- sacs compris), relues au changement de metier ou a l'apprentissage d'une recette
local unlearned, unlearnedProf
local curSkill = 0
local present, catNodes = {}, {}

local function Unlearned(profID)
  if unlearned and unlearnedProf == profID then return unlearned end
  local T, W = C_TradeSkillUI, DB().W
  local list = {}
  for _, rid in ipairs(T.GetAllRecipeIDs() or {}) do
    if W[rid] and (not profID or not T.IsRecipeInSkillLine or T.IsRecipeInSkillLine(rid, profID)) then
      local ri = T.GetRecipeInfo(rid)
      if ri and not ri.learned and not ri.isDummyRecipe and not ri.isRecraft then
        ri._lname = ri.name and ri.name:lower() or ""
        list[#list + 1] = ri
      end
    end
  end
  unlearned, unlearnedProf = list, profID
  return list
end

function RS.ResetCache() unlearned = nil end

local function InjectUnlearned(page)
  if not FilterOn() then return end
  local list = page.RecipeList
  local sb = list and list.ScrollBox
  local dp = sb and sb.GetDataProvider and sb:GetDataProvider()
  local T = C_TradeSkillUI
  if not (dp and dp.GetRootNode and T.GetAllRecipeIDs) then return end
  local profID = ProfessionID(page)
  local search = SearchText(page)
  local pi = page.professionInfo
  curSkill = pi and pi.skillLevel or 0

  -- Recettes deja presentes (le filtre natif a pu en fournir) et categories des recettes connues
  wipe(present); wipe(catNodes)
  local cmp
  for _, node in dp:EnumerateEntireRange() do
    local d = node:GetData()
    if d then
      if d.recipeInfo then
        present[d.recipeInfo.recipeID] = true
      elseif d.categoryInfo and d.group ~= 1 and not catNodes[d.categoryInfo.categoryID] then   -- 1 = Favoris
        catNodes[d.categoryInfo.categoryID] = node
        cmp = cmp or node.sortComparator
      end
    end
  end

  local root = dp:GetRootNode()
  local function CategoryNode(cid)
    local cn = catNodes[cid]
    if cn then return cn end
    -- Categorie sans recette connue : creee parmi les connues (meme groupe), sans section separee
    local ci = cid > 0 and T.GetCategoryInfo and T.GetCategoryInfo(cid)
    ci = ci and CopyTable(ci) or { categoryID = cid, name = OTHER or "Other", uiOrder = 9999 }
    ci.group, ci.parentCategoryID = GROUP_LEARNED, nil
    ci.uiOrder = ci.uiOrder or 0
    cn = root:Insert({ categoryInfo = ci, group = GROUP_LEARNED })
    if cmp then cn:SetSortComparator(cmp, false, true) end
    cn:Insert({ topPadding = true, order = -1 })
    cn:Insert({ bottomPadding = true, order = 1 })
    catNodes[cid] = cn
    return cn
  end

  -- Chaque Insert invalide le provider, et la ScrollBox se redessine aussitot (FullUpdate) : avec ~100 recettes,
  -- gros freeze, repete a chaque reconstruction de la liste (elle suit la distance aux stations d'artisanat, donc
  -- en continu en marchant). Provider detache le temps des insertions, puis rattache une seule fois.
  local detached = false
  for _, ri in ipairs(Unlearned(profID)) do
    if not present[ri.recipeID] and (not search or ri._lname:find(search, 1, true)) then
      if not detached and sb.RemoveDataProvider then sb:RemoveDataProvider(); detached = true end
      CategoryNode(ri.categoryID or 0):Insert({ recipeInfo = ri, order = 0 })
    end
  end
  if detached then sb:SetDataProvider(dp, true) end   -- true : position de defilement gardee
  if list.NoResultsText then list.NoResultsText:SetShown(dp:IsEmpty()) end
end

-- Libelle d'une recette non apprise : "Nom - 280" (competence en rouge si le joueur ne l'a pas encore)
local function DecorateRow(frame, node)
  if not Enabled() then return end
  local d = node and node.GetData and node:GetData()
  local ri = d and d.recipeInfo
  if not (ri and not ri.learned and frame.Label) then return end
  local skill = SkillOf(ri.recipeID)
  if skill <= 0 then return end
  local col = curSkill >= skill and "|cff9a9a9a" or "|cffc05050"
  local label = frame.Label
  label:SetText((ri.name or "") .. "  " .. col .. "- " .. skill .. "|r")
  -- Meme calcul que ProfessionsRecipeListRecipeMixin:Init, sur le nouveau texte (largeur figee sur l'ancien)
  local used = 10
  if frame.Count and frame.Count:IsShown() then used = used + frame.Count:GetStringWidth() end
  if frame.SkillUps and frame.SkillUps:IsShown() then used = used + frame.SkillUps:GetWidth() end
  if frame.LockedIcon and frame.LockedIcon:IsShown() then used = used + frame.LockedIcon:GetWidth() end
  local avail = frame:GetWidth() - used
  label:SetWidth(frame:GetWidth())
  label:SetWidth(math.max(10, math.min(avail, label:GetStringWidth())))
end

-- ── Menu Filtrer ──────────────────────────────────────────────────────────────────────────────────────
local function Refresh()
  local pf = _G.ProfessionsFrame
  local page = pf and pf.CraftingPage
  if ns.IsGamepadUI() then return end   -- Init relance par nous : taint (cf. FilterOn)
  if page and page.professionInfo and page:IsVisible() then page:Init(page.professionInfo) end
end

-- Bouton "x" du menu Filtrer : visible aussi quand notre filtre est le seul actif (cf. HookPage)
local function FilterDropdown()
  local pf = _G.ProfessionsFrame
  local list = pf and pf.CraftingPage and pf.CraftingPage.RecipeList
  return list and list.FilterDropdown
end

local function SetFilter(on)
  if ns.DB and ns.DB.comfort then ns.DB.comfort.unlearnedRecipes = on and true or false end
  local dd = FilterDropdown()
  if dd and dd.ValidateResetState then dd:ValidateResetState() end
  Refresh()
end

local menuHooked
local function HookMenu()
  if menuHooked or not (Menu and Menu.ModifyMenu) then return end
  menuHooked = true
  Menu.ModifyMenu("MENU_PROFESSIONS_FILTER", function(_, root)
    if not Enabled() or ns.IsGamepadUI() or C_TradeSkillUI.IsNPCCrafting and C_TradeSkillUI.IsNPCCrafting() then return end
    local label = L["RECIPES_UNLEARNED"] or "Unlearned Recipes"
    local function IsOn() return FilterOn() end
    local function Toggle() SetFilter(not FilterOn()) end
    -- Juste sous "Peut faire progresser" (1re case du menu Camelot)
    if MenuUtil and MenuUtil.CreateCheckbox and root.Insert then
      local desc = MenuUtil.CreateCheckbox(label, IsOn, Toggle)
      root:Insert(desc, 2)
    else
      root:CreateCheckbox(label, IsOn, Toggle)
    end
  end)
end

-- ── Accroches ─────────────────────────────────────────────────────────────────────────────────────────
local pageHooked
local function HookPage()
  local pf = _G.ProfessionsFrame
  local page = pf and pf.CraftingPage
  if pageHooked or not (page and page.Init and page.RecipeList and page.SchematicForm) then return end
  pageHooked = true
  hooksecurefunc(page, "Init", function(self) InjectUnlearned(self) end)
  hooksecurefunc(page.SchematicForm, "Init", function(form, recipeInfo) DecorateForm(form, recipeInfo) end)
  -- Menu Filtrer : le "x" remet aussi notre filtre a zero, et s'affiche tant qu'il est actif
  local dd = page.RecipeList.FilterDropdown
  if dd and dd.ResetButton then
    dd.ResetButton:HookScript("OnClick", function() if FilterOn() then SetFilter(false) end end)
    if dd.ValidateResetState then
      hooksecurefunc(dd, "ValidateResetState", function(self)
        if FilterOn() and not self.ResetButton:IsShown() then self.ResetButton:Show() end
      end)
      dd:ValidateResetState()
    end
  end
  local sb = page.RecipeList.ScrollBox
  if ScrollUtil and ScrollUtil.AddInitializedFrameCallback then
    ScrollUtil.AddInitializedFrameCallback(sb, function(_, frame, node) DecorateRow(frame, node) end, RS)
  end
end

local function TryHook()
  if not ns.IsForever or not DB() then return end
  HookMenu()
  HookPage()
end

function RS.ApplySettings()
  TryHook()
  if not Enabled() then
    HidePanel()
    if block then block:Hide() end
  end
  Refresh()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_LOGIN")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_SHOW")
pcall(ev.RegisterEvent, ev, "TRADE_SKILL_CLOSE")
pcall(ev.RegisterEvent, ev, "NEW_RECIPE_LEARNED")
pcall(ev.RegisterEvent, ev, "SKILL_LINES_CHANGED")
ev:SetScript("OnEvent", function(_, event, arg1)
  if event == "NEW_RECIPE_LEARNED" or event == "SKILL_LINES_CHANGED" or event == "TRADE_SKILL_SHOW" then
    unlearned = nil   -- recettes non apprises a relire
  end
  if event == "NEW_RECIPE_LEARNED" or event == "SKILL_LINES_CHANGED" then return end
  if event == "ADDON_LOADED" then
    if arg1 == "Blizzard_Professions" then TryHook() end
  elseif event == "TRADE_SKILL_CLOSE" then
    HidePanel()
  else
    TryHook()
  end
end)
