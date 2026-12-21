-- Modules/Comfort.lua : confort de jeu. CVars de rendu en un clic + petits raccourcis de commandes.
local addonName, ns = ...

ns.Modules = ns.Modules or {}
local Comfort = {}
ns.Modules.Comfort = Comfort

-- Cle de reglage -> CVar, valeur activee par defaut, valeur desactivee (defaut Blizzard).
-- min / max / step : petit curseur sous la case (valeur choisie : _device[key .. "Val"]) ; values : paliers imposes
-- (le curseur va de 1 a #values). Sans min ni values : simple bascule.
local CVAR_TOGGLES = {
  { key = "groundDensity", cvar = "groundEffectDensity",   on = 256, off = 48,  min = 16, max = 256, step = 8 },
  { key = "groundFade",    cvar = "groundEffectFade",      on = 370, off = 70,  min = 0, max = 510, step = 10 },
  { key = "groundDist",    cvar = "groundEffectDist",      on = 500, off = 320, min = 70, max = 500, step = 10 },
  { key = "sharpen",       cvar = "ResampleAlwaysSharpen", on = 1,   off = 0,   min = 0, max = 1, step = 1 },
  -- off = nil : valeur par defaut du jeu, lue a l'application (C_CVar.GetCVarDefault)
  { key = "objFade",       cvar = "lodObjectFadeScale",    on = 200, min = 50, max = 400, step = 10 },
  -- invert : curseur inverse (valeur basse = plus de details, a droite comme les autres)
  { key = "objCull",       cvar = "lodObjectCullSize",     on = 8,   min = 0, max = 100, step = 1, invert = true },
  { key = "terrainLod",    cvar = "terrainLodDist",        on = 1000, min = 100, max = 1000, step = 50 },
  { key = "reflection",    cvar = "reflectionMode",        on = 3,   off = 1,   min = 0, max = 3, step = 1 },
  { key = "weather",       cvar = "weatherDensity",        on = 3,   off = 1,   min = 0, max = 3, step = 1 },
  -- Repris de Forever Graphics Enhancer
  { key = "ripple",        cvar = "rippleDetail",          on = 2,   min = 0, max = 2, step = 1 },
  { key = "sunshafts",     cvar = "sunshafts",            on = 2,   min = 0, max = 2, step = 1 },
  { key = "horizon",       cvar = "horizonStart",          on = 4000, min = 400, max = 5000, step = 100 },
  { key = "wmoLod",        cvar = "wmoLodDist",            on = 800, min = 100, max = 1200, step = 50 },
  { key = "shadowSize",    cvar = "shadowTextureSize",     on = 2048, values = { 512, 1024, 2048, 4096 } },
}
local TOGGLE_BY_KEY = {}
for _, t in ipairs(CVAR_TOGGLES) do TOGGLE_BY_KEY[t.key] = t end

local function Cfg()
  if not ns.QoLEnabled() then return {} end
  return ns.GetCfg("comfort") or {}
end

-- ── Rendu graphique : reglages du PC, pas du profil ─────────────────────────
-- Les 4 bascules de CVAR_TOGGLES dependent de la machine (carte graphique, gout d'affichage) : elles
-- vivent dans AishaddonDB._device[<compte>], jamais dans le profil. Un profil partage n'en emporte donc
-- aucune (desactivees par defaut chez les autres) ; la cle de compte (hash du BattleTag, comme le setup
-- AishUI) empeche aussi un pack livre avec ma SavedVariable de les activer chez les joueurs.
local function DeviceKey()
  if BNGetInfo then
    local _, tag = BNGetInfo()
    if tag and tag ~= "" then
      local h = 5381
      for i = 1, #tag do h = (h * 33 + tag:byte(i)) % 4294967296 end
      return string.format("%08x", h)
    end
  end
  return "local"
end

local function GetDevice()
  if not AishaddonDB then return {} end
  AishaddonDB._device = AishaddonDB._device or {}
  local k = DeviceKey()
  AishaddonDB._device[k] = AishaddonDB._device[k] or {}
  return AishaddonDB._device[k]
end
-- Partage avec les autres reglages "du compte, jamais du profil" (ex. icones de nouveautes, Data/PatchNotes.lua)
ns.GetDeviceSettings = GetDevice

-- Ancien emplacement (profil) : on recupere la valeur du profil actif une fois, puis on la retire du profil.
local function MigrateFromProfile()
  local prof = ns.DB and ns.DB.comfort
  if not prof then return end
  local dev = GetDevice()
  for _, t in ipairs(CVAR_TOGGLES) do
    if prof[t.key] ~= nil then
      if dev[t.key] == nil then dev[t.key] = prof[t.key] and true or false end
      prof[t.key] = nil
    end
  end
end

function Comfort.GetToggle(key)
  return GetDevice()[key] == true
end

local function GetCVarNum(name)
  local ok, v = pcall(C_CVar.GetCVar, name)
  return ok and tonumber(v) or nil
end

local function DefaultOff(t)
  if t.off ~= nil then return t.off end
  local ok, v = pcall(C_CVar.GetCVarDefault, t.cvar)
  return ok and tonumber(v) or nil
end

-- Valeur choisie au curseur "Base" (sinon la valeur "on" d'origine)
-- Valeur enregistree ramenee dans les bornes actuelles (ex. horizon plafonne a 5000 apres coup)
local function Clamp(t, v)
  if v and t.min and t.max then v = math.max(t.min, math.min(t.max, v)) end
  return v
end

local function OnValue(t)
  local v = tonumber(GetDevice()[t.key .. "Val"])
  return Clamp(t, v or t.on)
end

-- ── Reglages specifiques par zone ───────────────────────────────────────────
-- raid : raids (10 joueurs et +) et champs de bataille ; instance : donjons, gouffres, scenarios, arenes ;
-- city : capitales. Zone cochee (dev.zone_<z>) : chaque option y prend dev[<key>Val_<z>] (defaut : la Base).
Comfort.ZONES = { "raid", "instance", "city" }

-- uiMapID des capitales (Retail et Forever, sans collision) ; les sous-cartes sont trouvees par leurs parents
local CAPITALS = {}
for _, id in ipairs({
  84, 85, 86, 87, 88, 89, 90, 998, 103, 110, 111,     -- capitales historiques, Shattrath
  1453, 1454, 1455, 1456, 1457, 1458,                 -- Forever
  125, 126, 627, 628, 629,                            -- Dalaran (Norfendre, Legion)
  391, 392, 393, 394, 622, 624,                       -- Pandarie, Ashran
  1161, 1163, 1164, 1165, 1670, 1671, 1672, 1673,     -- Boralus, Dazar'alor, Oribos
  2112, 2134, 2339, 2393, 2605,                       -- Valdrakken, Dornogal, Lune-d'argent (Midnight)
}) do CAPITALS[id] = true end

local function InCapital()
  local id = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
  for _ = 1, 8 do
    if not id or id == 0 then return false end
    if CAPITALS[id] then return true end
    local info = C_Map.GetMapInfo(id)
    id = info and info.parentMapID
  end
  return false
end

local function ZoneKind()
  local inInst, itype = IsInInstance()
  if inInst then
    if itype == "raid" or itype == "pvp" then return "raid" end
    if itype == "party" or itype == "scenario" or itype == "arena" then return "instance" end
    return nil
  end
  return InCapital() and "city" or nil
end
Comfort.CurrentZone = ZoneKind

-- Valeur a poser ici : celle de la zone si elle est cochee, sinon la Base
local function EffectiveValue(t, zone)
  local dev = GetDevice()
  if zone and dev["zone_" .. zone] then
    local v = tonumber(dev[t.key .. "Val_" .. zone])
    if v then return Clamp(t, v) end
  end
  return OnValue(t)
end

-- Active : pose la valeur choisie. Desactive : ne restaure la valeur Blizzard que si la valeur actuelle
-- est bien la notre (lastSet : celle posee avant un changement de zone), pour ne jamais ecraser un reglage
-- fait ailleurs.
local lastSet = {}
local lastZone = false   -- type de zone des valeurs posees ("none" hors zone), false = jamais applique
-- "Qualite graphismes en raid" de Blizzard (RAIDsettingsEnabled 1) : en raid et en champ de bataille, le jeu lit
-- les doublons RAID<cvar> (RAIDhorizonStart...) a la place des CVars normaux. On y pose la valeur Raids (sinon la
-- Base) ; la valeur Blizzard d'avant est gardee (<key>RaidPrev) et rendue quand l'option ou ce mode est coupe.
local function ApplyRaidCVar(dev, t, raidOn)
  local rc = "RAID" .. t.cvar
  local rcur = GetCVarNum(rc)
  if rcur == nil then return end
  local prevK, setK = t.key .. "RaidPrev", t.key .. "RaidSet"
  if dev[t.key] and raidOn then
    local want = EffectiveValue(t, "raid")
    if dev[prevK] == nil then dev[prevK] = rcur end
    if rcur ~= want then pcall(C_CVar.SetCVar, rc, want) end
    dev[setK] = want
  elseif dev[prevK] ~= nil then
    if rcur == dev[setK] then pcall(C_CVar.SetCVar, rc, dev[prevK]) end
    dev[prevK], dev[setK] = nil, nil
  end
end

local function ApplyCVars()
  local dev = GetDevice()
  local zone = ZoneKind()
  lastZone = zone or "none"
  local raidOn = GetCVarNum("RAIDsettingsEnabled") == 1
  for _, t in ipairs(CVAR_TOGGLES) do
    ApplyRaidCVar(dev, t, raidOn)
    local cur = GetCVarNum(t.cvar)
    local want = EffectiveValue(t, zone)
    if cur == nil then
      -- CVar absent de ce client : rien
    elseif dev[t.key] then
      if cur ~= want then pcall(C_CVar.SetCVar, t.cvar, want) end
      lastSet[t.key] = want
    elseif cur == want or cur == lastSet[t.key] then
      local off = DefaultOff(t)
      if off ~= nil and cur ~= off then pcall(C_CVar.SetCVar, t.cvar, off) end
      lastSet[t.key] = nil
    end
  end
end

-- Changement de zone : on ne repasse que si le type de zone change. Apres un ecran de chargement, la carte du
-- joueur peut encore etre inconnue : on reverifie un peu plus tard.
local function CheckZone()
  if (ZoneKind() or "none") ~= lastZone then ApplyCVars() end
end
local zoneEv = CreateFrame("Frame")
for _, e in ipairs({ "ZONE_CHANGED_NEW_AREA", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "PLAYER_ENTERING_WORLD" }) do
  zoneEv:RegisterEvent(e)
end
-- Un reglage Blizzard (preset, curseur, mode raid) reecrit le CVar d'une option cochee : on repasse juste apres lui.
-- Option decochee : on laisse faire Blizzard.
local WATCHED = { raidsettingsenabled = true }
for _, t in ipairs(CVAR_TOGGLES) do
  WATCHED[t.cvar:lower()] = t.key
  WATCHED[("RAID" .. t.cvar):lower()] = t.key
end
local reapplyPending = false
pcall(zoneEv.RegisterEvent, zoneEv, "CVAR_UPDATE")
zoneEv:SetScript("OnEvent", function(_, event, name)
  if event == "CVAR_UPDATE" then
    local w = type(name) == "string" and WATCHED[name:lower()]
    if not w or reapplyPending then return end
    if w ~= true and GetDevice()[w] ~= true then return end
    reapplyPending = true
    C_Timer.After(0.5, function() reapplyPending = false; ApplyCVars() end)
    return
  end
  CheckZone()
  if event == "PLAYER_ENTERING_WORLD" or event == "ZONE_CHANGED_NEW_AREA" then
    C_Timer.After(1, CheckZone)
    C_Timer.After(3, CheckZone)
  end
end)

-- ── Raccourcis ──────────────────────────────────────────────────────────────

local function Say(msg)
  print("|cff33aaffAishCore|r " .. msg)
end

local function SlashReload()
  C_UI.Reload()
end

local function SlashEditMode()
  if InCombatLockdown() then return Say(ERR_NOT_IN_COMBAT) end
  local f = _G.EditModeManagerFrame
  if not f then return end
  if f:IsShown() then HideUIPanel(f) else ShowUIPanel(f) end
end

local function SlashCDM()
  if InCombatLockdown() then return Say(ERR_NOT_IN_COMBAT) end
  if not _G.CooldownViewerSettings and C_AddOns and C_AddOns.LoadAddOn then
    pcall(C_AddOns.LoadAddOn, "Blizzard_CooldownViewer")
  end
  local f = _G.CooldownViewerSettings
  if not f then return end
  if f:IsShown() then HideUIPanel(f) else ShowUIPanel(f) end
end

-- /tt message : chuchote a la cible (joueur) ; sans message, ouvre la saisie du chuchotement
local function SlashTellTarget(msg)
  if ns.InPvPInstance() then return end   -- champ de bataille / arene : coupe (saisie de Blizzard taintee)
  if not (UnitExists("target") and UnitIsPlayer("target")) then
    return Say(ERR_GENERIC_NO_TARGET or "No target")
  end
  -- Nom-Royaume (royaume sans espaces) ; royaume absent = meme royaume que le joueur
  local name, realm = UnitName("target")
  local secret = ns.IsSecret and (ns.IsSecret(name) or ns.IsSecret(realm))
  if secret or not name or name == "" then return end
  if realm and realm ~= "" then name = name .. "-" .. realm:gsub("[%s%-]", "") end
  msg = msg and msg:match("^%s*(.-)%s*$") or ""
  if msg == "" then
    local tell = (ChatFrameUtil and ChatFrameUtil.SendTell) or _G.ChatFrame_SendTell
    if tell then tell(name) end
    return
  end
  local send = (C_ChatInfo and C_ChatInfo.SendChatMessage) or _G.SendChatMessage
  send(msg, "WHISPER", nil, name)
end

-- Enregistre / retire les commandes : SlashCmdList est relu a chaque saisie, donc un simple
-- nil rend la commande a un eventuel autre addon.
local SLASHES = {
  { name = "AISHCORE_RL",   cmd = "/rl",   fn = SlashReload   },
  { name = "AISHCORE_EDIT", cmd = "/edit", fn = SlashEditMode },
  { name = "AISHCORE_CDM",  cmd = "/cdm",  fn = SlashCDM      },
  { name = "AISHCORE_TT",   cmd = "/tt",   fn = SlashTellTarget },
}

local function ApplySlashes()
  local on = Cfg().shortcuts and true or false
  for _, s in ipairs(SLASHES) do
    if on then
      _G["SLASH_" .. s.name .. "1"] = s.cmd
      SlashCmdList[s.name] = s.fn
    else
      SlashCmdList[s.name] = nil
    end
  end
end

-- ── Fenetre marchand multi-pages ────────────────────────────────────────────
-- Meme principe que ElvUI_WindTools (ExtendMerchantPages) : MERCHANT_ITEMS_PER_PAGE agrandi,
-- frames MerchantItem supplementaires, puis repositionnement apres chaque mise a jour Blizzard.
local PAGE_ITEMS, BUYBACK_ITEMS = 10, 12
local merchantActive, merchantHooked = false, false
local CONFLICTS = { "ExtVendor", "Krowi_ExtendedVendorUI", "CompactVendor", "ElvUI_WindTools" }

local function MerchantConflict()
  -- Mode manette : MERCHANT_ITEMS_PER_PAGE reecrit par nous taint MerchantFrame_Update a chaque ouverture, donc
  -- l'etat du FrameControlsManager (cf. ns.IsGamepadUI) -> SetPreferredGamepadInteractTarget bloque.
  if ns.IsGamepadUI and ns.IsGamepadUI() then return true end
  for _, a in ipairs(CONFLICTS) do
    if C_AddOns.IsAddOnLoaded(a) then return true end
  end
  -- EllesmereUI en mode "liste" remplace toute la grille native
  if C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") and EllesmereUIDB and EllesmereUIDB.merchantShowAsList then
    return true
  end
  return false
end

-- EllesmereUI ne reskinne que MerchantItem1-12 : les cases ajoutees recoivent un habillage equivalent
-- (carte sombre, art Blizzard efface, icone carree, bordure 1 px a la couleur de qualite).
local function SkinExtraTile(item)
  if not C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") then return end
  if not item._aishBg then
    local bg = item:CreateTexture(nil, "BACKGROUND", nil, -7)
    bg:SetColorTexture(0.08, 0.08, 0.08, 0.92)
    bg:SetPoint("TOPLEFT", 2, -1)
    bg:SetPoint("BOTTOMRIGHT", -2, 1)
    item._aishBg = bg
    local edges = {}
    for k = 1, 4 do
      edges[k] = item:CreateTexture(nil, "BORDER", nil, -7)
      edges[k]:SetColorTexture(0.2, 0.2, 0.2, 1)
    end
    edges[1]:SetPoint("TOPLEFT", bg, "TOPLEFT");     edges[1]:SetPoint("TOPRIGHT", bg, "TOPRIGHT");       edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT", bg, "TOPLEFT");     edges[3]:SetPoint("BOTTOMLEFT", bg, "BOTTOMLEFT");   edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT", bg, "TOPRIGHT");   edges[4]:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT"); edges[4]:SetWidth(1)
    item._aishEdges = edges
  end
  -- Blizzard repeint l'art a chaque page : on le re-efface a chaque passe
  for _, r in ipairs({ item:GetRegions() }) do
    if r ~= item._aishBg and r.IsObjectType and r:IsObjectType("Texture") then
      local isEdge = false
      for _, e in ipairs(item._aishEdges) do if e == r then isEdge = true end end
      if not isEdge then r:SetAlpha(0) end
    end
  end
  local btn = item.ItemButton or _G[item:GetName() .. "ItemButton"]
  if btn then
    local nt = btn.GetNormalTexture and btn:GetNormalTexture()
    if nt then nt:SetAlpha(0) end
    local slot = _G[item:GetName() .. "SlotTexture"]
    if slot then slot:SetAlpha(0) end
    local icon = btn.icon or btn.Icon or _G[btn:GetName() .. "IconTexture"]
    if icon then
      pcall(icon.SetTexCoord, icon, 0.08, 0.92, 0.08, 0.92)
      -- Blizzard remet le cadrage d'origine a chaque mise a jour : on le reimpose au vol
      if not icon._aishCropHook then
        icon._aishCropHook = true
        local busy = false
        local function Crop(self)
          if busy then return end
          busy = true
          pcall(self.SetTexCoord, self, 0.08, 0.92, 0.08, 0.92)
          busy = false
        end
        hooksecurefunc(icon, "SetTexCoord", Crop)
        hooksecurefunc(icon, "SetTexture", Crop)
      end
    end
    local ring = btn.IconBorder
    local r, g, b = 0.2, 0.2, 0.2
    if ring then
      if ring:IsShown() then
        local qr, qg, qb = ring:GetVertexColor()
        -- Qualite commune/pauvre (blanc ou gris 0.66) : gris sombre neutre, comme EllesmereUI.
        -- Seules les vraies couleurs de qualite (vert, bleu, violet...) sont reprises.
        if qr and (math.max(qr, qg, qb) - math.min(qr, qg, qb)) > 0.15 then r, g, b = qr, qg, qb end
      end
      ring:SetAlpha(0)
    end
    if not btn._aishEdges then
      local edges = {}
      for k = 1, 4 do edges[k] = btn:CreateTexture(nil, "OVERLAY") end
      edges[1]:SetPoint("TOPLEFT");     edges[1]:SetPoint("TOPRIGHT");     edges[1]:SetHeight(1)
      edges[2]:SetPoint("BOTTOMLEFT");  edges[2]:SetPoint("BOTTOMRIGHT");  edges[2]:SetHeight(1)
      edges[3]:SetPoint("TOPLEFT");     edges[3]:SetPoint("BOTTOMLEFT");   edges[3]:SetWidth(1)
      edges[4]:SetPoint("TOPRIGHT");    edges[4]:SetPoint("BOTTOMRIGHT");  edges[4]:SetWidth(1)
      btn._aishEdges = edges
    end
    for _, e in ipairs(btn._aishEdges) do e:SetColorTexture(r, g, b, 1) end
    -- Tout autre calque du bouton (cadre blanc de slot, surbrillances Blizzard...) est efface,
    -- comme le fait EllesmereUI : seuls l'icone et nos bordures restent.
    local keep = {}
    if icon then keep[icon] = true end
    for _, e in ipairs(btn._aishEdges) do keep[e] = true end
    for _, rg in ipairs({ btn:GetRegions() }) do
      if not keep[rg] and rg.IsObjectType and rg:IsObjectType("Texture") then rg:SetAlpha(0) end
    end
    if not btn._aishCentred then
      btn._aishCentred = true
      btn:ClearAllPoints()
      btn:SetPoint("LEFT", item, "LEFT", 0, 0)
    end
  end
end

local function MerchantPages()
  return math.max(2, math.min(4, math.floor(Cfg().merchantPages or 3)))
end

-- Etat Blizzard d'origine, capture avant la 1re modification, pour pouvoir revenir en arriere en direct
local saved
local RESTORE_FRAMES = { "MerchantBuyBackItem", "MerchantSellAllJunkButton", "MerchantPrevPageButton", "MerchantNextPageButton", "MerchantPageText" }

local function CapturePoints(f)
  local t = {}
  for i = 1, f:GetNumPoints() do t[i] = { f:GetPoint(i) } end
  return t
end

local function SaveMerchantOriginals()
  if saved then return end
  saved = { width = MerchantFrame:GetWidth(), perPage = _G.MERCHANT_ITEMS_PER_PAGE, pts = {} }
  for i = 1, 12 do
    local f = _G["MerchantItem" .. i]
    if f then saved.pts[f] = CapturePoints(f) end
  end
  for _, n in ipairs(RESTORE_FRAMES) do
    local f = _G[n]
    if f then saved.pts[f] = CapturePoints(f) end
  end
end

local function RestoreMerchant()
  if not (saved and merchantActive) or InCombatLockdown() then return end
  merchantActive = false
  _G.MERCHANT_ITEMS_PER_PAGE = saved.perPage
  MerchantFrame:SetWidth(saved.width)
  for f, pts in pairs(saved.pts) do
    f:ClearAllPoints()
    for _, p in ipairs(pts) do f:SetPoint(p[1], p[2], p[3], p[4], p[5]) end
  end
  -- EllesmereUI avait decale MerchantItem1 de 3 px vers le bas (une seule fois)
  if C_AddOns.IsAddOnLoaded("EllesmereUIBlizzardSkin") and MerchantItem1 and saved.pts[MerchantItem1] then
    MerchantItem1:ClearAllPoints()
    for _, p in ipairs(saved.pts[MerchantItem1]) do MerchantItem1:SetPoint(p[1], p[2], p[3], p[4], (p[5] or 0) - 3) end
  end
  for i = 13, PAGE_ITEMS * 4 do
    local b = _G["MerchantItem" .. i]
    if b then b:Hide() end
  end
  if MerchantFrame:IsShown() and _G.MerchantFrame_Update then pcall(MerchantFrame_Update) end
end

-- Habillage protege (une erreur ne doit jamais casser la grille) : signalee une seule fois
local _skinErrShown = false
local function SafeSkinExtra(b)
  local ok, err = pcall(SkinExtraTile, b)
  if not ok and not _skinErrShown then
    _skinErrShown = true
    print("|cff33aaffAishCore|r habillage marchand : " .. tostring(err))
  end
end

-- Crochets de MerchantFrame_UpdateMerchantInfo / UpdateBuybackInfo : aussi appeles fenetre fermee (des dizaines de
-- fois par seconde en changeant de zone), ou l'habillage des cases faisait ~23 Ko de garbage par appel
local function LayoutMerchantItems()
  if not (merchantActive and MerchantFrame:IsShown()) then return end
  local numItems = GetMerchantNumItems()
  local page = MerchantFrame.page or 1
  for i = 1, _G.MERCHANT_ITEMS_PER_PAGE do
    local b = _G["MerchantItem" .. i]
    if not b then break end
    b:ClearAllPoints()
    -- Les cases 11-12 sont masquees par Blizzard (reservees au rachat) : on les remontre, mais
    -- seulement si un article existe a cet index.
    b:SetShown((page - 1) * _G.MERCHANT_ITEMS_PER_PAGE + i <= numItems)
    if i > 12 then SafeSkinExtra(b) end
    if (i % PAGE_ITEMS) == 1 then
      if i == 1 then
        b:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 11, -69)
      else
        b:SetPoint("TOPLEFT", _G["MerchantItem" .. (i - (PAGE_ITEMS - 1))], "TOPRIGHT", 12, 0)
      end
    elseif (i % 2) == 1 then
      b:SetPoint("TOPLEFT", _G["MerchantItem" .. (i - 2)], "BOTTOMLEFT", 0, -8)
    else
      b:SetPoint("TOPLEFT", _G["MerchantItem" .. (i - 1)], "TOPRIGHT", 12, 0)
    end
  end
  C_Timer.After(0, function()
    if not merchantActive then return end
    for i = 13, _G.MERCHANT_ITEMS_PER_PAGE do
      local b = _G["MerchantItem" .. i]
      if b and b:IsShown() then SafeSkinExtra(b) end
    end
  end)
end

-- Rachat : 12 cases sur toute la largeur (2 colonnes par page). Blizzard ne reaffiche que les
-- cases 11-12, or LayoutMerchantItems a pu masquer les 1-10 (marchand avec peu ou pas d'articles).
local function LayoutBuybackItems()
  if not (merchantActive and MerchantFrame:IsShown()) then return end
  local cols = MerchantPages() * 2
  for i = 1, _G.MERCHANT_ITEMS_PER_PAGE do
    local b = _G["MerchantItem" .. i]
    if not b then break end
    if i <= BUYBACK_ITEMS then
      local col = (i - 1) % cols
      b:ClearAllPoints()
      if i == 1 then
        b:SetPoint("TOPLEFT", MerchantFrame, "TOPLEFT", 11, -69)
      elseif col == 0 then
        b:SetPoint("TOPLEFT", _G["MerchantItem" .. (i - cols)], "BOTTOMLEFT", 0, -15)
      else
        b:SetPoint("TOPLEFT", _G["MerchantItem" .. (i - 1)], "TOPRIGHT", 12, 0)
      end
      b:Show()
    else
      b:Hide()
    end
  end
end

local function ApplyMerchant()
  if not MerchantFrame then return end
  if not Cfg().merchantExtend or MerchantConflict() then
    RestoreMerchant()
    return
  end
  if InCombatLockdown() then return end
  SaveMerchantOriginals()
  local pages = MerchantPages()
  merchantActive = true
  _G.MERCHANT_ITEMS_PER_PAGE = pages * PAGE_ITEMS
  MerchantFrame:SetWidth(30 + pages * 330)
  for i = 1, _G.MERCHANT_ITEMS_PER_PAGE do
    if not _G["MerchantItem" .. i] then
      CreateFrame("Frame", "MerchantItem" .. i, MerchantFrame, "MerchantItemTemplate")
      local alt = _G["MerchantItem" .. i .. "AltCurrencyFrame"]
      if alt then alt:Hide() end
    end
  end
  -- Pages en moins : masquer les cases en trop
  for i = _G.MERCHANT_ITEMS_PER_PAGE + 1, PAGE_ITEMS * 4 do
    local b = _G["MerchantItem" .. i]
    if b then b:Hide() end
  end
  -- Rachat a la suite du bouton "vendre la camelote" (meme ligne que les reparations)
  MerchantBuyBackItem:ClearAllPoints()
  if MerchantSellAllJunkButton then
    MerchantBuyBackItem:SetPoint("LEFT", MerchantSellAllJunkButton, "RIGHT", 12, 0)
  else
    MerchantBuyBackItem:SetPoint("TOPLEFT", MerchantItem10, "BOTTOMLEFT", 30, -53)
  end
  local off = 25 + ((pages - 1) * 165)
  MerchantPrevPageButton:ClearAllPoints()
  MerchantPrevPageButton:SetPoint("CENTER", MerchantFrame, "BOTTOMLEFT", off, 93)
  MerchantPageText:ClearAllPoints()
  MerchantPageText:SetPoint("BOTTOM", MerchantFrame, "BOTTOM", 0, 86)
  MerchantNextPageButton:ClearAllPoints()
  MerchantNextPageButton:SetPoint("CENTER", MerchantFrame, "BOTTOMRIGHT", -off, 93)
  if not merchantHooked and _G.MerchantFrame_UpdateMerchantInfo then
    merchantHooked = true
    hooksecurefunc("MerchantFrame_UpdateMerchantInfo", LayoutMerchantItems)
    if _G.MerchantFrame_UpdateBuybackInfo then
      hooksecurefunc("MerchantFrame_UpdateBuybackInfo", LayoutBuybackItems)
    end
  end
  if MerchantFrame:IsShown() and _G.MerchantFrame_Update then pcall(MerchantFrame_Update) end
end

-- ── Horizon Suite coupe avec RestedXP ───────────────────────────────────────
-- Les modules actifs d'Horizon Suite sont coupes (DisableModule, sans /reload) tant que RestedXP
-- est charge ; ceux qu'on a coupes sont memorises pour etre rallumes quand la condition tombe.
local function RXPLoaded()
  return C_AddOns.IsAddOnLoaded("RXPGuides") or C_AddOns.IsAddOnLoaded("EUI-RestedXP")
end

-- Tracker de quetes Blizzard : masque tant que la coupure Horizon/RestedXP est active
-- (Horizon, qui le remplaçait, est coupe aussi). Hook Show pour qu'il ne reapparaisse pas.
local trackerHidden, trackerHooked = false, false
local function ApplyTracker(hide)
  local T = _G.ObjectiveTrackerFrame
  if not T then return end
  if hide then
    trackerHidden = true
    if not trackerHooked then
      trackerHooked = true
      hooksecurefunc(T, "Show", function(self)
        if trackerHidden then self:Hide() end
      end)
    end
    T:Hide()
  elseif trackerHidden then
    trackerHidden = false
    T:Show()
  end
end

local function ApplyHorizon()
  ApplyTracker(Cfg().horizonOffWithRXP and RXPLoaded())
  local H = _G.HorizonSuite
  if not (H and H.modules and H.DisableModule and H.EnableModule) then return end
  local cfg = ns.DB and ns.DB.comfort
  if Cfg().horizonOffWithRXP and RXPLoaded() then
    for key, m in pairs(H.modules) do
      if m.enabled then
        cfg = cfg or {}
        ns.DB.comfort = cfg
        cfg.horizonSuspended = cfg.horizonSuspended or {}
        cfg.horizonSuspended[key] = true
        pcall(H.DisableModule, H, key)
      end
    end
  elseif cfg and cfg.horizonSuspended then
    for key in pairs(cfg.horizonSuspended) do
      if H.modules[key] then pcall(H.EnableModule, H, key) end
    end
    cfg.horizonSuspended = nil
  end
end

-- Diagnostic : /aishmerchdbg [n] decrit les calques de MerchantItem<n> (13 par defaut)
SLASH_AISHMERCHDBG1 = "/aishmerchdbg"
SlashCmdList["AISHMERCHDBG"] = function(msg)
  local n = tonumber(msg) or 13
  local item = _G["MerchantItem" .. n]
  if not item then print("MerchantItem" .. n .. " introuvable") return end
  local function Key(owner, obj)
    for k, v in pairs(owner) do if v == obj and type(k) == "string" then return k end end
    return "?"
  end
  local function Dump(owner, label)
    for _, r in ipairs({ owner:GetRegions() }) do
      local layer, sub = r:GetDrawLayer()
      local tex = r.GetTexture and r:GetTexture()
      local atlas = r.GetAtlas and r:GetAtlas()
      local cr, cg, cb = 0, 0, 0
      if r.GetVertexColor then cr, cg, cb = r:GetVertexColor() end
      print(string.format("%s region %s [%s/%s] shown=%s alpha=%.2f tex=%s atlas=%s col=%.2f,%.2f,%.2f", label,
        Key(owner, r), tostring(layer), tostring(sub), tostring(r:IsShown()), r:GetAlpha(), tostring(tex), tostring(atlas), cr, cg, cb))
    end
    for _, c in ipairs({ owner:GetChildren() }) do
      print(string.format("%s child %s (%s) shown=%s alpha=%.2f", label, Key(owner, c), tostring(c:GetObjectType()), tostring(c:IsShown()), c:GetAlpha()))
    end
  end
  Dump(item, "item")
  local btn = item.ItemButton or _G[item:GetName() .. "ItemButton"]
  if btn then Dump(btn, "btn") end
end

-- ── spellID dans l'infobulle des buffs / debuffs ────────────────────────────
-- Client 12.1 : l'id d'une aura est une valeur secrete pour le Lua, seul le CVar moteur
-- tooltipShowAuraSpellIDs sait l'afficher. Touche requise : on bascule le CVar selon l'etat
-- de la touche (MODIFIER_STATE_CHANGED). Repli Lua (UnitAura) si le CVar n'existe pas.
local AURA_CVAR = "tooltipShowAuraSpellIDs"
local MOD_CHECK = { ALT = IsAltKeyDown, SHIFT = IsShiftKeyDown, CTRL = IsControlKeyDown }

local function CVarSupported()
  local ok, v = pcall(C_CVar.GetCVar, AURA_CVAR)
  return ok and v ~= nil
end

local function SpellIDWanted()
  local cfg = Cfg()
  if not cfg.spellIDTooltip then return false end
  local check = MOD_CHECK[cfg.spellIDModifier]
  return not check or check() and true or false
end

local lastCVar
local function ApplySpellIDCVar()
  if not CVarSupported() then return end
  local want = SpellIDWanted() and "1" or "0"
  if want == lastCVar then return end
  if pcall(C_CVar.SetCVar, AURA_CVAR, want) then lastCVar = want end
end

local function AddSpellID(tooltip, data)
  if CVarSupported() or not SpellIDWanted() then return end
  local id = data and data.id
  if id == nil or (issecretvalue and issecretvalue(id)) then return end
  tooltip:AddLine("Spell ID: |cffffffff" .. tostring(id) .. "|r", 0.5, 0.8, 1)
  tooltip:Show()
end

if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum.TooltipDataType.UnitAura then
  TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.UnitAura, AddSpellID)
end

function Comfort.SetToggle(key, value)
  GetDevice()[key] = value and true or false
  ApplyCVars()
end

-- Curseur sous la case : bornes { min, max, step, values } ou nil (simple bascule)
function Comfort.GetRange(key)
  local t = TOGGLE_BY_KEY[key]
  if not t or not (t.min or t.values) then return nil end
  return { min = t.min, max = t.max, step = t.step, values = t.values, invert = t.invert }
end

-- CVar connu de ce client ? (sinon l'option n'est pas proposee)
function Comfort.Supported(key)
  local t = TOGGLE_BY_KEY[key]
  return t ~= nil and GetCVarNum(t.cvar) ~= nil
end

-- zone nil : valeur de Base ; sinon valeur de la zone (la Base tant qu'elle n'a pas ete reglee)
function Comfort.GetValue(key, zone)
  local t = TOGGLE_BY_KEY[key]
  if not t then return nil end
  if zone then
    local v = tonumber(GetDevice()[key .. "Val_" .. zone])
    if v then return Clamp(t, v) end
  end
  return OnValue(t)
end

function Comfort.SetValue(key, v, zone)
  local t = TOGGLE_BY_KEY[key]
  if not t then return end
  GetDevice()[key .. (zone and ("Val_" .. zone) or "Val")] = v
  ApplyCVars()
end

function Comfort.GetZoneEnabled(zone)
  return GetDevice()["zone_" .. zone] == true
end

function Comfort.SetZoneEnabled(zone, on)
  GetDevice()["zone_" .. zone] = on and true or false
  ApplyCVars()
end

-- ── Clic droit sur la minimap : menu de pistage ─────────────────────────────
-- Selon le client, le bouton de pistage est un DropdownButton moderne (MinimapCluster.Tracking.Button) ou l'ancien
-- MiniMapTracking + menu deroulant. Si un autre addon a deja ouvert un menu au meme clic, on ne fait rien : un second
-- appel le refermerait.
local function AnyMenuOpen()
  if _G.DropDownList1 and _G.DropDownList1:IsShown() then return true end
  if _G.Menu and Menu.GetManager then
    local ok, m = pcall(function() return Menu.GetManager():GetOpenMenu() end)
    if ok and m then return true end
  end
  return false
end

-- Le menu s'ouvre sous le curseur : ancre au bouton de pistage, il resterait a l'ancienne place d'une minimap deplacee.
-- Il deborde vers le centre de l'ecran : un menu qui sortirait par le bas serait rejete en haut a droite par le jeu.
local function CursorAnchor()
  if not (_G.AnchorUtil and AnchorUtil.CreateAnchor) then return nil end
  local x, y = GetCursorPosition()
  local s = UIParent:GetEffectiveScale()
  x, y = x / s, y / s
  local v = (y < UIParent:GetHeight() / 2) and "BOTTOM" or "TOP"
  local h = (x > UIParent:GetWidth() / 2) and "RIGHT" or "LEFT"
  return AnchorUtil.CreateAnchor(v .. h, UIParent, "BOTTOMLEFT", x, y)
end

local function OpenTrackingMenu()
  local cluster = _G.MinimapCluster
  local btn = cluster and cluster.Tracking and cluster.Tracking.Button
  if btn then
    if btn.OpenMenu then
      local anchor = CursorAnchor()
      local prev = btn.menuAnchor
      if anchor and btn.SetMenuAnchor then pcall(btn.SetMenuAnchor, btn, anchor) end
      pcall(btn.OpenMenu, btn)
      if anchor and btn.SetMenuAnchor then pcall(btn.SetMenuAnchor, btn, prev) end
      return
    end
    if btn.ToggleMenu then pcall(btn.ToggleMenu, btn); return end
    if btn.Click then pcall(btn.Click, btn); return end
  end
  if _G.ToggleDropDownMenu and _G.MiniMapTrackingDropDown then
    pcall(ToggleDropDownMenu, 1, nil, _G.MiniMapTrackingDropDown, "cursor")
    return
  end
  local old = _G.MiniMapTrackingButton or _G.MiniMapTracking
  if old and old.Click then pcall(old.Click, old) end
end

local minimapHooked = false
local function ApplyMinimapTracking()
  if minimapHooked or not Cfg().minimapTracking then return end
  local mm = _G.Minimap
  if not mm or not mm.SetScript then return end
  minimapHooked = true
  -- Le script d'origine (Minimap_OnClick) lance un ping a CHAQUE clic, droit compris : on le remplace par un relais qui
  -- ne l'appelle pas pour le clic droit (quand l'option est cochee) et le laisse intact pour tout le reste.
  local orig = mm:GetScript("OnMouseUp")
  mm:SetScript("OnMouseUp", function(self, button, ...)
    if button == "RightButton" and Cfg().minimapTracking then
      C_Timer.After(0, function()
        if not AnyMenuOpen() then OpenTrackingMenu() end   -- un autre addon (hook) a pu l'ouvrir entre-temps
      end)
      return
    end
    if orig then return orig(self, button, ...) end
  end)
end

-- Messages d'erreur rouges au centre de l'ecran ("Pas assez de mana", "Hors de portee"...) : UIErrorsFrame cesse
-- d'ecouter UI_ERROR_MESSAGE. Les messages jaunes d'information (progression de quete...) restent affiches.
local errorsHidden = false
local function ApplyHideErrors()
  local f = _G.UIErrorsFrame
  if not f then return end
  local want = Cfg().hideErrors == true
  if want == errorsHidden then return end
  errorsHidden = want
  if want then f:UnregisterEvent("UI_ERROR_MESSAGE") else f:RegisterEvent("UI_ERROR_MESSAGE") end
end

-- Panneau de gestion du raid Blizzard (CompactRaidFrameManager, bord gauche de l'ecran) : attenue a raidManagerAlpha,
-- opacite pleine au survol (deplie compris : le cadre s'agrandit avec son contenu). SetAlpha n'est pas bloque en combat.
local RM_FADE_SPEED, RM_TICK = 8, 0.02
local rmAlpha          -- opacite courante, nil tant que l'option ne pilote pas le panneau
local rmAcc = 0
local rmTicker = CreateFrame("Frame")
rmTicker:SetScript("OnUpdate", function(_, elapsed)
  local f = _G.CompactRaidFrameManager
  if not f then return end
  local cfg = Cfg()
  if not cfg.raidManagerHover then
    if rmAlpha then
      f:SetAlpha(1)
      rmAlpha = nil
    end
    return
  end
  rmAcc = rmAcc + elapsed
  if rmAcc < RM_TICK then return end
  local dt = rmAcc
  rmAcc = 0
  local ok, over = pcall(f.IsMouseOver, f)
  local target = (ok and over == true) and 1 or (cfg.raidManagerAlpha or 0)
  local cur = rmAlpha or f:GetAlpha() or 1
  if math.abs(cur - target) > 0.002 then
    cur = cur + (target - cur) * (1 - math.exp(-RM_FADE_SPEED * dt))
  else
    cur = target
  end
  if cur ~= rmAlpha then
    f:SetAlpha(cur)
    rmAlpha = cur
  end
end)

-- Ctrl + clic gauche sur une unite (dans le monde) : la met en focalisation. Bouton securise "/focus mouseover" lie a
-- CTRL-BUTTON1 par une liaison prioritaire, posee hors combat seulement. Client sans focalisation (pas de FocusFrame) :
-- rien.
local focusBtn, focusPending = nil, false
local function ApplyCtrlFocus()
  if not _G.FocusFrame then return end
  if InCombatLockdown() then focusPending = true; return end
  focusPending = false
  if not focusBtn then
    focusBtn = CreateFrame("Button", "AishCoreFocusButton", UIParent, "SecureActionButtonTemplate")
    focusBtn:SetAttribute("type1", "macro")
    focusBtn:SetAttribute("macrotext1", "/focus mouseover")
    focusBtn:RegisterForClicks("AnyUp", "AnyDown")
  end
  ClearOverrideBindings(focusBtn)
  if Cfg().ctrlFocus then SetOverrideBindingClick(focusBtn, true, "CTRL-BUTTON1", "AishCoreFocusButton") end
end

-- Double clic droit dans le monde : lance la peche. Forever : canne equipee en main droite. Retail : Ctrl + double clic,
-- sans canne (la canne est un outil de metier). Au 2e appui, BUTTON2 est lie (liaison prioritaire, hors combat) a un
-- bouton securise "spell = Peche" : le relachement lance le sort, puis la liaison est retiree. Aucune API ne dit s'il y a
-- de l'eau : sans eau, c'est le message d'erreur du jeu.
local FISH_SPELL = ns.IsForever and 7620 or 131474
local FISH_KEY = ns.IsForever and "BUTTON2" or "CTRL-BUTTON2"
local DOUBLE_CLICK = 0.4
local fishBtn, fishArmed, lastRightDown = nil, false, nil
local GetItemInfoInstant = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
local GetSpellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo

local function FishDisarm()
  if not fishArmed or InCombatLockdown() then return end
  fishArmed = false
  ClearOverrideBindings(fishBtn)
end

local function PoleEquipped()
  local id = GetInventoryItemID("player", 16)
  if not id then return false end
  local _, _, _, _, _, classID, subID = GetItemInfoInstant(id)
  return classID == 2 and subID == 20   -- Arme / Canne a peche
end

local function FishReady()
  if not Cfg().doubleClickFish or InCombatLockdown() then return false end
  if UnitExists("mouseover") or IsMounted() or UnitInVehicle("player") then return false end
  if ns.IsForever then return PoleEquipped() and not IsModifierKeyDown() end
  return IsControlKeyDown() and not IsShiftKeyDown() and not IsAltKeyDown()
end

local function EnsureFishButton()
  if fishBtn or InCombatLockdown() then return fishBtn end
  -- Par nom : Forever lance ainsi le rang le plus haut connu
  local spell = GetSpellName(FISH_SPELL) or FISH_SPELL
  fishBtn = CreateFrame("Button", "AishCoreFishButton", UIParent, "SecureActionButtonTemplate")
  fishBtn:SetAttribute("type", "spell")
  fishBtn:SetAttribute("spell", spell)
  fishBtn:RegisterForClicks("AnyUp", "AnyDown")
  fishBtn:SetScript("PostClick", function() C_Timer.After(0, FishDisarm) end)
  return fishBtn
end

local fishHooked = false
local function ApplyDoubleClickFish()
  if not Cfg().doubleClickFish then FishDisarm(); return end
  if not EnsureFishButton() or fishHooked then return end
  fishHooked = true
  WorldFrame:HookScript("OnMouseDown", function(_, button)
    if button ~= "RightButton" or not FishReady() then lastRightDown = nil; return end
    local now = GetTime()
    if lastRightDown and now - lastRightDown <= DOUBLE_CLICK then
      lastRightDown = nil
      fishArmed = true
      SetOverrideBindingClick(fishBtn, true, FISH_KEY, "AishCoreFishButton")
      C_Timer.After(1, FishDisarm)   -- secours si le relachement n'a pas declenche le bouton
    else
      lastRightDown = now
    end
  end)
end

-- Rendu automatique des quetes : case carree a l'ecran, affichee en permanence quand l'option est active, deplacable
-- a tout moment (glisser) et de taille reglable. Cochee (clic), les quetes terminees sont rendues d'elles-memes pendant
-- une discussion avec un PNJ (recompense prise s'il n'y a pas de choix ; avec un choix, la fenetre reste ouverte).
-- Maj enfoncee : rien d'automatique. Etat : comfort.autoTurnIn ; position : comfort.questTurnInX / questTurnInY.
local turnBox
local DEFAULT_X, DEFAULT_Y = 16, -16   -- depuis le coin haut gauche de l'ecran

local function PlaceTurnBox()
  local c = Cfg()
  turnBox:ClearAllPoints()
  turnBox:SetPoint("TOPLEFT", UIParent, "TOPLEFT", c.questTurnInX or DEFAULT_X, c.questTurnInY or DEFAULT_Y)
end

local function RefreshTurnBox()
  if not turnBox then return end
  local c = Cfg()
  local sz = c.questTurnInSize or 22
  turnBox:SetSize(sz, sz)
  -- Cochee : carre rempli de la couleur de spe "Decorations A" + petit texte a sa droite
  local on = c.autoTurnIn == true
  local CLR = ns.Modules and ns.Modules.Colors
  local col = (CLR and CLR.Get and CLR.Get("powerdotsa")) or { 0.776, 0.710, 0.471, 1 }
  turnBox.fill:SetColorTexture(col[1], col[2], col[3], 1)
  turnBox.fill:SetShown(on)
  turnBox.label:SetShown(on)
  PlaceTurnBox()
  turnBox:SetShown(c.questTurnInBox == true)
end

local function EnsureTurnBox()
  if turnBox then return turnBox end
  local L = ns.L
  local b = CreateFrame("Button", "AishCoreQuestTurnInBox", UIParent, "BackdropTemplate")
  b:SetFrameStrata("DIALOG")
  b:SetClampedToScreen(true)
  b:SetMovable(true)
  b:RegisterForDrag("LeftButton")
  b:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  b:SetBackdropColor(0, 0, 0, 0.6)
  b:SetBackdropBorderColor(0.776, 0.710, 0.471, 0.8)
  b.fill = b:CreateTexture(nil, "ARTWORK")
  b.fill:SetPoint("TOPLEFT", 2, -2)
  b.fill:SetPoint("BOTTOMRIGHT", -2, 2)
  b.label = b:CreateFontString(nil, "OVERLAY")
  b.label:SetFont(ns.FONT_FALLBACK, 11, "OUTLINE")
  b.label:SetPoint("LEFT", b, "RIGHT", 5, 0)
  b.label:SetTextColor(1, 1, 1, 1)
  b.label:SetText(L["SETTINGS_TURNIN_LABEL"])
  b:SetScript("OnClick", function(self)
    local c = ns.GetCfg("comfort")
    if c then c.autoTurnIn = not c.autoTurnIn end
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    RefreshTurnBox()
    if self:IsMouseOver() then self:GetScript("OnEnter")(self) end
  end)
  if ns.Nudge then ns.Nudge.Attach(b, nil, "comfortQoL") end   -- fleches = deplacement au pixel
  b:SetScript("OnDragStart", function(self) self:StartMoving() end)
  b:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local c = ns.GetCfg("comfort")
    if c then
      local sc = self:GetEffectiveScale() / UIParent:GetEffectiveScale()
      c.questTurnInX = math.floor(self:GetLeft() * sc + 0.5)
      c.questTurnInY = math.floor(self:GetTop() * sc - UIParent:GetHeight() + 0.5)
    end
    PlaceTurnBox()
  end)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
    GameTooltip:SetText(L["SETTINGS_COMFORT_AUTO_TURNIN_BOX"], 1, 1, 1)
    GameTooltip:AddLine(Cfg().autoTurnIn and L["SETTINGS_TURNIN_ON"] or L["SETTINGS_TURNIN_OFF"], 0.776, 0.710, 0.471)
    GameTooltip:AddLine(L["SETTINGS_TURNIN_HINT"], 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  turnBox = b
  return b
end

function Comfort.ResetTurnInBox()
  local c = ns.GetCfg("comfort")
  if c then c.questTurnInX, c.questTurnInY = nil, nil end
  RefreshTurnBox()
end

local function ApplyTurnBox()
  if Cfg().questTurnInBox then EnsureTurnBox() end
  RefreshTurnBox()
end

local function AutoTurnInWanted()
  local c = Cfg()
  return c.questTurnInBox == true and c.autoTurnIn == true and not IsShiftKeyDown()
end

local function OnQuestEvent(event)
  if not AutoTurnInWanted() then return end
  if event == "GOSSIP_SHOW" and C_GossipInfo and C_GossipInfo.GetActiveQuests then
    for _, q in ipairs(C_GossipInfo.GetActiveQuests() or {}) do
      if q.isComplete then C_GossipInfo.SelectActiveQuest(q.questID); return end
    end
  elseif event == "QUEST_GREETING" and GetNumActiveQuests then
    for i = 1, GetNumActiveQuests() do
      local _, isComplete = GetActiveTitle(i)
      if isComplete then SelectActiveQuest(i); return end
    end
  elseif event == "QUEST_PROGRESS" then
    if IsQuestCompletable() then CompleteQuest() end
  elseif event == "QUEST_COMPLETE" then
    if (GetNumQuestChoices() or 0) <= 1 then GetQuestReward(1) end
  end
end

local questEv = CreateFrame("Frame")
for _, e in ipairs({ "GOSSIP_SHOW", "QUEST_GREETING", "QUEST_PROGRESS", "QUEST_COMPLETE" }) do
  pcall(questEv.RegisterEvent, questEv, e)
end
questEv:SetScript("OnEvent", function(_, event) OnQuestEvent(event) end)

local lastQoL
function Comfort.ApplySettings()
  -- Interrupteur QoL bascule : le curseur et les noeuds de minimap suivent
  local qol = ns.QoLEnabled()
  if lastQoL ~= nil and qol ~= lastQoL then
    if ns.Modules.BigCursor then ns.Modules.BigCursor.ApplySettings() end
    if ns.Modules.MinimapNodes then ns.Modules.MinimapNodes.ApplySettings() end
  end
  lastQoL = qol
  MigrateFromProfile()
  ApplyHideErrors()
  ApplyCtrlFocus()
  ApplyDoubleClickFish()
  ApplyTurnBox()
  if ns.Modules.MapReveal then ns.Modules.MapReveal.ApplySettings() end
  if ns.Modules.MapQuests then ns.Modules.MapQuests.ApplySettings() end
  if ns.Modules.SpellRanks then ns.Modules.SpellRanks.ApplySettings() end
  if ns.Modules.CraftableReagents then ns.Modules.CraftableReagents.ApplySettings() end
  if ns.Modules.ReagentSearch then ns.Modules.ReagentSearch.ApplySettings() end
  ApplyMinimapTracking()
  ApplyCVars()
  ApplySlashes()
  ApplyMerchant()
  lastCVar = nil
  ApplySpellIDCVar()
  -- EllesmereUI reecrit ce CVar a chaque PLAYER_ENTERING_WORLD : on repasse apres lui
  C_Timer.After(2, function() lastCVar = nil; ApplySpellIDCVar() end)
  -- Horizon Suite active ses modules apres nous : on attend qu'ils le soient
  C_Timer.After(2, ApplyHorizon)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("MODIFIER_STATE_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event)
  if event == "MODIFIER_STATE_CHANGED" then ApplySpellIDCVar()
  elseif event == "PLAYER_REGEN_DISABLED" then FishDisarm()   -- dernier instant avant le verrouillage
  elseif event == "PLAYER_REGEN_ENABLED" then
    if focusPending then ApplyCtrlFocus() end   -- liaison differee : posee a la sortie du combat
    if Cfg().doubleClickFish and not fishBtn then ApplyDoubleClickFish() end
  else Comfort.ApplySettings() end
end)
