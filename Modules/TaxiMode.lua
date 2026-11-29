-- Modules/TaxiMode.lua : "Mode Taxi" -- pendant un vol (maitre de vol), deux bandes noires facon cinema et, dans la
-- bande du bas, la route : depart a gauche, destination a droite, etapes intermediaires (cercles) avec leur heure
-- d'arrivee estimee, et un losange qui suit le personnage avec le temps ecoule.
--
-- Route : capturee au clic sur la carte des vols (hook de TakeTaxiNode : GetNumRoutes / TaxiGetNodeSlot).
-- Durees : longueur reelle du trace (Data/TaxiPaths.lua) / vitesse des taxis (apprise sur les vols
-- complets : AishaddonDB.taxiFlightSpeed, x1.2 avec le talent Forever "Vols frequents"). Sans trace connu : duree
-- apprise par troncon (taxiTimes), sinon
-- distance a vol d'oiseau / vitesse moyenne apprise (taxiSpeed).
-- Passage d'une etape : detecte par la position du joueur sur la carte des vols (repli : au temps estime).
-- "Arret ici" : TaxiRequestEarlyLanding() pose a l'etape SUIVANTE ; pour une etape plus lointaine, la demande est
-- differee jusqu'au passage de l'etape qui la precede.
-- Interface : UIParent rendu transparent (toujours cliquable) ; l'element survole (chat, minimap, barres...)
-- reapparait le temps du survol, et une fenetre ouverte (sacs, personnage...) reste visible tant qu'elle l'est
-- (SetIgnoreParentAlpha sur son cadre de plus haut niveau).
local addonName, ns = ...
local L = ns.L

ns.Modules = ns.Modules or {}
local TaxiMode = {}
ns.Modules.TaxiMode = TaxiMode

local GetTime, floor, max, min, sqrt, format = GetTime, math.floor, math.max, math.min, math.sqrt, string.format

local GLOW_TEX   = "Interface\\AddOns\\AishCore\\Media\\UI\\SpotGlow.tga"
local WHITE      = "Interface\\Buttons\\WHITE8x8"
local FLY        = "Interface\\AddOns\\AishCore\\Media\\UI\\Fly\\"
local NODE_TEX   = { todo = FLY .. "node_etape.png", done = FLY .. "node_etape_checked.png", stop = FLY .. "node_etape_stop.png" }
local NODE_END   = 22     -- depart / arrivee
local NODE_STEP  = 16     -- etapes intermediaires
local NODE_HOVER = 1.2    -- etape survolee (arret possible) : legerement plus grande

local DEFAULT_SPEED = 24     -- verges/s a vol d'oiseau (trajet reel plus long que la ligne droite)
local DEFAULT_HOP   = 60     -- secondes, troncon sans position connue
local DEFAULT_PATH_SPEED = 30.4 -- verges/s le long du trace reel (Data/TaxiPaths.lua)
local ANIM_TIME     = 0.45   -- entree / sortie des bandes et fondu de l'interface
local REVEAL_GRACE  = 0.6    -- un element survole reste visible ce temps apres le depart de la souris
local PASS_WINDOW   = 45     -- passage d'etape (hors contact direct) refuse plus tot que ce delai avant l'heure estimee
local UI_FADE       = 1.6    -- fondu de l'interface au decollage / a l'atterrissage
local FADE_IN       = 0.35   -- un element qui reapparait
local FADE_OUT      = 1.4    -- un element qui redevient transparent
local CHAT_REVEAL   = 8      -- une nouvelle ligne de chat le montre ce temps
local OFF_TAXI_GRACE = 1     -- hors taxi ce temps (continu) : atterrissage

local CAN_STOP = type(TaxiRequestEarlyLanding) == "function"

local function Cfg() return ns.GetCfg("taxiMode") or {} end

-- ═══ Stockage du compte ═══════════════════════════════════════════════════════════════════════════
local function Store()
  if type(AishaddonDB) ~= "table" then return nil end
  AishaddonDB.taxiTimes = AishaddonDB.taxiTimes or {}
  -- Anciennes mesures par troncon (passage d'etape approximatif) : faussaient les estimations
  AishaddonDB.taxiPathTimes, AishaddonDB.taxiPathSpeed, AishaddonDB.taxiPathSamples = nil, nil, nil
  return AishaddonDB
end

local function Speed()
  local db = Store()
  local s = db and tonumber(db.taxiSpeed)
  return (s and s > 4) and s or DEFAULT_SPEED
end

local function HopKey(a, b) return tostring(a.id or a.name) .. ">" .. tostring(b.id or b.name) end

local function Dist(a, b)
  if not (a and b and a.wx and b.wx) then return nil end
  local dx, dy = a.wx - b.wx, a.wy - b.wy
  return sqrt(dx * dx + dy * dy)
end

-- Longueur reelle du trace (Data/TaxiPaths.lua), seulement avec les nodeID
local function PathLength(a, b)
  if not (a.id and b.id and ns.TaxiPathLength) then return nil end
  return ns.TaxiPathLength[a.id .. ">" .. b.id]
end

-- Bonus de vitesse des taxis : talent d'heritage Forever "Vols frequents" (+20 %), noeud 110300 de l'arbre
-- d'heritage 1188 (le sort seul n'est pas toujours vu par IsPlayerSpell)
local FREQUENT_FLIER = 1225490
local function SpeedMult()
  if C_Traits and C_Traits.GetConfigIDByTreeID then
    local ok, rank = pcall(function()
      local configID = C_Traits.GetConfigIDByTreeID(1188)
      local node = configID and C_Traits.GetNodeInfo(configID, 110300)
      return node and node.activeRank or 0
    end)
    if ok and rank and rank > 0 then return 1.2 end
  end
  return (IsPlayerSpell and IsPlayerSpell(FREQUENT_FLIER)) and 1.2 or 1
end

-- Vitesse de base le long du trace (sans bonus), apprise par client (SavedVariables separees) sur des vols
-- complets uniquement (cf. LearnFlight) ; 30.4 verges/s ajuste sur les temps de vol Classic
local PATH_SPEED_MIN, PATH_SPEED_MAX = 10, 200
local function PathSpeed()
  local db = Store()
  local s = db and tonumber(db.taxiFlightSpeed)
  return (s and s > PATH_SPEED_MIN and s < PATH_SPEED_MAX) and s or DEFAULT_PATH_SPEED
end

local function HopEstimate(a, b)
  local len = PathLength(a, b)
  if len then return max(3, len / (PathSpeed() * SpeedMult())) end
  local db = Store()
  local t = db and db.taxiTimes[HopKey(a, b)]
  if t then return t end
  local d = Dist(a, b)
  if d then return max(5, d / Speed()) end
  return DEFAULT_HOP
end

-- Vol complet pose a destination (sans arret anticipe), tous les troncons de longueur connue : la vitesse
-- apprise avance d'un quart vers la mesure. Une mesure a plus d'un tiers de l'estimation = donnee aberrante.
-- Le passage des etapes (detection approximative) n'apprend plus rien sur les troncons traces.
local function LearnFlight(nodes, seconds, mult)
  local db = Store()
  if not db or not seconds or seconds < 10 or seconds > 3600 then return end
  local len = 0
  for i = 1, #nodes - 1 do
    local l = PathLength(nodes[i], nodes[i + 1])
    if not l then return end
    len = len + l
  end
  if len < 300 then return end
  local s, cur = len / seconds / (mult or 1), PathSpeed()
  if s <= PATH_SPEED_MIN or s >= PATH_SPEED_MAX then return end
  local n = tonumber(db.taxiFlightSamples) or 0
  if n == 0 or (s > cur * 0.75 and s < cur * 1.33) then
    db.taxiFlightSpeed = cur + (s - cur) * (n == 0 and 0.5 or 0.25)
    db.taxiFlightSamples = n + 1
  end
end

-- Troncon sans trace connu : duree retenue, vitesse a vol d'oiseau ajustee
local function Learn(a, b, seconds)
  local db = Store()
  if not db or not seconds or seconds < 3 or seconds > 1800 then return end
  if PathLength(a, b) then return end
  db.taxiTimes[HopKey(a, b)] = floor(seconds + 0.5)
  local d = Dist(a, b)
  if d and d > 50 then
    local s = d / seconds
    if s > 4 and s < 120 then db.taxiSpeed = Speed() * 0.7 + s * 0.3 end
  end
end

-- ═══ Capture de la route ═════════════════════════════════════════════════════════════════════════
-- "Ratchet, Les Tarides" -> nom + zone ; sans virgule, zone de la carte a cet endroit.
local function SplitName(full, mapID, x, y)
  full = full or "?"
  local name, zone = full:match("^(.-),%s*(.+)$")
  if not name then
    name = full
    if mapID and x and C_Map and C_Map.GetMapInfoAtPosition then
      local info = C_Map.GetMapInfoAtPosition(mapID, x, y)
      if info and info.name and info.name ~= name then zone = info.name end
    end
  end
  -- Premiere lettre en majuscule ("rives Claires" dans les donnees de Blizzard), accent compris
  if zone then
    zone = zone:gsub("^%l", string.upper):gsub("^\195([\160-\190])", function(c)
      if c ~= "\183" then return "\195" .. string.char(c:byte() - 32) end
    end)
  end
  return name, zone
end

-- Donnees communes a toutes les routes de la carte des vols ouverte
local function MapContext()
  local mapID = GetTaxiMapID and GetTaxiMapID()
  local byslot = {}
  if mapID and C_TaxiMap and C_TaxiMap.GetAllTaxiNodes then
    for _, n in ipairs(C_TaxiMap.GetAllTaxiNodes(mapID) or {}) do
      if n.slotIndex then byslot[n.slotIndex] = n end
    end
  end
  local w, h
  if mapID and C_Map and C_Map.GetMapWorldSize then w, h = C_Map.GetMapWorldSize(mapID) end
  if not (w and h and w > 0 and h > 0) then w, h = nil, nil end
  return { mapID = mapID, byslot = byslot, w = w, h = h }
end

local function CaptureRoute(destSlot, ctx)
  if not (GetNumRoutes and TaxiGetNodeSlot and TaxiNodeName) then return nil end
  local hops = GetNumRoutes(destSlot)
  if not hops or hops < 1 then return nil end
  local slots = { TaxiGetNodeSlot(destSlot, 1, true) }
  for h = 1, hops do slots[#slots + 1] = TaxiGetNodeSlot(destSlot, h, false) end

  ctx = ctx or MapContext()
  local mapID, byslot, w, h = ctx.mapID, ctx.byslot, ctx.w, ctx.h

  local nodes = {}
  for i, slot in ipairs(slots) do
    local info = byslot[slot]
    local x, y
    if info and info.position then x, y = info.position.x, info.position.y
    elseif TaxiNodePosition then x, y = TaxiNodePosition(slot) end
    local name, zone = SplitName((info and info.name) or TaxiNodeName(slot), mapID, x, y)
    nodes[i] = {
      id = info and info.nodeID, name = name, zone = zone, x = x, y = y,
      wx = (w and x) and x * w or nil, wy = (h and y) and y * h or nil,
    }
  end
  return { mapID = mapID, w = w, h = h, nodes = nodes }
end

-- ═══ Etat du vol ═════════════════════════════════════════════════════════════════════════════════
local pending        -- route capturee au clic, en attente du decollage
local flight         -- vol en cours : route + start, reached, times, est, stop, requested
local preview = false
local demo           -- vol fictif de l'apercu

local function Elapsed(f) return GetTime() - f.start end

-- Positions de l'axe : temps estimes cumules au decollage (figes : les cercles ne bougent pas)
local function BuildEstimates(f)
  local n = f.nodes
  f.hop, f.axis = {}, { 0 }
  for i = 1, #n - 1 do
    f.hop[i] = HopEstimate(n[i], n[i + 1])
    f.axis[i + 1] = f.axis[i] + f.hop[i]
  end
end

-- Heure d'arrivee (temps de vol) de chaque etape : reelle si passee ; sinon estimee depuis le decollage (le passage
-- d'une etape n'est detecte qu'approximativement), decalee seulement si le vol est en retard sur la suivante
local function ETAs(f, el)
  local eta = {}
  for i = 1, f.reached do eta[i] = f.times[i] end
  local r = f.reached
  if r >= #f.nodes then return eta end
  -- Retard : sur l'etape attendue, ou deja constate au passage de la derniere
  local lag = max(0, el - f.axis[r + 1], (f.times[r] or 0) - f.axis[r])
  for i = f.reached + 1, #f.nodes do eta[i] = f.axis[i] + lag end
  return eta
end

local function SaveFlight()
  local db = Store()
  if not db then return end
  if flight and not flight.isDemo then
    db._taxiFlight = { route = flight.route, start = flight.start, reached = flight.reached, times = flight.times,
      stop = flight.stop, requested = flight.requested }
  else
    db._taxiFlight = nil
  end
end

local function NewFlight(route, start)
  local f = { route = route, nodes = route.nodes, start = start or GetTime(), reached = 1, times = { 0 },
    mult = SpeedMult() }
  BuildEstimates(f)
  return f
end

-- ═══ Affichage ═══════════════════════════════════════════════════════════════════════════════════
local root, topBand, bottomBand, track, lineDone, lineShine, lineGlow, lineTodo, diamond, elapsedText
local startDot, endDot, startName, startZone, endName, endZone, endEta, startGroup, endGroup
local checkpoints = {}
local animP, animTarget = 0, 0

-- Couleur thematique de la spe (element du module Couleurs, "powertext" par defaut) ; nil si indisponible
local function ThemeColor(key)
  local CLR = ns.Modules and ns.Modules.Colors
  return CLR and CLR.Get and CLR.Get(key or "powertext")
end

local function Accent()
  local cfg = Cfg()
  if cfg.useThemeColors then
    local c = ThemeColor()
    if c then return c end
  end
  return cfg.accentColor or { 1, 0.76, 0.25, 1 }
end

local function FontPath(f)
  return (ns.SafeFontPath and ns.SafeFontPath(f or ns.FONT_FALLBACK)) or f or ns.FONT_FALLBACK
end

-- Textes dont la case couleur est "couleurs thematiques" (au lieu de "couleur d'accent") -> element du
-- module Couleurs utilise
local THEME_TEXTS = { startName = "powertext", endName = "powertext", elapsed = "powertext",
  zone = "powerdotsa", step = "powerdotsb", eta = "powerdotsb" }

-- Reglages d'un texte (prefixe : startName, endName, zone, step, eta, elapsed) : police, taille, couleur, alignement
local function TextCfg(prefix)
  local cfg = Cfg()
  -- <prefixe>Theme : couleurs thematiques (element THEME_TEXTS), sinon <prefixe>Color
  local c = (THEME_TEXTS[prefix] and cfg[prefix .. "Theme"] and ThemeColor(THEME_TEXTS[prefix]))
    or cfg[prefix .. "Color"] or { 1, 1, 1, 1 }
  return cfg[prefix .. "Font"], cfg[prefix .. "Size"] or 12, c, cfg[prefix .. "Align"] or "CENTER"
end

-- "LEFT" / "RIGHT" -> suffixe de point d'ancrage ; "CENTER" -> "" (TOP / BOTTOM)
local function J(align) return (align == "LEFT" or align == "RIGHT") and align or "" end

local function NewText(parent, layer)
  local fs = parent:CreateFontString(nil, layer or "OVERLAY")
  fs:SetFont(ns.FONT_FALLBACK, 12, "")
  fs:SetShadowOffset(1, -1)
  fs:SetShadowColor(0, 0, 0, 0.9)
  return fs
end

local function StyleText(fs, size, c, font)
  if not fs:SetFont(FontPath(font), max(6, floor(size + 0.5)), "") then fs:SetFont(ns.FONT_FALLBACK, max(6, floor(size + 0.5)), "") end
  if c then fs:SetTextColor(c[1], c[2], c[3], c[4] or 1) end
end

-- Style complet d'un texte d'apres ses reglages ; renvoie son alignement
local function ApplyText(fs, prefix)
  local font, size, c, align = TextCfg(prefix)
  StyleText(fs, size, c, font)
  fs:SetJustifyH(align)
  return align
end

-- Noeud (depart, arrivee, etape) : texture Media/UI/Fly selon l'etat, non colorisee
local function NewDot(parent, size)
  local b = CreateFrame("Button", nil, parent)
  b:SetSize(size, size)
  b.baseSize = size
  b.tex = b:CreateTexture(nil, "ARTWORK")
  b.tex:SetAllPoints()
  b.tex:SetTexture(NODE_TEX.todo)
  return b
end

local RED = { 0.9, 0.12, 0.1, 1 }

-- state : "done" (passee), "todo", "stop" (survol / arret choisi)
-- b.tint : teinte de la pastille passee (nil = texture d'origine), fixee par Layout
local function PaintDot(b, state)
  if b.state == state then return end
  b.state = state
  b.tex:SetTexture(NODE_TEX[state] or NODE_TEX.todo)
  -- Texture deja coloree (or) : desaturee puis teintee
  local c = state == "done" and b.tint
  b.tex:SetDesaturated(c and true or false)
  if c then b.tex:SetVertexColor(c[1], c[2], c[3], 1) else b.tex:SetVertexColor(1, 1, 1, 1) end
end

local function FormatTime(s)
  s = max(0, floor(s + 0.5))
  return format("%d:%02d", floor(s / 60), s % 60)
end

-- Majuscules, accents compris (string.upper ignore les lettres accentuees UTF-8 : "Croisée" -> "CROISéE")
local function Upper(s)
  return (s or ""):upper():gsub("\195([\160-\190])", function(c)
    if c ~= "\183" then return "\195" .. string.char(c:byte() - 32) end   -- \183 : signe de division
  end)
end

local function Ease(v) v = min(1, max(0, v)); return v * v * (3 - 2 * v) end

local Refresh   -- forward

-- Etape intermediaire : clic = s'arreter ici (re-clic = annuler tant que la demande n'est pas partie)
local function RequestLanding()
  if not (flight and CAN_STOP) or flight.requested then return end
  flight.requested = true
  pcall(TaxiRequestEarlyLanding)
  SaveFlight()
end

local function OnCheckpointClick(self)
  local f = flight
  if not f or f.isDemo or not CAN_STOP then return end
  local i = self.index
  if i <= f.reached or f.requested then return end
  if f.stop == i then f.stop = nil
  else
    f.stop = i   -- demande envoyee par DeferredLanding (Track), des que le troncon est bien entame
  end
  SaveFlight()
  PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
  Refresh(true)
end

local function CheckpointStoppable(cp)
  local f = flight or demo
  return f and CAN_STOP and cp.index > f.reached and not f.requested
end

-- Survol d'une etape : le cadre garde sa taille (nom / ETA ancres dessus restent fixes) ; seuls l'icone
-- (agrandie), la lueur rouge et "ARRET ICI" (glisse depuis la gauche) s'animent.
local STOP_ANIM  = 0.18   -- duree des transitions
local STOP_SLIDE = 12     -- distance de glissement du texte

local function CheckpointAnim(cp, elapsed)
  local step = elapsed / STOP_ANIM
  local function Toward(cur, target)
    if cur < target then return min(target, cur + step) end
    return max(target, cur - step)
  end
  cp.sP = Toward(cp.sP, cp.sT)
  cp.tP = Toward(cp.tP, cp.tT)
  local s, t = Ease(cp.sP), Ease(cp.tP)
  local sz = cp.baseSize * (1 + (NODE_HOVER - 1) * s)
  cp.tex:SetSize(sz, sz)
  cp.glow:SetAlpha(0.75 * t)
  local x = 6 - STOP_SLIDE * (1 - t)
  cp.stopText:SetPoint("BOTTOMLEFT", cp, "RIGHT", x, 1)
  cp.stopText2:SetPoint("TOPLEFT", cp, "RIGHT", x, -1)
  cp.stopText:SetAlpha(t); cp.stopText2:SetAlpha(t)
  cp.stopText:SetShown(t > 0); cp.stopText2:SetShown(t > 0)
  if cp.sP == cp.sT and cp.tP == cp.tT then cp:SetScript("OnUpdate", nil) end
end

local function SetCheckpointTargets(cp, big, red)
  local sT, tT = big and 1 or 0, red and 1 or 0
  if cp.sT == sT and cp.tT == tT then return end
  cp.sT, cp.tT = sT, tT
  cp:SetScript("OnUpdate", CheckpointAnim)
end

local function NewCheckpoint()
  local cp = NewDot(track, NODE_STEP)
  cp:SetFrameLevel(track:GetFrameLevel() + 3)
  cp:SetHitRectInsets(-8, -8, -18, -14)
  cp.tex:ClearAllPoints()
  cp.tex:SetPoint("CENTER")
  cp.tex:SetSize(NODE_STEP, NODE_STEP)
  cp.glow = cp:CreateTexture(nil, "BACKGROUND")
  cp.glow:SetTexture(GLOW_TEX)
  cp.glow:SetBlendMode("ADD")
  cp.glow:SetSize(NODE_STEP * 5, NODE_STEP * 5)
  cp.glow:SetPoint("CENTER")
  cp.glow:SetVertexColor(RED[1], RED[2], RED[3], 1)
  cp.glow:SetAlpha(0)
  cp.sP, cp.tP, cp.sT, cp.tT = 0, 0, 0, 0
  cp.name = NewText(cp)
  cp.eta = NewText(cp)
  -- "ARRET ICI" de part et d'autre de la ligne : 1re ligne au-dessus, le reste en dessous, a droite du noeud
  local w1, w2 = (L["TAXIMODE_STOP_HERE"] or ""):match("^([^\n]*)\n?(.*)$")
  cp.stopText = NewText(cp)
  cp.stopText:SetJustifyH("LEFT")
  cp.stopText:SetText(w1)
  cp.stopText2 = NewText(cp)
  cp.stopText2:SetJustifyH("LEFT")
  cp.stopText2:SetText(w2)
  CheckpointAnim(cp, 0)
  cp:SetScript("OnEnter", function(self) self.hover = true; Refresh(true) end)
  cp:SetScript("OnLeave", function(self) self.hover = false; Refresh(true) end)
  cp:SetScript("OnClick", OnCheckpointClick)
  return cp
end

local function Build()
  if root then return end
  root = CreateFrame("Frame", "AishCoreTaxiMode", UIParent)
  root:SetAllPoints(UIParent)
  root:SetIgnoreParentAlpha(true)    -- reste visible quand l'interface est rendue transparente
  root:SetFrameStrata("BACKGROUND")  -- l'interface survolee s'affiche par-dessus les bandes
  root:Hide()

  topBand = root:CreateTexture(nil, "BACKGROUND")
  topBand:SetTexture(WHITE)
  bottomBand = root:CreateTexture(nil, "BACKGROUND")
  bottomBand:SetTexture(WHITE)

  -- L'axe passe au-dessus de l'interface transparente : ses etapes doivent rester survolables
  track = CreateFrame("Frame", nil, root)
  track:SetFrameStrata("HIGH")
  track:SetFixedFrameStrata(true)   -- ne suit pas la strate de root (BACKGROUND en vol)
  track:SetHeight(1)

  -- Timeline : texture Media/UI/Fly ; partie parcourue = meme texture teintee, recadree (pas etiree)
  lineTodo = track:CreateTexture(nil, "ARTWORK", nil, 0)
  lineTodo:SetTexture(FLY .. "timeline_off.png")
  lineTodo:SetHeight(6)
  lineTodo:SetPoint("LEFT"); lineTodo:SetPoint("RIGHT")
  lineGlow = track:CreateTexture(nil, "ARTWORK", nil, 1)
  lineGlow:SetTexture(GLOW_TEX)
  lineGlow:SetBlendMode("ADD")
  lineGlow:SetHeight(16)
  -- Partie parcourue : barre pleine en relief (timeline_on, niveaux de gris teintes) + reflet additif au centre
  -- (timeline_on_shine, quasi blanc) ; la barre utile occupe ~14/32 de la hauteur de la texture
  lineDone = track:CreateTexture(nil, "ARTWORK", nil, 2)
  lineDone:SetTexture(FLY .. "timeline_on.png")
  lineDone:SetHeight(15)
  lineShine = track:CreateTexture(nil, "ARTWORK", nil, 3)
  lineShine:SetTexture(FLY .. "timeline_on_shine.png")
  lineShine:SetBlendMode("ADD")
  lineShine:SetAllPoints(lineDone)

  startDot = NewDot(track, NODE_END)
  startDot:EnableMouse(false)
  startDot:SetPoint("CENTER", track, "LEFT", 0, 0)
  endDot = NewDot(track, NODE_END)
  endDot:EnableMouse(false)
  endDot:SetPoint("CENTER", track, "RIGHT", 0, 0)
  startDot:SetFrameLevel(track:GetFrameLevel() + 3)
  endDot:SetFrameLevel(track:GetFrameLevel() + 3)

  -- Groupes nom + zone : cadre d'un pixel de haut sur la ligne de base (nom au-dessus, zone en dessous), aussi large
  -- que le plus long des deux textes ; place a cote de son cercle (cf. Layout)
  startGroup = CreateFrame("Frame", nil, track)
  startGroup:SetFrameLevel(track:GetFrameLevel() + 3)
  endGroup = CreateFrame("Frame", nil, track)
  endGroup:SetFrameLevel(track:GetFrameLevel() + 3)
  startName = NewText(startGroup)
  startZone = NewText(startGroup)
  endName = NewText(endGroup)
  endZone = NewText(endGroup)
  endEta = NewText(endDot)

  -- Filets sous les noms (degrade vers l'exterieur)
  local function Rule(anchorFs, left)
    local t = track:CreateTexture(nil, "ARTWORK")
    t:SetTexture(WHITE)
    t:SetHeight(1)
    if left then
      t:SetPoint("TOPRIGHT", anchorFs, "BOTTOMRIGHT", 0, -1)
      t:SetWidth(160)
    else
      t:SetPoint("TOPLEFT", anchorFs, "BOTTOMLEFT", 0, -1)
      t:SetWidth(160)
    end
    t.left = left
    return t
  end
  startDot.rule = Rule(startName, true)
  endDot.rule = Rule(endName, false)

  -- Losange (position du joueur) : cadre fixe (diamond) + coeur (diamond_center), seul colorise, en couleurs
  -- thematiques ; sinon le coeur d'origine du losange reste visible
  diamond = CreateFrame("Frame", nil, track)
  diamond:SetSize(26, 27)   -- 41 x 43 a l'origine
  diamond:SetFrameLevel(track:GetFrameLevel() + 6)
  diamond.glow = diamond:CreateTexture(nil, "BACKGROUND")
  diamond.glow:SetTexture(GLOW_TEX)
  diamond.glow:SetBlendMode("ADD")
  diamond.glow:SetSize(52, 52)
  diamond.glow:SetPoint("CENTER")
  diamond.glow:SetVertexColor(0.2, 0.75, 0.9, 0.5)
  diamond.frame = diamond:CreateTexture(nil, "ARTWORK", nil, 1)
  diamond.frame:SetTexture(FLY .. "diamond.png")
  diamond.frame:SetAllPoints()
  diamond.core = diamond:CreateTexture(nil, "ARTWORK", nil, 2)
  diamond.core:SetTexture(FLY .. "diamond_center.png")
  diamond.core:SetAllPoints()

  elapsedText = NewText(diamond)
end

-- Route : centre de la bande du bas + decalage
local function PlaceTrack()
  local cfg = Cfg()
  track:ClearAllPoints()
  track:SetPoint("CENTER", bottomBand, "CENTER", cfg.trackX or 0, cfg.trackY or 0)
end

-- Texte au-dessus (above) ou en dessous d'un cercle, selon son alignement
local function PlaceAround(fs, dot, align, above, gap)
  local j = J(align)
  fs:ClearAllPoints()
  if above then fs:SetPoint("BOTTOM" .. j, dot, "TOP" .. j, 0, gap)
  else fs:SetPoint("TOP" .. j, dot, "BOTTOM" .. j, 0, -gap) end
end

-- Groupe nom + zone : a gauche du cercle de depart (left) ou a droite de celui de destination
local function PlaceGroup(g, name, zone, dot, left, nameAlign, zoneAlign, ox, oy, zx, zy)
  g:SetSize(max(1, name:GetStringWidth() or 0, zone:GetStringWidth() or 0), 1)
  g:ClearAllPoints()
  if left then g:SetPoint("RIGHT", dot, "LEFT", -12 + ox, -1 + oy)
  else g:SetPoint("LEFT", dot, "RIGHT", 12 + ox, -1 + oy) end
  local jn, jz = J(nameAlign), J(zoneAlign)
  name:ClearAllPoints()
  name:SetPoint("BOTTOM" .. jn, g, "TOP" .. jn, 0, 0)
  zone:ClearAllPoints()
  zone:SetPoint("TOP" .. jz, g, "BOTTOM" .. jz, zx or 0, -2 + (zy or 0))   -- decalage propre de la zone
end

-- Mise en page (taille ecran, bandes, police, etapes)
local function Layout()
  local cfg, f = Cfg(), flight or demo
  if not (root and f) then return end
  local W = UIParent:GetWidth()
  local topH, botH = cfg.panelTopHeight or 60, cfg.panelBottomHeight or 90
  local bg = cfg.panelBgColor or { 0, 0, 0, 0.92 }
  topBand:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 1)
  bottomBand:SetVertexColor(bg[1], bg[2], bg[3], bg[4] or 1)
  topBand:SetHeight(max(0.001, topH)); topBand:SetShown(topH > 0)
  bottomBand:SetHeight(botH)
  topBand:SetWidth(W); bottomBand:SetWidth(W)

  local tw = W * min(0.9, max(0.2, cfg.width or 0.5))
  track:SetWidth(tw)

  PlaceTrack()
  local a = Accent()
  local n = f.nodes
  local alStart = ApplyText(startName, "startName"); startName:SetText(Upper(n[1].name))
  local alEnd   = ApplyText(endName, "endName");     endName:SetText(Upper(n[#n].name))
  local alZone  = ApplyText(startZone, "zone");      startZone:SetText(n[1].zone or "")
  ApplyText(endZone, "zone");                        endZone:SetText(n[#n].zone or "")
  -- Zones en miroir : LEFT = exterieur (depart a gauche, arrivee a droite), RIGHT = interieur
  local alEndZone = (alZone == "LEFT" and "RIGHT") or (alZone == "RIGHT" and "LEFT") or alZone
  endZone:SetJustifyH(alEndZone)
  PlaceGroup(startGroup, startName, startZone, startDot, true, alStart, alZone, cfg.startX or 0, cfg.startY or 0,
    cfg.startZoneX, cfg.startZoneY)
  PlaceGroup(endGroup, endName, endZone, endDot, false, alEnd, alEndZone, cfg.endX or 0, cfg.endY or 0,
    cfg.endZoneX, cfg.endZoneY)
  local alEta = ApplyText(endEta, "eta")
  PlaceAround(endEta, endDot, alEta, false, 4)
  local alElapsed = ApplyText(elapsedText, "elapsed")
  elapsedText:ClearAllPoints()
  local ex, ey = cfg.elapsedX or 0, cfg.elapsedY or 0
  if alElapsed == "LEFT" then elapsedText:SetPoint("TOPLEFT", diamond, "BOTTOMRIGHT", -6 + ex, 1 + ey)
  elseif alElapsed == "RIGHT" then elapsedText:SetPoint("TOPRIGHT", diamond, "BOTTOMLEFT", 6 + ex, 1 + ey)
  else elapsedText:SetPoint("TOP", diamond, "BOTTOM", ex, 1 + ey) end
  for _, d in ipairs({ startDot, endDot }) do
    local r = d.rule
    if r.SetGradient and CreateColor then
      local c0, c1 = CreateColor(a[1], a[2], a[3], 0), CreateColor(a[1], a[2], a[3], 0.35)
      if r.left then r:SetGradient("HORIZONTAL", c0, c1) else r:SetGradient("HORIZONTAL", c1, c0) end
    else
      r:SetVertexColor(a[1], a[2], a[3], 0.25)
    end
  end
  -- Texture de la partie parcourue : "fly" = barre en relief + reflet du mode taxi ; sinon texture de barre
  -- de la liste commune (pleine hauteur, donc barre plus basse, sans reflet)
  -- Hauteur : facteur applique a la hauteur de base de la texture (15 / 6)
  local texKey = cfg.doneTexture or "fly"
  local hScale = cfg.doneHeight or 1
  if texKey == "fly" or not ns.ResolveBarTexFromKey then
    lineDone:SetTexture(FLY .. "timeline_on.png")
    lineDone:SetHeight(15 * hScale)
    lineShine:Show()
  else
    lineDone:SetTexture(ns.ResolveBarTexFromKey(texKey))
    lineDone:SetHeight(6 * hScale)
    lineShine:Hide()
  end
  lineDone:SetVertexColor(a[1], a[2], a[3], 1)
  -- Reflet : couleur d'accent eclaircie (coeur "chauffe a blanc" du modele)
  lineShine:SetVertexColor(a[1] + (1 - a[1]) * 0.55, a[2] + (1 - a[2]) * 0.55, a[3] + (1 - a[3]) * 0.55, 0.8)
  lineGlow:SetVertexColor(a[1], a[2], a[3], 0.55)
  -- Pastilles passees : couleur choisie / thematique par section (repeintes au prochain Refresh)
  local function Tint(p)
    if not cfg[p .. "NodeTint"] then return nil end
    return cfg[p .. "NodeTheme"] and ThemeColor() or cfg[p .. "NodeColor"] or a
  end
  startDot.tint, endDot.tint = Tint("start"), Tint("end")
  startDot.state, endDot.state = nil, nil
  local stepTint = Tint("step")
  for _, cp in ipairs(checkpoints) do cp.tint, cp.state = stepTint, nil end
  -- Losange : apparence propre (taille, couleur / couleurs thematiques) ou celle de la route
  local custom = cfg.diamondCustom and true or false
  local scale = custom and (cfg.diamondSize or 1) or 1
  diamond:SetSize(26 * scale, 27 * scale)
  local gs = 52 * scale * (custom and cfg.diamondGlowSize or 1)
  diamond.glow:SetSize(gs, gs)
  -- Couleurs thematiques : coeur en "texte de puissance", lueur en "Lueur" (module Couleurs)
  local dc, gc
  local themed = (custom and cfg.diamondThemeColors) or (not custom and cfg.useThemeColors)
  if themed then
    dc = ThemeColor() or (custom and cfg.diamondColor) or a
    local CLR = ns.Modules and ns.Modules.Colors
    gc = CLR and CLR.Get and CLR.Get("glow")
  elseif custom then
    dc = cfg.diamondColor or a
  end
  gc = gc or dc
  diamond.core:SetShown(dc ~= nil)
  if dc then
    diamond.core:SetVertexColor(dc[1], dc[2], dc[3], 1)
    diamond.glow:SetVertexColor(gc[1], gc[2], gc[3], 0.5)
  else
    diamond.glow:SetVertexColor(0.2, 0.75, 0.9, 0.5)
  end

  -- Etapes intermediaires, placees au prorata des temps estimes
  local total = f.axis[#n]
  for i = 2, #n - 1 do
    local cp = checkpoints[i - 1] or NewCheckpoint()
    checkpoints[i - 1] = cp
    cp.index = i
    cp.tint = stepTint   -- etapes creees apres la boucle ci-dessus
    cp:ClearAllPoints()
    cp:SetPoint("CENTER", track, "LEFT", total > 0 and tw * f.axis[i] / total or tw * (i - 1) / (#n - 1), 0)
    local alStep = ApplyText(cp.name, "step"); cp.name:SetText(n[i].name or "")
    PlaceAround(cp.name, cp, alStep, true, 5)
    PlaceAround(cp.eta, cp, ApplyText(cp.eta, "eta"), false, 4)
    local sFont, sSize = TextCfg("step")
    StyleText(cp.stopText, sSize, RED, sFont)
    StyleText(cp.stopText2, sSize, RED, sFont)
    cp:Show()
  end
  for j = #n - 1, #checkpoints do checkpoints[j]:Hide() end
end

-- Rafraichissement (losange : chaque image ; textes : 4x/s ou force)
local textClock = 0
function Refresh(force)
  local f = flight or demo
  if not (root and f) then return end
  local el = Elapsed(f)
  local n = f.nodes
  local eta = ETAs(f, el)
  local tw = track:GetWidth()
  local total = f.axis[#n]
  local function X(i) return total > 0 and tw * f.axis[i] / total or tw * (i - 1) / (#n - 1) end

  -- Losange : interpolation dans le troncon en cours
  local k = min(f.reached, #n - 1)
  local t0, t1 = f.times[k] or 0, eta[k + 1] or el
  local frac = (t1 > t0) and (el - t0) / (t1 - t0) or 1
  -- Jusqu'au noeud suivant (plafond 0.97 retire : le losange se figeait juste avant l'arrivee en fin de vol,
  -- l'etape n'etant validee qu'a l'atterrissage) ; il y attend la validation si le vol est en retard
  frac = min(1, max(0, frac))
  if f.reached >= #n then frac = 1 end
  local x = X(k) + (X(k + 1) - X(k)) * frac
  diamond:ClearAllPoints()
  diamond:SetPoint("CENTER", track, "LEFT", x, 0)
  -- Lueur qui respire (meme courbe que la regen de mana)
  local cfg = Cfg()
  local breath = 1
  if cfg.diamondCustom and cfg.diamondGlowPulse then
    breath = 0.55 + 0.45 * (0.5 + 0.5 * math.sin(GetTime() * 2 * math.pi / 1.8))
  end
  diamond.glow:SetAlpha(breath)
  lineDone:ClearAllPoints()
  lineDone:SetPoint("LEFT", track, "LEFT", 0, 0)
  lineDone:SetWidth(max(0.001, x))
  lineDone:SetTexCoord(0, tw > 0 and min(1, max(0, x / tw)) or 0, 0, 1)
  lineShine:SetTexCoord(0, tw > 0 and min(1, max(0, x / tw)) or 0, 0, 1)
  lineGlow:ClearAllPoints()
  lineGlow:SetPoint("LEFT", track, "LEFT", -6, 0)
  lineGlow:SetWidth(max(0.001, x + 6))
  -- Temps ecoule (suit le losange) : masque les 8 premieres s (chevauche le depart), puis fondu sur 1 s
  elapsedText:SetAlpha(min(1, max(0, el - 8)))

  textClock = textClock + 1
  if not force and textClock % 15 ~= 0 then return end

  local stopIdx = f.stop
  -- Texte vide tant qu'il est masque (chevauche le depart), alpha reapplique apres SetText
  local elAlpha = min(1, max(0, el - 8))
  if elAlpha <= 0 then
    elapsedText:SetText("")
  elseif cfg.elapsedRemaining then
    -- Temps restant jusqu'a l'arret choisi a la main (sinon l'arrivee)
    local target = eta[(stopIdx and stopIdx <= #n) and stopIdx or #n] or el
    elapsedText:SetText(FormatTime(target - el))
  else
    elapsedText:SetText(FormatTime(el))
  end
  elapsedText:SetAlpha(elAlpha)
  PaintDot(startDot, "done")
  PaintDot(endDot, (f.reached >= #n) and "done" or "todo")
  endEta:SetText(f.reached >= #n and "" or FormatTime(eta[#n]))   -- etape atteinte : plus d'ETA
  local beyond = stopIdx and #n > stopIdx
  endDot:SetAlpha(beyond and 0.35 or 1)
  endName:SetAlpha(beyond and 0.5 or 1)
  for _, cp in ipairs(checkpoints) do
    if cp:IsShown() then
      local i = cp.index
      local selected = (stopIdx == i)
      local hot = selected or (cp.hover and CheckpointStoppable(cp))
      PaintDot(cp, hot and "stop" or (i <= f.reached and "done" or "todo"))
      SetCheckpointTargets(cp, cp.hover and hot, hot and CAN_STOP)
      cp.eta:SetText(i <= f.reached and "" or FormatTime(eta[i]))
      cp:SetAlpha((stopIdx and i > stopIdx) and 0.35 or 1)
    end
  end
end

-- ═══ Interface transparente ═══════════════════════════════════════════════════════════════════════
-- Un cadre de plus haut niveau (enfant direct d'UIParent) ignore l'alpha d'UIParent, donc reste visible :
--   - le temps du survol (+ REVEAL_GRACE) ;
--   - tant qu'une fenetre qu'il porte est ouverte (sacs, personnage, popups, fenetres fermables par Echap...).
local uiHidden, uiAlpha, uiSavedAlpha = false, 1, 1
local hoverUntil = {}    -- [cadre] = fin de grace du survol
local panels = {}        -- [cadre] = true : porte une fenetre ouverte (recalcule a chaque passage)
local tooltipIgnored

local function TopLevel(f)
  local guard = 0
  while f and guard < 40 do
    if f.IsForbidden and f:IsForbidden() then return nil end
    local p = f:GetParent()
    if p == UIParent then return f end
    if p == nil then return nil end
    f, guard = p, guard + 1
  end
end

-- Cadre a alpha/visibilite secrets (conteneurs d'auras natifs AuraTrackerContainer) : illisible, donc jamais fondu
local _issecretvalue = issecretvalue
local function IsSecretFrame(fr)
  if not _issecretvalue then return false end
  local ok, ign, a, shown = pcall(function()
    return fr.IsIgnoringParentAlpha and fr:IsIgnoringParentAlpha(), fr:GetAlpha(), fr:IsShown()
  end)
  if not ok then return true end
  return _issecretvalue(ign) or _issecretvalue(a) or _issecretvalue(shown)
end

local function Hover(f, now, dur)
  local top = f and TopLevel(f)
  if top and top ~= root and not IsSecretFrame(top) then hoverUntil[top] = max(hoverUntil[top] or 0, now + (dur or REVEAL_GRACE)) end
end

-- Fenetres ouvertes : panneaux Blizzard (UIPanelWindows), fenetres fermables par Echap (UISpecialFrames, y compris
-- celles des addons de sacs), sacs Blizzard, popups, butin, anciens menus deroulants.
local EXTRA_PANELS = { "ContainerFrameCombinedBags", "LootFrame", "GroupLootContainer", "StaticPopup1", "StaticPopup2",
  "StaticPopup3", "StaticPopup4", "DropDownList1", "DropDownList2", "DropDownList3",
  -- Invitations et appels de groupe (fenetres "speciales", hors StaticPopup) : visibles meme en vol
  "LFGInvitePopup", "LFGListInviteDialog", "LFGDungeonReadyPopup", "LFGDungeonReadyDialog", "LFDRoleCheckPopup",
  "RolePollPopup", "ReadyCheckFrame", "PVPReadyDialog", "PetBattleQueueReadyFrame" }
for i = 1, 13 do EXTRA_PANELS[#EXTRA_PANELS + 1] = "ContainerFrame" .. i end

local function AddPanel(name)
  local f = type(name) == "string" and _G[name]
  if type(f) ~= "table" or not f.IsShown or not f:IsShown() then return end
  local top = TopLevel(f)
  if top and top ~= root and not IsSecretFrame(top) then panels[top] = true end
end

local function ScanPanels()
  wipe(panels)
  if UIPanelWindows then for name in pairs(UIPanelWindows) do pcall(AddPanel, name) end end
  if UISpecialFrames then for _, name in ipairs(UISpecialFrames) do pcall(AddPanel, name) end end
  for _, name in ipairs(EXTRA_PANELS) do pcall(AddPanel, name) end
end

-- Fondu par cadre : ignore l'alpha d'UIParent et porte lui-meme l'opacite (alpha d'origine x avancement).
-- L'alpha d'origine est relu au debut de chaque disparition et rendu a la fin : un cadre qui gere son propre alpha
-- (barres en fondu, chat...) le retrouve tel quel ; une fois apparu, on ne le touche plus.
local fades = {}   -- [cadre] = { a = 0..1, base = alpha d'origine, want = bool, busy = bool }

local function Want(fr, want, instant)
  local s = fades[fr]
  if not s and IsSecretFrame(fr) then return end
  if want then
    if not s and instant then
      -- Fenetre ouverte : affichee telle quelle, sans toucher a son alpha (elle peut gerer son propre fondu
      -- d'ouverture, comme le GUI d'AishCore)
      if fr.IsIgnoringParentAlpha and fr:IsIgnoringParentAlpha() then return end
      if InCombatLockdown() and fr:IsProtected() then return end
      if not pcall(fr.SetIgnoreParentAlpha, fr, true) then return end
      fades[fr] = { a = 1, want = true, busy = false }
    elseif not s then
      if fr.IsIgnoringParentAlpha and fr:IsIgnoringParentAlpha() then return end   -- deja visible (autre addon)
      if InCombatLockdown() and fr:IsProtected() then return end
      local base = fr:GetAlpha()
      local start = uiSavedAlpha > 0 and uiAlpha / uiSavedAlpha or 0   -- part de l'opacite affichee
      if not pcall(fr.SetIgnoreParentAlpha, fr, true) then return end
      fr:SetAlpha(base * start)
      fades[fr] = { a = start, base = base, want = true, busy = true }
    elseif not s.want then
      s.want, s.busy = true, true
    end
  elseif s and s.want then
    if not fr:IsShown() then   -- fenetre fermee : rien a fondre
      if s.busy and s.base then fr:SetAlpha(s.base) end
      pcall(fr.SetIgnoreParentAlpha, fr, false)
      fades[fr] = nil
      return
    end
    if not s.busy then s.base = fr:GetAlpha() end   -- alpha courant du cadre, a rendre en fin de fondu
    s.want, s.busy = false, true
  end
end

local function StepFades(el)
  for fr, s in pairs(fades) do
    if s.busy then
      if s.want then
        s.a = min(1, s.a + el / FADE_IN)
        fr:SetAlpha(s.base * s.a)
        if s.a >= 1 then s.busy = false end
      else
        s.a = max(0, s.a - el / FADE_OUT)
        fr:SetAlpha(s.base * s.a)
        if s.a <= 0 then
          fr:SetAlpha(s.base)
          pcall(fr.SetIgnoreParentAlpha, fr, false)
          fades[fr] = nil
        end
      end
    end
  end
end

local function ClearReveals()
  for fr, s in pairs(fades) do
    fr:SetAlpha(s.busy and s.base or fr:GetAlpha())
    pcall(fr.SetIgnoreParentAlpha, fr, false)
  end
  wipe(fades); wipe(hoverUntil); wipe(panels)
end

-- Minimap : fleche du joueur, points et noeuds de vol ignorent l'alpha. La minimap est donc masquee quand son
-- opacite affichee tombe sous MM_MIN, et rendue au-dessus.
local MM_MIN = 0.25
local mmHidden = false

local function CursorOver(fr)
  local l, b, w, h = fr:GetRect()
  if not l then return false end
  local x, y = GetCursorPosition()
  local sc = fr:GetEffectiveScale()
  x, y = x / sc, y / sc
  return x >= l and x <= l + w and y >= b and y <= b + h
end

local function SyncMinimap()
  if not Minimap or (InCombatLockdown() and Minimap:IsProtected()) then return end
  local hide = (uiHidden or uiAlpha < uiSavedAlpha) and Minimap:GetEffectiveAlpha() < MM_MIN
  if hide then
    -- Reaffirme a chaque image : un addon de minimap (EllesmereUI, survol...) peut la reafficher
    if Minimap:IsShown() and pcall(Minimap.Hide, Minimap) then mmHidden = true end
  elseif not hide and mmHidden then
    mmHidden = false
    pcall(Minimap.Show, Minimap)
    -- Carte restee masquee pendant le vol : son rendu peut rester fige sur l'ancienne zone. Un aller-retour
    -- de zoom force le moteur a le refaire (maintenant et juste apres, le temps que le cadre soit affiche).
    local function Redraw()
      if not (Minimap.GetZoom and Minimap.SetZoom) then return end
      local z = Minimap:GetZoom()
      local levels = Minimap.GetZoomLevels and Minimap:GetZoomLevels() or 6
      pcall(Minimap.SetZoom, Minimap, z > 0 and z - 1 or min(z + 1, levels - 1))
      pcall(Minimap.SetZoom, Minimap, z)
    end
    Redraw()
    C_Timer.After(0.2, Redraw)
  end
end

-- Nouvelle ligne dans une fenetre de chat affichee : montree CHAT_REVEAL secondes. Pas pendant le fondu du
-- decollage (lignes systeme du depart) : le chat disparait avec le reste au lieu de remonter d'un coup.
local chatHooked
local function ChatReveal() return uiHidden and uiAlpha <= 0 end
local function OnChatLine(cf)
  if ChatReveal() and cf:IsShown() then pcall(Hover, cf, GetTime(), CHAT_REVEAL) end
end
local function HookChat()
  if chatHooked then return end
  chatHooked = true
  for i = 1, (NUM_CHAT_WINDOWS or 10) do
    local cf = _G["ChatFrame" .. i]
    if cf and cf.AddMessage then hooksecurefunc(cf, "AddMessage", OnChatLine) end
  end
  -- Chattynator : fenetres a lui (les ChatFrame de Blizzard sont masquees), toutes portees par son
  -- HyperlinkHandler. Un modificateur est appele pour chaque ligne preparee a l'affichage.
  local API = Chattynator and Chattynator.API
  if API and API.AddModifier and API.GetHyperlinkHandler then
    pcall(API.AddModifier, function()
      if not ChatReveal() then return end
      local h = API.GetHyperlinkHandler()
      if h then pcall(Hover, h, GetTime(), CHAT_REVEAL) end
    end)
  end
end

-- Survol relaye : un cadre survole revele aussi ses cadres associes (barre d'xp : la zone de survol, invisible,
-- revele la barre, le badge et les panneaux). getFrames renvoie la liste des cadres a reveler.
local hoverLinks = {}
function ns.TaxiLinkHover(owner, getFrames)
  if owner then hoverLinks[owner] = getFrames end
end

-- Cadres qui ignorent l'alpha d'UIParent mais doivent suivre le fondu (Retail : bouton "Descendre" du taxi, reparente
-- a UIParent par EllesmereUI / ElvUI) : opacite portee a la main, rendue au survol et a l'atterrissage
local STUBBORN = { "MainMenuBarVehicleLeaveButton" }
local stubBase = {}   -- [cadre] = alpha d'origine

local function SyncStubborn(restore)
  for _, name in ipairs(STUBBORN) do
    local fr = _G[name]
    if type(fr) == "table" and fr.IsIgnoringParentAlpha and not fades[fr] then
      if restore then
        if stubBase[fr] then fr:SetAlpha(stubBase[fr]); stubBase[fr] = nil end
      elseif fr:IsShown() and (stubBase[fr] or fr:IsIgnoringParentAlpha()) then
        stubBase[fr] = stubBase[fr] or fr:GetAlpha()
        local top = TopLevel(fr)
        local shown = (top and (hoverUntil[top] or panels[top])) and 1 or (uiSavedAlpha > 0 and uiAlpha / uiSavedAlpha or 0)
        fr:SetAlpha(stubBase[fr] * shown)
      end
    end
  end
end

-- Cadres de groupe dont des elements ignorent l'alpha de leur parent (EllesmereUI : familiers "a cote du
-- proprietaire", SetIgnoreParentAlpha pour porter eux-memes la portee) : restaient visibles en vol. Rattaches a
-- l'alpha de leur parent pendant le vol (ils suivent alors le fondu de l'interface), rendus a l'atterrissage.
-- Racines : memes cadres que Modules/Visibility.lua (ElvUI, EllesmereUI, Blizzard). Recherche sur DETACH_DEPTH
-- niveaux, toutes les DETACH_SCAN s (un familier peut apparaitre en vol).
local GROUP_ROOTS = { "ElvUF_Party", "ElvUF_Raid1", "ElvUF_Raid2", "ElvUF_Raid3", "ElvUF_Raidpet", "ERFPetHeader",
  "CompactPartyFrame", "CompactRaidFrameContainer", "PartyFrame" }
local GROUP_ROOT_PARENT_OF = { "ERFPartyHeader", "ERFFlatHeader", "ERFGroupHeader1" }   -- EllesmereUI : parent = conteneur
local DETACH_DEPTH, DETACH_SCAN = 4, 0.5
local detached = {}   -- [cadre] = true : SetIgnoreParentAlpha(false) pose par nous
local detachClock = DETACH_SCAN

local function CanTouch(fr)
  return not (fr.IsForbidden and fr:IsForbidden()) and not (InCombatLockdown() and fr:IsProtected())
end

local function ScanDetach(f, depth)
  for _, c in ipairs({ f:GetChildren() }) do
    if CanTouch(c) then
      if not detached[c] and not fades[c] and c.IsIgnoringParentAlpha and not IsSecretFrame(c)
          and c:IsIgnoringParentAlpha() and pcall(c.SetIgnoreParentAlpha, c, false) then
        detached[c] = true
      end
      if depth < DETACH_DEPTH then ScanDetach(c, depth + 1) end
    end
  end
end

local function SyncGroupDetached(restore, el)
  if restore then
    for c in pairs(detached) do
      if CanTouch(c) and pcall(c.SetIgnoreParentAlpha, c, true) then detached[c] = nil end
    end
    return
  end
  detachClock = detachClock + (el or 0)
  if detachClock < DETACH_SCAN then return end
  detachClock = 0
  local seen = {}
  local function Root(f)
    if type(f) == "table" and f.GetChildren and not seen[f] and CanTouch(f) then
      seen[f] = true
      pcall(ScanDetach, f, 1)
    end
  end
  for _, name in ipairs(GROUP_ROOTS) do Root(_G[name]) end
  for _, name in ipairs(GROUP_ROOT_PARENT_OF) do
    local h = _G[name]
    local p = h and h.GetParent and h:GetParent()
    if p and p ~= UIParent then Root(p) end
  end
end

-- Infobulles (tout cadre GameTooltip enfant d'UIParent : celles des addons, comme EllesmereUIGroupFinder, et pas
-- seulement GameTooltip) et detail de la file d'attente (oeil de recherche de groupe) : visibles en vol. Marquees
-- une fois (cachees comprises, pour qu'elles s'affichent sans delai), rendues a l'atterrissage.
-- Infobulles maison de simples Frame (pas GameTooltip) : nommees ici, et toute Frame en strate TOOLTIP cachee au
-- moment du passage (une infobulle l'est hors survol ; un cadre deja affiche en TOOLTIP n'est pas une infobulle).
local TIP_NAMES = { "QueueStatusFrame", "LFGBrowseSearchEntryTooltip" }
local TIP_SCAN = 0.5
local tips = {}   -- [cadre] = true : SetIgnoreParentAlpha(true) pose par nous
local tipClock = TIP_SCAN

local function MarkTip(c)
  if type(c) ~= "table" or tips[c] or fades[c] or not c.SetIgnoreParentAlpha or not CanTouch(c) or IsSecretFrame(c) then return end
  -- Deja insensible : surveillee quand meme (reaffirmee si remise a zero), mais pas rendue a l'atterrissage
  if c:IsIgnoringParentAlpha() then tips[c] = "keep"; return end
  if pcall(c.SetIgnoreParentAlpha, c, true) then tips[c] = true end
end

local function SyncTooltips(restore, el)
  if restore then
    for c, v in pairs(tips) do
      if v == "keep" then tips[c] = nil
      elseif CanTouch(c) and pcall(c.SetIgnoreParentAlpha, c, false) then tips[c] = nil end
    end
    return
  end
  -- Reaffirme a chaque image sur les infobulles affichees : leur code d'affichage (Blizzard, skins) peut remettre
  -- SetIgnoreParentAlpha(false) a chaque ouverture
  for c in pairs(tips) do
    if c:IsShown() and not c:IsIgnoringParentAlpha() and CanTouch(c) then pcall(c.SetIgnoreParentAlpha, c, true) end
  end
  tipClock = tipClock + (el or 0)
  if tipClock < TIP_SCAN then return end
  tipClock = 0
  for _, name in ipairs(TIP_NAMES) do pcall(MarkTip, _G[name]) end
  for _, c in ipairs({ UIParent:GetChildren() }) do
    if not tips[c] and not (c.IsForbidden and c:IsForbidden()) and c.GetObjectType
       and (c:GetObjectType() == "GameTooltip" or (c:GetFrameStrata() == "TOOLTIP" and not c:IsShown())) then
      pcall(MarkTip, c)
    end
  end
end

local revealClock = 0
local function UpdateReveal(el)
  StepFades(el)
  revealClock = revealClock + el
  if revealClock < 0.1 then return end
  revealClock = 0
  local now = GetTime()
  if Cfg().revealOnHover ~= false then
    local foci = GetMouseFoci and GetMouseFoci() or { GetMouseFocus and GetMouseFocus() }
    for _, f in ipairs(foci or {}) do pcall(Hover, f, now) end
    local kb = GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()   -- saisie dans le chat
    if kb then pcall(Hover, kb, now) end
    if mmHidden and CursorOver(Minimap) then pcall(Hover, Minimap, now) end   -- minimap masquee : plus de souris
    for owner, get in pairs(hoverLinks) do
      if hoverUntil[owner] then
        local ok, list = pcall(get)
        for _, f in pairs(ok and list or {}) do
          if f.IsShown and f:IsShown() then pcall(Hover, f, now) end
        end
      end
    end
  end
  ScanPanels()
  for fr, t in pairs(hoverUntil) do
    if now > t then hoverUntil[fr] = nil end
  end
  for fr in pairs(fades) do
    if not (panels[fr] or hoverUntil[fr]) then Want(fr, false) end
  end
  for fr in pairs(panels) do Want(fr, true, true) end
  for fr in pairs(hoverUntil) do Want(fr, true) end
end

local function SetUIHidden(on)
  if on == uiHidden then return end
  uiHidden = on
  -- Modeles 3D des animations (cercle hors combat...) : insensibles a l'alpha d'UIParent, coupes a part
  local SE = ns.Modules and ns.Modules.SpellEffects
  if SE and SE.SetTaxiMode then SE.SetTaxiMode(on) end
  if on then
    if uiAlpha >= uiSavedAlpha then   -- sinon : retour d'un vol precedent encore en cours, on repart de la
      uiSavedAlpha = UIParent:GetAlpha()
      if uiSavedAlpha < 0.05 then uiSavedAlpha = 1 end
      uiAlpha = uiSavedAlpha
    end
    if GameTooltip and not GameTooltip:IsIgnoringParentAlpha() then
      GameTooltip:SetIgnoreParentAlpha(true); tooltipIgnored = true
    end
    revealClock = 1   -- fenetres deja ouvertes : visibles des la premiere image
    detachClock = DETACH_SCAN   -- cadres de groupe : premier passage des la premiere image
    tipClock = TIP_SCAN         -- infobulles : idem
    HookChat()
  else
    -- Atterrissage : les elements visibles le restent, l'interface remonte autour d'eux ; ils rendent l'alpha
    -- d'UIParent une fois celle-ci revenue (cf. OnUpdate)
    for _, st in pairs(fades) do if not st.want then st.want, st.busy = true, true end end
    if tooltipIgnored then GameTooltip:SetIgnoreParentAlpha(false); tooltipIgnored = nil end
  end
end

-- ═══ Boucle ═══════════════════════════════════════════════════════════════════════════════════════
local driver = CreateFrame("Frame")
local posClock = 0

local function PlayerYards(f)
  local r = f.route
  if not (r.mapID and r.w and C_Map and C_Map.GetPlayerMapPosition) then return nil end
  local pos = C_Map.GetPlayerMapPosition(r.mapID, "player")
  if not pos then return nil end
  local x, y = pos:GetXY()
  if not (x and y) or (x == 0 and y == 0) then return nil end
  return { wx = x * r.w, wy = y * r.h }
end

-- Etape franchie : temps note, duree du troncon apprise, arret differe declenche
local function Pass(f, el, measured)
  local i = f.reached
  f.reached = i + 1
  f.times[i + 1] = el
  f.minD = nil
  if measured then Learn(f.nodes[i], f.nodes[i + 1], el - f.times[i]) end
  SaveFlight()
  Refresh(true)
end

-- Arret differe : l'atterrissage anticipe se fait a la prochaine etape vue par le serveur. Le passage de
-- l'etape precedente n'etant detecte qu'approximativement (trace lisse), la demande attend que le joueur
-- soit nettement engage sur le troncon (un cinquieme du trajet), sinon il se pose a l'etape d'avant.
local function DeferredLanding(f, el, p)
  if not (f.stop and f.stop == f.reached + 1 and not f.requested and f.stop < #f.nodes) then return end
  local a, b = f.nodes[f.reached], f.nodes[f.stop]
  local hopT = f.hop[f.reached] or DEFAULT_HOP
  local len = Dist(a, b)
  local dA, dB = p and Dist(p, a), p and Dist(p, b)
  local ok
  if len and dA and dB then
    ok = dA > max(150, len * 0.2) and dB < len * 0.85
  end
  -- Filet : position inexploitable ou trace tres courbe
  if not ok then ok = el >= f.times[f.reached] + max(10, hopT * ((len and dA) and 0.5 or 0.3)) end
  if ok then RequestLanding() end
end

local function Track(f, el)
  local nextI = f.reached + 1
  local p = PlayerYards(f)
  DeferredLanding(f, el, p)
  if nextI >= #f.nodes then return end   -- la derniere etape : l'atterrissage met fin au vol
  local hopT = f.hop[f.reached]
  local d = p and Dist(p, f.nodes[nextI])
  if d then
    f.minD = min(f.minD or d, d)
    -- Trace lisse (Retail) : la route coupe le virage et peut passer loin du maitre de vol de l'etape ;
    -- tolerance proportionnelle a la longueur du troncon
    local near = max(120, min(600, (Dist(f.nodes[f.reached], f.nodes[nextI]) or 0) * 0.2))
    if d < 40 then return Pass(f, el, true) end
    -- Criteres approches (virage, trace qui s'eloigne) : pas avant PASS_WINDOW s de l'heure estimee de l'etape,
    -- sinon un arret differe (+1) serait demande trop tot et l'atterrissage se ferait a l'etape precedente
    if el < f.times[f.reached] + hopT - PASS_WINDOW then return end
    if f.minD < near and d > f.minD + 20 then return Pass(f, el, true) end
    -- Deja plus pres de l'etape d'apres que l'etape attendue ne l'est elle-meme : franchie
    local d2 = Dist(p, f.nodes[nextI + 1])
    local hop2 = Dist(f.nodes[nextI], f.nodes[nextI + 1])
    if d2 and hop2 and d2 < hop2 - 60 and d > f.minD + 20 then return Pass(f, el, true) end
    if el > f.times[f.reached] + hopT * 1.8 + 30 then return Pass(f, el, false) end   -- filet de securite
  elseif el >= f.times[f.reached] + hopT then
    Pass(f, el, false)
  end
end

local EndFlight   -- forward

local function OnUpdate(_, el)
  -- Entree / sortie des bandes et fondu de l'interface
  if animP ~= animTarget then
    if animTarget > animP then animP = min(animTarget, animP + el / ANIM_TIME)
    else animP = max(animTarget, animP - el / ANIM_TIME) end
    local e = Ease(animP)
    local cfg = Cfg()
    topBand:ClearAllPoints()
    topBand:SetPoint("TOP", root, "TOP", 0, (1 - e) * (cfg.panelTopHeight or 60))
    bottomBand:ClearAllPoints()
    bottomBand:SetPoint("BOTTOM", root, "BOTTOM", 0, -(1 - e) * (cfg.panelBottomHeight or 90))
    PlaceTrack()
    track:SetAlpha(e)
    if animP == 0 and animTarget == 0 then
      root:Hide()
    end
  end
  if uiHidden or uiAlpha < uiSavedAlpha then
    -- Interface cachee puis reaffichee (Alt+Z) : le client remet UIParent a 1. On repart de l'alpha reel
    -- pour refaire le fondu, sinon uiAlpha (deja a 0) ne serait jamais reapplique.
    local real = UIParent:GetAlpha()
    if UIParent:IsShown() and math.abs(real - uiAlpha) > 0.01 then uiAlpha = min(real, uiSavedAlpha) end
    local want = uiHidden and 0 or uiSavedAlpha
    if uiAlpha ~= want then
      local step = el / UI_FADE * uiSavedAlpha
      uiAlpha = (want < uiAlpha) and max(want, uiAlpha - step) or min(want, uiAlpha + step)
      UIParent:SetAlpha(uiAlpha)
    end
  end
  if uiHidden or uiAlpha < uiSavedAlpha then SyncStubborn(false)
  elseif next(stubBase) then SyncStubborn(true) end
  if uiHidden then SyncGroupDetached(false, el)
  elseif next(detached) and uiAlpha >= uiSavedAlpha then SyncGroupDetached(true) end
  if uiHidden then SyncTooltips(false, el)
  elseif next(tips) then SyncTooltips(true) end
  if uiHidden then UpdateReveal(el)
  elseif next(fades) then
    StepFades(el)
    if uiAlpha >= uiSavedAlpha then ClearReveals() end
  end
  if uiHidden or mmHidden then SyncMinimap() end

  if flight then
    -- Hors taxi un court instant au passage d'une etape (changement de troncon) : fin du vol seulement
    -- apres OFF_TAXI_GRACE s continues hors taxi
    if not UnitOnTaxi("player") then
      flight.offSince = flight.offSince or GetTime()
      if GetTime() - flight.offSince >= OFF_TAXI_GRACE then return EndFlight() end
    else
      flight.offSince = nil
    end
    posClock = posClock + el
    if posClock >= 0.2 then posClock = 0; Track(flight, Elapsed(flight)) end
  elseif demo then
    -- Apercu : boucle sur la duree du vol fictif, etapes franchies au temps estime
    local d = demo
    if Elapsed(d) > d.axis[#d.nodes] + 4 then d.start = GetTime() - 150; d.reached = 1; d.times = { 0 } end
    while d.reached < #d.nodes and Elapsed(d) >= d.axis[d.reached + 1] do
      d.reached = d.reached + 1; d.times[d.reached] = d.axis[d.reached]
    end
  end
  if root and root:IsShown() and (flight or demo) then Refresh(false) end

  if animP == 0 and animTarget == 0 and not uiHidden and uiAlpha >= uiSavedAlpha and not mmHidden and not flight and not demo
      and not next(detached) then
    driver:SetScript("OnUpdate", nil)
  end
end

local function ShowOverlay(strata)
  Build()
  Layout()
  root:SetFrameStrata(strata or "BACKGROUND")
  root:Show()
  animTarget = 1
  Refresh(true)
  driver:SetScript("OnUpdate", OnUpdate)
end

local function HideOverlay()
  animTarget = 0
  driver:SetScript("OnUpdate", OnUpdate)
end

-- Buffs manquants coupes pendant tout le vol (alertes et leurs animations)
local function SetMissingBuffsOff(on)
  local MB = ns.Auras and ns.Auras.MissingBuffs
  if MB and MB.SetTaxiMode then MB.SetTaxiMode(on) end
end

local function StartFlight(route, start)
  local cfg = Cfg()
  if not cfg.enabled or not route then return end
  demo = nil
  flight = NewFlight(route, start)
  SaveFlight()
  SetMissingBuffsOff(true)
  ShowOverlay("BACKGROUND")
  if cfg.hideUI ~= false then SetUIHidden(true) end
end

-- Son d'arrivee (celui de l'hotel des ventes) ; aussi joue en apercu quand on coche l'option
function TaxiMode.PlayArrivalSound()
  PlaySound((SOUNDKIT and SOUNDKIT.AUCTION_WINDOW_OPEN) or 5274, "Master")
end

function EndFlight()
  local f = flight
  if f then
    -- Atterrissage (pas la desactivation du module) : son optionnel
    if Cfg().enabled and Cfg().arrivalSound then TaxiMode.PlayArrivalSound() end
    local n = #f.nodes
    local p = PlayerYards(f)
    if Cfg().enabled and not f.requested and not f.resumed then
      -- Pose a destination (position connue : a moins de 300 verges ; inconnue : on se fie a l'absence d'arret)
      local d = p and Dist(p, f.nodes[n])
      if not p or (d and d < 300) then
        -- Instant de l'atterrissage : debut de la periode hors taxi (la fin du vol attend OFF_TAXI_GRACE)
        local el = (f.offSince or GetTime()) - f.start
        LearnFlight(f.nodes, el, f.mult)
        -- Dernier troncon sans trace connu : duree retenue
        if f.reached == n - 1 then Learn(f.nodes[n - 1], f.nodes[n], el - f.times[f.reached]) end
      end
    end
  end
  flight = nil
  pending = nil
  SaveFlight()
  SetUIHidden(false)
  SetMissingBuffsOff(false)
  if preview then TaxiMode.SetPreview(true) else HideOverlay() end
end

-- ═══ Apercu (page de reglages) ═══════════════════════════════════════════════════════════════════
local function DemoRoute()
  local list = L["TAXIMODE_DEMO"] or {}
  local nodes = {}
  for i, e in ipairs(list) do nodes[i] = { name = e[1], zone = e[2], demoT = e[3] } end
  return { nodes = nodes }
end

function TaxiMode.SetPreview(on)
  preview = on and true or false
  if flight then return end   -- un vrai vol garde la main
  if preview and Cfg().enabled then
    local r = DemoRoute()
    if #r.nodes < 2 then return end
    demo = { route = r, nodes = r.nodes, start = GetTime() - 215, reached = 1, times = { 0 }, isDemo = true,
      hop = {}, axis = { 0 } }
    for i = 2, #r.nodes do
      demo.axis[i] = r.nodes[i].demoT
      demo.hop[i - 1] = demo.axis[i] - demo.axis[i - 1]
    end
    ShowOverlay("HIGH")   -- sous le panneau de reglages (DIALOG)
  else
    demo = nil
    HideOverlay()
  end
end

function TaxiMode.ApplySettings()
  local cfg = Cfg()
  if not cfg.enabled then
    if flight then EndFlight() end
    if demo then TaxiMode.SetPreview(false); preview = true end
    return
  end
  if flight then
    if cfg.hideUI ~= false then SetUIHidden(true) else SetUIHidden(false) end
  elseif preview and not demo then
    TaxiMode.SetPreview(true)
  end
  if root and root:IsShown() then Layout(); Refresh(true) end
end

-- ═══ Evenements ═══════════════════════════════════════════════════════════════════════════════════
-- Routes de toutes les destinations, relevees a l'ouverture de la carte des vols : sur Retail, la carte
-- est deja refermee (routes videes) quand le hook de TakeTaxiNode s'execute.
local routeCache

local function CacheRoutes()
  routeCache = nil
  if not Cfg().enabled then return end
  local ctx = MapContext()
  local slots = {}
  if NumTaxiNodes then
    for i = 1, NumTaxiNodes() or 0 do slots[#slots + 1] = i end
  else
    for slot in pairs(ctx.byslot) do slots[#slots + 1] = slot end
  end
  routeCache = {}
  for _, slot in ipairs(slots) do
    local ok, route = pcall(CaptureRoute, slot, ctx)
    if ok and route then routeCache[slot] = route end
  end
end

local WatchTakeoff

if hooksecurefunc and TakeTaxiNode then
  hooksecurefunc("TakeTaxiNode", function(slot)
    if not Cfg().enabled then return end
    local ok, route = pcall(CaptureRoute, slot)
    if not (ok and route) then route = routeCache and routeCache[slot] end
    routeCache = nil
    if route then
      pending = { route = route, at = GetTime() }
      -- Sans attendre PLAYER_CONTROL_LOST (pas toujours envoye selon le client)
      C_Timer.After(0.25, WatchTakeoff)
    end
  end)
end

-- Decollage : UnitOnTaxi passe a vrai un peu apres la perte de controle
function WatchTakeoff()
  local tries = 0
  local function check()
    tries = tries + 1
    if flight or not pending then return end
    if UnitOnTaxi("player") then
      StartFlight(pending.route)
      pending = nil
    elseif tries < 40 and GetTime() - pending.at < 15 then
      C_Timer.After(0.25, check)
    end
  end
  check()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_CONTROL_LOST")
ev:RegisterEvent("TAXIMAP_OPENED")
ev:RegisterEvent("PLAYER_CONTROL_GAINED")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:SetScript("OnEvent", function(_, event)
  if event == "TAXIMAP_OPENED" then
    CacheRoutes()
  elseif event == "PLAYER_CONTROL_LOST" then
    if pending then WatchTakeoff() end
  elseif event == "PLAYER_CONTROL_GAINED" then
    -- Fin du vol geree par OnUpdate (hors taxi pendant OFF_TAXI_GRACE) : un regain de controle a une etape
    -- intermediaire ne doit pas couper le vol
  elseif event == "PLAYER_ENTERING_WORLD" then
    -- /reload en plein vol : on reprend le vol enregistre
    local db = Store()
    local saved = db and db._taxiFlight
    if flight or not saved then return end
    if UnitOnTaxi("player") and Cfg().enabled and type(saved.route) == "table" and saved.start
       and saved.start <= GetTime() and GetTime() - saved.start < 3600 then
      StartFlight(saved.route, saved.start)
      flight.reached, flight.times = saved.reached or 1, saved.times or { 0 }
      flight.stop, flight.requested = saved.stop, saved.requested
      flight.resumed = true   -- /reload en vol : depart approximatif, rien a apprendre
      SaveFlight()
      Refresh(true)
    else
      db._taxiFlight = nil
    end
  elseif root and root:IsShown() then
    Layout(); Refresh(true)
  end
end)
