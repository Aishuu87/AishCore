-- Modules/PriorityBar.lua : Barre de priorite avec 4 slots fixes
-- Chaque slot affiche le sort highlight en priorite, sinon le premier sort de sa liste
-- 2 conteneurs (gauche: slots 1+2, droite: slots 3+4) de part et d'autre du cercle
local addonName, ns = ...
local L = ns.L

local PriorityBar = {}
ns.Modules.PriorityBar = PriorityBar

-- TWW 12.0 : plusieurs globals de sorts ont migré vers des namespaces C_* ;
-- GetMacroSpell suit potentiellement le même sort côté macros.
local GetMacroSpellID = (C_Macro and C_Macro.GetMacroSpell) or GetMacroSpell

-- SetFont leve une erreur sur un chemin mort (police d'un addon absent) : sans repli,
-- toute l'init de la barre s'arrete en plein milieu.
local function SetFontSafe(fs, path, size, flags)
  local ok, ret = pcall(fs.SetFont, fs, path or ns.Media.font, size, flags)
  if not ok or ret == false then fs:SetFont(ns.FONT_FALLBACK, size, flags) end
end

-- Noms des boutons d'action Blizzard + ElvUI (meme template, on scanne les deux jeux de noms)
local BUTTON_PREFIXES = {
  "ActionButton",
  "MultiBarBottomLeftButton",
  "MultiBarBottomRightButton",
  "MultiBarRightButton",
  "MultiBarLeftButton",
  "MultiBar5Button",
  "MultiBar6Button",
  "MultiBar7Button",
  "ElvUI_Bar1Button",
  "ElvUI_Bar2Button",
  "ElvUI_Bar3Button",
  "ElvUI_Bar4Button",
  "ElvUI_Bar5Button",
  "ElvUI_Bar6Button",
  "ElvUI_Bar7Button",
  "ElvUI_Bar8Button",
  "ElvUI_Bar9Button",
  "ElvUI_Bar10Button",
  "ElvUI_Bar13Button",
  "ElvUI_Bar14Button",
  "ElvUI_Bar15Button",
}

-- Types de glow (loop) — flipbook sprite-sheet animations, textures bundlees dans Media/Glows/
local ABE_ASSETS = "Interface/AddOns/AishCore/Media/Glows/"

local LOOP_GLOW_TYPES = {
  -- 1 : Aucun
  { name = L["PRIO_GLOW_NONE"] },
  -- 2 : Pulse (ancien glow maison — alpha bounce, pas flipbook)
  { name = "Pulse", useAlphaPulse = true,
    texture = "Interface\\SpellActivationOverlay\\IconAlert",
    texCoord = { 0.00781250, 0.50781250, 0.27734375, 0.52734375 },
    blendMode = "ADD", fromAlpha = 0.4, toAlpha = 0.8, duration = 0.8 },
  -- 3..N : Flipbook-based (from ABE templates)
  { name = "Modern Blizzard Glow",
    atlas = "UI-HUD-ActionBar-Proc-Loop-Flipbook" },
  { name = "Modern Blizzard Assist Blue",
    atlas = "RotationHelper-ProcLoopBlue-Flipbook" },
  { name = "Modern Blizzard Assist Ants",
    atlas = "RotationHelper_Ants_Flipbook" },
  { name = "Modern Blizzard Assist White",
    texture = ABE_ASSETS .. "flipbook2.tga" },
  { name = "Modern Blizzard Assist Rainbow",
    texture = ABE_ASSETS .. "ABE_flipbook_rainbow.png",
    rows = 6, columns = 10, frames = 60, duration = 0.9,
    frameW = 80, frameH = 80, scale = 1.05 },
  { name = "Classic Blizzard Glow",
    texture = "Interface\\SpellActivationOverlay\\IconAlertAnts",
    rows = 5, columns = 5, frames = 25, duration = 0.3,
    frameW = 48, frameH = 48, scale = 0.85 },
  { name = "ABE Classic-like Blizzard Glow",
    texture = ABE_ASSETS .. "AB_ClassicLike_Glow.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.5,
    frameW = 100, frameH = 100, scale = 1 },
  { name = "ABE Star 1",
    texture = ABE_ASSETS .. "stars_new2.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.5,
    frameW = 100, frameH = 100, scale = 0.9 },
  { name = "ABE Star 2",
    texture = ABE_ASSETS .. "stars_new.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.5,
    frameW = 100, frameH = 100, scale = 0.9 },
  { name = "ABE Star 2 Rainbow",
    texture = ABE_ASSETS .. "stars_rainbow_new.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.5,
    frameW = 100, frameH = 100, scale = 0.9 },
  { name = "ABE Lines",
    texture = ABE_ASSETS .. "AB_Lines.tga",
    rows = 6, columns = 4, frames = 24, duration = 1.0,
    frameW = 50, frameH = 50, scale = 0.85 },
  { name = "ABE Lines Pixel-like",
    texture = ABE_ASSETS .. "AB_Lines_Pixel.tga",
    rows = 6, columns = 2, frames = 12, duration = 0.35,
    frameW = 50, frameH = 50, scale = 0.85 },
  { name = "ABE Leaves",
    texture = ABE_ASSETS .. "AB_Leaves.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 50, frameH = 50, scale = 0.85 },
  { name = "ABE Void",
    texture = ABE_ASSETS .. "AB_Void.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 50, frameH = 50, scale = 0.85 },
  { name = "ABE Garg",
    texture = ABE_ASSETS .. "AB_Garg.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 100, frameH = 100, scale = 0.85 },
  { name = "ABE Energy",
    texture = ABE_ASSETS .. "ABE_Energy.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.5,
    frameW = 72, frameH = 72, scale = 0.85 },
  { name = "ABE Fire",
    texture = ABE_ASSETS .. "ABE_Fire.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 72, frameH = 72, scale = 0.9 },
  { name = "ABE Fire2",
    texture = ABE_ASSETS .. "ABE_Fire2.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 80, frameH = 80, scale = 0.9 },
  { name = "ABE Antorus",
    texture = ABE_ASSETS .. "ABE_Antorus.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.9,
    frameW = 100, frameH = 100, scale = 0.85 },
  { name = "ABE Lightning",
    texture = ABE_ASSETS .. "ABE_Lightning.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.2,
    frameW = 100, frameH = 100, scale = 0.85 },
  { name = "ABE Zereth Square",
    texture = ABE_ASSETS .. "proc_4.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.2,
    frameW = 100, frameH = 100, scale = 1.01, offX = -1 },
  { name = "ABE Pulse",
    texture = ABE_ASSETS .. "pulse_01.tga",
    rows = 6, columns = 5, frames = 30, duration = 1.0,
    frameW = 100, frameH = 100, scale = 0.95 },
  { name = "ABE Square Pixel-like",
    texture = ABE_ASSETS .. "ABE_Square_PixelLike.png",
    rows = 6, columns = 5, frames = 30, duration = 0.35,
    frameW = 100, frameH = 100, scale = 0.82 },
  { name = "ABE Arc Raiders",
    texture = ABE_ASSETS .. "ABE_ArcRaiders.png",
    rows = 10, columns = 6, frames = 60, duration = 1,
    frameW = 100, frameH = 100, scale = 1 },
  { name = "GCD",
    atlas = "UI-CooldownManager-Alert-Flipbook",
    rows = 11, columns = 2, frames = 22, duration = 1.0, scale = 0.7 },
  { name = "GCD 2",
    texture = ABE_ASSETS .. "GCD_2.tga",
    rows = 6, columns = 2, frames = 12, duration = 0.5,
    frameW = 47, frameH = 47, scale = 0.7 },
  { name = "Rogue CP Blue",
    atlas = "UF-RogueCP-Slash-Blue",
    rows = 3, columns = 6, frames = 18, duration = 0.7, scale = 1.3 },
  { name = "Rogue CP Red",
    atlas = "UF-RogueCP-Slash-Red",
    rows = 3, columns = 6, frames = 18, duration = 0.7, scale = 1.3 },
  { name = "Druid CP Red",
    atlas = "UF-DruidCP-Slash",
    rows = 3, columns = 8, frames = 24, duration = 0.7, scale = 1.3 },
  { name = "Chi Wind",
    atlas = "UF-Chi-WindFX",
    rows = 3, columns = 6, frames = 18, duration = 0.7, scale = 1.3 },
  { name = "Essence",
    atlas = "UF-Essence-Flipbook-FX-Circ",
    rows = 3, columns = 10, frames = 30, duration = 1.0, scale = 1.2 },
  { name = "Vigor",
    atlas = "dragonriding_sgvigor_burst_flipbook",
    rows = 4, columns = 4, frames = 16, duration = 1.0, scale = 1.2 },
  { name = "Vigor 2",
    atlas = "dragonriding_sgvigor_decor_flipbook_left",
    rows = 2, columns = 4, frames = 8, duration = 0.7, scale = 0.8 },
  { name = "FX",
    atlas = "groupfinder-eye-flipbook-foundfx",
    rows = 5, columns = 15, frames = 75, duration = 1.0, scale = 1.0 },
  { name = "Arrow",
    atlas = "Ping_Marker_FlipBook_OnMyWay",
    rows = 4, columns = 6, frames = 24, duration = 1.0, scale = 0.7 },
  { name = "Soul",
    atlas = "UF-SoulShards-Flipbook-Soul",
    rows = 3, columns = 7, frames = 21, duration = 1.2, scale = 0.9 },
  { name = "Frost",
    atlas = "perks-frost-FX",
    rows = 3, columns = 5, frames = 15, duration = 0.7, scale = 0.9 },
}

-- Types de proc start (one-shot entry animation)
local PROC_START_TYPES = {
  -- 1 : Aucun
  { name = L["PRIO_GLOW_NONE"] },
  -- 2..N : Flipbook-based (from ABE templates)
  { name = "Modern Blizzard Proc",
    atlas = "UI-HUD-ActionBar-Proc-Start-Flipbook" },
  { name = "Modern Blizzard Proc Short",
    texture = ABE_ASSETS .. "ProcStartYellow.tga",
    rows = 3, columns = 6, frames = 18, duration = 0.5, scale = 1.0 },
  { name = "Modern Blizzard Proc Shorter",
    texture = ABE_ASSETS .. "ProcStartYellow_Shorter.tga",
    rows = 2, columns = 5, frames = 10, duration = 0.35, scale = 1.0 },
  { name = "Modern Blizzard Blue Proc",
    atlas = "RotationHelper-ProcStartBlue-Flipbook-2x" },
  { name = "Modern Blizzard Blue Proc Short",
    texture = ABE_ASSETS .. "ProcStartBlue.tga",
    rows = 3, columns = 6, frames = 18, duration = 0.5, scale = 1.0 },
  { name = "Modern Blizzard Blue Proc Shorter",
    texture = ABE_ASSETS .. "ProcStartBlue_Shorter.tga",
    rows = 2, columns = 5, frames = 10, duration = 0.35, scale = 1.0 },
  { name = "Modern Blizzard White Proc Short",
    texture = ABE_ASSETS .. "ProcStartWhite.tga",
    rows = 3, columns = 6, frames = 18, duration = 0.5, scale = 1.0 },
  { name = "Modern Blizzard White Proc Shorter",
    texture = ABE_ASSETS .. "ProcStartWhite_Shorter.tga",
    rows = 2, columns = 5, frames = 10, duration = 0.35, scale = 1.0 },
  { name = "Modern Blizzard Rainbow Proc Short",
    texture = ABE_ASSETS .. "ABE_ProcRainbow_Short.png",
    rows = 3, columns = 6, frames = 18, duration = 0.5, scale = 1.0 },
  { name = "Modern Blizzard Rainbow Proc Shorter",
    texture = ABE_ASSETS .. "ABE_ProcRainbow_Shorter.png",
    rows = 2, columns = 5, frames = 10, duration = 0.35, scale = 1.0 },
  { name = "Classic-like Blizzard Proc",
    texture = ABE_ASSETS .. "ClassicLike_Flipbook.tga",
    rows = 4, columns = 3, frames = 12, duration = 0.25,
    frameW = 80, frameH = 80, scale = 0.9 },
  { name = "ABE Burst Square",
    texture = ABE_ASSETS .. "burst_square.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.33,
    frameW = 100, frameH = 100, scale = 0.38 },
  { name = "ABE Burst Rune Square",
    texture = ABE_ASSETS .. "burst_2.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.33,
    frameW = 100, frameH = 100, scale = 0.38 },
  { name = "ABE Burst Rune Square 2",
    texture = ABE_ASSETS .. "burst_3.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.33,
    frameW = 100, frameH = 100, scale = 0.38 },
  { name = "ABE Burst Zereth Square",
    texture = ABE_ASSETS .. "burst_4.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.33,
    frameW = 100, frameH = 100, scale = 0.42 },
  { name = "ABE Burst Ring",
    texture = ABE_ASSETS .. "burst_5.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.7,
    frameW = 100, frameH = 100, scale = 0.38 },
  { name = "ABE Burst Ring 2",
    texture = ABE_ASSETS .. "burst_6.tga",
    rows = 6, columns = 5, frames = 30, duration = 0.4,
    frameW = 100, frameH = 100, scale = 0.38 },
}

-- Exporter pour le SettingsPanel (dropdown options)
PriorityBar.LOOP_GLOW_TYPES  = LOOP_GLOW_TYPES
PriorityBar.PROC_START_TYPES = PROC_START_TYPES

-- Layouts disponibles (2 conteneurs symétriques gauche/droite) : rows/cols par côté, totalSlots = leftNames + rightNames
local LAYOUT_DEFS = {
  { id = "2x2",     name = L["PRIO_LAYOUT_2X2"],        totalSlots = 4,  rows = 1, cols = 2,
    leftNames  = {"A", "B"},
    rightNames = {"Y", "Z"} },
  { id = "3x3",     name = L["PRIO_LAYOUT_3X3"],        totalSlots = 6,  rows = 1, cols = 3,
    leftNames  = {"A", "B", "C"},
    rightNames = {"X", "Y", "Z"} },
  { id = "4x4line", name = L["PRIO_LAYOUT_4X4_INLINE"], totalSlots = 8,  rows = 1, cols = 4,
    leftNames  = {"A", "B", "C", "D"},
    rightNames = {"W", "X", "Y", "Z"} },
  { id = "4x4sq",   name = L["PRIO_LAYOUT_4X4_SQUARE"], totalSlots = 8,  rows = 2, cols = 2,
    leftNames  = {"A", "B", "C", "D"},
    rightNames = {"Y", "Z", "W", "X"} },
  { id = "6x6",     name = L["PRIO_LAYOUT_6X6"],        totalSlots = 12, rows = 2, cols = 3,
    leftNames  = {"A", "B", "C", "D", "E", "F"},
    rightNames = {"X", "Y", "Z", "U", "V", "W"} },
  -- Meme jeu de 12 slots que "6x6", grille simplement transposee (3 lignes de 2 au lieu de 2
  -- lignes de 3). Les noms de slots sont identiques a dessein : passer d'un layout a l'autre
  -- conserve les sorts deja assignes.
  { id = "6x6v",    name = L["PRIO_LAYOUT_6X6_VERTICAL"], totalSlots = 12, rows = 3, cols = 2,
    leftNames  = {"A", "B", "C", "D", "E", "F"},
    rightNames = {"X", "Y", "Z", "U", "V", "W"} },
}
PriorityBar.LAYOUT_DEFS = LAYOUT_DEFS

local MAX_SLOTS = 12  -- nombre maximum de slots (layout 6x6)

-- State
local slotFrames = {}          -- { [1..MAX_SLOTS] = frame }
local leftContainer = nil      -- conteneur gauche
local rightContainer = nil     -- conteneur droite
local pbFadeTicker  = nil      -- ticker pour l'animation fade in/out combat
local initialized = false
local _initTime = nil  -- GetTime() au moment de Init() (PLAYER_ENTERING_WORLD)
local pollTicker = nil
local cdViewerTicker = nil  -- ticker isole pour ScanCooldownViewer (evite taint propagation)
local debugMode = false
local testMode = false
local dragEnabled = false
-- Edition par glisser-deposer depuis le grimoire (section "GLISSER-DEPOSER" plus bas)
local PBEdit = { on = false, bookOpen = false, drag = nil, pending = nil }
-- Kill-switch canal event-driven ChargeCount (cf. CDMHooks.lua) ; false = fallback poll+estimation
local CDM_CHARGE_HOOK_ENABLED = true
-- Kill-switch isolation swipe/desat (cf. ScanLiveSwipeState) ; desactive, ticker partage pas assez isole
local CD_SWIPE_ISOLATION_ENABLED = false
-- Kill-switch auto-guerison _realCDEndTimes ; desactive, isRealCD pas assez fiable comme source
local CD_STALE_AUTOHEAL_ENABLED = false
local _liveSwipeState    = {}  -- spellID → { isActive=bool, durObj=handle } (ticker isole, propre)
local chargeCache        = {}  -- spellID → maxCharges (construit hors combat)
local overrideToBase     = {}  -- overrideSpellID → baseSpellID (reverse map)
local learnedSpells      = {}  -- spellID → true si IsPlayerSpell (construit hors combat, jamais tainted)
local learnedBuilt       = false -- cache construit au moins une fois (un cache VIDE est alors un vrai resultat : perso sans aucun de ces sorts)
local spellCDBase        = {}  -- spellID → base cooldown en secondes (construit hors combat)
local _realCDEndTimes    = {}  -- spellID → GetTime() estimé de fin de CD (en combat)
-- [spellID] = true des qu'un vrai cooldown a ete constate au moins une fois hors GCD. Distingue un
-- sort au cooldown inconnu d'un sort qui n'en a pas : ce dernier n'est jamais vu en cooldown hors
-- GCD. Declaree ici, et non pres de ResolveNonGCD, parce que RebuildChargeCache la purge bien plus
-- haut dans le fichier.
local _everHadRealCD     = {}
-- [spellID] = duree de cooldown mesuree en jeu, pour les sorts dont aucune source ne la connait
-- (cooldown remanie par les talents ou la hate). On retient la plus COURTE observee : elle ne peut
-- qu'etre surestimee, l'instant "de nouveau disponible" n'etant constate qu'a la passe suivante.
local _learnedCD         = {}

-- Durees de CD reelles apprises, sauvegardees par perso (AishUILearnDB) et par spe : evite de
-- reapprendre 2 cycles a chaque session. Une mesure plus courte ecrase toujours la valeur stockee.
local function LearnedStore()
  local idx = ns.GetSpecialization and ns.GetSpecialization() or 0
  AishUILearnDB = AishUILearnDB or { learnedDurations = {}, verbose = false }
  AishUILearnDB.pbLearnedCD = AishUILearnDB.pbLearnedCD or {}
  local t = AishUILearnDB.pbLearnedCD[idx]
  if not t then t = {}; AishUILearnDB.pbLearnedCD[idx] = t end
  return t
end
local function LoadLearnedCD()
  wipe(_learnedCD)
  for sid, d in pairs(LearnedStore()) do _learnedCD[sid] = d end
end
local function SetLearnedCD(sid, d)
  _learnedCD[sid] = d
  LearnedStore()[sid] = d
end
-- [spellID] = instant ou le sort a ete CONSTATE disponible, hors GCD (donc sans ambiguite). Sert a
-- perimer les preuves de cooldown : un cooldown peut etre remis a zero par un proc (Main brulante
-- sur Fouet de lave, par exemple), et dans ce cas la prediction posee au cast comme la fenetre
-- "cast + duree" continueraient a certifier un cooldown qui n'existe plus.
local _cdFreeSince       = {}
local estimatedCharges   = {}  -- spellID → nombre estimé de charges actuelles (en combat)
local chargeRechargeTime = {}  -- spellID → durée de recharge d'une charge en sec
local chargeTimers             = {}  -- spellID → C_Timer handle pour recharge programmée
local _chargeRechargeStartedAt = {}  -- spellID → GetTime() quand la recharge courante a démarré
local _chargeRechargeData      = {}  -- spellID → { start, duration } recharge en cours (ticker isolé)
local _chargeSwipeStartTime    = {}  -- spellID → GetTime() du dernier cast (pour swipe recharge)
local _chargeHasRecharge       = {}  -- spellID → bool : currentCharges < max (ticker isolé, propre)
local _chargeCountCache        = {}  -- spellID → dernier currentCharges connu (ticker isolé)
local _chargeHastedRechargeTime = {} -- spellID → durée de recharge hastée (GetSpellCooldown, ticker isolé)
local _chargeIsOnRealCD        = {}  -- spellID → bool : duration>1.5s (vrai CD) vs GCD (ticker isolé)
-- Les deux CooldownViewer Blizzard scannes par ScanCooldownViewer. Essential porte les sorts
-- de rotation, Utility les utilitaires : la barre a besoin des deux.
local CD_VIEWERS = { "EssentialCooldownViewer", "UtilityCooldownViewer" }
local _cdViewerState           = {}  -- spellID → { onCD = bool, charges = number|nil }
local _usableState             = {}  -- spellID → { usable = bool, noPower = bool } (ticker isolé)
-- spellID → false (cible hors de portee) / true (a portee) / nil (question sans objet : pas de
-- cible, ou sort qui n'en demande pas). Lu dans le ticker isole comme les autres appels C_Spell.
local _rangeState              = {}
local _cdViewerAvail     = false  -- true si le dernier scan CDViewer a trouvé des données
local _cvDbgSnap         = ""   -- fingerprint du dernier état CDViewer logué
local _swipeDbg          = {}   -- [slot] → dernier état logué (swipeRunning|spellOnCD|spellID)
local _lastSuccessTime   = {}  -- spellName → GetTime() du dernier UNIT_SPELLCAST_SUCCEEDED (dedupe)

-- Sorts affichant des STACKS (buff cumulatif) plutot que des charges. Clé = spellID affiché, valeur = spellID de l'aura à lire.
local STACK_SPELLS = {
  [399491] = 399491, -- Don de Sheilun (Moine Mistweaver)
}

-- 2 mécaniques possibles (aura qui stack, ou compteur natif sans aura type Don de Sheilun) ; valeur passée telle quelle à SetText (jamais tonumber/comparaison, secrète possible en combat).
-- Masquage à 0 testé via pcall (comparaison directe planterait sur une valeur secrète) ; si ça plante on affiche quand même par sécurité.
local function IsConfirmedZero(val)
  if val == nil then return false end
  local ok, isZero = pcall(function() return val == 0 end)
  return ok and isZero == true
end

local function ApplyStackToText(fontString, auraSpellID)
  local A = ns.Auras
  local cdmPlayer = A and A.cdmData and A.cdmData.player
  local cdmEntry = cdmPlayer and cdmPlayer[auraSpellID]
  if cdmEntry and cdmEntry.instID then
    local ok, disp = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, cdmEntry.instID, 1, 999)
    if ok and disp ~= nil and not IsConfirmedZero(disp) then
      local okSet = pcall(fontString.SetText, fontString, disp)
      if okSet then return true end
    end
    -- Instance périmée (cdmData n'est jamais nettoyé) : on tombe dans les fallbacks.
  end

  -- Fallback 1 : GetPlayerAuraBySpellID (fonctionne même sans config Cooldown Manager)
  local okAura, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, auraSpellID)
  if okAura and aura and aura.auraInstanceID then
    local ok2, disp2 = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, aura.auraInstanceID, 1, 999)
    if ok2 and disp2 ~= nil and not IsConfirmedZero(disp2) then
      local okSet2 = pcall(fontString.SetText, fontString, disp2)
      if okSet2 then return true end
    end
  end

  -- Fallback 2 : compteur natif sans aura (ex : Don de Sheilun)
  if C_Spell and C_Spell.GetSpellCastCount then
    local ok3, count = pcall(C_Spell.GetSpellCastCount, auraSpellID)
    if ok3 and count ~= nil and not IsConfirmedZero(count) then
      local okSet3 = pcall(fontString.SetText, fontString, count)
      if okSet3 then return true end
    end
  end

  return false
end

-- Forward declarations (définitions effectives plus bas dans le fichier)
local GetCurrentLayoutDef

-- Convertit un secret number TWW en nombre Lua clean (OOC uniquement ; en combat, comparer via GetSpellName())
local function SecretToNumber(val)
  if val == nil then return nil end
  if type(val) == "number" then
    local ok, res = pcall(function() return val + 0 end)
    if ok then return res end
  end
  local n = tonumber(val)
  if n then return n end
  -- Dernier recours: tonumber(tostring(val)) pour OOC
  local ok2, s = pcall(tostring, val)
  if ok2 and s then return tonumber(s) end
  return nil
end

-- Extraire un entier PROPRE (0-20) à partir d'une valeur potentiellement tainted, via pcall(==) contre chaque littéral.
local function CleanInt(val)
  if type(val) ~= "number" then return nil end
  if issecretvalue and issecretvalue(val) then return nil end
  -- math.floor(secret+0) peut encore être secret : on valide via pcall(==) contre un littéral.
  local ok, n = pcall(function() return math.floor(val + 0) end)
  if not ok or type(n) ~= "number" then return nil end
  for i = 0, 20 do
    local okEq, eq = pcall(function() return n == i end)
    if not okEq then return nil end  -- n est secret → abandon total
    if eq then return i end           -- match : on retourne le littéral clean
  end
  return nil  -- hors range (ne devrait pas arriver pour des charges)
end

-- Debug
local function Debug(msg)
  if debugMode then
    print("|cff00b0ff[PB]|r " .. tostring(msg))
  end
end

-- Utilitaires
local function GetSpellIcon(spellID)
  if C_Spell and C_Spell.GetSpellTexture then
    local ok, tex = pcall(C_Spell.GetSpellTexture, spellID)
    if ok and tex then return tex end
  end
  return nil
end

local function GetSpellName(spellID)
  if C_Spell and C_Spell.GetSpellName then
    local ok, name = pcall(C_Spell.GetSpellName, spellID)
    if ok and name then return name end
  end
  return "Spell#" .. tostring(spellID)
end

local function FormatCooldown(remaining)
  if remaining >= 60 then
    return string.format("%dm", math.ceil(remaining / 60))
  elseif remaining >= 3 then
    return string.format("%d", math.ceil(remaining))
  else
    return string.format("%.1f", remaining)
  end
end

-- Cache bouton → spellID (reconstruit HORS combat, évite GetActionInfo en combat/taint)
local cachedButtonData = {}        -- buttonKey → { button, spellID }
local cachedSpellToAction = {}     -- spellID → actionSlotNumber
local cachedSpellToButton = {}     -- spellID → ActionButton frame (pour lire le Count FontString)

-- Interception du nombre de charges via hook SetText : capture le nombre propre avant taint en combat.
local liveChargeByButton = {}
local _hookedCountTexts  = {}      -- éviter de re-hooker le même FontString

-- Cache des charges alimenté par un ticker dédié isolé (stack propre → API clean, cf. RebuildSpellButtonCache).
local liveChargesByID = {}
local _chargesTicker  = nil
-- Compteurs diag : quelle source alimente liveChargesByID
local _chargesStats = {
  eventFires     = 0,  -- SPELL_UPDATE_CHARGES firé
  eventWrites    = 0,  -- écriture effective depuis l'event
  tickerRuns     = 0,  -- ticker dédié exécuté
  tickerWrites   = 0,  -- écriture effective depuis le ticker
  lastEventTime  = 0,
  lastTickerTime = 0,
}

-- Snapshot du cache pris avant décollage Skyriding, pour restaurer la version "combat" au dismount.
local _preDrakeButtonData     = {}   -- snapshot buttonKey → { button, spellID }
local _preDrakeSpellToAction  = {}   -- snapshot spellID → actionSlotNumber
local _preDrakeSpellToButton  = {}   -- snapshot spellID → button (frame ref, jamais un secret number)
local _hasDrakeSnapshot       = false

-- true si le cache bouton→sort n'a pas pu être reconstruit proprement (combat/Dragonriding) : peut refléter des barres périmées.
-- Initialisé à true : au chargement, aucun scan n'a encore eu lieu (évite un faux positif au premier combat après /reload).
local _actionBarCacheStale = true

local function RebuildSpellButtonCache()
  if InCombatLockdown() then
    Debug("RebuildSpellButtonCache SKIPPED (InCombat)")
    _actionBarCacheStale = true
    return
  end
  -- Ne jamais écraser le cache avec les sorts de montée (UnitPowerBarID 631 = Dragonriding actif)
  if UnitPowerBarID("player") == 631 then
    Debug("RebuildSpellButtonCache SKIPPED (Dragonriding actif)")
    _actionBarCacheStale = true
    return
  end
  _actionBarCacheStale = false
  _hasDrakeSnapshot = false   -- snapshot obsolète, on vient de reconstruire proprement
  wipe(cachedButtonData)
  wipe(cachedSpellToAction)
  wipe(cachedSpellToButton)
  for _, prefix in ipairs(BUTTON_PREFIXES) do
    for i = 1, 12 do
      local bName = prefix .. i
      local button = _G[bName]
      if button and button.action and type(button.action) == "number" then
        local id = nil
        -- 1) GetSpellID() résout aussi les macros mono-sort (healers), que GetActionInfo ne résout pas
        if button.GetSpellID then
          local ok, sid = pcall(button.GetSpellID, button)
          if ok and sid and type(sid) == "number" and sid > 0 then id = sid end
        end
        -- 2) Fallback GetActionInfo (sorts liés directement, ou si GetSpellID absent)
        if not id then
          local aType, aId = GetActionInfo(button.action)
          if aType == "spell" and aId and aId > 0 then id = aId end
        end
        -- 3) Fallback macro explicite
        if not id then
          local aType, aId = GetActionInfo(button.action)
          if aType == "macro" and aId and GetMacroSpellID then
            local ok, macroSid = pcall(GetMacroSpellID, aId)
            if ok and macroSid and macroSid > 0 then id = macroSid end
          end
        end
        if id then
          cachedButtonData[bName] = { button = button, spellID = id }
          cachedSpellToAction[id] = button.action
          cachedSpellToButton[id] = button
          Debug("  cache: " .. bName .. " -> " .. id .. " (" .. (GetSpellName(id) or "?") .. ")")
        end
      end
    end
  end
  local count = 0; for _ in pairs(cachedButtonData) do count = count + 1 end
  Debug("Button cache rebuilt: " .. count .. " entrees")
end


-- Cache des charges (hors combat uniquement, les API de charges retournent des secret numbers en combat).
-- Synchronise aussi les charges actuelles (estimatedCharges) et le temps de recharge (chargeRechargeTime).
local function RebuildChargeCache()
  if InCombatLockdown() then return end
  wipe(chargeCache)
  wipe(_chargeCountCache)
  wipe(overrideToBase)
  -- Memoires d'anticipation du GCD : un changement de talents peut allonger, raccourcir ou
  -- supprimer le cooldown d'un sort. Les repartir de zero evite qu'un "ce sort a un cooldown"
  -- appris avant le changement ne grise l'icone a tort pendant les GCD suivants.
  wipe(_everHadRealCD)
  LoadLearnedCD()
  wipe(_cdFreeSince)
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot and slot.spellIDs then
      for _, sid in ipairs(slot._allIDs or slot.spellIDs) do
        if C_Spell and C_Spell.GetSpellCharges then
          local chargeInfo = C_Spell.GetSpellCharges(sid)
          if chargeInfo and chargeInfo.maxCharges then
            local okCmp, isMulti = pcall(function() return chargeInfo.maxCharges > 1 end)
            if okCmp and isMulti then
              local okNum, maxC = pcall(function() return math.floor(chargeInfo.maxCharges + 0) end)
              chargeCache[sid] = (okNum and maxC) or 2
              -- Sync charges actuelles + recharge time (hors combat = clean)
              if chargeInfo.currentCharges then
                local cur = CleanInt(chargeInfo.currentCharges)
                if cur then estimatedCharges[sid] = cur end
              end
              if chargeInfo.cooldownDuration then
                local okDur, dur = pcall(function() return chargeInfo.cooldownDuration + 0 end)
                if okDur and dur and dur > 0 then chargeRechargeTime[sid] = dur end
              end
              -- Aussi cacher l'override (ex: sort modifie par talent)
              if C_Spell.GetOverrideSpell then
                local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
                if ok and ov and ov ~= sid and ov > 0 then
                  chargeCache[ov] = chargeCache[sid]
                  overrideToBase[ov] = sid
                  estimatedCharges[ov] = estimatedCharges[sid]
                  chargeRechargeTime[ov] = chargeRechargeTime[sid]
                end
              end
            end
          end
        end
        -- Construire le reverse override map pour tous les sorts (pas seulement charges)
        if C_Spell and C_Spell.GetOverrideSpell then
          local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
          if ok and ov and ov ~= sid and ov > 0 then
            overrideToBase[ov] = sid
          end
        end
      end
    end
  end
  Debug("Charge cache rebuilt (" .. (next(chargeCache) and "OK" or "empty") .. ")")
end

-- Programmation de recharge d'une charge (timer-based, en combat)
-- Quand le joueur utilise une charge, on programme un C_Timer pour la regen.
local ScheduleChargeRecharge  -- forward decl

ScheduleChargeRecharge = function(spellID)
  -- Si un timer de recharge est deja en cours, ne pas le redemarrer.
  -- Dans WoW, consommer une 2e charge ne relance pas le timer de la 1ere.
  if chargeTimers[spellID] then return end
  local rechargeTime = chargeRechargeTime[spellID]
  local maxC = chargeCache[spellID]
  if not rechargeTime or rechargeTime <= 0 or not maxC then return end
  local clean = CleanInt(estimatedCharges[spellID]) or 0
  if clean >= maxC then return end
  _chargeRechargeStartedAt[spellID] = GetTime()
  chargeTimers[spellID] = C_Timer.NewTimer(rechargeTime, function()
    chargeTimers[spellID] = nil
    local prev = CleanInt(estimatedCharges[spellID]) or 0
    estimatedCharges[spellID] = math.min(maxC, prev + 1)
    Debug("Charge regen: " .. (GetSpellName(spellID) or spellID) .. " → " .. tostring(estimatedCharges[spellID]) .. "/" .. maxC)
    -- Programmer la prochaine recharge si pas encore au max
    if (CleanInt(estimatedCharges[spellID]) or 0) < maxC then
      ScheduleChargeRecharge(spellID)
      -- Relancer le swipe pour la prochaine charge
      local cfg = ns.GetCfg("priorityBar") or {}
      if cfg.showCooldownSwipe ~= false then
        for i = 1, MAX_SLOTS do
          local slot = slotFrames[i]
          if slot and slot.currentSpellID and slot.cooldown then
            local sid = slot.currentSpellID
            local base = overrideToBase[sid] or sid
            local chSid = chargeCache[sid] and sid or (chargeCache[base] and base)
            if chSid == spellID then
              slot.cooldown:Show()
              slot.cooldown:SetCooldown(GetTime(), rechargeTime)
              -- Mettre à jour le tracking pour que UpdateSlotExtras ne relance
              -- pas le swipe inutilement au prochain tick (évite le double reset)
              local sName = GetSpellName(spellID)
              if sName then
                slot._swipeSpellName = sName
                slot._onCooldown = true
              end
              break
            end
          end
        end
      end
    end
  end)
end

-- Cache des CD de base en secondes (hors combat). Pas de wipe : les CD appris persistent entre rebuilds
-- car GetSpellBaseCooldown ne marche pas pour tous les sorts en TWW (wipe seulement au changement de spec).
local function RebuildCooldownCache()
  if InCombatLockdown() then return end
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot and slot.spellIDs then
      for _, sid in ipairs(slot._allIDs or slot.spellIDs) do
        -- Methode 1 : GetSpellBaseCooldown (retourne ms)
        if GetSpellBaseCooldown then
          local ok, ms = pcall(GetSpellBaseCooldown, sid)
          if ok and ms and type(ms) == "number" and ms > 0 then
            spellCDBase[sid] = ms / 1000
          end
        end
        -- Methode 2 (fallback) : Si le sort est actuellement en CD, lire la duree
        if not spellCDBase[sid] and C_Spell and C_Spell.GetSpellCooldown then
          local ok, cdInfo = pcall(C_Spell.GetSpellCooldown, sid)
          if ok and cdInfo and cdInfo.duration then
            local okDur, dur = pcall(function()
              local d = cdInfo.duration + 0
              if d > 1.5 then return d end
            end)
            if okDur and dur then
              spellCDBase[sid] = dur
            end
          end
        end
        -- Override spell
        if C_Spell and C_Spell.GetOverrideSpell then
          local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
          if ok and ov and ov ~= sid and ov > 0 then
            if not spellCDBase[ov] and spellCDBase[sid] then
              spellCDBase[ov] = spellCDBase[sid]
            end
            if not spellCDBase[ov] and GetSpellBaseCooldown then
              local ok2, ms2 = pcall(GetSpellBaseCooldown, ov)
              if ok2 and ms2 and type(ms2) == "number" and ms2 > 0 then
                spellCDBase[ov] = ms2 / 1000
              end
            end
          end
        end
      end
    end
  end
  Debug("Cooldown cache rebuilt (" .. (next(spellCDBase) and "OK" or "empty") .. ")")
end

-- Synchronisation OOC des charges (sortie de combat) : relit les valeurs réelles, annule les timers prédictifs devenus inutiles.
local function SyncChargesOOC()
  for sid, maxC in pairs(chargeCache) do
    if C_Spell and C_Spell.GetSpellCharges then
      local ok, info = pcall(C_Spell.GetSpellCharges, sid)
      if ok and info and info.currentCharges then
        local cur = tonumber(tostring(info.currentCharges))
        if cur then
          estimatedCharges[sid] = cur
          Debug("SyncCharges: " .. (GetSpellName(sid) or sid) .. " = " .. cur .. "/" .. maxC)
          -- Annuler le timer prédictif : on a la vraie valeur, plus besoin de lui.
          if chargeTimers[sid] then chargeTimers[sid]:Cancel(); chargeTimers[sid] = nil end
        end
      end
    end
  end
end

-- Live-read tentatif des charges en combat via CleanInt ; retombe sur l'estimation prédictive si secret number.
-- @param spellID number
-- @return number? current, number? max (ou nil, nil si illisible)
local function TryLiveReadCharges(spellID)
  local maxC = chargeCache[spellID]

  if not (C_Spell and C_Spell.GetSpellCharges) then return nil, maxC end
  local ok, info = pcall(C_Spell.GetSpellCharges, spellID)
  if not ok or not info then return nil, maxC end
  -- tonumber(tostring()) marche partout, contrairement à CleanInt (pcall peut échouer si stack taintée)
  local cur = tonumber(tostring(info.currentCharges))
  local max = tonumber(tostring(info.maxCharges)) or maxC

  -- Filet de secours "at max" si currentCharges est nil
  if cur == nil and max ~= nil then
    if info.cooldownDuration ~= nil then
      local okDur, isZero = pcall(function() return info.cooldownDuration + 0 == 0 end)
      if okDur and isZero then cur = max end
    end
    if cur == nil and C_Spell.GetSpellChargeDuration then
      local okCD, dur = pcall(C_Spell.GetSpellChargeDuration, spellID)
      if okCD and dur ~= nil then
        local okZ, isZ = pcall(function() return dur + 0 == 0 end)
        if okZ and isZ then cur = max end
      end
    end
  end
  return cur, max
end

-- Combien de charges actuellement, en privilégiant le live read ; met à jour estimatedCharges si valeur live obtenue.
local function GetAuthoritativeCharges(spellID)
  local cur, _max = TryLiveReadCharges(spellID)
  if cur ~= nil then
    -- Écriture inconditionnelle via pcall : estimatedCharges peut contenir un reliquat de secret number.
    pcall(function() estimatedCharges[spellID] = cur end)
    -- Si au max, annuler le timer de recharge prédictif (éviter qu'il dépasse le max)
    local maxC = chargeCache[spellID]
    if maxC and cur >= maxC and chargeTimers[spellID] then
      chargeTimers[spellID]:Cancel(); chargeTimers[spellID] = nil
    end
    return cur
  end
  return CleanInt(estimatedCharges[spellID])
end

-- Synchronisation OOC des CD en cours (appele a la sortie du combat)
-- Relit les vrais CD et corrige _realCDEndTimes pour les sorts encore en CD.
local function SyncCooldownsOOC()
  if InCombatLockdown() then return end
  -- 1) Corriger _realCDEndTimes pour les sorts encore en CD
  for sid, _ in pairs(_realCDEndTimes) do
    if C_Spell and C_Spell.GetSpellCooldown then
      local ok, cdInfo = pcall(C_Spell.GetSpellCooldown, sid)
      if ok and cdInfo and cdInfo.duration and cdInfo.startTime then
        local dur   = tonumber(tostring(cdInfo.duration))
        local start = tonumber(tostring(cdInfo.startTime))
        if dur and start and dur > 1.5 then
          local remaining = (start + dur) - GetTime()
          if remaining > 0 then
            _realCDEndTimes[sid] = GetTime() + remaining
          else
            _realCDEndTimes[sid] = nil
          end
        else
          _realCDEndTimes[sid] = nil
        end
      else
        _realCDEndTimes[sid] = nil
      end
    else
      _realCDEndTimes[sid] = nil
    end
  end
  -- 2) Apprendre spellCDBase depuis les sorts en CD (OOC=clean) : couvre les sorts où GetSpellBaseCooldown ne marche pas
  if C_Spell and C_Spell.GetSpellCooldown then
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs then
        for _, sid in ipairs(slot._allIDs or slot.spellIDs) do
          if not spellCDBase[sid] then
            local ok, cdInfo = pcall(C_Spell.GetSpellCooldown, sid)
            if ok and cdInfo and cdInfo.duration then
              local dur = tonumber(tostring(cdInfo.duration))
              if dur and dur > 1.5 then
                spellCDBase[sid] = dur
                Debug("LearnCD OOC: " .. (GetSpellName(sid) or sid) .. " = " .. string.format("%.1f", dur) .. "s")
              end
            end
          end
          -- Idem pour l'override
          if C_Spell.GetOverrideSpell then
            local ok2, ov = pcall(C_Spell.GetOverrideSpell, sid)
            if ok2 and ov and ov ~= sid and ov > 0 and not spellCDBase[ov] then
              local okCD, cdInfo = pcall(C_Spell.GetSpellCooldown, ov)
              if okCD and cdInfo and cdInfo.duration then
                local dur = tonumber(tostring(cdInfo.duration))
                if dur and dur > 1.5 then
                  spellCDBase[ov] = dur
                  Debug("LearnCD OOC override: " .. (GetSpellName(ov) or ov) .. " = " .. string.format("%.1f", dur) .. "s")
                end
              end
            end
          end
        end
      end
    end
  end
end

-- Lit une itemFrame d'un CooldownViewer et depose son etat dans _cdViewerState.
-- Extrait de ScanCooldownViewer pour que la boucle sur les deux viewers reste lisible.
-- Tables d'etat recyclees d'un passage a l'autre (ticker 0,15 s) : les recreer a chaque scan produisait un
-- flux continu de garbage. Lues sur le champ par UpdateSlot, jamais conservees.
local _scanPool = {}
local function RecycleInto(map)
  for k, t in pairs(map) do
    map[k] = nil
    _scanPool[#_scanPool + 1] = t
  end
end
local function PooledTable()
  local n = #_scanPool
  if n > 0 then
    local t = _scanPool[n]
    _scanPool[n] = nil
    return wipe(t)   -- pool commun a plusieurs etats : aucun champ d'un autre usage ne doit trainer
  end
  return {}
end
local function ToBool(v) return v and true or false end   -- pcall(ToBool, x) : sans closure par appel

-- Entrees de _cdViewerState distribuees pendant le scan (une meme table peut etre indexee sous plusieurs IDs)
local _cvUsed = {}
local function ReadChargeText(fs)
  local t = fs:GetText()
  if t then local _ = t .. ""; return tonumber(t) end
  return nil
end
local function OverrideOf(info, spellID)
  if info.overrideSpellID ~= spellID and info.overrideSpellID > 0 then return info.overrideSpellID end
  return nil
end

local function ScanViewerFrame(itemFrame)
  local info = itemFrame.cooldownInfo
  if info and info.spellID then
    local spellID = info.spellID
    -- CD state : Cooldown:IsShown() = true → en CD
    -- isOnGCD filtre les frames GCD (booléen natif CDM, lisible en tainté).
    local onCD = false
    local cdStart, cdDuration = nil, nil
    local isGCDFrame = itemFrame.isOnGCD == true
    if not isGCDFrame and itemFrame.Cooldown then
      local okS, shown = pcall(itemFrame.Cooldown.IsShown, itemFrame.Cooldown)
      if okS and shown then onCD = true end
      -- Temps exacts du swipe via GetCooldownTimes (ms → s)
      local okT, s, d = pcall(itemFrame.Cooldown.GetCooldownTimes, itemFrame.Cooldown)
      -- s/d peuvent etre secrets : ne jamais les comparer sans garde
      if okT and s and d and not (issecretvalue and (issecretvalue(s) or issecretvalue(d))) and d > 500 then
        cdStart   = s / 1000
        cdDuration = d / 1000
      end
    end

    -- Charges : lire le FontString (toujours clean, nil si non-charge)
    local charges = nil
    if itemFrame.ChargeCount and itemFrame.ChargeCount.Current then
      local okC, txt = pcall(ReadChargeText, itemFrame.ChargeCount.Current)
      if okC then charges = txt end
    end

    -- Préférer la durée la plus longue si deux frames existent pour le même sort (GCD vs vrai CD)
    local _prev = _cdViewerState[spellID]
    local _useNew = not _prev
                 or (cdDuration and (not _prev.cdDuration or cdDuration > _prev.cdDuration))
    if _useNew then
      local e = PooledTable()
      e.onCD, e.charges, e.cdStart, e.cdDuration = onCD, charges, cdStart, cdDuration
      _cvUsed[#_cvUsed + 1] = e
      _cdViewerState[spellID] = e
      -- Apprendre spellCDBase depuis le CDViewer (couvre les sorts sans GetSpellBaseCooldown en TWW)
      if cdDuration and cdDuration > 1.5 and not spellCDBase[spellID] then
        spellCDBase[spellID] = cdDuration
      end
    end
    _cdViewerAvail = true

    -- Indexer aussi sous l'overrideSpellID du cooldownInfo (si différent)
    if info.overrideSpellID then
      local okOv, ovID = pcall(OverrideOf, info, spellID)
      if okOv and ovID then
        _cdViewerState[ovID] = _cdViewerState[spellID]
      end
    end

    -- Indexer aussi sous l'override LIVE (GetOverrideSpell reste lisible en combat, simple lookup)
    if C_Spell and C_Spell.GetOverrideSpell then
      local okOv2, ovID2 = pcall(C_Spell.GetOverrideSpell, spellID)
      if okOv2 and ovID2 and ovID2 ~= spellID and ovID2 > 0 then
        _cdViewerState[ovID2] = _cdViewerState[spellID]
      end
    end

    -- Indexer aussi sous le spellID DE BASE, pour retrouver l'entrée quand slot.spellIDs contient le sort de base
    local baseOfCD = overrideToBase[spellID]
    if baseOfCD and baseOfCD ~= spellID then
      _cdViewerState[baseOfCD] = _cdViewerState[spellID]
    end
  end
end

-- Scan du CooldownViewer Blizzard (seule source fiable de l'état CD en combat en TWW), appelé à chaque tick de PollSlots.
-- Si indisponible, _cdViewerAvail reste false et UpdateSlotExtras tombe sur le fallback event-driven.
local function IsLongerThanGCD(d) return d > 1.5 end   -- pcall sans closure par appel
local function ScanViewers()
  for _, viewerName in ipairs(CD_VIEWERS) do
    local viewer = _G[viewerName]
    if viewer and viewer.itemFramePool then
      for itemFrame in viewer.itemFramePool:EnumerateActive() do
        ScanViewerFrame(itemFrame)
      end
    end
  end
end

local function ScanCooldownViewer()
  wipe(_cdViewerState)
  for i = #_cvUsed, 1, -1 do
    _scanPool[#_scanPool + 1] = _cvUsed[i]
    _cvUsed[i] = nil
  end
  _cdViewerAvail = false
  -- Sorts à charges : durée > 1.5s = vrai CD, sinon GCD seul. Stocké dans _chargeIsOnRealCD (utilisé par UpdateSlotExtras).
  wipe(_chargeRechargeData)
  if C_Spell and C_Spell.GetSpellCooldown then
    for chSid in pairs(chargeCache) do
      local okCD, cdInfo = pcall(C_Spell.GetSpellCooldown, chSid)
      if okCD and cdInfo and cdInfo.duration then
        local okCmp, isLong = false, nil
        if not (issecretvalue and issecretvalue(cdInfo.duration)) then
          okCmp, isLong = pcall(IsLongerThanGCD, cdInfo.duration)
        end
        _chargeIsOnRealCD[chSid] = (okCmp and isLong) or nil
      else
        _chargeIsOnRealCD[chSid] = nil
      end

      -- Charges restantes, lues ICI et pas ailleurs : c'est le seul endroit isole ou
      -- GetSpellCharges est exploitable en combat (la meme lecture depuis PollSlots revient
      -- taintee). Sans ca, la desaturation "0 charge" n'avait que le FontString ChargeCount
      -- et l'estimation predictive, qui ne disent rien de fiable une fois a zero.
      _chargeCountCache[chSid] = nil
      if C_Spell.GetSpellCharges then
        local okCh, chInfo = pcall(C_Spell.GetSpellCharges, chSid)
        if okCh and chInfo and chInfo.currentCharges ~= nil then
          -- CleanInt d'abord (valide contre des litteraux), tostring en repli. En combat la
          -- valeur est secrete et les deux echouent : la desaturation "0 charge" s'appuie alors
          -- sur le cooldown du sort (swipeIsRealCD), pas sur un compteur.
          local cur = CleanInt(chInfo.currentCharges)
          if cur == nil then cur = tonumber(tostring(chInfo.currentCharges)) end
          _chargeCountCache[chSid] = cur
        end
      end
    end
  end
  if ns._cdViewerDisabled then return end
  -- Les DEUX viewers : les sorts de rotation vivent dans Essential, les utilitaires dans
  -- Utility. N'en scanner qu'un laissait l'autre moitie sans etat de CD -- symptome : la
  -- desaturation marchait sur les utilitaires et jamais sur la rotation.
  local ok = pcall(ScanViewers)

  -- Debug : loguer l'état CDViewer quand il change (on ne spam pas, seulement sur delta)
  if debugMode then
    local snap = {}
    for id, cv in pairs(_cdViewerState) do
      table.insert(snap, tostring(id) .. (cv.onCD and "Y" or "N")
        .. (cv.charges ~= nil and ("c" .. tostring(cv.charges)) or "")
        .. (cv.cdStart and ("@" .. string.format("%.0f", cv.cdStart)) or ""))
    end
    table.sort(snap)
    local s = table.concat(snap, "|")
    if s ~= _cvDbgSnap then
      _cvDbgSnap = s
      if #snap > 0 then
        local detail = {}
        for id, cv in pairs(_cdViewerState) do
          local n = (GetSpellName(id) or tostring(id)) .. "(" .. id .. ")"
          local rem = (cv.cdStart and cv.cdDuration)
            and string.format(" rem=%.1fs", cv.cdStart + cv.cdDuration - GetTime())
            or ""
          table.insert(detail, n .. ":onCD=" .. tostring(cv.onCD)
            .. " chg=" .. (cv.charges ~= nil and tostring(cv.charges) or "nil") .. rem)
        end
        Debug("CDViewer: " .. table.concat(detail, " | "))
      else
        Debug("CDViewer: (vide)")
      end
    end
  end

  -- GetSpellCharges retourne des secret numbers en combat : tracking basé sur SPELLCAST_SUCCEEDED + ScheduleChargeRecharge, corrigé OOC.
end

-- Cache des sorts appris (hors combat, IsPlayerSpell peut retourner un secret boolean en combat).
-- Rebuild : login/reload, sortie de combat, changement de spé.
local function RebuildLearnedCache()
  if InCombatLockdown() then
    Debug("RebuildLearnedCache SKIPPED (InCombat)")
    return
  end
  wipe(learnedSpells)
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot and slot.spellIDs then
      for _, sid in ipairs(slot._allIDs or slot.spellIDs) do
        -- Test direct
        local ok, known = pcall(IsPlayerSpell, sid)
        if ok and known then
          learnedSpells[sid] = true
        end
        -- Fallback : IsSpellKnownOrOverridesKnown (couvre les IDs talent-upgrade
        -- que IsPlayerSpell ne reconnaît pas, ex: 382266 Souffle de feu)
        if not learnedSpells[sid] and IsSpellKnownOrOverridesKnown then
          local ok2, known2 = pcall(IsSpellKnownOrOverridesKnown, sid)
          if ok2 and known2 then
            learnedSpells[sid] = true
          end
        end
        -- Test sur l'override eventuel (talent qui remplace un sort de base)
        if C_Spell and C_Spell.GetOverrideSpell then
          local ok2, ov = pcall(C_Spell.GetOverrideSpell, sid)
          if ok2 and ov and ov ~= sid and ov > 0 then
            local ok3, known2 = pcall(IsPlayerSpell, ov)
            if ok3 and known2 then
              learnedSpells[sid] = true   -- le sort de base est consideré appris via son override
              learnedSpells[ov]  = true
            end
          end
        end
        -- Sort configure = override d'un sort de base (ex: Execute 281000 / base 163201) : si l'override
        -- n'est pas actif (talent absent du loadout), le sort de base reste lancable et s'affiche a sa place
        if not learnedSpells[sid] and FindBaseSpellByID then
          local ok2, base = pcall(FindBaseSpellByID, sid)
          if ok2 and base and base ~= sid and base > 0 then
            local ok3, known3 = pcall(IsPlayerSpell, base)
            if ok3 and known3 then learnedSpells[sid] = true end
          end
        end
      end
    end
  end
  learnedBuilt = true
  Debug("Learned cache rebuilt (" .. (next(learnedSpells) and "OK" or "empty") .. ")")
end

-- Suit uniquement le highlight de l'Assistant de rotation Blizzard (pas les procs de sort, autre widget)
local _ignoreAssisted = false -- option "ignorer l'Assistant de rotation", relue a chaque passe de scan

local function ButtonHasGlow(button)
  if not button or _ignoreAssisted then return false end
  if button.AssistedCombatHighlightFrame then
    local ok, shown = pcall(button.AssistedCombatHighlightFrame.IsShown, button.AssistedCombatHighlightFrame)
    if ok and shown then return true end
  end
  return false
end

-- API Blizzard directe pour le sort suggere par l'Assistant, independante de l'addon de barres (ABE/ElvUI/Bartender/etc.)
local C_AC_GetNextCastSpell = C_AssistedCombat and C_AssistedCombat.GetNextCastSpell

local function GetAssistedCombatHighlightSpell()
  if not C_AC_GetNextCastSpell or _ignoreAssisted then return nil end
  local ok, sid = pcall(C_AC_GetNextCastSpell)
  if not ok or not sid or sid == 0 then return nil end
  -- Une valeur retournee depuis une pile taintee peut etre secrete
  if type(issecretvalue) == "function" then
    local okSec, isSec = pcall(issecretvalue, sid)
    if okSec and isSec then return nil end
  end
  return sid
end

-- Table réutilisable pour éviter une allocation par tick
local _glowedSpells = {}

-- Lit le spellID LIVE d'un bouton (safe en combat via pcall) : couvre les changements de forme Druide (action bar paging).
local function GetLiveButtonSpellID(button)
  if not button then return nil end
  -- 1) Via GetSpellID method (TWW buttons) — API propre, préférée
  if button.GetSpellID then
    local ok, sid = pcall(button.GetSpellID, button)
    if ok and sid and type(sid) == "number" and sid > 0 then return sid end
  end
  -- 2) Via action slot + GetActionInfo (fallback)
  if button.action and type(button.action) == "number" then
    local ok, aType, id = pcall(GetActionInfo, button.action)
    if ok and aType == "spell" and id and id > 0 then return id end
  end
  return nil
end

-- Ajoute un spellID glowé + ses overrides/base dans la table glowed.
local function AddGlowedSpell(glowed, sid, bName)
  glowed[sid] = true
  if debugMode then Debug("  glow: " .. bName .. " spellID=" .. sid .. " (" .. (GetSpellName(sid) or "?") .. ")") end
  -- Ajouter aussi l'override courant (ex: Flame Shock -> Voltaic Blaze)
  if C_Spell and C_Spell.GetOverrideSpell then
    local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
    if ok and ov and ov ~= sid and ov > 0 then
      glowed[ov] = true
      if debugMode then Debug("    override: " .. ov .. " (" .. (GetSpellName(ov) or "?") .. ")") end
    end
  end
  -- Ajouter le base spell (lien inverse override→base, ex: 444995→1221348)
  if FindBaseSpellByID then
    local ok, base = pcall(FindBaseSpellByID, sid)
    if ok and base and base ~= sid and base > 0 then
      glowed[base] = true
      if debugMode then Debug("    base: " .. base .. " (" .. (GetSpellName(base) or "?") .. ")") end
    end
  end
end

-- Surbrillance (Procs) : option activee, et spe Soigneur / Tank si "seulement Heal/Tank". Le sort est
-- ensuite teste par slot via l'API d'alerte d'activation de Blizzard (celle des barres d'action), qui
-- retombe a faux des que le proc finit : aucune etat a nous a tenir a jour.
local function ProcGlowAllowed()
  local pbCfg = ns.GetCfg("priorityBar")
  if not (pbCfg and pbCfg.procGlowEnabled) then return false end
  if pbCfg.procGlowRoleOnly then
    local okR, role = pcall(function() return ns.GetSpecializationRole and ns.GetSpecializationRole(ns.GetSpecialization()) end)
    if not (okR and (role == "HEALER" or role == "TANK")) then return false end
  end
  return true
end

local function SpellIsOverlayed(sid)
  local fn = (C_SpellActivationOverlay and C_SpellActivationOverlay.IsSpellOverlayed) or IsSpellOverlayed
  if not (fn and sid) then return false end
  local ok, res = pcall(fn, sid)
  if not ok or res == nil then return false end
  if issecretvalue and issecretvalue(res) then return false end
  return res and true or false
end

local _scannedButtons = {}
local function CollectGlowedSpells()
  local glowed = _glowedSpells
  local pbCfg = ns.GetCfg("priorityBar")
  _ignoreAssisted = pbCfg and pbCfg.ignoreAssistedHighlight and true or false
  wipe(glowed)
  local foundAny = false
  local scannedButtons = wipe(_scannedButtons)   -- reutilisee : une entree par bouton, recreee a chaque passe (~4 Ko)

  -- Passe 0 : sort suggere par l'Assistant via l'API directe, independante de tout bouton d'action
  local assistedSid = GetAssistedCombatHighlightSpell()
  if assistedSid then
    foundAny = true
    AddGlowedSpell(glowed, assistedSid, "assisted-combat-direct")
  end

  -- Passe 1 : boutons du cache (ou snapshot Dragonriding), spellID live pour couvrir les changements de forme Druide
  local sourceData = (_hasDrakeSnapshot and next(_preDrakeButtonData) ~= nil) and _preDrakeButtonData or cachedButtonData
  for bName, data in pairs(sourceData) do
    scannedButtons[bName] = true
    local button = data.button
    if button and ButtonHasGlow(button) then
      foundAny = true
      -- Préférer le spellID live (couvre les changements de forme en combat)
      local liveID = GetLiveButtonSpellID(button)
      local sid = liveID or data.spellID
      AddGlowedSpell(glowed, sid, bName)
      -- Si le live diffère du cache, ajouter aussi le cache (ceinture+bretelles)
      if liveID and liveID ~= data.spellID then
        glowed[data.spellID] = true
      end
    end
  end

  -- Passe 2 : scanner tous les boutons non encore vérifiés (slots remplis après un changement de forme en combat)
  for _, prefix in ipairs(BUTTON_PREFIXES) do
    for i = 1, 12 do
      local bName = prefix .. i
      if not scannedButtons[bName] then
        local button = _G[bName]
        if button and ButtonHasGlow(button) then
          local sid = GetLiveButtonSpellID(button)
          if sid then
            foundAny = true
            AddGlowedSpell(glowed, sid, bName .. " (uncached)")
          end
        end
      end
    end
  end

  if not foundAny and debugMode then   -- chaine de debug construite seulement en mode debug
    local cacheSize = 0; for _ in pairs(sourceData) do cacheSize = cacheSize + 1 end
    Debug("CollectGlowedSpells: aucun glow (source=" .. (_hasDrakeSnapshot and "snapshot" or "cache") .. " " .. cacheSize .. " entrees, full scan done)")
  end
  return glowed
end

-- Creation des conteneurs (gauche et droite)
local function CreateContainer(name)
  local cfg = ns.GetCfg("priorityBar") or {}
  local size = cfg.iconSize or 34
  local spacing = cfg.iconSpacing or 6
  local container = CreateFrame("Frame", name, UIParent)
  container:SetSize(size * 2 + spacing, size)
  container:SetFrameStrata("MEDIUM")
  container:SetFrameLevel(55)
  container:SetMovable(true)
  -- Position geree par le profil seul : jamais par le cache de disposition du client (layout-local.txt), qui
  -- replace a sa facon un cadre nomme deplace par StartMoving
  if container.SetDontSavePosition then pcall(container.SetDontSavePosition, container, true) end
  container:EnableMouse(false)
  container:SetClampedToScreen(true)
  container:Show()       -- toujours visible pour WoW, jamais de Show/Hide en lockdown
  container:SetAlpha(0)  -- visuellement caché au départ : géré par alpha uniquement
  return container
end

-- Tooltip des slots : mêmes règles ALT/combat que les icônes d'auras (ns.ShouldShowSpellTooltip), refresh immédiat sur ALT/combat.
local hoveredPBFrame
local function RefreshPBTooltip()
  if not hoveredPBFrame or GameTooltip:IsForbidden() then return end
  if not ns.ShouldShowSpellTooltip() then
    GameTooltip:Hide()
    return
  end
  if hoveredPBFrame.currentSpellID then
    GameTooltip:SetOwner(hoveredPBFrame, "ANCHOR_BOTTOM", 0, -4)
    if ns.TooltipKind then ns.TooltipKind(hoveredPBFrame, "hud") end   -- type d'infobulle (Modules/Tooltips.lua)
    GameTooltip:SetSpellByID(hoveredPBFrame.currentSpellID)
    local alt = hoveredPBFrame._altNames
    if alt then
      if alt[2] then GameTooltip:AddLine(string.format(L["PB_TT_RIGHT_CLICK"], alt[2]), 0.7, 0.9, 1) end
      if alt[3] then GameTooltip:AddLine(string.format(L["PB_TT_MIDDLE_CLICK"], alt[3]), 0.7, 0.9, 1) end
    end
    GameTooltip:Show()
  end
end

local _pbTooltipWatcher = CreateFrame("Frame")
_pbTooltipWatcher:RegisterEvent("MODIFIER_STATE_CHANGED")
_pbTooltipWatcher:RegisterEvent("PLAYER_REGEN_DISABLED")
_pbTooltipWatcher:RegisterEvent("PLAYER_REGEN_ENABLED")
_pbTooltipWatcher:SetScript("OnEvent", RefreshPBTooltip)

-- Creation d'un slot. preview = copie non securisee, sans nom global ni scripts de jeu, pour l'apercu du GUI
-- (UI/PriorityBarPage.lua) : meme rendu que la vraie barre, puisque c'est le meme code.
local function CreateSlotFrame(index, parent, preview)
  local cfg = ns.GetCfg("priorityBar") or {}
  local size = cfg.iconSize or 34

  -- SecureActionButton : cliquable pour caster le sort
  local frame = CreateFrame("Button", (not preview) and ("AishCorePriorityBarSlot" .. index) or nil, parent,
    (not preview) and "SecureActionButtonTemplate" or nil)
  frame:SetSize(size, size)
  if not preview then
    frame:SetFrameStrata("MEDIUM")
    frame:SetFrameLevel(60)
    frame:RegisterForClicks("AnyDown", "AnyUp")
  end

  -- Conteneur interne (icone/cooldown/glows/charges) : c'est ce frame qu'on anime, la bordure reste sur le button frame
  local inner = CreateFrame("Frame", (not preview) and ("AishCorePBInner" .. index) or nil, frame)
  inner:SetAllPoints()
  inner:SetFrameLevel(frame:GetFrameLevel() + 1)
  frame.innerFrame = inner

  -- Texture de fond : affiche l'ancienne icone pendant le slide-in, ancree au slot frame pour rester fixe
  frame.iconBg = frame:CreateTexture(nil, "ARTWORK", nil, -1)
  frame.iconBg:SetAllPoints()
  frame.iconBg:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  frame.iconBg:Hide()

  -- Icone du sort (plein cadre dans inner)
  frame.icon = inner:CreateTexture(nil, "ARTWORK")
  frame.icon:SetAllPoints()
  frame.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

  -- Frame dummy pour l'animation slide-in (OnUpdate pur Lua, zero taint)
  frame.slideAnimFrame = CreateFrame("Frame", nil, frame)

  -- Cooldown swipe – parente a inner pour suivre le slide
  frame.cooldown = CreateFrame("Cooldown", (not preview) and ("AishCorePBCD" .. index) or nil, inner, "CooldownFrameTemplate")
  frame.cooldown:SetAllPoints()
  frame.cooldown:SetDrawSwipe(true)
  frame.cooldown:SetDrawEdge(false)
  frame.cooldown:SetSwipeColor(0, 0, 0, 0.8)
  frame.cooldown:SetHideCountdownNumbers(false)
  frame.cooldown:SetFrameLevel(frame:GetFrameLevel() + 2)

  -- Callback fin de cooldown swipe : mécanisme principal pour savoir qu'un sort n'est plus en CD (secret numbers bloquent la lecture directe en combat)
  if not preview then frame.cooldown:SetScript("OnCooldownDone", function()
    frame._onCooldown = false
    frame._swipeSpellName = nil  -- swipe terminé → libérer pour restart
    -- Nettoyer _realCDEndTimes seulement si le CD est vraiment fini (préserve l'end-time si le swipe s'est arrêté prématurément)
    if frame.currentSpellID then
      local endTime = _realCDEndTimes[frame.currentSpellID]
      if not endTime or endTime <= GetTime() + 0.3 then
        _realCDEndTimes[frame.currentSpellID] = nil
        local base = overrideToBase[frame.currentSpellID] or frame.currentSpellID
        local baseEnd = _realCDEndTimes[base]
        if not baseEnd or baseEnd <= GetTime() + 0.3 then
          _realCDEndTimes[base] = nil
        end
      end
    end
  end) end

  -- Bordure (4 textures + ombre optionnelle)
  frame.borderLines = {}
  for _, side in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
    frame.borderLines[side] = frame:CreateTexture(nil, "OVERLAY", nil, 0)
  end

  local function ApplyBorder()
    local c = ns.GetCfg("priorityBar") or {}
    local show = c.showBorder ~= false
    local style = c.borderStyle or "solid"
    local t = c.borderSize or 2
    local bc = c.borderColor or { 0.15, 0.15, 0.15, 0.9 }
    local lines = frame.borderLines

    if not show then
      for _, line in pairs(lines) do line:Hide() end
      if frame.borderShadow then
        for _, s in pairs(frame.borderShadow) do s:Hide() end
      end
      return
    end

    local blend = (style == "glow") and "ADD" or "BLEND"

    lines.TOP:ClearAllPoints(); lines.TOP:SetHeight(t)
    lines.TOP:SetPoint("TOPLEFT", frame, "TOPLEFT", -t, t)
    lines.TOP:SetPoint("TOPRIGHT", frame, "TOPRIGHT", t, t)
    lines.TOP:SetColorTexture(bc[1], bc[2], bc[3], bc[4])
    lines.TOP:SetBlendMode(blend)

    lines.BOTTOM:ClearAllPoints(); lines.BOTTOM:SetHeight(t)
    lines.BOTTOM:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -t, -t)
    lines.BOTTOM:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", t, -t)
    lines.BOTTOM:SetColorTexture(bc[1], bc[2], bc[3], bc[4])
    lines.BOTTOM:SetBlendMode(blend)

    lines.LEFT:ClearAllPoints(); lines.LEFT:SetWidth(t)
    lines.LEFT:SetPoint("TOPLEFT", frame, "TOPLEFT", -t, t)
    lines.LEFT:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -t, -t)
    lines.LEFT:SetColorTexture(bc[1], bc[2], bc[3], bc[4])
    lines.LEFT:SetBlendMode(blend)

    lines.RIGHT:ClearAllPoints(); lines.RIGHT:SetWidth(t)
    lines.RIGHT:SetPoint("TOPRIGHT", frame, "TOPRIGHT", t, t)
    lines.RIGHT:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", t, -t)
    lines.RIGHT:SetColorTexture(bc[1], bc[2], bc[3], bc[4])
    lines.RIGHT:SetBlendMode(blend)

    -- Shadow style : anneau exterieur sombre
    if style == "shadow" then
      if not frame.borderShadow then
        frame.borderShadow = {}
        for _, s in ipairs({"TOP","BOTTOM","LEFT","RIGHT"}) do
          frame.borderShadow[s] = frame:CreateTexture(nil, "OVERLAY", nil, -1)
        end
      end
      local so = frame.borderShadow
      local st = t + 1
      so.TOP:ClearAllPoints(); so.TOP:SetHeight(1)
      so.TOP:SetPoint("TOPLEFT", frame, "TOPLEFT", -st, st)
      so.TOP:SetPoint("TOPRIGHT", frame, "TOPRIGHT", st, st)
      so.TOP:SetColorTexture(0, 0, 0, 0.7); so.TOP:Show()
      so.BOTTOM:ClearAllPoints(); so.BOTTOM:SetHeight(1)
      so.BOTTOM:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -st, -st)
      so.BOTTOM:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", st, -st)
      so.BOTTOM:SetColorTexture(0, 0, 0, 0.7); so.BOTTOM:Show()
      so.LEFT:ClearAllPoints(); so.LEFT:SetWidth(1)
      so.LEFT:SetPoint("TOPLEFT", frame, "TOPLEFT", -st, st)
      so.LEFT:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", -st, -st)
      so.LEFT:SetColorTexture(0, 0, 0, 0.7); so.LEFT:Show()
      so.RIGHT:ClearAllPoints(); so.RIGHT:SetWidth(1)
      so.RIGHT:SetPoint("TOPRIGHT", frame, "TOPRIGHT", st, st)
      so.RIGHT:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", st, -st)
      so.RIGHT:SetColorTexture(0, 0, 0, 0.7); so.RIGHT:Show()
    elseif frame.borderShadow then
      for _, s in pairs(frame.borderShadow) do s:Hide() end
    end

    for _, line in pairs(lines) do line:Show() end
  end
  ApplyBorder()
  frame.ApplyBorder = ApplyBorder

  -- Glow system (pulse fallback + flipbook)

  -- Container frame for the glow overlays (above icon, below cooldown)
  local glowContainer = CreateFrame("Frame", nil, inner)
  glowContainer:SetAllPoints(inner)
  glowContainer:SetFrameLevel(inner:GetFrameLevel() + 1)
  frame.glowContainer = glowContainer  -- expose pour réappliquer le level après SetParent

  -- Pulse glow texture (legacy alpha-bounce, used only for type #1 "Pulse")
  frame.glow = glowContainer:CreateTexture(nil, "OVERLAY", nil, 1)
  frame.glow:SetBlendMode("ADD")
  frame.glow:SetAlpha(0)
  frame.glow:Hide()

  frame.glowAG = frame.glow:CreateAnimationGroup()
  frame.glowAG:SetLooping("BOUNCE")
  frame.glowPulse = frame.glowAG:CreateAnimation("Alpha")
  frame.glowPulse:SetSmoothing("IN_OUT")

  -- Flipbook loop glow: texture + AnimationGroup owned by the texture
  frame.loopFlipTex = glowContainer:CreateTexture(nil, "OVERLAY", nil, 2)
  frame.loopFlipTex:SetAlpha(0)
  frame.loopFlipTex:Hide()

  frame.loopFlipAG = frame.loopFlipTex:CreateAnimationGroup()
  frame.loopFlipAG:SetLooping("REPEAT")
  frame.loopFlipAnim = frame.loopFlipAG:CreateAnimation("FlipBook")
  frame.loopFlipAnim:SetOrder(1)

  -- Flipbook proc start: texture + AnimationGroup (one-shot)
  frame.procStartTex = glowContainer:CreateTexture(nil, "OVERLAY", nil, 3)
  frame.procStartTex:SetAlpha(0)
  frame.procStartTex:Hide()

  frame.procStartAG = frame.procStartTex:CreateAnimationGroup()
  frame.procStartAG:SetLooping("NONE")
  frame.procStartFlip = frame.procStartAG:CreateAnimation("FlipBook")
  frame.procStartFlip:SetOrder(1)

  -- Applique la config du glow (type, couleur, taille)
  -- mode "rot" : surbrillance Rotation (Assistant) ; "proc" : surbrillance Procs (reglages procGlow*)
  local function ApplyGlowConfig(mode)
    mode = mode or frame._glowMode or "rot"
    frame._glowMode = mode
    local isProc = (mode == "proc")
    local c = ns.GetCfg("priorityBar") or {}

    -- Resolve glow color
    local glowColor
    if (isProc and c.procGlowUseSpecColor) or (not isProc and c.useSpecGlowColor) then
      local Clr = ns.Modules and ns.Modules.Colors
      if Clr and Clr.Get then glowColor = Clr.Get("glow") end
    end
    glowColor = glowColor or (isProc and c.procGlowColor or c.glowColor) or { 1, 0.85, 0, 0.8 }
    local glowSize = (isProc and c.procGlowSize or c.glowSize) or 4
    local loopIdx = (isProc and c.procGlowLoopIndex or c.loopGlowIndex) or 1
    local gt = LOOP_GLOW_TYPES[loopIdx] or LOOP_GLOW_TYPES[1]

    -- === Pulse (type #1) vs Flipbook ===
    if gt.useAlphaPulse then
      -- Legacy pulse mode
      frame.loopFlipAG:Stop(); frame.loopFlipTex:SetAlpha(0); frame.loopFlipTex:Hide()
      frame._useFlipbook = false

      if gt.atlas then
        frame.glow:SetTexture(nil); frame.glow:SetAtlas(gt.atlas); frame.glow:SetTexCoord(0,1,0,1)
      else
        frame.glow:SetTexture(gt.texture)
        if gt.texCoord then frame.glow:SetTexCoord(unpack(gt.texCoord))
        else frame.glow:SetTexCoord(0,1,0,1) end
      end
      frame.glow:SetBlendMode(gt.blendMode or "ADD")
      -- Le pulse est une animation d'alpha : l'opacite de la couleur doit la mettre a l'echelle (l'alpha du
      -- vertex seul ne suffit pas a le faire), sinon le reglage d'opacite n'a aucun effet sur ce type.
      local pa = glowColor[4] or 1
      frame._pulseFrom, frame._pulseTo = gt.fromAlpha or 0.4, gt.toAlpha or 0.8
      frame.glow:SetVertexColor(glowColor[1], glowColor[2], glowColor[3], 1)
      frame.glow:ClearAllPoints()
      frame.glow:SetPoint("TOPLEFT", inner, "TOPLEFT", -glowSize, glowSize)
      frame.glow:SetPoint("BOTTOMRIGHT", inner, "BOTTOMRIGHT", glowSize, -glowSize)
      frame.glowPulse:SetFromAlpha(frame._pulseFrom * pa)
      frame.glowPulse:SetToAlpha(frame._pulseTo * pa)
      frame.glowPulse:SetDuration(gt.duration or 0.8)
    else
      -- Flipbook mode
      frame.glowAG:Stop(); frame.glow:SetAlpha(0); frame.glow:Hide()
      frame._useFlipbook = true

      if gt.atlas then
        frame.loopFlipTex:SetTexture(nil); frame.loopFlipTex:SetAtlas(gt.atlas)
      elseif gt.texture then
        frame.loopFlipTex:SetTexture(gt.texture)
      end
      local sc = gt.scale or 1
      local baseSize = (c.iconSize or 34)
      local texSize = baseSize * sc + glowSize * 2
      frame.loopFlipTex:ClearAllPoints()
      frame.loopFlipTex:SetSize(texSize, texSize)
      frame.loopFlipTex:SetPoint("CENTER", inner, "CENTER", gt.offX or 0, gt.offY or 0)
      frame.loopFlipTex:SetVertexColor(glowColor[1], glowColor[2], glowColor[3], glowColor[4] or 1)
      frame.loopFlipTex:SetBlendMode("ADD")
      frame.loopFlipAnim:SetFlipBookRows(gt.rows or 6)
      frame.loopFlipAnim:SetFlipBookColumns(gt.columns or 5)
      frame.loopFlipAnim:SetFlipBookFrames(gt.frames or 30)
      frame.loopFlipAnim:SetDuration(gt.duration or 1.0)
      frame.loopFlipAnim:SetFlipBookFrameWidth(gt.frameW or 0)
      frame.loopFlipAnim:SetFlipBookFrameHeight(gt.frameH or 0)
    end

    -- === Proc start ===
    local psIdx = (isProc and c.procGlowStartIndex or c.procStartIndex) or 1
    local ps = PROC_START_TYPES[psIdx]
    frame._procStartEnabled = (ps and psIdx > 1) or false
    if frame._procStartEnabled then
      if ps.atlas then
        frame.procStartTex:SetTexture(nil); frame.procStartTex:SetAtlas(ps.atlas)
      elseif ps.texture then
        frame.procStartTex:SetTexture(ps.texture)
      end
      local psc = ps.scale or 1
      local psScale = psc * ((c.iconSize or 34) / 42)
      frame.procStartTex:ClearAllPoints()
      frame.procStartTex:SetSize(150, 150)
      frame.procStartTex:SetScale(psScale)
      frame.procStartTex:SetPoint("CENTER", inner, "CENTER", 0, 0)
      frame.procStartTex:SetVertexColor(glowColor[1], glowColor[2], glowColor[3], glowColor[4] or 1)
      frame.procStartTex:SetBlendMode("ADD")
      frame.procStartFlip:SetFlipBookRows(ps.rows or 6)
      frame.procStartFlip:SetFlipBookColumns(ps.columns or 5)
      frame.procStartFlip:SetFlipBookFrames(ps.frames or 30)
      frame.procStartFlip:SetDuration(ps.duration or 0.7)
      frame.procStartFlip:SetFlipBookFrameWidth(ps.frameW or 0)
      frame.procStartFlip:SetFlipBookFrameHeight(ps.frameH or 0)
    end
  end
  ApplyGlowConfig()
  frame.ApplyGlowConfig = ApplyGlowConfig

  -- Overlay au-dessus du cooldown swipe (pour charges)
  local cdOverlay = CreateFrame("Frame", nil, inner)
  cdOverlay:SetAllPoints(inner)
  cdOverlay:SetFrameLevel(inner:GetFrameLevel() + 5)
  frame._cdOverlay = cdOverlay  -- expose pour debug /pbzdbg

  -- Compteur de charges (au-dessus du cooldown swipe)
  frame.chargeText = cdOverlay:CreateFontString(nil, "OVERLAY")
  local chargePos  = cfg.chargePosition or "BOTTOMRIGHT"
  local cx = cfg.chargeOffsetX or 0
  local cy = cfg.chargeOffsetY or 0
  frame.chargeText:SetPoint(chargePos, inner, chargePos, cx, cy)
  SetFontSafe(frame.chargeText, cfg.chargeFont, cfg.chargeFontSize or 12, "OUTLINE")
  local cc = cfg.chargeColor or { 1, 1, 1, 1 }
  frame.chargeText:SetTextColor(cc[1], cc[2], cc[3], cc[4] or 1)
  frame.chargeText:Hide()

  -- Raccourci clavier du sort affiche : meme calque que les charges, ancre sur inner
  -- pour pouvoir deborder de l'icone (position "TOP" avec decalage positif).
  frame.keybindText = cdOverlay:CreateFontString(nil, "OVERLAY")
  ns.ApplyKeybindFontString(frame.keybindText, inner, cfg)
  frame.keybindText:Hide()

  frame.slotIndex = index
  frame.spellIDs = {}
  if preview then return frame end

  -- Tooltip
  frame:EnableMouse(true)
  -- Barre cachee par alpha 0 : souris coupee, sinon le slot invisible bloque le clic droit de la camera
  if ns.MouseFollowsVisibility then ns.MouseFollowsVisibility(frame) end
  -- Glisser-deposer (cf. PBEdit) : recoit aussi un sort pris dans le grimoire
  frame:RegisterForDrag("LeftButton")
  frame:SetScript("OnReceiveDrag", function(self) PBEdit.OnReceive(self) end)
  frame:SetScript("OnEnter", function(self)
    hoveredPBFrame = self
    RefreshPBTooltip()
  end)
  frame:SetScript("OnLeave", function(self)
    if hoveredPBFrame == self then hoveredPBFrame = nil end
    if not GameTooltip:IsForbidden() then GameTooltip:Hide() end
  end)

  -- State
  frame.slotIndex = index
  frame.currentSpellID = nil
  frame._isHighlighted = false
  frame._onCooldown = false
  frame.spellIDs = {}

  frame:SetAlpha(1)
  frame:Show()

  return frame
end

-- Glow ON / OFF
local function StartSlotGlow(slot, mode)
  mode = mode or "rot"
  -- Ré-appliquer le frame level du glowContainer à chaque activation : corrige la dérive Z-order après PlaySlideIn/SetParent
  if slot.glowContainer and slot.innerFrame then
    slot.glowContainer:SetFrameLevel(slot.innerFrame:GetFrameLevel() + 1)
  end

  if slot.isHighlighted and slot._glowSpellID == slot.currentSpellID and slot._glowActiveMode == mode then return end
  -- Changement de style (Rotation <-> Procs) : on repart d'un glow propre avec l'autre config
  if slot.isHighlighted and slot._glowActiveMode ~= mode then
    slot.isHighlighted = false
    slot._glowSpellID = nil
    if slot.glowAG then slot.glowAG:Stop() end
    if slot.glow then slot.glow:SetAlpha(0); slot.glow:Hide() end
    if slot.loopFlipAG then slot.loopFlipAG:Stop() end
    if slot.loopFlipTex then slot.loopFlipTex:SetAlpha(0); slot.loopFlipTex:Hide() end
    if slot.procStartAG then slot.procStartAG:Stop() end
    if slot.procStartTex then slot.procStartTex:SetAlpha(0); slot.procStartTex:Hide() end
  end
  if slot._glowMode ~= mode and slot.ApplyGlowConfig then slot.ApplyGlowConfig(mode) end
  slot._glowActiveMode = mode
  -- isNewProc = vrai si le slot n'était pas en glow, OU si le sort a changé (slide-in vers un nouveau sort)
  local isNewProc = not slot.isHighlighted or (slot._glowSpellID ~= slot.currentSpellID)
  slot.isHighlighted = true
  slot._glowSpellID  = slot.currentSpellID

  local cfg = ns.GetCfg("priorityBar") or {}
  local gc
  local isProc = (mode == "proc")
  if not isProc and cfg.spellColors and slot.currentSpellID then
    gc = cfg.spellColors[slot.currentSpellID]
  end
  if not gc and ((isProc and cfg.procGlowUseSpecColor) or (not isProc and cfg.useSpecGlowColor)) then
    local Clr = ns.Modules and ns.Modules.Colors
    if Clr and Clr.Get then gc = Clr.Get("glow") end
  end
  gc = gc or (isProc and cfg.procGlowColor or cfg.glowColor) or { 1, 0.85, 0, 0.8 }

  if slot._useFlipbook then
    -- Flipbook loop glow
    slot.loopFlipTex:SetVertexColor(gc[1], gc[2], gc[3], gc[4] or 1)
    slot.loopFlipTex:SetAlpha(1)
    slot.loopFlipTex:Show()
    if not slot.loopFlipAG:IsPlaying() then slot.loopFlipAG:Play() end
  else
    -- Legacy pulse mode
    local pa = gc[4] or 1
    slot.glow:SetVertexColor(gc[1], gc[2], gc[3], 1)
    if slot.glowPulse and slot._pulseFrom then
      slot.glowPulse:SetFromAlpha(slot._pulseFrom * pa)
      slot.glowPulse:SetToAlpha(slot._pulseTo * pa)
    end
    slot.glow:SetAlpha(0.6 * pa)
    slot.glow:Show()
    if not slot.glowAG:IsPlaying() then slot.glowAG:Play() end
  end

  -- Animation de proc (one-shot), independante du halo en boucle. Elle etait imbriquee dans la
  -- branche flipbook ci-dessus : avec le glow "Pulse" -- celui par defaut -- elle n'etait donc
  -- jamais jouee, quel que soit le reglage choisi. Les deux effets n'ont pourtant rien a voir :
  -- l'un est un eclat au declenchement, l'autre un halo qui tourne tant que le proc dure.
  if isNewProc and slot._procStartEnabled then
    slot.procStartTex:SetVertexColor(gc[1], gc[2], gc[3], gc[4] or 1)
    slot.procStartTex:SetAlpha(1)
    slot.procStartTex:Show()
    slot.procStartAG:Stop()
    slot.procStartAG:Play()
  end
  Debug("Slot " .. slot.slotIndex .. " GLOW ON → spellID=" .. tostring(slot.currentSpellID))
end

local function StopSlotGlow(slot)
  if not slot.isHighlighted then return end
  slot.isHighlighted = false
  slot._glowSpellID  = nil
  -- Stop all animation systems
  if slot.glowAG then slot.glowAG:Stop() end
  if slot.glow then slot.glow:SetAlpha(0); slot.glow:Hide() end
  if slot.loopFlipAG then slot.loopFlipAG:Stop() end
  if slot.loopFlipTex then slot.loopFlipTex:SetAlpha(0); slot.loopFlipTex:Hide() end
  if slot.procStartAG then slot.procStartAG:Stop() end
  if slot.procStartTex then slot.procStartTex:SetAlpha(0); slot.procStartTex:Hide() end
  Debug("Slot " .. slot.slotIndex .. " GLOW OFF")
end

-- Apercu du GUI (UI/PriorityBarPage.lua) : slots non securises et glows, meme code que la vraie barre
function PriorityBar.NewPreviewSlot(parent, index)
  return CreateSlotFrame(index or 0, parent, true)
end
PriorityBar.StartSlotGlow = StartSlotGlow
PriorityBar.StopSlotGlow  = StopSlotGlow
PriorityBar.GetSpellIcon  = function(sid) return GetSpellIcon(sid) end

-- Positionnement des slots
-- Ancrage des deux conteneurs : position glissee du profil (leftAnchor/rightAnchor) sinon decalages des sliders.
-- Appele aussi seul (cf. Init) a chaque ecran de chargement et changement de taille / d'echelle d'ecran : un
-- conteneur pouvait rester coince en haut a gauche de l'ecran en entrant en instance, jusqu'au prochain reglage.
function PriorityBar.AnchorContainers()
  local cfg = ns.GetCfg("priorityBar") or {}
  local sideOffset = cfg.sideOffset or 150
  -- En spe tank, la barre de vie du joueur peut etre plus haute (unitBars.useTankHeight) :
  -- verticalOffsetTank surcharge alors le decalage normal (pas de reglage a rejouer a chaque spe).
  local verticalOffset = cfg.verticalOffset or 0
  local UB = ns.Modules and ns.Modules.UnitBars
  if cfg.verticalOffsetTank and UB and UB.IsTankSpec and UB.IsTankSpec() then
    verticalOffset = cfg.verticalOffsetTank
  end
  local function Place(c, side, defPoint, defX)
    if not c then return end
    c:ClearAllPoints()
    local point = cfg[side .. "Anchor"]
    if point then
      c:SetPoint(point, UIParent, point, cfg[side .. "X"] or 0, cfg[side .. "Y"] or 0)
      c._userPlaced = true
    else
      c._userPlaced = false
      c:SetPoint(defPoint, UIParent, "CENTER", defX, verticalOffset)
    end
  end
  Place(leftContainer, "left", "TOPLEFT", -sideOffset)
  Place(rightContainer, "right", "TOPRIGHT", sideOffset)
end

local function LayoutSlots()
  local cfg = ns.GetCfg("priorityBar") or {}
  local size = cfg.iconSize or 34
  local spacing = cfg.iconSpacing or 6

  local layoutDef = GetCurrentLayoutDef()
  local cols = layoutDef.cols
  local rows = layoutDef.rows
  local leftCount  = #layoutDef.leftNames
  local rightCount = #layoutDef.rightNames

  -- Taille des conteneurs selon la grille
  local containerW = cols * size + (cols - 1) * spacing
  local containerH = rows * size + (rows - 1) * spacing
  if leftContainer  then leftContainer:SetSize(containerW, containerH)  end
  if rightContainer then rightContainer:SetSize(containerW, containerH) end

  PriorityBar.AnchorContainers()

  -- Cacher tous les slots puis repositionner les actifs
  for i = 1, MAX_SLOTS do
    if slotFrames[i] then
      slotFrames[i]:ClearAllPoints()
      slotFrames[i]:Hide()
    end
  end

  -- Helper : réappliquer les niveaux de frame après un SetParent
  -- (SetParent peut perturber les niveaux des sous-frames dans WoW)
  local function ReapplyLevels(f)
    local base = f:GetFrameLevel()
    if f.innerFrame    then f.innerFrame:SetFrameLevel(base + 1) end
    if f.glowContainer then f.glowContainer:SetFrameLevel(base + 2) end
    if f.cooldown      then f.cooldown:SetFrameLevel(base + 2) end
  end

  -- Slots gauche : indices 1..leftCount
  for j = 1, leftCount do
    local f = slotFrames[j]
    if f then
      f:SetParent(leftContainer)
      f:SetFrameLevel(60)
      ReapplyLevels(f)
      local row0 = math.floor((j - 1) / cols)
      local col0 = (j - 1) % cols
      f:SetSize(size, size)
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", leftContainer, "TOPLEFT",
                 col0 * (size + spacing), -row0 * (size + spacing))
      -- Visibilité réelle gérée par ConfigureSlots ; on ne montre que si pas explicitement caché
      if not f._hidden then f:Show() end
    end
  end

  -- Slots droite : indices leftCount+1..totalSlots
  for j = 1, rightCount do
    local i = leftCount + j
    local f = slotFrames[i]
    if f then
      f:SetParent(rightContainer)
      f:SetFrameLevel(60)
      ReapplyLevels(f)
      local row0 = math.floor((j - 1) / cols)
      local col0 = (j - 1) % cols
      f:SetSize(size, size)
      f:ClearAllPoints()
      f:SetPoint("TOPLEFT", rightContainer, "TOPLEFT",
                 col0 * (size + spacing), -row0 * (size + spacing))
      if not f._hidden then f:Show() end
    end
  end
end

-- SLOTS VIDES : ICONE PLACEHOLDER (UNIQUEMENT PANNEAU DE REGLAGES OUVERT)
-- Un slot sans sort est masque : une barre a moitie (ou entierement) vide ne montre alors plus sa
-- vraie forme, impossible de la placer ou de la dimensionner. Tant que le panneau de reglages est
-- ouvert, ces slots affichent donc une icone neutre, desaturee et attenuee. Panneau ferme, le slot
-- redevient invisible : rien n'est jamais ecrit dans la configuration, c'est un pur habillage.
local PLACEHOLDER_ICON = 134400  -- INV_Misc_QuestionMark

local function PanelOpen()
  local panel = ns.SettingsPanel
  return ((panel and panel.IsShown and panel:IsShown()) or PBEdit.bookOpen) and true or false
end

-- Nombre de slots reellement utilises par la disposition courante : au-dela, rien a montrer.
local function LayoutSlotCount()
  local def = GetCurrentLayoutDef()
  return def and (#def.leftNames + #def.rightNames) or 0
end

-- Rend son aspect normal a l'icone : le placeholder la desature et l'attenue, et l'alpha n'est
-- repose nulle part ailleurs.
local function ClearPlaceholder(slot)
  if not slot._placeholder then return end
  slot._placeholder = nil
  slot.icon:SetDesaturated(false)
  slot.icon:SetAlpha(1)
end

--- Aspect d'un slot sans sort : placeholder si `withPlaceholder`, sinon masque (comportement normal).
local function ApplyEmptySlot(slot, index, withPlaceholder)
  if withPlaceholder and index <= LayoutSlotCount() then
    slot._placeholder = true
    slot:SetAlpha(1)
    slot.icon:SetTexture(PLACEHOLDER_ICON)
    slot.icon:SetDesaturated(true)
    slot.icon:SetAlpha(0.55)
    slot._hidden = false
    slot:Show()
  else
    ClearPlaceholder(slot)
    slot.icon:SetTexture(nil)
    slot._hidden = true
    slot:Hide()
  end
end

--- Allume / eteint les placeholders de tous les slots vides (ouverture et fermeture du panneau).
function PriorityBar.SetPlaceholders(on)
  if InCombatLockdown() then return end
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    -- Un slot qui a des sorts configures n'est jamais concerne, meme si aucun n'est appris ici :
    -- ce cas-la garde le comportement normal (slot masque).
    if slot and #(slot.spellIDs or {}) == 0 then ApplyEmptySlot(slot, i, on) end
  end
end

-- Cherche si un spellID du slot est highlight : match direct, puis override courant, puis lien inverse override→base
local function FindHighlightedSpell(slot, glowedSpells)
  if not slot or not slot.spellIDs then return nil end
  for _, spellID in ipairs(slot.spellIDs) do
    -- Match direct
    if glowedSpells[spellID] then
      return spellID
    end
    -- Le bouton pourrait montrer l'override du sort configure
    if C_Spell and C_Spell.GetOverrideSpell then
      local ok, overrideID = pcall(C_Spell.GetOverrideSpell, spellID)
      if ok and overrideID and overrideID ~= spellID and overrideID > 0 then
        if glowedSpells[overrideID] then
          return overrideID
        end
      end
    end
    -- Lien inverse : le sort configuré est l'override d'un base spell glowé
    if FindBaseSpellByID then
      local ok, baseID = pcall(FindBaseSpellByID, spellID)
      if ok and baseID and baseID ~= spellID and baseID > 0 then
        if glowedSpells[baseID] then
          return spellID
        end
      end
    end
  end
  -- Recherche inverse : un spell glowé est le base d'un sort configuré (GetOverrideSpell(glowedBase) → sort configuré)
  if C_Spell and C_Spell.GetOverrideSpell then
    for glowedID in pairs(glowedSpells) do
      local ok, ov = pcall(C_Spell.GetOverrideSpell, glowedID)
      if ok and ov and ov ~= glowedID and ov > 0 then
        for _, spellID in ipairs(slot.spellIDs) do
          if ov == spellID then
            return spellID
          end
        end
      end
    end
  end
  return nil
end

-- Animation slide-in : l'icone entre par le haut au changement de sort affiché (OnUpdate pur Lua, zero taint)
local SLIDE_DIST = 20    -- pixels depuis le haut
local SLIDE_DUR  = 0.26 -- secondes

local function PlaySlideIn(slot)
  if not slot.slideAnimFrame or not slot.innerFrame then return end
  local anim  = slot.slideAnimFrame
  local inner = slot.innerFrame
  -- Stopper l'animation precedente si elle tournait encore
  anim:SetScript("OnUpdate", nil)
  -- Copier l'ancienne icone dans iconBg pour la garder visible pendant le slide
  if slot.iconBg then
    local prevTex = slot.icon:GetTexture()
    if prevTex then
      slot.iconBg:SetTexture(prevTex)
      slot.iconBg:Show()
    end
  end
  inner:SetAlpha(0)
  local startTime = GetTime()
  anim:SetScript("OnUpdate", function()
    local t = math.min((GetTime() - startTime) / SLIDE_DUR, 1)
    -- Slide : ease-out cubique pour le mouvement (decelere vite)
    local easeSlide = 1 - (1 - t) * (1 - t) * (1 - t)
    -- Alpha : exponentielle (demarre tres lentement, accelere vers la fin)
    local easeAlpha = t == 0 and 0 or (1 - math.pow(2, -10 * t))
    local yOff = SLIDE_DIST * (1 - easeSlide)
    inner:ClearAllPoints()
    inner:SetPoint("TOPLEFT",     slot, "TOPLEFT",     0,  yOff)
    inner:SetPoint("BOTTOMRIGHT", slot, "BOTTOMRIGHT", 0,  yOff)
    inner:SetAlpha(easeAlpha)
    if t >= 1 then
      anim:SetScript("OnUpdate", nil)
      inner:ClearAllPoints()
      inner:SetAllPoints()
      inner:SetAlpha(1)
      if slot.iconBg then slot.iconBg:Hide() end
    end
  end)
end

PriorityBar.PlaySlideIn = PlaySlideIn   -- apercu du GUI : meme animation au changement de sort

-- Retrouve le slot d'action dans le cache pour un slot de la PriorityBar
local function FindActionSlotForSpell(slot)
  if not slot then return nil end
  -- 1) Match sur le spell actuellement affiche
  if slot.currentSpellID and cachedSpellToAction[slot.currentSpellID] then
    return cachedSpellToAction[slot.currentSpellID]
  end
  -- 2) Match sur les base spellIDs configures + leurs overrides
  if slot.spellIDs then
    for _, sid in ipairs(slot.spellIDs) do
      if cachedSpellToAction[sid] then
        return cachedSpellToAction[sid]
      end
      if C_Spell and C_Spell.GetOverrideSpell then
        local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
        if ok and ov and ov ~= sid and ov > 0 and cachedSpellToAction[ov] then
          return cachedSpellToAction[ov]
        end
      end
    end
  end
  return nil
end

-- Recherche CDViewer state pour un slot. Priorité : ns.Auras.cdmCDData (event-driven, instantané) puis
-- _cdViewerState (polling, fournit les charges). Cherche sous displayedID/baseDisplayed puis tous les spellIDs + overrides du slot.
local function FindCDViewerState(slot)
  -- Source event-driven (plus fiable que IsShown polling)
  local cdmEventData = ns.Auras and ns.Auras.cdmCDData
  local displayedID   = slot.currentSpellID
  local baseDisplayed = overrideToBase[displayedID] or displayedID

  -- Auto-expire une entrée cdmCDData si son timing est dépassé (cas "pool return sans Clear()")
  local function autoExpire(ev, id)
    if not (ev and ev.onCD) then return end
    if ev.cdStart and ev.cdDuration then
      if ev.cdStart + ev.cdDuration <= GetTime() + 0.15 then
        ev.onCD = false  -- auto-expire
      end
      return
    end
    -- onCD=true SANS timing exploitable : rien ne pourra jamais l'expirer, la condition ci-dessus
    -- ne s'executant pas. Sur un sort qui n'a aucun cooldown de base (Frappe purulente et les
    -- autres sorts a ressource pure), ce residu grisait l'icone jusqu'a la fin de la session --
    -- l'utilisateur voyait le sort rester terne alors que ses runes etaient revenues. Sans duree
    -- connue on ne saurait de toute facon pas quand le lever : ne pas desaturer vaut mieux qu'un
    -- grisement definitif. Un sort avec un vrai CD de base garde le comportement d'origine.
    local baseDur = id and (spellCDBase[id] or spellCDBase[overrideToBase[id] or id]) or nil
    if not (baseDur and baseDur > 1.5) then
      ev.onCD = false
    end
  end

  -- Pour un ID donné : préfère cdmEventData pour onCD+timing, enrichit avec les charges du polling.
  local function tryID(id)
    local evEntry = cdmEventData and cdmEventData[id]
    if evEntry then autoExpire(evEntry, id) end
    local pollEntry = _cdViewerAvail and _cdViewerState[id]

    if evEntry then
      if pollEntry then
        return {
          onCD       = evEntry.onCD,
          cdStart    = evEntry.cdStart    or pollEntry.cdStart,
          cdDuration = evEntry.cdDuration or pollEntry.cdDuration,
          charges    = pollEntry.charges,
        }
      end
      -- Retourner même si onCD=false (signal explicite "pas en CD")
      return { onCD=evEntry.onCD, cdStart=evEntry.cdStart, cdDuration=evEntry.cdDuration }
    end

    -- Pas de données event-driven → retomber sur le polling
    if pollEntry then return pollEntry end

    -- Chercher aussi sous l'override LIVE (GetOverrideSpell)
    if C_Spell and C_Spell.GetOverrideSpell then
      local ok, ov = pcall(C_Spell.GetOverrideSpell, id)
      if ok and ov and ov ~= id and ov > 0 then
        local evOv = cdmEventData and cdmEventData[ov]
        if evOv then autoExpire(evOv, ov) end
        local pollOv = _cdViewerAvail and _cdViewerState[ov]
        if evOv then
          if pollOv then
            return { onCD=evOv.onCD, cdStart=evOv.cdStart or pollOv.cdStart,
                     cdDuration=evOv.cdDuration or pollOv.cdDuration, charges=pollOv.charges }
          end
          return { onCD=evOv.onCD, cdStart=evOv.cdStart, cdDuration=evOv.cdDuration }
        end
        if pollOv then return pollOv end
      end
    end
    return nil
  end

  -- 1) Match direct (displayedID + base via overrideToBase)
  local cv = tryID(displayedID)
  if cv then return cv end
  if baseDisplayed ~= displayedID then
    cv = tryID(baseDisplayed)
    if cv then return cv end
  end

  -- 2) Chercher sous les spellIDs du slot, uniquement les variantes du sort affiché (filtre isRelated,
  -- évite de retourner le CD d'un sort indépendant du slot type Lava Lash dans un slot Stormstrike)
  if slot.spellIDs then
    for _, sid in ipairs(slot.spellIDs) do
      if sid ~= displayedID and sid ~= baseDisplayed then
        -- Le sid est-il une variante du sort affiché ?
        local isRelated = (overrideToBase[sid] == displayedID)
                       or (overrideToBase[sid] == baseDisplayed)
        if not isRelated and C_Spell and C_Spell.GetOverrideSpell then
          local ok, ovSid = pcall(C_Spell.GetOverrideSpell, sid)
          if ok and ovSid and (ovSid == displayedID or ovSid == baseDisplayed) then
            isRelated = true
          end
        end
        if isRelated then
          cv = tryID(sid)
          if cv then return cv end
          local base = overrideToBase[sid] or sid
          if base ~= sid then
            cv = tryID(base)
            if cv then return cv end
          end
        end
      end
    end
  end
  return nil
end

-- Mise a jour cooldown/charges/desaturation : swipe en C-to-C (secret numbers), desat/charges event-driven
-- Désabonnement CDM swipe pour un slot (appelé à la mise à nil de currentSpellID)
local function ClearSlotCDMSubscription(slot)
  if not (ns.Auras and ns.Auras.UnsubscribeCDMCooldown) then return end
  if slot.currentSpellID then
    ns.Auras.UnsubscribeCDMCooldown(slot.currentSpellID, slot)
    local base = overrideToBase[slot.currentSpellID] or slot.currentSpellID
    if base ~= slot.currentSpellID then
      ns.Auras.UnsubscribeCDMCooldown(base, slot)
    end
  end
end

-- Repli si le profil n'a pas encore de couleur "hors de portee" (profil anterieur a l'option).
local OUT_OF_RANGE_COLOR_FALLBACK = { 0.9, 0.25, 0.25, 1 }

-- Forever : isActive inclut le GCD (contrairement a Retail). On le retire via isOnGCD, ou a defaut
-- via la duree (> 1.5 s = vrai cooldown). Retail : isActive tel quel, inchange.
-- En combat, ces champs peuvent etre des valeurs secretes (illisibles) : la lecture echouait et le sort etait alors
-- declare "disponible" pendant tout son cooldown (pas de swipe, pas de grisage). Dans ce cas, c'est la preuve par
-- prediction (cast observe + duree connue, cf. HasRealCDEvidence) qui tranche ; `sid` la rend possible.
local HasRealCDEvidence   -- definie plus bas (depend de variables declarees apres)
local function CDInfoIsRealCD(cd, sid)
  if not cd then return false end
  if not ns.IsForever then return cd.isActive end
  local function Secret(v) return issecretvalue and issecretvalue(v) end
  local state    -- true / false, ou nil si indeterminable
  pcall(function()
    local a = cd.isActive
    if Secret(a) then return end
    if not a then state = false; return end
    local g = cd.isOnGCD
    if g ~= nil and not Secret(g) then state = not g; return end
    local d = cd.duration
    if type(d) == "number" and not Secret(d) then state = d > 1.5 end
  end)
  if state == nil then
    return (sid and HasRealCDEvidence and HasRealCDEvidence(sid)) and true or false
  end
  return state
end

-- Retail : isOnGCD natif (booleen) du cooldown actif. true = c'est le GCD, false = vrai cooldown du
-- sort, nil = inconnu/secret. Tranche pendant le GCD sans dependre d'un cast observe.
local function CDInfoNativeOnGCD(cd)
  if not cd or ns.IsForever then return nil end
  local v = cd.isOnGCD
  if v == nil or (issecretvalue and issecretvalue(v)) then return nil end
  return v and true or false
end

-- 61304 : le sort "Global Cooldown" de Blizzard, reference standard pour savoir si le GCD tourne.
local GCD_SPELL_ID = 61304
local _gcdActiveCache, _gcdActiveAt = false, -1
local _gcdLog = {}   -- transitions observees de IsGCDActive (diagnostic /pbcddbg)
local _gcdTrueCount = 0

-- isActive du GCD global. Mis en cache sur le timestamp de la passe : les 4 slots interrogent la
-- meme chose au meme instant.
local function IsGCDActive()
  local now = GetTime()
  if now == _gcdActiveAt then return _gcdActiveCache end
  _gcdActiveAt = now
  _gcdActiveCache = false
  if C_Spell and C_Spell.GetSpellCooldown then
    local ok, cd = pcall(C_Spell.GetSpellCooldown, GCD_SPELL_ID)
    if ok and cd then
      local okA, act = pcall(function() return cd.isActive and true or false end)
      _gcdActiveCache = (okA and act) or false
      if _gcdActiveCache then _gcdTrueCount = _gcdTrueCount + 1 end
      -- Trace : readOk / isActive lisible / valeur retenue. Un pcall en echec ou un isActive
      -- toujours faux expliquerait a lui seul le retour des balayages de GCD.
      local entry = string.format("ok=%s okA=%s val=%s", tostring(ok), tostring(okA), tostring(_gcdActiveCache))
      if _gcdLog[#_gcdLog] ~= entry then
        _gcdLog[#_gcdLog + 1] = entry
        if #_gcdLog > 5 then table.remove(_gcdLog, 1) end
      end
    else
      local entry = "GetSpellCooldown(61304) a echoue"
      if _gcdLog[#_gcdLog] ~= entry then
        _gcdLog[#_gcdLog + 1] = entry
        if #_gcdLog > 5 then table.remove(_gcdLog, 1) end
      end
    end
  end
  return _gcdActiveCache
end

function PriorityBar.DebugGCDLog()
  return _gcdLog, _gcdTrueCount
end

-- Preuves qu'un cooldown actif PENDANT le GCD est bien celui du sort, et pas seulement le GCD.
-- Sans elles il faut attendre la fin du GCD pour trancher, soit jusqu'a 1,5 s avant que l'icone ne
-- se grise -- tres visible en rotation. Chacune est une confirmation POSITIVE : aucune ne peut
-- empecher un grisage, seulement l'anticiper.
-- Regle cardinale : une preuve doit attester un cooldown EN COURS. "Ce sort possede un cooldown"
-- n'en est pas une -- sur ce seul critere, le GCD declenche par n'importe quel autre sort
-- ternirait d'un coup toutes les icones a cooldown pourtant disponibles.
local GCD_CAST_WINDOW = 2  -- secondes ; le GCD plafonne a 1,5 s, le reste est une marge

HasRealCDEvidence = function(sid)
  if not sid then return false end
  local base = overrideToBase[sid] or sid

  -- Le sort a ete CONSTATE disponible depuis son dernier cast : son cooldown est termine, ou a ete
  -- remis a zero par un proc. Les preuves ci-dessous reposent toutes sur l'instant du cast et
  -- continueraient sinon a affirmer un cooldown revolu -- c'est ce qui grisait l'icone a chaque
  -- GCD une fois le sort lance.
  local freeAt = _cdFreeSince[sid] or _cdFreeSince[base]
  if freeAt then
    local nmF = GetSpellName(sid)
    local castF = nmF and _lastSuccessTime[nmF]
    if not castF or freeAt >= castF then return false end
  end

  -- 1. Prediction posee au cast (UNIT_SPELLCAST_SUCCEEDED) et encore valide : elle date d'un cast
  -- de CE sort et porte sa duree, donc elle atteste bien un cooldown en cours.
  local cdEnd = _realCDEndTimes[sid] or _realCDEndTimes[base]
  if cdEnd and GetTime() < cdEnd then return true end

  -- 2. Le sort a ete lance il y a MOINS longtemps que ne dure son cooldown : il est donc encore
  -- dedans. La fenetre est bornee par la duree du cooldown, ce qui est capital -- en rotation
  -- soutenue le GCD est quasi permanent, et toute conclusion non bornee resterait figee jusqu'a
  -- la fin du combat.
  local nm = GetSpellName(sid)
  local castAt = nm and _lastSuccessTime[nm]
  if castAt then
    local elapsed = GetTime() - castAt
    -- Le CD reel peut depasser la base annoncee (talents) : on retient la plus longue duree connue
    local bd = math.max(spellCDBase[sid] or spellCDBase[base] or 0,
                        _learnedCD[sid] or _learnedCD[base] or 0)
    if bd == 0 then bd = nil end
    if bd and bd > 1.5 and elapsed < bd then return true end
    -- Sort dont le cooldown n'a pas encore ete mesure : on n'anticipe que sur la duree d'un GCD,
    -- le temps d'en apprendre la duree au premier cycle complet.
    if not bd and (_everHadRealCD[sid] or _everHadRealCD[base])
       and elapsed <= GCD_CAST_WINDOW then
      return true
    end
  end

  -- cdmCDData n'est VOLONTAIREMENT pas consulte ici : il reste bloque sur onCD=true pour des sorts
  -- qui n'ont aucun cooldown, et certifiait alors un "vrai cooldown" la ou il n'y a que le GCD.
  return false
end

local function ResolveNonGCD(sid, isActive, nativeOnGCD)
  -- Forever : isActive est deja purge du GCD par CDInfoIsRealCD
  if ns.IsForever then return isActive and true or false end
  -- Verdict natif : cooldown actif dont isOnGCD est explicite -> pas de devinette pendant le GCD.
  if isActive and nativeOnGCD ~= nil then
    if nativeOnGCD == false then
      local nmN = GetSpellName(sid)
      local castN = nmN and _lastSuccessTime[nmN]
      if (not castN) or (GetTime() - castN) > GCD_CAST_WINDOW then
        _everHadRealCD[sid] = true
      end
    end
    if not nativeOnGCD then return true end
    -- GCD annonce : seul un verdict "faux" est fiable (un sort a override peut exposer le GCD sur
    -- un id et son vrai CD sur l'autre) ; on laisse la preuve positive trancher.
    return HasRealCDEvidence(sid) and true or false
  end
  local inGCD = IsGCDActive()

  if not isActive then
    -- Le sort est disponible. Constate HORS GCD, c'est aussi l'occasion de mesurer le cooldown
    -- qui vient de s'ecouler, pour les sorts dont aucune source ne donne la duree.
    if not inGCD then
      local nm = GetSpellName(sid)
      local castAt = nm and _lastSuccessTime[nm]
      local base = overrideToBase[sid] or sid
      _cdFreeSince[sid] = GetTime()
      -- La prediction posee au cast est caduque : le sort est disponible, qu'il ait fini son
      -- cooldown ou qu'un proc l'ait remis a zero.
      _realCDEndTimes[sid] = nil
      if base ~= sid then _realCDEndTimes[base] = nil end
      -- _everHadRealCD est exige : sans lui, un sort SANS cooldown lance il y a dix secondes
      -- ferait apprendre "dix secondes de cooldown", duree ensuite servie comme preuve.
      if castAt and (_everHadRealCD[sid] or _everHadRealCD[base]) then
        local d = GetTime() - castAt
        local known = spellCDBase[sid] or spellCDBase[base]
        -- Au-dela du GCD (sinon c'est un sort sans cooldown) et sous dix minutes (garde-fou
        -- contre un cast oublie depuis longtemps).
        if d > GCD_CAST_WINDOW and d < 600 then
          local prev = _learnedCD[sid]
          if not known then
            if not prev or d < prev then SetLearnedCD(sid, d) end
          elseif d > known + 1 and d < known * 2
                 and (not prev or d > prev or d < prev - 1.5) then
            -- CD reel plus long que la base annoncee (talent) : sinon la preuve expire trop tot
            -- et l'icone clignote en "dispo" pendant le GCD de fin de cooldown.
            SetLearnedCD(sid, d)
          end
        end
      end
    end
    return false
  end

  if not inGCD then
    -- Hors GCD, un cooldown actif ne peut etre que celui du sort.
    -- La marque n'est posee que si ce cooldown se prolonge au-dela d'un GCD : la detection du GCD
    -- global peut accuser une passe de retard sur le debut du GCD, et cet instant suffirait sinon
    -- a marquer un sort qui n'a aucun cooldown (Chaine d'eclairs et consorts). Ce sont justement
    -- eux qui se retrouvaient ensuite grises a chaque GCD.
    local nmM = GetSpellName(sid)
    local castM = nmM and _lastSuccessTime[nmM]
    if (not castM) or (GetTime() - castM) > GCD_CAST_WINDOW then
      _everHadRealCD[sid] = true
    end
    return true
  end

  -- Pendant le GCD, seule une preuve positive tranche. Aucun repli sur un verdict precedent : le
  -- GCD s'enchainant sans interruption en rotation, un "en cooldown" fige ne serait plus jamais
  -- reevalue et grisait l'icone a chaque GCD jusqu'a la fin du combat.
  return HasRealCDEvidence(sid) and true or false
end

local function UpdateSlotExtras(slot)
  local cfg = ns.GetCfg("priorityBar") or {}
  if not slot.currentSpellID then return end

  -- Verdict "vrai cooldown en cours" calcule par la section swipe ci-dessous, reutilise ensuite par
  -- la desaturation. Pour un sort A CHARGES c'est le signal de "plus aucune charge" : Blizzard ne
  -- rapporte un cooldown actif que lorsqu'il n'en reste aucune -- exactement la raison pour
  -- laquelle le swipe de recharge n'apparait qu'a ce moment. isActive est un booleen lisible en
  -- combat (la section swipe le teste deja), la ou duration et le compteur de charges sont
  -- secrets : duration ne survit meme pas a une comparaison, et le texte du compteur est une
  -- chaine secrete dont tonumber ne tire que nil.
  local swipeIsRealCD = nil

  local actionSlot = FindActionSlotForSpell(slot)

  -- Cooldown swipe : GetSpellCooldownDuration→SetCooldownFromDurationObject (combat-safe, pas de comparaison secret number)
  if slot.cooldown then
    local showSwipe = cfg.showCooldownSwipe ~= false
    local showText  = cfg.showCooldownText  ~= false
    if not showSwipe and not showText then
      slot.cooldown:Clear()
      slot.cooldown:Hide()
      slot._swipeSpellName = nil
      slot._onCooldown = false
    elseif slot._isHighlighted then
      -- Sort procce ou recommande : le CD a ete reset, annuler le swipe
      slot.cooldown:Clear()
      slot._swipeSpellName = nil
      slot._onCooldown = false
      if slot.currentSpellID then
        local base = overrideToBase[slot.currentSpellID] or slot.currentSpellID
        _realCDEndTimes[slot.currentSpellID] = nil
        _realCDEndTimes[base] = nil
      end
    else
      -- CD swipe : GetSpellCooldown pour isActive (GCD vs vrai CD), SetCooldownFromDurationObject pour l'animation (durObj opaque).
      -- Uniquement slot.currentSpellID, pour ne jamais déclencher le swipe d'un sort caché du même slot.
      local curID  = slot.currentSpellID
      local baseID = curID and (overrideToBase[curID] or curID)

      -- _liveSwipeState (ticker isolé, cf. ScanLiveSwipeState) est prioritaire : la même lecture dans la stack PollSlots peut être taintée.
      local liveEntry = CD_SWIPE_ISOLATION_ENABLED
                         and (_liveSwipeState[curID] or (baseID ~= curID and _liveSwipeState[baseID]))
      local isRealCD, nativeOnGCD
      if liveEntry then
        isRealCD = liveEntry.isActive
        nativeOnGCD = liveEntry.onGCD
      else
        local spellCD = C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldown(curID)
        if not spellCD and baseID and baseID ~= curID then
          spellCD = C_Spell.GetSpellCooldown(baseID)
        end
        isRealCD = CDInfoIsRealCD(spellCD, curID)
        nativeOnGCD = CDInfoNativeOnGCD(spellCD)
      end

      -- Auto-guérison _realCDEndTimes : si isRealCD dit "pas en CD" alors qu'une prédiction UNIT_SPELLCAST_SUCCEEDED est encore armée (proc qui reset le CD), on la nettoie immédiatement.
      if CD_STALE_AUTOHEAL_ENABLED and curID and not isRealCD then
        if _realCDEndTimes[curID] then _realCDEndTimes[curID] = nil end
        if baseID and baseID ~= curID and _realCDEndTimes[baseID] then _realCDEndTimes[baseID] = nil end
      end

      local _chSwipeSid = chargeCache[curID] and curID
                       or (baseID ~= curID and chargeCache[baseID] and baseID)

      -- Verdict unique : ce cooldown actif est-il autre chose que le GCD ? Il pilote a la fois le
      -- swipe et la desaturation, qui ne peuvent donc plus se contredire. L'ancienne garde
      -- s'appuyait sur cdmCDData, dont les deux sens d'erreur produisaient exactement les symptomes
      -- observes : un sort grise en permanence d'un cote, un vrai cooldown sans swipe de l'autre.
      local nonGCD = ResolveNonGCD(curID, isRealCD and true or false, nativeOnGCD)
      swipeIsRealCD = nonGCD

      -- Masquer le balayage du GCD : au choix de l'utilisateur pour un sort normal, toujours pour
      -- un sort a charges (un swipe de GCD sur une icone a charges n'a aucun sens).
      if isRealCD and not nonGCD and (cfg.hideGCDSwipe or _chSwipeSid) then
        isRealCD = false
      end

      if isRealCD then
        -- Vrai CD : durObj opaque (même préférence liveEntry isolé, sinon fallback direct)
        local durObj = (liveEntry and liveEntry.durObj)
                       or C_Spell.GetSpellCooldownDuration(curID)
                       or (baseID ~= curID and C_Spell.GetSpellCooldownDuration(baseID))
        if durObj then
          pcall(slot.cooldown.SetCooldownFromDurationObject, slot.cooldown, durObj)
          slot.cooldown:SetDrawSwipe(showSwipe)
          slot.cooldown:SetHideCountdownNumbers(not showText)
          slot.cooldown:Show()
          slot._onCooldown     = true
          slot._swipeSpellName = curID and GetSpellName(curID)
        else
          slot.cooldown:Clear()
          slot._onCooldown     = false
          slot._swipeSpellName = nil
        end
      else
        slot.cooldown:Clear()
        slot._onCooldown     = false
        slot._swipeSpellName = nil
      end
    end
  end

  -- Désaturation "si non disponible" -- trois causes, evaluees dans cet ordre :
  --   1. ressources insuffisantes            -> _usableState (C_Spell.IsSpellUsable, ticker isolé)
  --   2. sort A CHARGES : 0 charge restante   -> ChargeCount CDM > CDViewer > estimation
  --   3. sort SANS charges : vrai CD en cours -> cdmCDData.onCD > CDViewer > prédiction
  -- Le GCD ne desature JAMAIS : cdmCDData filtre les frames GCD via isOnGCD (cf. CDMHooks.lua),
  -- ScanCooldownViewer fait de meme, et IsSpellUsable ignore le GCD par construction.
  if cfg.desaturateOnCooldown then
    local desat = false

    do
      local displayedID   = slot.currentSpellID
      local baseDisplayed = overrideToBase[displayedID] or displayedID

      -- 1) Ressources. Independant du CooldownViewer, donc couvre aussi les sorts de
      -- rotation qu'aucun viewer ne liste.
      -- noPower SEUL : `usable == false` couvre aussi "pas de cible valide", "mauvaise
      -- forme"... qui ne sont pas un manque de ressource et ne doivent pas griser.
      local usable = _usableState[displayedID]
                  or (baseDisplayed ~= displayedID and _usableState[baseDisplayed] or nil)
      if usable and (usable.noPower or usable.procMissing) then
        desat = true
      end

      -- Sort en surbrillance : son CD est considere reset, seul le manque de ressource compte
      -- (le highlight peut tomber sur le dernier sort dispo, meme s'il manque de ressource).
      if not desat and not slot._isHighlighted then
        -- isChargeSpell : uniquement le sort AFFICHÉ, jamais un sort caché du slot (qui ne doit pas désaturer le sort affiché disponible).
        local isChargeSpell = chargeCache[displayedID] or chargeCache[baseDisplayed]
        local chargeSid     = chargeCache[displayedID] and displayedID
                           or (chargeCache[baseDisplayed] and baseDisplayed or nil)

        local _cdmData  = ns.Auras and ns.Auras.cdmCDData
        local cdmEntry  = _cdmData and (_cdmData[displayedID] or _cdmData[baseDisplayed]) or nil
        local hasRealCD = (spellCDBase[displayedID] and spellCDBase[displayedID] > 1.5)
                       or (spellCDBase[baseDisplayed] and spellCDBase[baseDisplayed] > 1.5)
                       -- Fallback live : CDViewer onCD==true même si spellCDBase l'ignore
                       or (_cdViewerAvail
                           and (_cdViewerState[displayedID] and _cdViewerState[displayedID].onCD
                                or _cdViewerState[baseDisplayed] and _cdViewerState[baseDisplayed].onCD)
                           and true or false)
                       -- Fallback event-driven : cdmCDData signale un vrai CD (couvre le cas spellCDBase nil)
                       or (cdmEntry and true or false)
        local cvState = (hasRealCD or isChargeSpell) and FindCDViewerState(slot) or nil

        if isChargeSpell then
          -- Desat uniquement si charges==0 confirmées : jamais via GetSpellCharges direct (tainté dans PollSlots),
          -- seulement cvState.charges (CDViewer, ticker isolé) ou estimatedCharges (SyncChargesOOC). Sinon pas de désaturation (optimiste).
          if chargeSid then
            -- Source la plus sure : GetSpellCharges lu dans le ticker isolé (cf.
            -- ScanCooldownViewer). Passe AVANT les FontString : a zero charge, Blizzard
            -- masque le ChargeCount au lieu d'y ecrire "0", et le canal event-driven
            -- garde alors la derniere valeur non nulle -- soit exactement le cas a detecter.
            local cur = _chargeCountCache[chargeSid]
            if cur == nil and baseDisplayed ~= chargeSid then
              cur = _chargeCountCache[baseDisplayed]
            end
            -- Puis le canal event-driven ChargeCount (CDMHooks.lua), zéro-lag vs le poll 0.15s.
            -- "Plus aucune charge" = le cooldown du sort est actif (cf. swipeIsRealCD en tete de
            -- fonction). Place AVANT les deux canaux suivants, qui mentent precisement a zero
            -- charge : Blizzard masque le ChargeCount au lieu d'y ecrire "0", donc le canal
            -- event-driven ressert sa derniere valeur non nulle.
            if cur == nil then
              local zero = swipeIsRealCD
              if zero == nil and C_Spell and C_Spell.GetSpellCooldown then
                -- La section swipe n'a pas tourne (swipe ET compte a rebours desactives) : meme
                -- lecture, faite ici. isActive se teste, contrairement a duration.
                local okCD, cdI = pcall(C_Spell.GetSpellCooldown, chargeSid)
                if okCD and cdI then
                  zero = CDInfoIsRealCD(cdI, chargeSid) and true or false
                end
              end
              -- 1 est ici un simple "il reste des charges" : seul le test == 0 compte plus bas.
              if zero ~= nil then cur = zero and 0 or 1 end
            end
            if cur == nil and CDM_CHARGE_HOOK_ENABLED then
              local cdmChg = ns.Auras and ns.Auras.cdmChargeData
              local txt = cdmChg and cdmChg[chargeSid]
              if txt ~= nil then
                local okNum, num = pcall(tonumber, txt)
                if okNum and num then cur = num end
              end
            end
            if cur == nil and cvState and type(cvState.charges) == "number" then
              -- Valeur directe : 0, 1, 2 … issue du ChargeCount FontString Blizzard
              cur = cvState.charges
            end
            if cur == nil then
              -- Fallback estimatedCharges : ne jamais utiliser cvState.onCD comme proxy (onCD=true avec 1 charge restante ≠ désaturé).
              cur = CleanInt(estimatedCharges[chargeSid])
            end
            -- Traces de diagnostic : /pbcddbg les imprime. Elles disent laquelle des sources a
            -- repondu et ce que la branche a reellement decide, au lieu de le deduire.
            slot._dbgChargeSid  = chargeSid
            slot._dbgChargeZero = swipeIsRealCD
            slot._dbgChargeTxt  = slot.chargeText and select(2, pcall(slot.chargeText.GetText, slot.chargeText)) or nil
            slot._dbgChargeCur  = cur
            if cur ~= nil then
              desat = (cur == 0)
            end
          end
        else
          -- Sort normal : vrai CD uniquement, jamais GCD. L'etat live (swipeIsRealCD, issu de
          -- GetSpellCooldown.isActive purge du GCD) fait autorite -- cdmCDData ment dans les deux
          -- sens et grisait soit a tort, soit jamais. Les sources suivantes ne servent plus que
          -- si la section cooldown n'a pas tourne du tout.
          if swipeIsRealCD ~= nil then
            desat = swipeIsRealCD
          elseif cvState then
            desat = cvState.onCD
          else
            local cvPoll = _cdViewerAvail and (_cdViewerState[displayedID] or _cdViewerState[baseDisplayed])
            if cvPoll then
              desat = cvPoll.onCD
            else
              local cdEnd = _realCDEndTimes[displayedID] or _realCDEndTimes[baseDisplayed]
              desat = cdEnd ~= nil and GetTime() < cdEnd
            end
          end
        end
      end
    end

    slot.icon:SetDesaturated(desat)
  else
    slot.icon:SetDesaturated(false)
  end

  -- Teinte "hors de portee", cumulable avec la desaturation ci-dessus (les deux s'appliquent a la
  -- meme texture : SetDesaturated retire la couleur, SetVertexColor la remplace). L'etat vient du
  -- ticker isole, jamais d'une lecture directe ici -- meme regle que pour IsSpellUsable.
  if slot.icon then
    local tint
    if cfg.outOfRangeTint then
      local sid  = slot.currentSpellID
      local base = sid and (overrideToBase[sid] or sid)
      local inRange = _rangeState[sid]
      if inRange == nil and base ~= sid then inRange = _rangeState[base] end
      if inRange == false then
        -- Couleur thematique : "Cercle de puissance" de la spe courante (module Couleurs), qui
        -- prend le pas sur la couleur fixe. Repli sur cette derniere si le module ne repond pas,
        -- pour ne jamais perdre la teinte.
        if cfg.outOfRangeUseTheme then
          local CLR = ns.Modules and ns.Modules.Colors
          tint = CLR and CLR.Get and CLR.Get("powercircle") or nil
        end
        tint = tint or cfg.outOfRangeColor or OUT_OF_RANGE_COLOR_FALLBACK
      end
    end
    if tint then
      -- Desature d'abord : la teinte se multiplie sur la couleur de base, d'ou des rendus etranges
      slot.icon:SetDesaturated(true)
      slot.icon:SetVertexColor(tint[1] or 1, tint[2] or 1, tint[3] or 1, tint[4] or 1)
    else
      slot.icon:SetVertexColor(1, 1, 1, 1)
    end
  end

  -- Charges : afficher uniquement pour le sort AFFICHÉ (ou son override live), jamais celles d'un autre sort du même slot.
  if slot.chargeText and cfg.showCharges then
    local displayedID   = slot.currentSpellID
    local baseDisplayed = overrideToBase[displayedID] or displayedID

    -- Match direct : le sort affiche est dans chargeCache
    local isChargeSpell = chargeCache[displayedID] or chargeCache[baseDisplayed]
    local chargeSid     = chargeCache[displayedID] and displayedID
                       or (chargeCache[baseDisplayed] and baseDisplayed or nil)

    -- Match override live : le sort affiché est l'override actuel d'un sort à charges (ex: Attaque Mentale → Trait de Vide)
    if not isChargeSpell and slot.spellIDs and C_Spell and C_Spell.GetOverrideSpell then
      for _, sid in ipairs(slot.spellIDs) do
        if chargeCache[sid] then
          local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
          if ok and ov and ov == displayedID then
            isChargeSpell = true; chargeSid = sid; break
          end
        end
      end
    end

    if isChargeSpell and chargeSid and C_Spell and C_Spell.GetSpellCharges then
      -- Lecture directe : SetText accepte la valeur brute, pas de conversion/fallback.
      local ok, cInfo = pcall(C_Spell.GetSpellCharges, chargeSid)
      if ok and cInfo then
        slot.chargeText:SetText(cInfo.currentCharges)
        slot.chargeText:Show()
      else
        slot.chargeText:Hide()
      end
    else
      -- Pas un sort à charges : certains sorts (ex: Don de Sheilun) affichent des STACKS de buff via le même widget (cf. STACK_SPELLS).
      local auraSpellID = STACK_SPELLS[displayedID] or STACK_SPELLS[baseDisplayed]
      if auraSpellID and ApplyStackToText(slot.chargeText, auraSpellID) then
        slot.chargeText:Show()
      else
        slot.chargeText:Hide()
      end
    end
  elseif slot.chargeText then
    slot.chargeText:Hide()
  end

  -- Raccourci clavier du sort actuellement affiche par le slot
  if slot.keybindText then
    local kb = cfg.showKeybind and ns.GetKeybindForSpell(slot.currentSpellID) or nil
    if kb then
      slot.keybindText:SetText(kb)
      slot.keybindText:Show()
    else
      slot.keybindText:Hide()
    end
  end
end

-- Les slots portent des boutons securises : Show()/Hide() sont interdits en combat (ADDON_ACTION_BLOCKED).
-- En combat on joue donc sur l'opacite, et le vrai Show/Hide est rattrape a la passe suivante hors combat.
-- Sorts "Camouflage" (Voleur / Druide) : un slot qui en a les affiche en tete en furtivite (ses autres sorts suivent,
-- visibles seulement s'ils sont mis en avant), et seulement ses autres sorts hors furtivite. slot._allIDs = tous les sorts configures, slot._stealthSet = { [id] = true }, slot.spellIDs = la liste
-- effective, lue par le reste du module (les caches parcourent _allIDs). Edition au grimoire : liste complete.
-- La macro du bouton porte tous les sorts, departages par [stealth] (cf. BuildSlotMacro) : la furtivite peut changer
-- en combat (Danse de l'ombre), ou la macro est figee.
function PBEdit.HasStealth(slot)
  return slot and slot._stealthSet and next(slot._stealthSet) ~= nil or false
end

function PBEdit.StealthFilter(slot)
  local all = slot._allIDs or slot.spellIDs or {}
  slot._allIDs = all
  if not PBEdit.HasStealth(slot) or PBEdit.on then slot.spellIDs = all; return end
  local st = PBEdit.stealthed == true
  local out = {}
  for _, sid in ipairs(all) do
    if (slot._stealthSet[sid] == true) == st then out[#out + 1] = sid end
  end
  -- En furtivite, les autres sorts suivent : jamais affiches par defaut, mais un highlight les met en tete
  -- (ex. Tempete de shuriken pendant Danse de l'ombre)
  if st then
    for _, sid in ipairs(all) do
      if not slot._stealthSet[sid] then out[#out + 1] = sid end
    end
  end
  slot.spellIDs = out
end

-- Un slot a sorts Camouflage n'est jamais masque par Hide() : la furtivite peut revenir en combat, ou Show() est
-- interdit sur un bouton securise. Il passe par l'opacite.
local function SlotHide(slot)
  if InCombatLockdown() or PBEdit.HasStealth(slot) then slot:SetAlpha(0) else slot:SetAlpha(1); slot:Hide() end
end
local function SlotShow(slot)
  slot:SetAlpha(1)
  if not InCombatLockdown() then slot:Show() end
end

-- Forever : sorts "Glow si disponible" (slot._readySet, comme _stealthSet). Un tel sort s'illumine des qu'il est
-- lancable : ressource suffisante, pas en recharge (GCD ignore) ou une charge dispo, et a portee de la cible.
-- Le premier pret, dans l'ordre du slot, passe en tete de pile (meme chemin que le highlight Retail).
function PBEdit.IsSpellReady(sid)
  if learnedBuilt and not learnedSpells[sid] then return false end
  local CS = C_Spell
  if not (CS and CS.IsSpellUsable) then return false end
  local ok, usable = pcall(CS.IsSpellUsable, sid)
  if not (ok and usable) then return false end
  if PBEdit.GateMissing and PBEdit.GateMissing(sid) then return false end
  if PBEdit.MaelstromBlocks(sid) then return false end
  local charged = false
  if CS.GetSpellCharges then
    local okC, ch = pcall(CS.GetSpellCharges, sid)
    if okC and type(ch) == "table" and type(ch.maxCharges) == "number" and ch.maxCharges > 1 then
      if (ch.currentCharges or 0) < 1 then return false end
      charged = true
    end
  end
  if not charged and CS.GetSpellCooldown then
    local okCD, cd = pcall(CS.GetSpellCooldown, sid)
    if okCD and CDInfoIsRealCD(cd, sid) then return false end
  end
  -- Portee : sort offensif sans cible attaquable = pas pret ; hors de portee de la cible = pas pret
  local harmful = CS.IsSpellHarmful and select(2, pcall(CS.IsSpellHarmful, sid)) == true
  local ranged = CS.SpellHasRange and select(2, pcall(CS.SpellHasRange, sid)) == true
  if UnitExists("target") then
    if harmful and not UnitCanAttack("player", "target") then return false end
    if CS.IsSpellInRange then
      local okR, inRange = pcall(CS.IsSpellInRange, sid, "target")
      if okR and inRange == false then return false end
    end
  elseif harmful and ranged then
    return false
  end
  return true
end

-- Chaman Amelioration avec la rune Arme du Maelstrom (408498) : Eclair (403, tous rangs par nom) ne s'illumine qu'a
-- 5 charges du buff (408505). Compte illisible = pas de glow. Sans la rune : Eclair normal.
do
  local MW_RUNE, BOLT_REF = 408498, 403
  local boltName, hasRune
  local function Aura(id)
    if not (C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID) then return nil end
    local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, id)
    return ok and a or nil
  end
  function PBEdit.MaelstromBlocks(sid)
    if not ns.IsForever then return false end
    boltName = boltName or GetSpellName(BOLT_REF)
    if sid ~= BOLT_REF and (not boltName or GetSpellName(sid) ~= boltName) then return false end
    -- Rune : IsPlayerSpell hors combat (memorise), aura passive de la rune sinon
    if not InCombatLockdown() and IsPlayerSpell then
      local ok, k = pcall(IsPlayerSpell, MW_RUNE)
      if ok and not (issecretvalue and issecretvalue(k)) then hasRune = k and true or false end
    end
    if not hasRune and not Aura(MW_RUNE) then return false end
    -- Meme compteur que les orbes du Cercle de ressource (duree d'incantation d'Eclair, cf. ResourceCircle._mw)
    local RC = ns.Modules and ns.Modules.ResourceCircle
    local mw = RC and RC._mw
    if not (mw and mw.CastCount) then return true end
    local ok, n = pcall(mw.CastCount)
    if not ok or not n then return true end
    return n < mw.MAX
  end
  -- Rune et etalonnage du compteur relus hors evaluation des slots : GUI ouvert (apercu), la barre n'evalue pas
  -- Eclair ; entre en combat ensuite, la rune restait inconnue (aura illisible) -> Eclair allume sans 5 stacks.
  -- PLAYER_REGEN_DISABLED : dernier instant ou IsPlayerSpell et les stacks sont lisibles.
  if ns.IsForever then
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_DISABLED", "PLAYER_TALENT_UPDATE",
      "CHARACTER_POINTS_CHANGED", "LEARNED_SPELL_IN_TAB", "TRAIT_CONFIG_UPDATED" }) do
      pcall(f.RegisterEvent, f, e)
    end
    f:SetScript("OnEvent", function()
      if select(2, UnitClass("player")) ~= "SHAMAN" then return end
      pcall(PBEdit.MaelstromBlocks, BOLT_REF)
    end)
  end
end

function PBEdit.FindReadySpell(slot)
  local set = slot._readySet
  if not set then return nil end
  for _, sid in ipairs(slot.spellIDs) do
    if set[sid] and PBEdit.IsSpellReady(sid) then return sid end
  end
  return nil
end

-- Mise a jour d'un slot : icone + glow
local function UpdateSlot(slot, glowedSpells, procAllowed)
  if not slot or not slot.spellIDs or #slot.spellIDs == 0 then
    -- Emplacement vide en apercu (GUI ouvert / grimoire ouvert) : le placeholder doit rester affiche, c'est la
    -- cible du glisser-deposer. Avant, cette passe le recachait aussitot.
    if slot and slot._placeholder then return end
    -- Slot vide : cacher la frame entière (pas seulement la texture)
    if slot and slot:IsShown() then SlotHide(slot); slot._hidden = true end
    return
  end

  -- Hide unlearned via learnedSpells cache (jamais IsPlayerSpell direct, secret boolean en combat) ; fail-open si cache vide
  local cfg = ns.GetCfg("priorityBar") or {}
  if cfg.hideUnlearned and not PBEdit.on and learnedBuilt then
    local anyKnown = false
    for _, sid in ipairs(slot.spellIDs) do
      if learnedSpells[sid] then anyKnown = true; break end
    end
    if not anyKnown then
      SlotHide(slot)
      slot._hidden = true
      return
    elseif slot._hidden then
      slot._hidden = false
      SlotShow(slot)
    end
  elseif slot._hidden then
    slot._hidden = false
    SlotShow(slot)
  end

  local highlightedID = FindHighlightedSpell(slot, glowedSpells)
  if not highlightedID and slot._readySet then highlightedID = PBEdit.FindReadySpell(slot) end

  -- Sort par défaut : premier sort appris de la liste (fallback spellIDs[1] si cache vide), résout l'override pour l'icône live
  local defaultID = nil
  local cacheReady = learnedBuilt
  for _, sid in ipairs(slot.spellIDs) do
    if not cacheReady or learnedSpells[sid] then
      defaultID = sid
      break
    end
  end
  -- Fallback ultime : prendre le premier si aucun sort appris (ne devrait pas arriver)
  if not defaultID then defaultID = slot.spellIDs[1] end
  if not highlightedID and defaultID and C_Spell and C_Spell.GetOverrideSpell then
    local ok, ov = pcall(C_Spell.GetOverrideSpell, defaultID)
    if ok and ov and ov ~= defaultID and ov > 0 then
      defaultID = ov
    end
  end

  local displayID = highlightedID or defaultID

  -- Icône : GetActionTexture (live, capte les proc swaps) si highlighted, sinon GetSpellIcon (statique)
  do
    local tex
    if highlightedID then
      -- Sort highlighted : GetActionTexture pour le proc icon swap (ex: Ravage remplace Mutiler sans changer le spellID).
      -- Lookup direct displayID→actionSlot uniquement : un fallback vers un autre spellID du slot est dangereux après un changement de forme Druide.
      local actionSlotForIcon = cachedSpellToAction[displayID]
      if actionSlotForIcon then
        local ok, actionTex = pcall(GetActionTexture, actionSlotForIcon)
        if ok and actionTex then tex = actionTex end
      end
      tex = tex or GetSpellIcon(displayID)
    else
      -- Sort par defaut (non-highlighted) : icone statique du spellID
      tex = GetSpellIcon(displayID)
    end

    -- Mettre a jour si le sort OU la texture a change (proc swap sans changement de spellID).
    if tex and (displayID ~= slot.currentSpellID or tex ~= slot._displayTex) then
      slot.icon:SetTexture(tex)
      slot._displayTex = tex
    end
    if displayID ~= slot.currentSpellID then
      local hadSpell = slot.currentSpellID ~= nil
      -- Réabonnement CDM swipe : désabonner l'ancien sort, s'abonner au nouveau sous displayID ET son ID de base (le CDM peut indexer l'un ou l'autre).
      if ns.Auras and ns.Auras.UnsubscribeCDMCooldown then
        if slot.currentSpellID then
          ns.Auras.UnsubscribeCDMCooldown(slot.currentSpellID, slot)
          local oldBase = overrideToBase[slot.currentSpellID] or slot.currentSpellID
          if oldBase ~= slot.currentSpellID then
            ns.Auras.UnsubscribeCDMCooldown(oldBase, slot)
          end
        end
        -- forDisplayID=displayID : empêche un sort caché du même slot de déclencher le swipe du sort affiché.
        ns.Auras.SubscribeCDMCooldown(displayID, slot, slot.cooldown, slot, displayID)
        local newBase = overrideToBase[displayID] or displayID
        if newBase ~= displayID then
          ns.Auras.SubscribeCDMCooldown(newBase, slot, slot.cooldown, slot, displayID)
        end
      end
      slot.currentSpellID = displayID
      -- Le sort a changé → clear le swipe s'il était pour un autre sort
      if slot.cooldown and slot._swipeSpellName then
        local newName = GetSpellName(displayID)
        if newName ~= slot._swipeSpellName then
          local oldSwipe = slot._swipeSpellName
          slot.cooldown:Clear()
          slot._swipeSpellName = nil
          slot._onCooldown = false
          Debug("Slot " .. slot.slotIndex .. " swipe cleared (was " .. oldSwipe .. ", now " .. (newName or "?") .. ")")
        end
      end
      Debug("Slot " .. slot.slotIndex .. " → " .. GetSpellName(displayID) .. " (" .. displayID .. ")" .. (highlightedID and " [HL]" or ""))
      -- Animer uniquement quand on remplace un sort existant (pas au premier affichage)
      if hadSpell then PlaySlideIn(slot) end
    end
  end

  -- Tracker le highlight pour la desaturation
  slot._isHighlighted = (highlightedID ~= nil)

  -- Glow : on/off
  if highlightedID then
    StartSlotGlow(slot, "rot")
  else
    -- Surbrillance de proc : seulement sur le sort affiche, jamais sur un sort cache du slot
    local procOn = false
    if procAllowed and slot.currentSpellID then
      local sid = slot.currentSpellID
      procOn = SpellIsOverlayed(sid) or SpellIsOverlayed(overrideToBase[sid] or sid)
    end
    if procOn then StartSlotGlow(slot, "proc") else StopSlotGlow(slot) end
  end

  -- Cooldown, charges, desaturation
  UpdateSlotExtras(slot)
end

-- Utilisabilite live des sorts affiches : `usable` tombe a false quand le sort est bloque
-- (ressources manquantes, condition non remplie), `noPower` isole le cas ressource. Lu dans le
-- ticker ISOLE, comme les autres lectures C_Spell : la meme lecture depuis la stack PollSlots
-- peut revenir taintee. Le GCD n'influence pas IsSpellUsable, donc aucun filtre a faire ici.
-- Forever : sorts "reactifs", lancables seulement apres un blocage / une esquive / une parade
-- (Revanche, Fulgurance...). Pour eux, `usable == false` sans manque de ressource = proc absent,
-- donc grise. Compare par nom : chaque rang a son propre id.
-- Chunk deja a 200 locales : l'aide vit dans le do, seul ScanSpellUsable en sort.
local ScanSpellUsable
do
  local REACTIVE_SPELL_IDS = { 6572, 7384, 14251, 19306, 1495 } -- Revanche, Fulgurance, Riposte, Contre-attaque, Morsure de la mangouste
  -- Tous clients : Ivresse de la victoire, lancable seulement sous Elan victorieux.
  local REACTIVE_ALL_CLIENTS = { 34428 }
  local reactiveNames
  local function IsReactiveSpell(sid)
    if not reactiveNames then
      reactiveNames = {}
      for _, id in ipairs(REACTIVE_ALL_CLIENTS) do
        local n = GetSpellName(id)
        if n then reactiveNames[n] = true end
      end
      if ns.IsForever then
        for _, id in ipairs(REACTIVE_SPELL_IDS) do
          local n = GetSpellName(id)
          if n then reactiveNames[n] = true end
        end
      end
    end
    local n = GetSpellName(sid)
    return n and reactiveNames[n] or false
  end

  -- Forever : IsSpellUsable reste vrai pour Ivresse de la victoire meme sans Elan victorieux
  -- (402975). On lit donc le buff directement. Ids du sort : 34428 et la rune SoD 402927.
  local AURA_GATED = { [34428] = 402975, [402927] = 402975 }
  local gatedNames
  local function GatedAuraMissing(sid)
    if not ns.IsForever then return false end
    if not gatedNames then
      gatedNames = {}
      for id, aura in pairs(AURA_GATED) do
        local n = GetSpellName(id)
        if n then gatedNames[n] = aura end
      end
    end
    local n = GetSpellName(sid)
    local aura = AURA_GATED[sid] or (n and gatedNames[n])
    if not aura then return false end
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
      local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, aura)
      if ok then return a == nil end
    end
    for i = 1, 40 do
      local name, _, _, _, _, _, _, _, _, auraID = UnitBuff("player", i)
      if not name then break end
      if auraID == aura then return false end
    end
    return true
  end

  -- Forever : Nova de feu (rune SoD 408341, meme nom a tous les rangs) part du totem de feu pose : sans lui, rien
  -- ne part. Seuls 4 totems comptent (Langue de feu, Magma, Incendiaire, Resistance au givre), reconnus par nom.
  -- Hors combat, GetTotemInfo est lisible. En combat son nom est secret : on suit alors la pose au lancement d'un
  -- de ces totems (UNIT_SPELLCAST_SUCCEEDED) et le retrait par PLAYER_TOTEM_UPDATE de son emplacement sans pose
  -- dans la foulee (expiration, totem tue, remplace par un autre totem).
  local FIRE_NOVA_REF = 408341
  local FIRE_TOTEM_REFS = { 8227, 8190, 3599, 8181 }
  local novaName, fireNames
  local fireUp, fireSlot, lastFireCast = false, nil, 0
  local function Readable(v) return v ~= nil and not (issecretvalue and issecretvalue(v)) end
  local function IsFireTotemName(n)
    if type(n) ~= "string" or n == "" then return false end
    if not fireNames then
      fireNames = {}
      for _, id in ipairs(FIRE_TOTEM_REFS) do
        local sn = GetSpellName(id)
        if sn then fireNames[#fireNames + 1] = sn end
      end
    end
    for _, sn in ipairs(fireNames) do
      if n == sn or n:sub(1, #sn) == sn then return true end   -- "Totem incendiaire II" : rang en suffixe
    end
    return false
  end
  -- Lecture directe des emplacements : true / false, ou nil si un emplacement est illisible (combat)
  local function ReadFireTotem()
    if not GetTotemInfo then return nil end
    local found = false
    for slot = 1, 4 do
      local ok, have, name = pcall(GetTotemInfo, slot)
      if not ok or not Readable(have) or (have and not Readable(name)) then return nil end
      if have and IsFireTotemName(name) then found = true; fireSlot = slot end
    end
    return found
  end
  if ns.IsForever then
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("PLAYER_TOTEM_UPDATE")
    ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    ev:SetScript("OnEvent", function(_, event, a1, _, a3)
      if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if Readable(a3) and IsFireTotemName(GetSpellName(a3)) then fireUp = true; lastFireCast = GetTime() end
        return
      end
      local r = ReadFireTotem()
      if r ~= nil then fireUp = r; return end
      if event == "PLAYER_TOTEM_UPDATE" and Readable(a1) and a1 == (fireSlot or 1)
         and GetTime() - lastFireCast > 0.5 then
        fireUp = false
      end
    end)
  end
  local function TotemMissing(sid)
    if not ns.IsForever then return false end
    novaName = novaName or GetSpellName(FIRE_NOVA_REF)
    if sid ~= FIRE_NOVA_REF and (not novaName or GetSpellName(sid) ~= novaName) then return false end
    local r = ReadFireTotem()
    if r ~= nil then fireUp = r end
    return not fireUp
  end

  -- Sorts bloques par une condition que IsSpellUsable ignore (buff, totem) : lu aussi par PBEdit.IsSpellReady
  function PBEdit.GateMissing(sid) return GatedAuraMissing(sid) or TotemMissing(sid) end

ScanSpellUsable = function()
  RecycleInto(_usableState)
  wipe(_rangeState)
  if not (C_Spell and C_Spell.IsSpellUsable) then return end
  -- Sans cible, la portee n'a pas de sens : on laisse _rangeState vide plutot que de teinter
  -- toute la barre.
  local hasTarget = UnitExists("target")
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    local sid  = slot and slot.currentSpellID
    if sid and not _usableState[sid] then
      local ok, usable, noPower = pcall(C_Spell.IsSpellUsable, sid)
      if ok and usable ~= nil then
        local e = PooledTable()
        e.usable, e.noPower = usable and true or false, noPower and true or false
        e.procMissing = ((not e.usable) and (not e.noPower) and IsReactiveSpell(sid)) or PBEdit.GateMissing(sid)
        _usableState[sid] = e
      end
      -- nil = le sort ne se preoccupe pas de la portee (buff perso, sort de zone...) : aucune
      -- teinte dans ce cas, seul un false explicite en declenche une.
      if hasTarget and C_Spell.IsSpellInRange then
        local okR, inRange = pcall(C_Spell.IsSpellInRange, sid, "target")
        if okR and inRange ~= nil then
          local okB, b = pcall(ToBool, inRange)
          if okB then _rangeState[sid] = b end
        end
      end
    end
  end
end
end

-- Scan isolé de l'état CD live par slot (même ticker que ScanCooldownViewer) pour éviter le taint entre lectures C_Spell
local function ScanLiveSwipeState()
  RecycleInto(_liveSwipeState)
  if not (C_Spell and C_Spell.GetSpellCooldown and C_Spell.GetSpellCooldownDuration) then return end
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    local sid = slot and slot.currentSpellID
    if sid and not _liveSwipeState[sid] then
      local okCD, cd     = pcall(C_Spell.GetSpellCooldown, sid)
      local okDur, durObj = pcall(C_Spell.GetSpellCooldownDuration, sid)
      local entry = PooledTable()
      entry.isActive = (okCD and CDInfoIsRealCD(cd, sid)) or false
      entry.onGCD    = okCD and CDInfoNativeOnGCD(cd) or nil
      entry.durObj   = (okDur and durObj) or nil
      -- Sort a override (ex. Brasier voltaique) : le vrai CD peut etre porte par l'id de base alors
      -- que l'id affiche ne montre que le GCD.
      local base = overrideToBase[sid]
      if base and base ~= sid and entry.onGCD ~= false then
        local okB, cdB = pcall(C_Spell.GetSpellCooldown, base)
        if okB and cdB and CDInfoNativeOnGCD(cdB) == false and cdB.isActive then
          local okDB, durB = pcall(C_Spell.GetSpellCooldownDuration, base)
          entry.isActive = true
          entry.onGCD = false
          if okDB and durB then entry.durObj = durB end
        end
      end
      _liveSwipeState[sid] = entry
    end
  end
end

-- Barre reellement affichee (le masquage passe par l'alpha des conteneurs, IsVisible reste vrai) :
-- hors de ce cas, aucun scan ne sert a rien et chaque passe alloue du garbage.
local function PBDisplayed()
  return (leftContainer and leftContainer:GetAlpha() > 0)
      or (rightContainer and rightContainer:GetAlpha() > 0)
end

-- Polling : scan les highlights et met a jour les 4 slots
local function PollSlots()
  if testMode then return end
  if not PBDisplayed() then return end
  -- Skip si aucun conteneur visible : pas la peine de scanner les glows
  if (not leftContainer or not leftContainer:IsVisible()) and
     (not rightContainer or not rightContainer:IsVisible()) then
    return
  end
  -- ScanCooldownViewer() tourne sur son propre ticker isole (voir StartPolling)
  local glowedSpells = CollectGlowedSpells()
  local procAllowed = ProcGlowAllowed()
  for i = 1, MAX_SLOTS do
    if slotFrames[i] and slotFrames[i]:IsShown() then
      UpdateSlot(slotFrames[i], glowedSpells, procAllowed)
    end
  end
end

-- /aishmem bench : passes du polling mesurees isolement (cf. Modules/MemDiag.lua)
PriorityBar._memBench = {
  displayed = function() return PBDisplayed() and true or false end,
  PollSlots = PollSlots,
  ScanCooldownViewer = ScanCooldownViewer,
  ScanSpellUsable = ScanSpellUsable,
  ScanLiveSwipeState = ScanLiveSwipeState,
}

local function StartPolling()
  if pollTicker then return end
  pollTicker = ns.NewTicker(0.15, PollSlots)
  -- Ticker isolé pour le scan CDViewer : évite la propagation de taint vers PollSlots
  if not cdViewerTicker then
    local skipOOC = false
    cdViewerTicker = ns.NewTicker(0.15, function()
      if not PBDisplayed() then return end
      -- Hors combat : un passage sur deux (0,3 s). Ces lectures C_Spell renvoient des tables neuves a chaque
      -- appel (~6 Ko par passe). En combat, cadence pleine : aucune perte de reactivite.
      if not InCombatLockdown() then
        skipOOC = not skipOOC
        if skipOOC then return end
      end
      ScanCooldownViewer()
      ScanSpellUsable()
      if CD_SWIPE_ISOLATION_ENABLED then ScanLiveSwipeState() end
    end)
  end
  Debug("Polling started")
end

local function StopPolling()
  if pollTicker then pollTicker:Cancel(); pollTicker = nil end
  if cdViewerTicker then cdViewerTicker:Cancel(); cdViewerTicker = nil end
  Debug("Polling stopped")
end

-- Helpers Show/Hide conteneurs. SetSlotsMouseEnabled : sync EnableMouse avec la visibilité (sinon tooltip au survol même masqué)
local function SetSlotsMouseEnabled(enabled)
  -- EnableMouse protégé : skip si InCombatLockdown (cutscenes), rattrapé au prochain UpdateVisibility OOC
  if InCombatLockdown() then return end
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot then slot:EnableMouse(enabled) end
  end
end

local function SafeShowContainers()
  if leftContainer  then leftContainer:SetAlpha(1)  end
  if rightContainer then rightContainer:SetAlpha(1) end
  SetSlotsMouseEnabled(true)
end

local function SafeHideContainers()
  if leftContainer  then leftContainer:SetAlpha(0)  end
  if rightContainer then rightContainer:SetAlpha(0) end
  SetSlotsMouseEnabled(false)
end

-- Visibilité pure Lua (même pattern que ResourceCircle) :
-- ShouldShow → lastVisState debounce → AnimatePB fade
local pbLastVisState       = nil   -- true/false/nil — dernier état connu
local pbHiddenForSkyriding = false -- masqué explicitement pour le skyriding
local pbHiddenForGui       = false -- masqué quand le panneau Animations 3D est ouvert
local pbForcedForGui       = false -- apercu force depuis le GUI (page Barres de vie) : passe outre les regles de visibilite

-- Hors combat : rattrape les slots masques par opacite pendant le combat (encore affiches, donc cliquables)
-- et la souris des slots, que le debounce de UpdateVisibility ne resynchronise pas si l'etat n'a pas change.
local function SyncSlotsOOC()
  if InCombatLockdown() then return end
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot and slot._hidden and slot:IsShown() and not PBEdit.HasStealth(slot) then slot:SetAlpha(1); slot:Hide() end
  end
  SetSlotsMouseEnabled(pbLastVisState == true)
end

local function PBShouldShow()
  if pbHiddenForGui       then return false end
  local cfg = ns.GetCfg("priorityBar") or {}
  if cfg.enabled == false then return false end
  if pbForcedForGui       then return true end
  if pbHiddenForSkyriding then return false end
  if ns.IsInBlockedState() then return false end
  if dragEnabled or PBEdit.on then return true end
  -- Furtivite : la visibilite du Mode furtif remplace les regles ci-dessous
  local ov = ns.StealthVisOverride and ns.StealthVisOverride("priority")
  if ov ~= nil then return ov end
  -- "Toujours actif en instance" : ignore les transitions combat tant qu'on
  -- est en donjon/raid (ns.inInstance, cf. Core.lua).
  if cfg.alwaysInInstance and ns.inInstance then return true end
  local vMode = cfg.visibilityMode or "combat"
  if vMode == "always" then return true end
  -- Regle commune du mode "Cible uniquement", cf. ns.ShouldShowForTargetMode
  if vMode == "target"  then return ns.ShouldShowForTargetMode() end
  -- "combat"
  return UnitAffectingCombat("player") and true or false
end

-- Remonte un spellID configure vers le rang le plus eleve actuellement appris. La configuration
-- garde le choix d'origine ; seule la resolution au moment de l'usage change. Sans cela, un sort
-- place dans un slot resterait bloque sur le rang connu le jour ou il a ete choisi -- et la macro
-- du bouton lancerait ce vieux rang, avec son cout et ses degats d'alors.
-- Appelee uniquement hors combat depuis ConfigureSlots, comme le reste de la configuration.
local function ResolveSlotSpellIDs(ids)
  -- Rangs de sorts : Forever uniquement. En Retail deux sorts distincts peuvent partager nom et
  -- icone, on ne touche donc pas a la configuration.
  if not ns.IsForever then return ids end
  if type(ids) ~= "table" or #ids == 0 then return ids end
  if not (ns.SpellIdentityKey and PriorityBar.GetSpecSpells) then return ids end

  -- GetSpecSpells est deja regroupe par sort et conserve le rang le plus eleve : il fait office
  -- d'index "identite -> meilleur rang connu".
  local best = {}
  for _, e in ipairs(PriorityBar.GetSpecSpells()) do
    local key = e.id and ns.SpellIdentityKey(e.id)
    if key then
      local cur = best[key]
      if not cur or e.id > cur then best[key] = e.id end
    end
  end

  local out, changed = {}, false
  for i, id in ipairs(ids) do
    local key = ns.SpellIdentityKey(id)
    local up = key and best[key]
    out[i] = up or id
    if up and up ~= id then changed = true end
  end
  if changed then Debug("Slots : rangs remontes vers les sorts les plus recents") end
  return out
end

local function AnimatePB(shouldShow)
  if pbFadeTicker then pbFadeTicker:Cancel(); pbFadeTicker = nil end
  SetSlotsMouseEnabled(shouldShow)
  if shouldShow then
    -- Déjà complètement visible : rien à faire
    if leftContainer and leftContainer:GetAlpha() >= 1 then return end
    if leftContainer  then leftContainer:SetAlpha(0)  end
    if rightContainer then rightContainer:SetAlpha(0) end
    local _t0 = GetTime()
    pbFadeTicker = ns.NewTicker(0.016, function()
      local _p = math.min((GetTime() - _t0) / 0.35, 1)
      local _a = 1 - (1 - _p)^3
      if leftContainer  then leftContainer:SetAlpha(_a)  end
      if rightContainer then rightContainer:SetAlpha(_a) end
      if _p >= 1 then pbFadeTicker:Cancel(); pbFadeTicker = nil end
    end)
  else
    -- Déjà complètement caché : rien à faire
    if leftContainer and leftContainer:GetAlpha() <= 0 then return end
    if leftContainer  then leftContainer:SetAlpha(1)  end
    if rightContainer then rightContainer:SetAlpha(1) end
    local _t0 = GetTime()
    pbFadeTicker = ns.NewTicker(0.016, function()
      local _p = math.min((GetTime() - _t0) / 0.35, 1)
      local _a = (1 - _p)^3
      if leftContainer  then leftContainer:SetAlpha(_a)  end
      if rightContainer then rightContainer:SetAlpha(_a) end
      if _p >= 1 then
        pbFadeTicker:Cancel(); pbFadeTicker = nil
        if leftContainer  then leftContainer:SetAlpha(0)  end
        if rightContainer then rightContainer:SetAlpha(0) end
      end
    end)
  end
end

function PriorityBar.SetSkyridingActive(active)
  if not leftContainer then return end
  pbHiddenForSkyriding = active
  -- Pas de reset de pbLastVisState : le debounce de UpdateVisibility
  -- détecte naturellement le changement via PBShouldShow().
  PriorityBar.UpdateVisibility()
end

function PriorityBar.SetGuiHidden(on)
  if not leftContainer then return end
  pbHiddenForGui = on
  pbLastVisState = nil  -- forcer UpdateVisibility à réévaluer
  PriorityBar.UpdateVisibility()
end

-- Apercu force depuis le GUI : la barre reste visible quelles que soient ses regles (combat, cible, furtivite...)
function PriorityBar.SetGuiForced(on)
  if not leftContainer then return end
  pbForcedForGui = on and true or false
  pbLastVisState = nil
  PriorityBar.UpdateVisibility()
end

function PriorityBar.UpdateVisibility()
  if not leftContainer then return end
  local shouldShow = PBShouldShow()
  if shouldShow == pbLastVisState then return end
  pbLastVisState = shouldShow
  AnimatePB(shouldShow)
end

-- Configuration des slots
function PriorityBar.ConfigureSlots(slotConfigs)
  if InCombatLockdown() then
    Debug("ConfigureSlots skipped (in combat)")
    return
  end
  local layoutDef = GetCurrentLayoutDef()
  local totalSlots = layoutDef and layoutDef.totalSlots or 4
  for i = 1, MAX_SLOTS do
    local slotCfg = slotConfigs and slotConfigs[i]
    if i <= totalSlots and slotCfg and slotFrames[i] then
      local rawIDs = slotCfg.spellIDs or {}
      local resolvedIDs = ResolveSlotSpellIDs(rawIDs)
      -- Sorts Camouflage : reportes sur les IDs resolus (meme index), classes concernees seulement
      local set
      if slotCfg.stealth and PBEdit.StealthClass() then
        for k, id in ipairs(rawIDs) do
          if slotCfg.stealth[id] then set = set or {}; set[resolvedIDs[k]] = true end
        end
      end
      slotFrames[i]._stealthSet = set
      -- Forever : sorts "Glow si disponible", reportes de la meme facon
      local rset
      if slotCfg.ready and ns.IsForever then
        for k, id in ipairs(rawIDs) do
          if slotCfg.ready[id] then rset = rset or {}; rset[resolvedIDs[k]] = true end
        end
      end
      slotFrames[i]._readySet = rset
      slotFrames[i]._allIDs = resolvedIDs
      PBEdit.StealthFilter(slotFrames[i])
      slotFrames[i].slotName = slotCfg.name or ("Slot " .. i)
      -- Reset glow
      slotFrames[i].isHighlighted = true
      StopSlotGlow(slotFrames[i])

      -- Configurer le SecureActionButton (hors combat seulement) : macro du sort affiche d'abord,
      -- puis des autres sorts du slot (cf. PBEdit.ApplyMacro)
      PBEdit.ApplyMacro(slotFrames[i])

      -- Afficher le premier sort par defaut
      if #slotFrames[i].spellIDs > 0 then
        local defaultID = slotFrames[i].spellIDs[1]
        if C_Spell and C_Spell.GetOverrideSpell then
          local ok, ov = pcall(C_Spell.GetOverrideSpell, defaultID)
          if ok and ov and ov ~= defaultID and ov > 0 then defaultID = ov end
        end
        ClearPlaceholder(slotFrames[i])
        local tex = GetSpellIcon(defaultID)
        if tex then
          slotFrames[i].icon:SetTexture(tex)
          slotFrames[i].currentSpellID = defaultID
        end
        -- S'assurer que le slot est visible (peut avoir été caché sur un profil précédent)
        slotFrames[i]._hidden = false
        slotFrames[i]:SetAlpha(1)
        slotFrames[i]:Show()
      elseif PBEdit.HasStealth(slotFrames[i]) then
        -- Que des sorts Camouflage, hors furtivite : masque par l'opacite (cf. SlotHide)
        ClearPlaceholder(slotFrames[i])
        slotFrames[i].currentSpellID = nil
        slotFrames[i]._hidden = true
        slotFrames[i]:SetAlpha(0)
        slotFrames[i]:Show()
      else
        -- Slot sans sort : masque, ou icone neutre si le panneau de reglages est ouvert
        ClearSlotCDMSubscription(slotFrames[i])
        slotFrames[i].currentSpellID = nil
        ApplyEmptySlot(slotFrames[i], i, PanelOpen())
      end
      Debug("Slot " .. i .. " configured: " .. (slotCfg.name or "?") .. " (" .. #(slotCfg.spellIDs or {}) .. " spells)")
    elseif slotFrames[i] then
      -- Aucune config pour ce slot dans le profil courant : vider et cacher
      slotFrames[i].spellIDs       = {}
      slotFrames[i]._allIDs        = nil
      slotFrames[i]._stealthSet    = nil
      slotFrames[i]._readySet      = nil
      slotFrames[i]:SetAlpha(1)
      slotFrames[i].slotName       = "Slot " .. i
      ClearSlotCDMSubscription(slotFrames[i])
      slotFrames[i].currentSpellID = nil
      slotFrames[i].icon:SetTexture(nil)
      slotFrames[i].isHighlighted  = true
      StopSlotGlow(slotFrames[i])
      slotFrames[i]:SetAttribute("type",      nil)
      slotFrames[i]:SetAttribute("macrotext", "")
      ApplyEmptySlot(slotFrames[i], i, PanelOpen())
    end
  end
  -- Les spellIDs sont maintenant à jour : reconstruire le cache des sorts appris
  -- immédiatement (ConfigureSlots est toujours appelé hors combat).
  RebuildLearnedCache()
  PBEdit.RefreshAllMacros()
end

-- API publique
-- Exposer slotFrames pour le debug (/aishdebug pbslots)
PriorityBar._debug_slotFrames = slotFrames
-- Exposer les tables internes pour le debug (/aishdebug pbcharges)
PriorityBar._debug_internals = {
  chargeCache      = chargeCache,
  overrideToBase   = overrideToBase,
  estimatedCharges = estimatedCharges,
  _cdViewerState   = _cdViewerState,
  spellCDBase      = spellCDBase,
  _realCDEndTimes  = _realCDEndTimes,
  SecretToNumber   = SecretToNumber,
}
-- _cdViewerAvail est un boolean plain → getter pour accès live
PriorityBar._debug_getCdViewerAvail = function() return _cdViewerAvail end

-- Helpers pour /aish charges : accès aux tables internes depuis le slash command.
function PriorityBar._GetCachedBtn(spellID)
  return cachedSpellToButton and cachedSpellToButton[spellID] or nil
end
function PriorityBar._GetLiveCharge(btn)
  return liveChargeByButton and liveChargeByButton[btn] or nil
end
function PriorityBar._GetEstimated(spellID)
  return estimatedCharges and estimatedCharges[spellID] or nil
end
function PriorityBar._GetMaxCharges(spellID)
  return chargeCache and chargeCache[spellID] or nil
end
function PriorityBar._GetLiveByID(spellID)
  return liveChargesByID and liveChargesByID[spellID] or nil
end
function PriorityBar._GetChargesStats()
  return _chargesStats
end
function PriorityBar._GetActionSlot(spellID)
  return cachedSpellToAction and cachedSpellToAction[spellID] or nil
end

-- Dump instantané de chaque slot référençant spellID (index, visible, currentSpellID, isChargeSpell détecté).
function PriorityBar._DumpSlotsForSpell(spellID)
  print("|cff00ccff  -- Slots PB référençant " .. tostring(spellID) .. " --|r")
  local anyFound = false
  for i, slot in ipairs(slotFrames or {}) do
    if slot and slot.spellIDs then
      local hit = false
      for _, sid in ipairs(slot.spellIDs) do
        if sid == spellID then hit = true; break end
      end
      if hit then
        anyFound = true
        local displayed = slot.currentSpellID
        local base      = overrideToBase[displayed] or displayed
        local isChargeSpell = chargeCache[displayed] or chargeCache[base]
        local chargeSid = (chargeCache[displayed] and displayed)
                       or (chargeCache[base] and base)
                       or nil
        -- Si pas de match direct, tenter override live (comme dans le render)
        if not isChargeSpell and C_Spell and C_Spell.GetOverrideSpell then
          for _, sid in ipairs(slot.spellIDs) do
            if chargeCache[sid] then
              local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
              if ok and ov and ov == displayed then
                isChargeSpell = true; chargeSid = sid; break
              end
            end
          end
        end
        local chText = "—"
        if slot.chargeText then
          chText = (slot.chargeText:IsShown() and (slot.chargeText:GetText() or "")) or "hidden"
        end
        print(string.format("  slot%d visible=%s current=%s base=%s isCharge=%s chSid=%s chargeText=%s",
          i, tostring(slot:IsShown()), tostring(displayed), tostring(base),
          tostring(isChargeSpell and true or false), tostring(chargeSid), tostring(chText)))
      end
    end
  end
  if not anyFound then
    print("  (aucun slot PB ne contient ce spellID)")
  end
end

-- ═══ GLISSER-DEPOSER : edition de la barre depuis le grimoire ═══════════════════════════════
-- Grimoire ouvert : la barre s'affiche (apercu + emplacements vides) et accepte les sorts qu'on y
-- depose, avec le meme effet que le menu "+ Ajouter un sort" (PriorityBar.SetSlotSpells) :
--   * depot d'un sort du grimoire sur un slot  -> ajoute au slot, sans remplacer les sorts deja la
--   * glisser un slot sur un autre             -> deplace le sort
--   * glisser un slot hors de la barre         -> retire le sort
-- Seuls les sorts proposes par le menu (PriorityBar.GetSpecSpells : sorts actifs de la spe) sont acceptes.
-- Une zone de depot non securisee recouvre chaque slot pendant l'edition : elle intercepte les clics
-- (sinon appuyer sur un slot pour le glisser lancerait le sort) et se cache en combat.
local function BuildSlotMacro(slot, startAt)
  local ids = slot._allIDs or slot.spellIDs or {}
  -- Sorts Camouflage : leur ligne ne vaut qu'en furtivite ([stealth]). Voleur : Danse de l'ombre et
  -- Subterfuge ne passent pas IsStealthed() mais activent la barre "bonus" (cf. ns.IsPlayerStealthed).
  local stSet = PBEdit.HasStealth(slot) and slot._stealthSet or nil
  local isRogue = (ns._playerClass or select(2, UnitClass("player"))) == "ROGUE"
  -- Ordre de PRIORITE de la config (le meme que celui du sort affiche par defaut). Un ordre calque sur le
  -- sort affiche au moment du calcul se figeait des l'entree en combat (SetAttribute est interdit) et le
  -- clic lancait alors un autre sort que celui montre. Les sorts non appris sont ecartes (cache des sorts
  -- appris) et chaque ligne porte [known:...] : jamais de /cast sur un sort que le joueur n'a pas.
  -- Avec des sorts Camouflage, ceux-ci passent en tete : en furtivite ils restent prioritaires, les autres
  -- sorts (lancables aussi en furtivite) suivent ; hors furtivite leurs lignes sont ignorees.
  local cacheReady = learnedBuilt
  local list = {}
  for pass = 1, stSet and 2 or 1 do
    for _, sid in ipairs(ids) do
      if (not cacheReady or learnedSpells[sid]) and (not stSet or (stSet[sid] == true) == (pass == 1)) then
        list[#list + 1] = sid
      end
    end
  end
  local lines, seen, firstName = {}, {}, nil
  local n = #list
  local start = startAt or 1
  for k = 0, n - 1 do
    local sid = list[((start - 1 + k) % n) + 1]
    local name = GetSpellName(sid)
    if name and name ~= ("Spell#" .. tostring(sid)) and not seen[name] then
      seen[name] = true
      local k = "known:" .. name
      local cond = "[" .. k .. "]"
      if stSet and stSet[sid] then
        cond = isRogue and ("[" .. k .. ",stealth][" .. k .. ",bonusbar]") or ("[" .. k .. ",stealth]")
      end
      lines[#lines + 1] = "/cast " .. cond .. " " .. name
      firstName = firstName or name
    end
  end
  return table.concat(lines, "\n"), #lines, firstName, n
end

-- Pose la macro du bouton securise (hors combat ; sinon repoussee a la fin du combat)
function PBEdit.ApplyMacro(slot)
  if InCombatLockdown() then slot._macroDirty = true; return end
  slot._macroDirty = nil
  local text, n, _, count = BuildSlotMacro(slot, 1)
  if n > 0 then
    slot:SetAttribute("type", "macro")
    slot:SetAttribute("macrotext", text)
  else
    slot:SetAttribute("type", nil)
    slot:SetAttribute("macrotext", nil)
  end
  -- En combat une macro ne peut plus changer : le clic gauche suit la priorite de la config. Les clics
  -- droit / milieu partent du 2e / 3e sort, pour lancer directement un autre sort du slot (ex. celui qui
  -- est mis en avant alors que le premier est en recharge).
  slot._altNames = nil
  for button = 2, 3 do
    local t, m, name = nil, 0, nil
    if count >= button then t, m, name = BuildSlotMacro(slot, button) end
    if m > 0 then
      slot:SetAttribute("type" .. button, "macro")
      slot:SetAttribute("macrotext" .. button, t)
      slot._altNames = slot._altNames or {}
      slot._altNames[button] = name
    else
      slot:SetAttribute("type" .. button, nil)
      slot:SetAttribute("macrotext" .. button, nil)
    end
  end
end

-- Recalcule la macro de tous les slots (hors combat) : apres un changement de sorts appris ou de config
function PBEdit.RefreshAllMacros()
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    local ids = slot and (slot._allIDs or slot.spellIDs)
    if ids and #ids > 0 then PBEdit.ApplyMacro(slot) end
  end
end

--- Classe qui a des sorts Camouflage (Voleur, Druide)
function PBEdit.StealthClass()
  local cls = ns._playerClass or select(2, UnitClass("player"))
  return cls == "ROGUE" or cls == "DRUID"
end
PriorityBar.StealthClass = PBEdit.StealthClass

-- Entree / sortie de furtivite (cf. StealthMode.lua) : chaque slot a sorts Camouflage bascule de liste. Possible en
-- combat : seul l'affichage change, la macro departage deja les deux etats.
function PBEdit.OnStealthChanged(v)
  PBEdit.stealthed = v and true or false
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if PBEdit.HasStealth(slot) then
      PBEdit.StealthFilter(slot)
      if #slot.spellIDs == 0 then
        SlotHide(slot); slot._hidden = true
      elseif slot._hidden then
        slot._hidden = false
        SlotShow(slot)
      end
    end
  end
end
if ns.CallbackRegistry then ns.CallbackRegistry:Register("StealthMode.Changed", PBEdit.OnStealthChanged) end

local function CursorSpell()
  local kind, a, b, c, d = GetCursorInfo()
  if kind ~= "spell" then return nil end
  if b == "pet" or (Enum.SpellBookSpellBank and b == Enum.SpellBookSpellBank.Pet) then return nil end
  local sid = type(c) == "number" and c or nil
  local base = type(d) == "number" and d or nil
  if not sid and a and b and C_SpellBook and C_SpellBook.GetSpellBookItemInfo then
    local ok, info = pcall(C_SpellBook.GetSpellBookItemInfo, a, b)
    if ok and info then sid, base = info.spellID, info.actionID end
  end
  return sid, base
end

-- Sort compatible = present dans la liste du menu. Renvoie l'ID a enregistrer (celui de la liste), ou nil.
local function CompatibleSpellID(sid, base)
  if not sid then return nil end
  local byID, byName = {}, {}
  local byOverride = {}
  for _, e in ipairs(PriorityBar.GetSpecSpells()) do
    byID[e.id] = true
    if e.name then byName[e.name] = e.id end
    -- Override actif de l'entree (talent Apex, ex. Malediction des satyres) : le curseur porte l'ID de
    -- l'override, absent de la liste qui garde l'ID du grimoire
    if C_Spell and C_Spell.GetOverrideSpell then
      local ok, ov = pcall(C_Spell.GetOverrideSpell, e.id)
      if ok and ov and ov ~= e.id and ov > 0 then
        byOverride[ov] = e.id
        local ovName = GetSpellName(ov)
        if ovName and not byName[ovName] then byName[ovName] = e.id end
      end
    end
  end
  if byID[sid] then return sid end
  if base and byID[base] then return base end
  if byOverride[sid] then return byOverride[sid] end
  if FindBaseSpellByID then
    local ok, b = pcall(FindBaseSpellByID, sid)
    if ok and b and byID[b] then return b end
  end
  local nm = GetSpellName(sid)
  return nm and byName[nm] or nil  -- rangs (Forever) / sorts remplaces par une aura
end

local function SlotIDs(slotIndex)
  local slots = PriorityBar.GetCurrentSpecSlots()
  local cfgSlot = slots and slots[slotIndex]
  return { unpack(cfgSlot and cfgSlot.spellIDs or {}) }
end

local function Notify()
  -- Meme signal que le changement de spe : le menu reconstruit l'editeur de slots et les cartes
  if ns.CallbackRegistry then ns.CallbackRegistry:Trigger("PriorityBar.SpecChanged") end
end

-- Le nouveau sort passe EN PREMIER (priorite maximale) ; l'ordre se reprend ensuite dans le menu
local function AddToSlot(slotIndex, sid)
  local ids = SlotIDs(slotIndex)
  for _, ex in ipairs(ids) do if ex == sid then return false end end
  table.insert(ids, 1, sid)
  PriorityBar.SetSlotSpells(slotIndex, ids)
  return true
end

local function RemoveFromSlot(slotIndex, sid)
  local ids = SlotIDs(slotIndex)
  for i = #ids, 1, -1 do if ids[i] == sid then table.remove(ids, i) end end
  PriorityBar.SetSlotSpells(slotIndex, ids)
end

local function RejectDrop()
  ClearCursor()
  if UIErrorsFrame then UIErrorsFrame:AddMessage(L["PB_DROP_INCOMPATIBLE"], 1, 0.2, 0.2) end
end

function PBEdit.OnReceive(slot)
  if not PBEdit.on or InCombatLockdown() then return end
  -- Glisser d'un slot de la barre : gere par PBEdit.OnDragStop (icone de glisser maison)
  if PBEdit.drag then return end
  -- Depuis le grimoire
  local sid, base = CursorSpell()
  if not sid then return end
  local id = CompatibleSpellID(sid, base)
  if not id then RejectDrop(); return end
  AddToSlot(slot.slotIndex, id)
  ClearCursor()
  Notify()
end

-- Sort enregistre correspondant a ce qu'affiche le slot
local function StoredIDOfSlot(slot)
  local ids = slot.spellIDs or {}
  local cur = slot.currentSpellID
  if cur then
    for _, sid in ipairs(ids) do
      if sid == cur or overrideToBase[cur] == sid or overrideToBase[sid] == cur then return sid end
    end
  end
  return ids[1]
end

-- Retour visuel : "+" vert et lueur sur le slot survole quand on s'apprete a y ajouter un sort
local function SetZoneHint(z, on)
  if not z then return end
  if on then
    if not z.hintGlow then
      z.hintGlow = z:CreateTexture(nil, "OVERLAY")
      z.hintGlow:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
      z.hintGlow:SetBlendMode("ADD")
      z.hintGlow:SetPoint("CENTER")
      z.hintGlow:SetVertexColor(0.3, 1, 0.4, 0.9)
      z.hintPlus = z:CreateFontString(nil, "OVERLAY")
      z.hintPlus:SetFont(ns.FONT_FALLBACK, 24, "OUTLINE")
      z.hintPlus:SetPoint("CENTER", z, "TOPRIGHT", -2, -2)
      z.hintPlus:SetTextColor(0.3, 1, 0.4, 1)
      z.hintPlus:SetText("+")
    end
    local w = z:GetWidth()
    z.hintGlow:SetSize(w * 1.9, w * 1.9)
    z.hintGlow:Show()
    z.hintPlus:Show()
  elseif z.hintGlow then
    z.hintGlow:Hide()
    z.hintPlus:Hide()
  end
end

-- Un depot est-il possible ici ? (sort du grimoire compatible, ou sort d'un autre slot de la barre)
local function ZoneAccepts(slot)
  if PBEdit.drag then return PBEdit.drag.slot ~= slot end
  local sid, base = CursorSpell()
  return sid ~= nil and CompatibleSpellID(sid, base) ~= nil
end

function PBEdit.RefreshHint()
  local z = PBEdit.hover
  if not z then return end
  SetZoneHint(z, z:IsShown() and ZoneAccepts(z._slot))
end

-- Icone de glisser maison (et non le curseur du jeu, toujours dessine par-dessus nos frames) : elle suit le
-- curseur, porte la croix rouge DEVANT elle quand on est hors de la barre, et allume le "+" du slot survole.
local function ZoneUnderCursor()
  for i = 1, MAX_SLOTS do
    local sl = slotFrames[i]
    local z = sl and sl._dropZone
    if z and z:IsShown() and ns.IsFrameMouseOver(z) then return z end
  end
  return nil
end

local function EnsureDragIcon()
  if PBEdit.dragIcon then return PBEdit.dragIcon end
  local f = CreateFrame("Frame", nil, UIParent)
  f:SetSize(38, 38)
  f:SetFrameStrata("TOOLTIP")
  f:SetFrameLevel(100)
  f.icon = f:CreateTexture(nil, "ARTWORK")
  f.icon:SetAllPoints()
  f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
  -- Croix rouge : calque au-dessus de l'icone, dans un sous-frame de niveau superieur
  local cf = CreateFrame("Frame", nil, f)
  cf:SetAllPoints()
  cf:SetFrameLevel(f:GetFrameLevel() + 5)
  f.cross = cf:CreateTexture(nil, "OVERLAY")
  f.cross:SetSize(40, 40)
  f.cross:SetPoint("CENTER")
  f.cross:SetTexture("Interface\\RaidFrame\\ReadyCheck-NotReady")
  f:SetScript("OnUpdate", function(self)
    local d = PBEdit.drag
    if not d then self:Hide(); return end
    local cx, cy = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", cx / s, cy / s)
    local z = ZoneUnderCursor()
    self.cross:SetShown(z == nil)
    -- "+" sur un AUTRE slot (le curseur du jeu n'est pas pris pendant ce glisser : pas de survol natif)
    local target = (z and z._slot ~= d.slot) and z or nil
    if self._hinted ~= target then
      if self._hinted then SetZoneHint(self._hinted, false) end
      if target then SetZoneHint(target, true) end
      self._hinted = target
    end
  end)
  f:Hide()
  PBEdit.dragIcon = f
  return f
end

function PBEdit.OnDragStart(slot)
  if not PBEdit.on or InCombatLockdown() then return end
  local id = StoredIDOfSlot(slot)
  if not id then return end
  PBEdit.drag = { slot = slot, id = id }
  local f = EnsureDragIcon()
  f.icon:SetTexture(GetSpellIcon(id) or slot.icon:GetTexture())
  f:Show()
end

function PBEdit.OnDragStop(slot)
  local d = PBEdit.drag
  if not d or d.slot ~= slot then return end
  PBEdit.drag = nil
  local f = PBEdit.dragIcon
  local target = ZoneUnderCursor()
  if f then
    if f._hinted then SetZoneHint(f._hinted, false); f._hinted = nil end
    f:Hide()
  end
  if InCombatLockdown() then return end
  if not target then
    -- Lache hors de la barre : le sort est retire
    RemoveFromSlot(slot.slotIndex, d.id)
    Notify()
  elseif target._slot ~= slot then
    -- Lache sur un autre slot : deplace (en tete du slot cible)
    RemoveFromSlot(slot.slotIndex, d.id)
    AddToSlot(target._slot.slotIndex, d.id)
    Notify()
  end
end

-- Zone de depot d'un slot : creee a la demande, cachee tant que l'edition est inactive
local function EnsureDropZone(slot)
  if slot._dropZone then return slot._dropZone end
  local z = CreateFrame("Button", nil, slot)
  z:SetAllPoints(slot)
  z:SetFrameLevel(slot:GetFrameLevel() + 20)
  z:EnableMouse(true)
  z:RegisterForDrag("LeftButton")
  z:SetScript("OnDragStart", function() PBEdit.OnDragStart(slot) end)
  z:SetScript("OnDragStop", function() PBEdit.OnDragStop(slot) end)
  z:SetScript("OnReceiveDrag", function() PBEdit.OnReceive(slot) end)
  z:SetScript("OnMouseUp", function()
    -- Un clic simple avec un sort au curseur depose aussi (comme sur une barre d'action)
    if GetCursorInfo() then PBEdit.OnReceive(slot) end
  end)
  -- Infobulle du slot : on renvoie vers le script d'origine
  z._slot = slot
  z:SetScript("OnEnter", function(self)
    PBEdit.hover = self
    PBEdit.RefreshHint()
    local h = slot:GetScript("OnEnter"); if h then h(slot) end
  end)
  z:SetScript("OnLeave", function(self)
    if PBEdit.hover == self then PBEdit.hover = nil end
    SetZoneHint(self, false)
    local h = slot:GetScript("OnLeave"); if h then h(slot) end
  end)
  z:SetScript("OnHide", function(self) SetZoneHint(self, false) end)
  z:Hide()
  slot._dropZone = z
  return z
end

local function ShowDropZones(on)
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot then
      local z = EnsureDropZone(slot)
      if on then z:Show() else z:Hide() end
    end
  end
end

-- Habillage de la barre pendant l'edition au grimoire : strata au-dessus du livre, grosse ombre grunge dessous,
-- titre ocre et filet lumineux, pour rester lisible sur les pages. Retire a la fermeture du grimoire.
local BOOK_STRATA = "FULLSCREEN_DIALOG"
local BOOK_TEX_DIR = "Interface\\AddOns\\AishCore\\Media\\UI\\"
local BOOK_OCRE = { 0.85, 0.65, 0.25 }
-- Atlas de la lueur sous le titre (blanc, teinte en ocre) ; liste pour pouvoir ajouter des replis
local BOOK_GLOW_ATLASES = { "pvpscoreboard-header-glow" }

-- Animation de l'habillage : l'ombre grossit, la lueur puis le titre montent depuis le bas (legerement
-- decales l'un de l'autre), le tout en fondu. Meme progression a l'ouverture et a la fermeture.
local BOOK_SHADOW1 = { -90, 25, 90, -70 }
local BOOK_SHADOW2 = { -55, 5, 55, -50 }
local BOOK_SLIDE = 24
-- Opacite des deux ombres du fond, en fraction de leur valeur de base (80 % : le parchemin reste lisible dessous)
local BOOK_SHADOW_OPACITY = 0.8
local BOOK_DELAY_GLOW, BOOK_DELAY_TITLE = 0.12, 0.28

local function BookElemProgress(p, delay)
  local v = (p - delay) / (1 - BOOK_DELAY_TITLE)
  if v < 0 then v = 0 elseif v > 1 then v = 1 end
  return 1 - (1 - v) * (1 - v)  -- ease out
end

local function ApplyBookAnim(b, p)
  local es = BookElemProgress(p, 0)
  local k = 0.35 + 0.65 * es
  b.shadow:SetAlpha(es * BOOK_SHADOW_OPACITY); b.shadow2:SetAlpha(es * BOOK_SHADOW_OPACITY)
  b.shadow:ClearAllPoints()
  b.shadow:SetPoint("TOPLEFT", b, "TOPLEFT", BOOK_SHADOW1[1] * k, BOOK_SHADOW1[2] * k)
  b.shadow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", BOOK_SHADOW1[3] * k, BOOK_SHADOW1[4] * k)
  b.shadow2:ClearAllPoints()
  b.shadow2:SetPoint("TOPLEFT", b, "TOPLEFT", BOOK_SHADOW2[1] * k, BOOK_SHADOW2[2] * k)
  b.shadow2:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", BOOK_SHADOW2[3] * k, BOOK_SHADOW2[4] * k)

  local et = BookElemProgress(p, BOOK_DELAY_TITLE)
  local eg = BookElemProgress(p, BOOK_DELAY_GLOW)
  local titleSlide = BOOK_SLIDE * (1 - et)
  b.title:SetAlpha(et)
  b.title:ClearAllPoints()
  b.title:SetPoint("TOP", b, "BOTTOM", 0, -28 - titleSlide)
  -- la lueur est ancree au titre : on retranche le glissement du titre pour qu'elle suive le sien
  local rel = BOOK_SLIDE * (1 - eg) - titleSlide
  if b.glow then
    b.glow:SetAlpha(eg)
    b.glow:ClearAllPoints()
    b.glow:SetPoint("CENTER", b.title, "TOP", 0, 28 + rel)
  end
  for _, ln in ipairs(b.lines or {}) do
    ln:SetAlpha(eg)
    ln:ClearAllPoints()
    ln:SetPoint(ln._pt, b.title, "TOP", 0, 4 + rel)
  end
end

local function FadeBackdrop(b, show)
  b._to = show and 1 or 0
  if show and not b:IsShown() then
    b._p = 0
    ApplyBookAnim(b, 0)
    b:Show()
  elseif not show and not b:IsShown() then
    return
  end
  if b._animating then return end
  b._animating = true
  b:SetScript("OnUpdate", function(self, el)
    local to = self._to
    local p = self._p or 0
    local step = el / (to == 1 and 0.5 or 0.3)
    if to == 1 then p = math.min(1, p + step) else p = math.max(0, p - step) end
    self._p = p
    ApplyBookAnim(self, p)
    if p == to then
      self:SetScript("OnUpdate", nil); self._animating = false
      if to == 0 then self:Hide() end
    end
  end)
end

local function EnsureBookBackdrop()
  if PBEdit.backdrop then return PBEdit.backdrop end
  local b = CreateFrame("Frame", nil, UIParent)
  b:SetFrameStrata(BOOK_STRATA)
  b:SetFrameLevel(40)
  b:EnableMouse(false)
  b:Hide()
  -- grosse ombre : deux couches pour assombrir franchement le parchemin
  b.shadow = b:CreateTexture(nil, "BACKGROUND", nil, 0)
  b.shadow:SetTexture(BOOK_TEX_DIR .. "ExtraBarGrungeSoft.tga")
  b.shadow:SetVertexColor(0, 0, 0, 0.7)
  b.shadow:SetPoint("TOPLEFT", b, "TOPLEFT", -90, 25)
  b.shadow:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 90, -70)
  b.shadow2 = b:CreateTexture(nil, "BACKGROUND", nil, 1)
  b.shadow2:SetTexture(BOOK_TEX_DIR .. "ExtraBarSoft.tga")
  b.shadow2:SetVertexColor(0, 0, 0, 0.55)
  b.shadow2:SetPoint("TOPLEFT", b, "TOPLEFT", -55, 5)
  b.shadow2:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 55, -50)
  -- titre
  b.title = b:CreateFontString(nil, "OVERLAY")
  b.title:SetFont(ns.FONT_FALLBACK, 17, "OUTLINE")
  b.title:SetTextColor(BOOK_OCRE[1], BOOK_OCRE[2], BOOK_OCRE[3])
  b.title:SetText(L["PB_BOOK_TITLE"])
  b.title:SetPoint("TOP", b, "BOTTOM", 0, -28)
  -- filet flou au-dessus du texte : trait net + halo, fondus sur les bords
  local function MakeLine(h, alpha)
    local t = b:CreateTexture(nil, "ARTWORK")
    t:SetHeight(h)
    t:SetWidth(280)
    t:SetPoint("BOTTOM", b.title, "TOP", 0, 4)
    local r, g, bl = BOOK_OCRE[1], BOOK_OCRE[2], BOOK_OCRE[3]
    if t.SetGradient and CreateColor then
      t:SetColorTexture(1, 1, 1, 1)
      -- moitie gauche/droite : on utilise deux textures par ligne (fondu vers le centre puis vers l'exterieur)
      t:SetWidth(170)
      t:ClearAllPoints()
      t:SetPoint("BOTTOMRIGHT", b.title, "TOP", 0, 4)
      t:SetGradient("HORIZONTAL", CreateColor(r, g, bl, 0), CreateColor(r, g, bl, alpha))
      b.lines = b.lines or {}
      t._pt = "BOTTOMRIGHT"; b.lines[#b.lines + 1] = t
      local t2 = b:CreateTexture(nil, "ARTWORK")
      t2:SetHeight(h); t2:SetWidth(170)
      t2:SetPoint("BOTTOMLEFT", b.title, "TOP", 0, 4)
      t2:SetColorTexture(1, 1, 1, 1)
      t2:SetGradient("HORIZONTAL", CreateColor(r, g, bl, alpha), CreateColor(r, g, bl, 0))
      t2._pt = "BOTTOMLEFT"; b.lines[#b.lines + 1] = t2
      return t2
    end
    t:SetColorTexture(r, g, bl, alpha * 0.7)
  end
  -- Lueur Blizzard (liseré sous le nom des persos a la selection de personnage) si un atlas candidat
  -- existe ; sinon repli sur le filet dessine a la main.
  local glowAtlas
  if C_Texture and C_Texture.GetAtlasInfo then
    for _, name in ipairs(BOOK_GLOW_ATLASES) do
      if C_Texture.GetAtlasInfo(name) then glowAtlas = name; break end
    end
  end
  if glowAtlas then
    b.glow = b:CreateTexture(nil, "ARTWORK")
    b.glow:SetAtlas(glowAtlas, true)
    b.glow:SetPoint("CENTER", b.title, "TOP", 0, 28)
    b.glow:SetWidth(360)
    b.glow:SetVertexColor(BOOK_OCRE[1], BOOK_OCRE[2], BOOK_OCRE[3], 1)
    b.glow:SetBlendMode("ADD")
  else
    -- plusieurs couches de plus en plus fines : bords du filet fondus, pas de delimitation nette
    MakeLine(16, 0.06)
    MakeLine(10, 0.1)
    MakeLine(5, 0.16)
    MakeLine(2, 0.45)
  end
  PBEdit.backdrop = b
  return b
end

-- Place l'habillage entre les deux conteneurs et monte barre + slots au-dessus du grimoire
local function ApplyBookStyle(on)
  if InCombatLockdown() then return end
  local b = EnsureBookBackdrop()
  local strata = on and BOOK_STRATA or "MEDIUM"
  for _, c in ipairs({ leftContainer, rightContainer }) do
    if c then c:SetFrameStrata(strata) end
  end
  for i = 1, MAX_SLOTS do
    local s = slotFrames[i]
    if s then s:SetFrameStrata(strata) end
  end
  if on and leftContainer and rightContainer then
    b:ClearAllPoints()
    b:SetPoint("TOPLEFT", leftContainer, "TOPLEFT", 0, 0)
    b:SetPoint("BOTTOMRIGHT", rightContainer, "BOTTOMRIGHT", 0, 0)
    FadeBackdrop(b, true)
  else
    FadeBackdrop(b, false)
  end
end

-- Active / coupe l'edition (grimoire ouvert / ferme)
function PBEdit.SetOn(on)
  local cfg = ns.GetCfg("priorityBar") or {}
  if on and cfg.enabled == false then return end
  PBEdit.on = on and true or false
  PBEdit.OnStealthChanged(PBEdit.stealthed)   -- edition : liste complete des slots a sorts Camouflage
  ShowDropZones(PBEdit.on and not InCombatLockdown())
  ApplyBookStyle(PBEdit.on)
  if on then
    PriorityBar.SetPreview(true)
    -- Slots dont aucun sort n'est appris (masques en temps normal) : visibles pendant l'edition, ce sont aussi
    -- des cibles de depot
    for i = 1, LayoutSlotCount() do
      local s = slotFrames[i]
      if s and s._hidden and #(s.spellIDs or {}) > 0 then s._hidden = false; s:Show() end
    end
  elseif not PanelOpen() then
    PriorityBar.SetPreview(false)
  end
  pbLastVisState = nil
  PriorityBar.UpdateVisibility()
end

function PriorityBar.SetSpellBookOpen(open)
  PBEdit.bookOpen = open and true or false
  if InCombatLockdown() then
    -- Ouverture en combat : ignoree, meme apres le combat (pas d'edition qui surgit grimoire ouvert).
    -- Fermeture en combat d'une edition deja active : rattrapee a la sortie du combat.
    PBEdit.pending = (not open and PBEdit.on) or nil
    return
  end
  PBEdit.pending = nil
  if not open and not PBEdit.on then return end
  PBEdit.SetOn(PBEdit.bookOpen)
end

-- Accroche l'ouverture / fermeture du grimoire (Retail : PlayerSpellsFrame.SpellBookFrame ; Forever : SpellBookFrame)
local function HookSpellBook()
  local fr = (_G.PlayerSpellsFrame and _G.PlayerSpellsFrame.SpellBookFrame) or _G.SpellBookFrame
  if not fr or fr._aishPBHooked then return fr ~= nil end
  fr._aishPBHooked = true
  fr:HookScript("OnShow", function() PriorityBar.SetSpellBookOpen(true) end)
  fr:HookScript("OnHide", function() PriorityBar.SetSpellBookOpen(false) end)
  if fr:IsShown() then PriorityBar.SetSpellBookOpen(true) end
  return true
end

function PBEdit.Setup()
  if PBEdit._setup then return end
  PBEdit._setup = true
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED")
  f:RegisterEvent("PLAYER_REGEN_DISABLED")
  f:RegisterEvent("PLAYER_REGEN_ENABLED")
  f:RegisterEvent("CURSOR_CHANGED")
  f:SetScript("OnEvent", function(_, event, arg1)
    if event == "CURSOR_CHANGED" then
      if PBEdit.on then
        PBEdit.RefreshHint()
      end
    elseif event == "ADDON_LOADED" then
      -- Le grimoire est un addon Blizzard charge a la demande
      if arg1 == "Blizzard_PlayerSpells" or arg1 == "Blizzard_SpellBook" then HookSpellBook() end
    elseif event == "PLAYER_REGEN_DISABLED" then
      -- Entree en combat grimoire ouvert : l'edition est coupee (dernier instant hors verrouillage,
      -- l'apercu peut encore etre retire) et reprend a la sortie du combat si le grimoire est toujours ouvert
      if PBEdit.on then
        PBEdit.SetOn(false)
        PBEdit.pending = PBEdit.bookOpen or nil
      end
    else -- PLAYER_REGEN_ENABLED
      for i = 1, MAX_SLOTS do
        local slot = slotFrames[i]
        if slot and slot._macroDirty then PBEdit.ApplyMacro(slot) end
      end
      if PBEdit.pending then
        PBEdit.pending = nil
        PBEdit.SetOn(PBEdit.bookOpen)
      elseif PBEdit.on then
        ShowDropZones(true)
      end
    end
  end)
  if not HookSpellBook() then
    -- Pas encore charge : ADDON_LOADED s'en charge ; filet apres le login
    C_Timer.After(3, HookSpellBook)
  end
end

function PriorityBar.Init()
  if initialized then return end
  initialized = true
  _initTime = GetTime()

  leftContainer = CreateContainer("AishCorePBLeft")
  rightContainer = CreateContainer("AishCorePBRight")

  slotFrames[1] = CreateSlotFrame(1, leftContainer)
  slotFrames[2] = CreateSlotFrame(2, leftContainer)
  slotFrames[3] = CreateSlotFrame(3, rightContainer)
  slotFrames[4] = CreateSlotFrame(4, rightContainer)
  -- Slots supplémentaires pour les layouts étendus (5-12)
  -- Initialement cachés ; LayoutSlots() les re-parentera et positionnera
  for i = 5, MAX_SLOTS do
    slotFrames[i] = CreateSlotFrame(i, leftContainer)
    slotFrames[i]:Hide()
  end

  LayoutSlots()   -- pose aussi les positions sauvegardees (AnchorContainers)

  -- Reancrage des conteneurs apres chaque ecran de chargement (entree d'instance...) et changement de taille /
  -- d'echelle d'ecran, en double (tout de suite et apres stabilisation). Conteneurs porteurs de boutons
  -- securises : en combat, reporte a la fin du combat.
  do
    local anchorPending = false
    local function Reanchor()
      if InCombatLockdown() then anchorPending = true; return end
      anchorPending = false
      PriorityBar.AnchorContainers()
    end
    local af = CreateFrame("Frame")
    af:RegisterEvent("PLAYER_ENTERING_WORLD")
    af:RegisterEvent("DISPLAY_SIZE_CHANGED")
    af:RegisterEvent("UI_SCALE_CHANGED")
    af:RegisterEvent("PLAYER_REGEN_ENABLED")
    af:SetScript("OnEvent", function(_, event)
      if event == "PLAYER_REGEN_ENABLED" then
        if anchorPending then Reanchor() end
        return
      end
      Reanchor()
      C_Timer.After(1.5, Reanchor)
    end)
  end

  -- Charger la config des slots selon la spec active
  C_Timer.After(0.1, function()
    local initSlots = PriorityBar.GetCurrentSpecSlots()
    PriorityBar.ConfigureSlots(initSlots)
  end)

  leftContainer:SetAlpha(0)
  rightContainer:SetAlpha(0)

  -- Évaluation initiale de la visibilité (remplace RegisterCombatStateDriver)
  PriorityBar.UpdateVisibility()

  -- Edition par glisser-deposer depuis le grimoire
  PBEdit.Setup()

  -- Rebuild differe et unique des caches (cf. fin du handler ci-dessous)
  local _cacheRebuildQueued = false
  -- Barres ou talents changes depuis le dernier rebuild : la sortie de combat ne reconstruit les caches que dans ce cas
  -- (le rebuild systematique, en double, participait au freeze a chaque mob tue)
  local _cacheDirty = true
  local function FlushCacheRebuild()
    _cacheRebuildQueued = false
    if InCombatLockdown() then _cacheDirty = true; return end
    _cacheDirty = false
    RebuildSpellButtonCache()
    RebuildChargeCache()
    RebuildCooldownCache()
  end
  -- Page de la barre 1 changee par le module Barres d'actions (furtivite, formes) : apres les evenements de Blizzard
  if ns.CallbackRegistry then
    ns.CallbackRegistry:Register("ActionBars.PageChanged", function()
      if _cacheRebuildQueued then return end
      _cacheRebuildQueued = true
      C_Timer.After(0.1, FlushCacheRebuild)
    end)
  end

  -- Frame d'evenements pour reconstruire le cache bouton→sort hors combat
  local eventFrame = CreateFrame("Frame")
  eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
  eventFrame:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
  eventFrame:RegisterEvent("UPDATE_MACROS")
  eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
  eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
  -- Snapshot du cache au décollage Dragonriding : UNIT_POWER_BAR_SHOW (montée)/HIDE (dismount, restaure même en combat)
  eventFrame:RegisterUnitEvent("UNIT_POWER_BAR_SHOW", "player")
  eventFrame:RegisterUnitEvent("UNIT_POWER_BAR_HIDE", "player")
  -- UNIT_SPELLCAST_START : snapshot préventif avant tout cast (signal le plus précoce du montage), validé/écrasé ensuite
  eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
  -- UNIT_SPELLCAST_SUCCEEDED : savoir quand le joueur lance un sort.
  -- C'est le mecanisme PRINCIPAL pour detecter les CD en combat (event-driven).
  eventFrame:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
  -- SPELL_UPDATE_COOLDOWN : détecte les CD resets, géré par le polling suivant (SetCooldown(0,0) → un-desat)
  eventFrame:RegisterEvent("SPELL_UPDATE_COOLDOWN")
  -- SPELL_UPDATE_CHARGES : backup pour re-sync les charges si notre estimation derive.
  eventFrame:RegisterEvent("SPELL_UPDATE_CHARGES")
  eventFrame:SetScript("OnEvent", function(_, event, arg1, arg2, arg3)
    -- Snapshot préventif à chaque cast (overhead minimal), validé par UNIT_POWER_BAR_SHOW ou ignoré si cast normal
    if event == "UNIT_SPELLCAST_START" then
      if not InCombatLockdown() and not _hasDrakeSnapshot then
        wipe(_preDrakeButtonData)
        wipe(_preDrakeSpellToAction)
        wipe(_preDrakeSpellToButton)
        for k, v in pairs(cachedButtonData)    do _preDrakeButtonData[k]   = { button = v.button, spellID = v.spellID } end
        for k, v in pairs(cachedSpellToAction) do _preDrakeSpellToAction[k] = v end
        for k, v in pairs(cachedSpellToButton) do _preDrakeSpellToButton[k] = v end
        Debug("UNIT_SPELLCAST_START : snapshot preventif (" .. (function() local n=0; for _ in pairs(_preDrakeButtonData) do n=n+1 end; return n end)() .. " entrees)")
      end
      return
    end

    -- UNIT_SPELLCAST_SUCCEEDED (arg3=spellID) : signal pour tracker CD/charges en combat.
    -- Dédupe par nom sur une fenêtre de 100ms : certains sorts fire l'event 2x pour un seul cast (ex: Stormstrike).
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
      local castSpellID = arg3
      if not castSpellID then return end
      -- Dedupe par spellID (secret number → on utilise le nom comme clé propre)
      do
        local rawName = GetSpellName(castSpellID)
        if rawName then
          local now = GetTime()
          local prev = _lastSuccessTime[rawName]
          if prev and (now - prev) < 0.1 then
            Debug("SPELLCAST dedupe: " .. rawName .. " ignoré (<100ms du précédent)")
            return
          end
          _lastSuccessTime[rawName] = now
        end
      end
      -- On compare les NOMS (GetSpellName, toujours clean) plutôt que les spellIDs (secret numbers en combat)
      local castName = GetSpellName(castSpellID)
      if not castName then return end
      local anyMatch = false
      for i = 1, MAX_SLOTS do
        local slot = slotFrames[i]
        if slot and slot.currentSpellID then
          local displayName = GetSpellName(slot.currentSpellID)
          if castName == displayName then
            anyMatch = true
            -- Résoudre si c'est un sort à charges : chercher quel spellID de la config (IDs propres, OOC) correspond au cast
            local isChargeSpell, chSid = nil, nil
            if slot.spellIDs then
              for _, sid in ipairs(slot.spellIDs) do
                if chargeCache[sid] then
                  -- Vérifier : le sort affiché est-il ce sid ou son override ?
                  local sidName = GetSpellName(sid)
                  if castName == sidName then
                    isChargeSpell = chargeCache[sid]
                    chSid = sid
                    break
                  end
                  -- Vérifier l'override live (ex: Attaque Mentale → Trait de Vide)
                  if C_Spell and C_Spell.GetOverrideSpell then
                    local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
                    if ok and ov then
                      local ovName = GetSpellName(ov)
                      if castName == ovName then
                        isChargeSpell = chargeCache[sid]
                        chSid = sid
                        break
                      end
                    end
                  end
                end
              end
            end
            Debug("SPELLCAST slot" .. i .. ": cast=" .. castName .. " isCharge=" .. tostring(isChargeSpell) .. " chSid=" .. tostring(chSid))
            if isChargeSpell and chSid then
              -- Timestamp du cast pour le swipe de recharge (utilisé par UpdateSlotExtras avec chargeRechargeTime)
              _chargeSwipeStartTime[chSid] = GetTime()
              -- Sort à charges : animer le swipe si on vient du max (le display des charges est lu directement dans UpdateSlotExtras)
              local maxC = chargeCache[chSid] or 2
              local wasAtMax = false
              if C_Spell and C_Spell.GetSpellCharges then
                local ok, cInfo = pcall(C_Spell.GetSpellCharges, chSid)
                if ok and cInfo then
                  local curPost = tonumber(tostring(cInfo.currentCharges)) or 0
                  wasAtMax = (curPost == maxC - 1)
                end
              end
              Debug("Cast charge: " .. castName .. " wasAtMax=" .. tostring(wasAtMax))
              local cfg = ns.GetCfg("priorityBar") or {}
              if wasAtMax and slot.cooldown and cfg.showCooldownSwipe ~= false then
                local rechargeT = chargeRechargeTime[chSid]
                if rechargeT and rechargeT > 0 then
                  slot.cooldown:Show()
                  slot.cooldown:SetCooldown(GetTime(), rechargeT)
                  slot._swipeSpellName = castName
                  slot._onCooldown = true
                end
              end
            else
              -- Sort normal avec CD : estimer la fin du CD et démarrer le swipe
              -- Chercher baseCD par NOM dans spellCDBase (les clés sont propres)
              local baseCD = nil
              local matchedSid = nil
              local matchedOvID = nil
              if slot.spellIDs then
                for _, sid in ipairs(slot.spellIDs) do
                  if spellCDBase[sid] then
                    local sidName = GetSpellName(sid)
                    if castName == sidName then
                      baseCD = spellCDBase[sid]; matchedSid = sid; break
                    end
                    if C_Spell and C_Spell.GetOverrideSpell then
                      local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
                      if ok and ov then
                        local ovName = GetSpellName(ov)
                        if castName == ovName then
                          baseCD = spellCDBase[sid]; matchedSid = sid; matchedOvID = ov; break
                        end
                      end
                    end
                  end
                end
              end
              if baseCD and baseCD > 1.5 then
                local adjustedCD = baseCD
                if GetHaste then
                  local ok, haste = pcall(GetHaste)
                  if ok and haste and type(haste) == "number" then
                    local okA, adj = pcall(function() return baseCD / (1 + haste / 100) end)
                    if okA and adj then adjustedCD = adj end
                  end
                end
                local now = GetTime()
                -- Stocker uniquement pour le sort casté et son override (les autres sorts du slot ont leurs propres CDs)
                if matchedSid then
                  _realCDEndTimes[matchedSid] = now + adjustedCD
                  if matchedOvID then
                    _realCDEndTimes[matchedOvID] = now + adjustedCD
                  end
                end
                local cfg = ns.GetCfg("priorityBar") or {}
                if slot.cooldown and cfg.showCooldownSwipe ~= false then
                  slot.cooldown:Show()
                  slot.cooldown:SetCooldown(now, adjustedCD)
                  slot._swipeSpellName = castName
                  slot._onCooldown = true
                end
                Debug("Cast CD: " .. castName .. " → adjusted=" .. string.format("%.1f", adjustedCD) .. "s")
              end
            end
          end
        end
      end
      if not anyMatch then
        Debug("SPELLCAST NO MATCH: cast=" .. castName)
      end
      return
    end

    -- SPELL_UPDATE_COOLDOWN : CD potentiellement reset/wipe, géré par le prochain tick de polling (aucune action directe ici).
    if event == "SPELL_UPDATE_COOLDOWN" then
      -- Pas d'action : le polling + OnCooldownDone gerent les resets
      return
    end

    -- SPELL_UPDATE_CHARGES : OOC → resync complet (SyncChargesOOC) ; en combat → tentative de live-read pour corriger estimatedCharges et annuler les timers redondants.
    if event == "SPELL_UPDATE_CHARGES" then
      _chargesStats.eventFires = _chargesStats.eventFires + 1
      _chargesStats.lastEventTime = GetTime()
      -- SyncChargesOOC lit les charges en et hors combat, corrige immédiatement toute dérive (procs de reset, CDR, maîtrise, etc.).
      SyncChargesOOC()
      return
    end

    -- UNIT_POWER_BAR_SHOW (Dragonriding) : valider le snapshot préventif, ou en prendre un nouveau si absent
    if event == "UNIT_POWER_BAR_SHOW" then
      if next(_preDrakeButtonData) ~= nil then
        -- Snapshot préventif déjà en place, juste le valider
        _hasDrakeSnapshot = true
        Debug("UNIT_POWER_BAR_SHOW : snapshot preventif valide (" .. (function() local n=0; for _ in pairs(_preDrakeButtonData) do n=n+1 end; return n end)() .. " entrees)")
      else
        -- Pas de snapshot préventif (ACTIONBAR_SLOT_CHANGED n'a pas encore frappé ?)
        -- Prendre un snapshot du cache actuel, même s'il peut déjà être partiellement corrompu
        wipe(_preDrakeButtonData)
        wipe(_preDrakeSpellToAction)
        wipe(_preDrakeSpellToButton)
        for k, v in pairs(cachedButtonData)    do _preDrakeButtonData[k]   = { button = v.button, spellID = v.spellID } end
        for k, v in pairs(cachedSpellToAction) do _preDrakeSpellToAction[k] = v end
        for k, v in pairs(cachedSpellToButton) do _preDrakeSpellToButton[k] = v end
        _hasDrakeSnapshot = true
        Debug("UNIT_POWER_BAR_SHOW : nouveau snapshot (" .. (function() local n=0; for _ in pairs(_preDrakeButtonData) do n=n+1 end; return n end)() .. " entrees)")
      end
      return
    end

    -- UNIT_POWER_BAR_HIDE (dismount) : restaure le snapshot, force stale=true jusqu'au rebuild différé (0.75s, boutons pas encore repeuplés)
    if event == "UNIT_POWER_BAR_HIDE" then
      _actionBarCacheStale = true
      if _hasDrakeSnapshot then
        wipe(cachedButtonData)
        wipe(cachedSpellToAction)
        wipe(cachedSpellToButton)
        for k, v in pairs(_preDrakeButtonData)    do cachedButtonData[k]    = { button = v.button, spellID = v.spellID } end
        for k, v in pairs(_preDrakeSpellToAction) do cachedSpellToAction[k] = v end
        for k, v in pairs(_preDrakeSpellToButton) do cachedSpellToButton[k] = v end
        _hasDrakeSnapshot = false
        Debug("UNIT_POWER_BAR_HIDE : cache restauré provisoirement, re-vérification différée (" .. (function() local n=0; for _ in pairs(cachedButtonData) do n=n+1 end; return n end)() .. " entrees)")
      end
      C_Timer.After(0.75, function()
        if not InCombatLockdown() then
          RebuildSpellButtonCache()
        end
      end)
      return
    end

    -- Combat enter : UpdateVisibility calcule ShouldShow → true → AnimatePB fade-in
    if event == "PLAYER_REGEN_DISABLED" then
      -- Wipe partiel cdmCDData : supprimer les entrées onCD=false uniquement, garder onCD=true pour continuité swipe/désat
      local cdmEventData = ns.Auras and ns.Auras.cdmCDData
      if cdmEventData then
        local _toRemove = {}
        for sid, entry in pairs(cdmEventData) do
          if not entry.onCD then _toRemove[#_toRemove + 1] = sid end
        end
        for _, sid in ipairs(_toRemove) do cdmEventData[sid] = nil end
      end
      PriorityBar.UpdateVisibility()
      return
    end

    -- Tous les autres events : jamais traiter en combat
    if InCombatLockdown() then
      Debug("EVENT " .. event .. " SKIPPED (InCombat)")
      _cacheDirty = true   -- rattrape a la sortie
      return
    end

    -- Fin de combat : UpdateVisibility calcule ShouldShow → false → AnimatePB fade-out
    if event == "PLAYER_REGEN_ENABLED" then
      PriorityBar.UpdateVisibility()  -- le debounce détecte le changement d'état
      SyncSlotsOOC()
      -- Synchroniser les CD et charges depuis l'API (hors combat = clean)
      SyncCooldownsOOC()
      SyncChargesOOC()
      if not (_cacheDirty or _actionBarCacheStale) then return end
    end

    -- Regroupe la rafale : un changement de forme / de furtivite emet un ACTIONBAR_SLOT_CHANGED par
    -- bouton de la barre bonus, chacun relancait les trois rebuilds complets (micro-freeze).
    if not _cacheRebuildQueued then
      _cacheRebuildQueued = true
      C_Timer.After(0.1, FlushCacheRebuild)
    end
    -- Ne pas appeler RebuildLearnedCache ici : provoquerait une race condition avec ACTIVE_TALENT_GROUP_CHANGED
  end)

  -- Rechargement des slots a chaque changement de spec. Les conteneurs portent des boutons securises :
  -- LayoutSlots (SetSize...) est interdit en combat. Si le combat commence pendant le delai, on reporte
  -- a la fin du combat au lieu de declencher ADDON_ACTION_BLOCKED.
  local specReloadPending = false
  local function ReloadSlotsForSpec()
    if InCombatLockdown() then specReloadPending = true; return end
    specReloadPending = false
    LayoutSlots()
    local newSlots = PriorityBar.GetCurrentSpecSlots()
    -- ConfigureSlots appelle RebuildLearnedCache en interne
    PriorityBar.ConfigureSlots(newSlots)
    RebuildChargeCache()
    -- Wipe complet des CD au changement de spec (les sorts changent)
    wipe(spellCDBase)
    wipe(_realCDEndTimes)
    RebuildCooldownCache()
    RebuildSpellButtonCache()
    if ns.CallbackRegistry then
      ns.CallbackRegistry:Trigger("PriorityBar.SpecChanged")
    end
  end
  local specEventFrame = CreateFrame("Frame")
  specEventFrame:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
  specEventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
  -- Sorts / talents modifies sans changement de spe (loadout change a l'entree d'instance, talent
  -- reapplique au chargement) : sans rebuild, un sort de talent vu "non appris" pendant la transition
  -- restait cache jusqu'au prochain changement de spe.
  specEventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
  specEventFrame:RegisterEvent("SPELLS_CHANGED")
  specEventFrame:RegisterEvent("TRAIT_CONFIG_UPDATED")
  specEventFrame:RegisterEvent("PLAYER_TALENT_UPDATE")
  local learnedRebuildPending, learnedRebuildQueued = false, false
  local function ScheduleLearnedRebuild()
    if InCombatLockdown() then learnedRebuildPending = true; return end
    if learnedRebuildQueued then return end
    learnedRebuildQueued = true
    C_Timer.After(0.5, function()
      learnedRebuildQueued = false
      if InCombatLockdown() then learnedRebuildPending = true; return end
      learnedRebuildPending = false
      RebuildLearnedCache()
    end)
  end
  specEventFrame:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_ENABLED" then
      if specReloadPending then C_Timer.After(0.5, ReloadSlotsForSpec) end
      if learnedRebuildPending then ScheduleLearnedRebuild() end
      return
    end
    if event ~= "ACTIVE_TALENT_GROUP_CHANGED" then
      -- Talent ou rang change sans ACTIONBAR_SLOT_CHANGED : caches refaits a la prochaine sortie de combat
      if not InCombatLockdown() then _cacheDirty = true end
      if event == "PLAYER_ENTERING_WORLD" then C_Timer.After(3.0, ScheduleLearnedRebuild) end
      ScheduleLearnedRebuild()
      return
    end
    if InCombatLockdown() then specReloadPending = true; return end
    C_Timer.After(0.5, ReloadSlotsForSpec)
    -- Second passage à 2s : filet de sécurité si IsPlayerSpell n'était pas
    -- encore à jour à 0.5s (changement de build talent lent).
    C_Timer.After(2.0, function()
      if not InCombatLockdown() then
        RebuildLearnedCache()
      end
    end)
  end)

  -- Construction initiale du cache
  C_Timer.After(1, function()
    RebuildSpellButtonCache()
    RebuildChargeCache()
    RebuildCooldownCache()
    RebuildLearnedCache()
  end)

  StartPolling()

  -- Diagnostic: dump le cache a l'entree en combat (actif si /pbdebug ON)
  local combatDebugFrame = CreateFrame("Frame")
  combatDebugFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
  combatDebugFrame:SetScript("OnEvent", function()
    if not debugMode then return end
    local count = 0
    local names = {}
    for bName, data in pairs(cachedButtonData) do
      count = count + 1
      names[#names+1] = bName .. "=" .. data.spellID .. "(" .. (GetSpellName(data.spellID) or "?") .. ")"
    end
    print("|cffff6600[PB-DEBUG] COMBAT START|r cache=" .. count .. " entrees")
    for _, s in ipairs(names) do print("|cffff6600[PB-DEBUG]|r  " .. s) end
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs then
        local ids = {}
        for _, sid in ipairs(slot.spellIDs) do
          ids[#ids+1] = sid .. "(" .. (GetSpellName(sid) or "?") .. ")"
        end
        print("|cffff6600[PB-DEBUG]|r slot" .. i .. " cherche: " .. table.concat(ids, ", "))
      end
    end
  end)

  -- /pbdebug : active/desactive les logs
  SLASH_PBDEBUG1 = "/pbdebug"
  SlashCmdList["PBDEBUG"] = function()
    debugMode = not debugMode
    print("|cff00b0ff[PB]|r debug: " .. (debugMode and "|cff00ff00ON|r (logs dans le chat)" or "|cffff0000OFF|r"))
    if debugMode then
      print("|cff00b0ff[PB]|r /pbcache pour voir le cache actuel")
    end
  end

  -- /pbcharges : dump chargeCache/estimatedCharges/lecture live + affichage par slot (IN ou HORS combat)
  SLASH_PBCHARGES1 = "/pbcharges"
  SlashCmdList["PBCHARGES"] = function()
    local P = "|cffff8800[PB-CHG]|r "
    print(P .. "=== DIAGNOSTIC CHARGES (InCombat=" .. tostring(InCombatLockdown()) .. ") ===")

    -- 1) chargeCache
    local nCache = 0; for _ in pairs(chargeCache) do nCache = nCache + 1 end
    print(P .. "chargeCache (" .. nCache .. " sorts):")
    if nCache == 0 then
      print(P .. "  |cffff4444VIDE — RebuildChargeCache n'a pas tourné (OOC seulement)|r")
    end
    for sid, maxC in pairs(chargeCache) do
      print(string.format("%s  [%d] %s  maxC=%s  estimated=%s",
        P, sid, GetSpellName(sid) or "?",
        tostring(maxC),
        tostring(estimatedCharges[sid])))
    end

    -- 2) Lecture API brute pour chaque sort du cache
    print(P .. "Lecture C_Spell.GetSpellCharges (brut, sans CleanInt) :")
    for sid, _ in pairs(chargeCache) do
      if C_Spell and C_Spell.GetSpellCharges then
        local ok, info = pcall(C_Spell.GetSpellCharges, sid)
        if ok and info then
          local rawCur = info.currentCharges
          local rawMax = info.maxCharges
          local tnCur  = tonumber(tostring(rawCur))
          local tnMax  = tonumber(tostring(rawMax))
          -- Test CleanInt séparé pour voir s'il échoue
          local ciCur  = CleanInt(rawCur)
          print(string.format(
            "%s  [%d] %s  rawCur=%s  tonumber(tostring)=%s  CleanInt=%s  rawMax=%s  tnMax=%s",
            P, sid, GetSpellName(sid) or "?",
            tostring(rawCur), tostring(tnCur), tostring(ciCur),
            tostring(rawMax), tostring(tnMax)))
        else
          print(P .. "  [" .. sid .. "] pcall FAILED: " .. tostring(info))
        end
      end
    end

    -- 3) TryLiveReadCharges + GetAuthoritativeCharges
    print(P .. "TryLiveReadCharges + GetAuthoritativeCharges :")
    for sid, _ in pairs(chargeCache) do
      local liveCur, liveMax = TryLiveReadCharges(sid)
      local auth = GetAuthoritativeCharges(sid)
      print(string.format("%s  [%d] %s  TryLive=(%s,%s)  GetAuth=%s  estimated_after=%s",
        P, sid, GetSpellName(sid) or "?",
        tostring(liveCur), tostring(liveMax),
        tostring(auth),
        tostring(estimatedCharges[sid])))
    end

    -- 4) Etat de chaque slot
    print(P .. "Slots (currentSpellID / chargeSid / texte affiché) :")
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot then
        local dispID = slot.currentSpellID
        local baseD  = dispID and (overrideToBase[dispID] or dispID)
        local csid   = nil
        if dispID then
          csid = (chargeCache[dispID] and dispID)
              or (chargeCache[baseD] and baseD)
        end
        local authVal = csid and GetAuthoritativeCharges(csid)
        local shown   = slot.chargeText and slot.chargeText:IsShown()
        local txt     = slot.chargeText and slot.chargeText:GetText()
        print(string.format(
          "%s  slot%d: displayed=%s(%s) base=%s chargeSid=%s GetAuth=%s  shown=%s txt=%s",
          P, i,
          tostring(dispID), dispID and (GetSpellName(dispID) or "?") or "nil",
          tostring(baseD),
          tostring(csid),
          tostring(authVal),
          tostring(shown), tostring(txt)))
      end
    end

    print(P .. "=== FIN DIAGNOSTIC ===")
  end

  -- /pbstacks : diagnostic de l'affichage de stacks (STACK_SPELLS / ApplyStackToText)
  SLASH_PBSTACKS1 = "/pbstacks"
  SlashCmdList["PBSTACKS"] = function()
    local P = "|cffff8800[PB-STK]|r "
    print(P .. "=== DIAGNOSTIC STACKS (InCombat=" .. tostring(InCombatLockdown()) .. ") ===")
    print(P .. "cfg.showCharges=" .. tostring(ns.GetCfg("priorityBar").showCharges))

    print(P .. "STACK_SPELLS enregistrés :")
    for sid, auraSid in pairs(STACK_SPELLS) do
      print(string.format("%s  [%d] %s -> aura %d", P, sid, GetSpellName(sid) or "?", auraSid))
    end

    local A = ns.Auras
    print(P .. string.format("ns.Auras présent=%s  cdmData.player présent=%s",
      tostring(A ~= nil), tostring(A and A.cdmData and A.cdmData.player ~= nil)))
    local cdmPlayer = A and A.cdmData and A.cdmData.player

    for sid, auraSid in pairs(STACK_SPELLS) do
      local cdmEntry = cdmPlayer and cdmPlayer[auraSid]
      local foundInstID = cdmEntry and cdmEntry.instID
      print(string.format("%s  aura %d : instID trouvé dans cdmData = %s", P, auraSid, tostring(foundInstID)))
      if foundInstID then
        local ok, disp = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, foundInstID, 1, 999)
        print(string.format("%s  GetAuraApplicationDisplayCount ok=%s value=%s type=%s",
          P, tostring(ok), tostring(disp), type(disp)))
      end
      -- Fallback GetPlayerAuraBySpellID (utilisé si cdmData n'a rien trouvé)
      local okAura, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, auraSid)
      print(string.format("%s  GetPlayerAuraBySpellID(%d) ok=%s aura=%s auraInstanceID=%s",
        P, auraSid, tostring(okAura), tostring(aura ~= nil),
        tostring(aura and aura.auraInstanceID)))
      if okAura and aura and aura.auraInstanceID then
        local ok2, disp2 = pcall(C_UnitAuras.GetAuraApplicationDisplayCount, aura.auraInstanceID, 1, 999)
        print(string.format("%s  (fallback1) GetAuraApplicationDisplayCount ok=%s value=%s type=%s",
          P, tostring(ok2), tostring(disp2), type(disp2)))
      end
      if C_Spell and C_Spell.GetSpellCastCount then
        local ok3, count = pcall(C_Spell.GetSpellCastCount, auraSid)
        print(string.format("%s  (fallback2) GetSpellCastCount ok=%s value=%s type=%s",
          P, tostring(ok3), tostring(count), type(count)))
        if ok3 then
          local hasIsSecret = type(issecretvalue) == "function"
          if hasIsSecret then
            local okSec, isSec = pcall(issecretvalue, count)
            print(string.format("%s  issecretvalue(count) ok=%s isSecret=%s", P, tostring(okSec), tostring(isSec)))
          end
          local okCmp, isZero = pcall(function() return count == 0 end)
          print(string.format("%s  pcall(count==0) ok=%s result=%s", P, tostring(okCmp), tostring(isZero)))
          local okStr, strIsZero = pcall(function() return tostring(count) == "0" end)
          print(string.format("%s  pcall(tostring(count)==\"0\") ok=%s result=%s", P, tostring(okStr), tostring(strIsZero)))
          local okFloor, floored = pcall(function() return math.floor(count) end)
          print(string.format("%s  pcall(math.floor(count)) ok=%s issecret=%s", P, tostring(okFloor),
            tostring(hasIsSecret and select(2, pcall(issecretvalue, floored)))))
        end
      end
    end

    print(P .. "Slots (displayed / base / match STACK_SPELLS / chargeText) :")
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot then
        local dispID = slot.currentSpellID
        local baseD  = dispID and (overrideToBase[dispID] or dispID)
        local auraSid = dispID and (STACK_SPELLS[dispID] or (baseD and STACK_SPELLS[baseD]))
        local shown  = slot.chargeText and slot.chargeText:IsShown()
        local txt    = slot.chargeText and slot.chargeText:GetText()
        print(string.format(
          "%s  slot%d: displayed=%s(%s) base=%s auraMatch=%s  chargeText shown=%s txt=%s",
          P, i, tostring(dispID), dispID and (GetSpellName(dispID) or "?") or "nil",
          tostring(baseD), tostring(auraSid), tostring(shown), tostring(txt)))
      end
    end
    print(P .. "=== FIN DIAGNOSTIC ===")
  end

  -- /pbcache : affiche le cache et les slots configures
  SLASH_PBCACHE1 = "/pbcache"
  SlashCmdList["PBCACHE"] = function()
    local count = 0
    print("|cff00b0ff[PB-CACHE]|r InCombat=" .. tostring(InCombatLockdown()) .. " snapshot=" .. tostring(_hasDrakeSnapshot) .. " PowerBarID=" .. tostring(UnitPowerBarID("player")))
    for bName, data in pairs(cachedButtonData) do
      count = count + 1
      print("|cff00b0ff[PB-CACHE]|r " .. bName .. " -> " .. data.spellID .. " (" .. (GetSpellName(data.spellID) or "?") .. ")")
    end
    print("|cff00b0ff[PB-CACHE]|r total: " .. count .. " entrees en cache")
    -- Snapshot
    local snap = 0; for _ in pairs(_preDrakeButtonData) do snap=snap+1 end
    print("|cff00b0ff[PB-CACHE]|r snapshot: " .. snap .. " entrees (_hasDrakeSnapshot=" .. tostring(_hasDrakeSnapshot) .. ")")
    for bName, data in pairs(_preDrakeButtonData) do
      print("|cff00b0ff[PB-CACHE]|r  SNAP: " .. bName .. " -> " .. data.spellID .. " (" .. (GetSpellName(data.spellID) or "?") .. ")")
    end
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs then
        local ids = {}
        for _, sid in ipairs(slot.spellIDs) do
          ids[#ids+1] = sid .. "(" .. (GetSpellName(sid) or "?") .. ")"
        end
        print("|cff00b0ff[PB-CACHE]|r slot" .. i .. ": " .. table.concat(ids, ", "))
      end
    end
  end

  -- /pbscan : scanne tous les boutons d'action pour trouver glows actifs et sorts non mappés (cache vide/incorrect)
  SLASH_PBSCAN1 = "/pbscan"
  SlashCmdList["PBSCAN"] = function()
    print("|cffff9900[PB-SCAN]|r Scan complet de TOUS les boutons d'action")
    print("|cffff9900[PB-SCAN]|r InCombat=" .. tostring(InCombatLockdown()) .. " snapshot=" .. tostring(_hasDrakeSnapshot))
    local glowFound  = 0
    local totalFound = 0
    local notInCache = {}
    for _, prefix in ipairs(BUTTON_PREFIXES) do
      for i = 1, 12 do
        local bName = prefix .. i
        local button = _G[bName]
        if button then
          -- Verifier si ce bouton a le highlight de l'Assistant de rotation actif
          -- (PAS le proc glow — SpellHighlightTexture/Anim volontairement ignores, cf. ButtonHasGlow)
          local glow = false
          if button.AssistedCombatHighlightFrame then
            local ok, s = pcall(button.AssistedCombatHighlightFrame.IsShown, button.AssistedCombatHighlightFrame)
            if ok and s then glow = true end
          end
          -- Lire le spellID du bouton
          local spellID = nil
          if button.action and type(button.action) == "number" then
            local ok2, aType, id = pcall(GetActionInfo, button.action)
            if ok2 and aType == "spell" and id and id > 0 then spellID = id end
          end
          if spellID then
            totalFound = totalFound + 1
            -- Est-il dans le cache ?
            local inCache = cachedButtonData[bName] ~= nil
            if not inCache then notInCache[#notInCache+1] = bName .. "=" .. spellID .. "(" .. (GetSpellName(spellID) or "?") .. ")" end
            if glow then
              glowFound = glowFound + 1
              print(string.format("|cffff9900[PB-SCAN]|r |cff00ff00GLOW|r %s spell=%d(%s) inCache=%s",
                bName, spellID, GetSpellName(spellID) or "?", tostring(inCache)))
            end
          end
        end
      end
    end
    print("|cffff9900[PB-SCAN]|r " .. glowFound .. " glow(s) detecTE(s) sur " .. totalFound .. " boutons avec sorts")
    if #notInCache > 0 then
      print("|cffff9900[PB-SCAN]|r |cffff4444Boutons avec sort HORS CACHE:|r " .. table.concat(notInCache, ", "))
    else
      print("|cffff9900[PB-SCAN]|r Tous les boutons avec sorts sont dans le cache. OK")
    end
    -- Comparer avec ce que cherchent les slots
    print("|cffff9900[PB-SCAN]|r Slots configurEs:")
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs then
        local parts = {}
        for _, sid in ipairs(slot.spellIDs) do
          local inCache = cachedSpellToAction[sid] ~= nil
          parts[#parts+1] = sid .. "(" .. (GetSpellName(sid) or "?") .. ")" .. (inCache and "|cff00ff00OK|r" or "|cffff4444MANQUANT|r")
        end
        print("|cffff9900[PB-SCAN]|r  slot" .. i .. ": " .. table.concat(parts, ", "))
      end
    end
    -- API directe (GetNextCastSpell) : marche même quand le scan de boutons est aveugle (widget pas encore créé)
    local assistedSid = GetAssistedCombatHighlightSpell()
    print("|cffff9900[PB-SCAN]|r GetAssistedCombatHighlightSpell() (API directe) = "
      .. (assistedSid and (assistedSid .. "(" .. (GetSpellName(assistedSid) or "?") .. ")") or "nil"))
  end

  -- /pbovr : dump complet des maps override + simulation CollectGlowedSpells + FindHighlightedSpell
  -- A lancer IN ou HORS combat pour voir si les overrides sont bien en place
  SLASH_PBOVR1 = "/pbovr"
  SlashCmdList["PBOVR"] = function()
    local P = "|cffff88ff[PB-OVR]|r "
    print(P .. "=== OVERRIDE MAPS (InCombat=" .. tostring(InCombatLockdown()) .. ") ===")
    -- 1) Dump overrideToBase
    local n1 = 0; for _ in pairs(overrideToBase) do n1 = n1 + 1 end
    print(P .. "overrideToBase (" .. n1 .. " entrees):")
    for ov, base in pairs(overrideToBase) do
      print(string.format("%s  %d(%s) -> base %d(%s)", P, ov, GetSpellName(ov) or "?", base, GetSpellName(base) or "?"))
    end
    -- 2) GetOverrideSpell live pour chaque sort configure
    print(P .. "GetOverrideSpell LIVE par slot:")
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs and #slot.spellIDs > 0 then
        for _, sid in ipairs(slot.spellIDs) do
          local liveOv = nil
          if C_Spell and C_Spell.GetOverrideSpell then
            local ok, ov = pcall(C_Spell.GetOverrideSpell, sid)
            if ok and ov and ov ~= sid and ov > 0 then liveOv = ov end
          end
          print(string.format("%s  slot%d sid=%d(%s) -> liveOv=%s", P, i, sid, GetSpellName(sid) or "?", liveOv and (liveOv .. "(" .. (GetSpellName(liveOv) or "?") .. ")") or "none"))
        end
      end
    end
    -- CollectGlowedSpells() réel (pas une réimplémentation, pour ne pas que ce diagnostic mente si l'algo évolue)
    print(P .. "CollectGlowedSpells() (source reelle):")
    local simGlowed = CollectGlowedSpells()
    local ng = 0; for _ in pairs(simGlowed) do ng = ng + 1 end
    if ng == 0 then
      print(P .. "  (aucun glow actif)")
    else
      print(P .. "glowedSpells finaux (" .. ng .. "):")
      for sid in pairs(simGlowed) do
        print(string.format("%s  -> %d (%s)", P, sid, GetSpellName(sid) or "?"))
      end
    end
    -- 5) FindHighlightedSpell par slot
    print(P .. "FindHighlightedSpell par slot:")
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.spellIDs and #slot.spellIDs > 0 then
        local found = FindHighlightedSpell(slot, simGlowed)
        print(string.format("%s  slot%d -> %s", P, i, found and (found .. "(" .. (GetSpellName(found) or "?") .. ")") or "nil"))
      end
    end
  end

  -- /pbglow : inspecte l'etat glow sur chaque bouton (cache + scan complet)
  -- A lancer EN COMBAT quand les glows sont absents pour voir pourquoi
  SLASH_PBGLOW1 = "/pbglow"
  SlashCmdList["PBGLOW"] = function()
    local P = "|cffffff00[PB-GLOW]|r "
    print(P .. "InCombat=" .. tostring(InCombatLockdown()) .. " cache=" .. (function() local n=0; for _ in pairs(cachedButtonData) do n=n+1 end; return n end)() .. " entrees")
    local assistedSid = GetAssistedCombatHighlightSpell()
    print(P .. "GetAssistedCombatHighlightSpell() (API directe) = "
      .. (assistedSid and (assistedSid .. "(" .. (GetSpellName(assistedSid) or "?") .. ")") or "nil")
      .. "  (rappel : SHT/SHA ci-dessous sont des procs, PLUS utilises pour la decision — informatif seulement)")
    local function DumpButton(bName, button, cachedSpell)
      if not button then
        print(P .. bName .. ": button=NIL")
        return
      end
      local visible = button:IsVisible()
      local hasACHF = button.AssistedCombatHighlightFrame ~= nil
      local achfShown = false
      if hasACHF then
        local ok, shown = pcall(button.AssistedCombatHighlightFrame.IsShown, button.AssistedCombatHighlightFrame)
        achfShown = ok and shown or false
      end
      local hasSHT  = button.SpellHighlightTexture ~= nil
      local shtShown = hasSHT and button.SpellHighlightTexture:IsShown() or false
      local hasSHA  = button.SpellHighlightAnim ~= nil
      local shaPlaying = hasSHA and button.SpellHighlightAnim:IsPlaying() or false
      local liveID = GetLiveButtonSpellID(button)
      local spellStr = cachedSpell and tostring(cachedSpell) or "nil"
      if liveID and liveID ~= cachedSpell then
        spellStr = spellStr .. "→live=" .. liveID .. "(" .. (GetSpellName(liveID) or "?") .. ")"
      end
      print(string.format("%s%s | vis=%s | ACHF=%s(shown=%s) | SHT=%s(shown=%s) | SHA=%s(playing=%s) | spell=%s",
        P, bName,
        tostring(visible),
        tostring(hasACHF), tostring(achfShown),
        tostring(hasSHT),  tostring(shtShown),
        tostring(hasSHA),  tostring(shaPlaying),
        spellStr
      ))
    end
    -- Cached buttons
    local scanned = {}
    for bName, data in pairs(cachedButtonData) do
      scanned[bName] = true
      DumpButton(bName, data.button, data.spellID)
    end
    -- Uncached buttons (form switch may have added spells to empty slots)
    local uncachedCount = 0
    for _, prefix in ipairs(BUTTON_PREFIXES) do
      for i = 1, 12 do
        local bName = prefix .. i
        if not scanned[bName] then
          local button = _G[bName]
          if button then
            local liveID = GetLiveButtonSpellID(button)
            local hasGlow = ButtonHasGlow(button)
            if liveID or hasGlow then
              uncachedCount = uncachedCount + 1
              DumpButton(bName .. " (uncached)", button, nil)
            end
          end
        end
      end
    end
    if uncachedCount > 0 then
      print(P .. uncachedCount .. " boutons non-cachés avec sort/glow détectés")
    end
  end

  -- /pbcharges : diagnostic charges (event-driven)
  SLASH_PBCHARGES1 = "/pbcharges"
  SlashCmdList["PBCHARGES"] = function()
    print("|cff00ffff[PB-CHARGES]|r InCombat=" .. tostring(InCombatLockdown()))
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.currentSpellID then
        local sid = slot.currentSpellID
        local base = overrideToBase[sid] or sid
        local chargeID = chargeCache[sid] and sid or (chargeCache[base] and base) or nil
        if chargeID then
          local maxC    = chargeCache[chargeID]
          local estim   = estimatedCharges[chargeID]
          local recharge = chargeRechargeTime[chargeID]
          local hasTimer = chargeTimers[chargeID] and true or false
          print(string.format("|cff00ffff[PB-CHARGES]|r slot%d %s(%d) estimated=%s/%s recharge=%.1fs timer=%s",
            i, GetSpellName(sid) or "?", sid,
            tostring(estim), tostring(maxC),
            recharge or 0, tostring(hasTimer)))
        end
      end
    end
  end

  -- /pbcddbg : diagnostic event-driven CD/charges/desat par slot (état interne + état visuel)
  SLASH_PBCDDBG1 = "/pbcddbg"
  SlashCmdList["PBCDDBG"] = function(msg)
    local P = "|cffff8800[PB-CDDBG]|r "
    -- Filtre optionnel : spellID exact ou fragment de nom. Sans lui le dump couvre tous les slots
    -- et la fenetre de chat tronque la partie utile.
    local filter = msg and msg:match("^%s*(.-)%s*$")
    if filter == "" then filter = nil end
    local filterID = filter and tonumber(filter) or nil
    local filterName = (filter and not filterID) and filter:lower() or nil
    local cfg = ns.GetCfg("priorityBar") or {}
    print(P .. "=== CD/CHARGES/DESAT v3 (event-driven) ===")
    print(P .. "InCombat=" .. tostring(InCombatLockdown())
      .. " desat=" .. tostring(cfg.desaturateOnCooldown)
      .. " charges=" .. tostring(cfg.showCharges))

    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      local skip = false
      if slot and slot.currentSpellID and (filterID or filterName) then
        local sidF  = slot.currentSpellID
        local baseF = overrideToBase[sidF] or sidF
        if filterID then
          skip = (sidF ~= filterID and baseF ~= filterID)
        else
          local nm = GetSpellName(sidF)
          skip = not (nm and nm:lower():find(filterName, 1, true))
        end
      end
      if slot and slot.currentSpellID and not skip then
        local sid = slot.currentSpellID
        local base = overrideToBase[sid] or sid
        local actionSlot = FindActionSlotForSpell(slot)
        local isCharge = chargeCache[sid] or chargeCache[base]
        print(P .. "--- slot" .. i .. " " .. (GetSpellName(sid) or "?") .. " (" .. sid .. ") base=" .. base .. " action=" .. tostring(actionSlot))

        -- CD base
        local baseCD = spellCDBase[sid] or spellCDBase[base]
        print(P .. "  baseCD=" .. tostring(baseCD and string.format("%.1fs", baseCD) or "nil"))

        -- Etat LIVE de l'API qui pilote le swipe + sources CDM consultees par la desaturation (print-only, diagnostic)
        for _, qinfo in ipairs({ {"sid", sid}, {"base", base} }) do
          local label, qid = qinfo[1], qinfo[2]
          if not (label == "base" and base == sid) then
            local ok, cd = false, nil
            if C_Spell and C_Spell.GetSpellCooldown then
              ok, cd = pcall(C_Spell.GetSpellCooldown, qid)
            end
            if ok and cd then
              print(P .. "  live[" .. label .. "=" .. qid .. "] isActive=" .. tostring(cd.isActive)
                .. " isEnabled=" .. tostring(cd.isEnabled) .. " duration=" .. tostring(cd.duration)
                .. " startTime=" .. tostring(cd.startTime))
            else
              print(P .. "  live[" .. label .. "=" .. qid .. "] GetSpellCooldown pcall FAILED")
            end
            print(P .. "  charges[" .. label .. "=" .. qid .. "] live=" .. tostring(_chargeCountCache[qid])
              .. " max=" .. tostring(chargeCache[qid]) .. " est=" .. tostring(estimatedCharges[qid]))
            local usE = _usableState[qid]
            print(P .. "  usable[" .. label .. "=" .. qid .. "]=" .. (usE and
              ("usable=" .. tostring(usE.usable) .. " noPower=" .. tostring(usE.noPower)) or "nil"))
            local cdmD = ns.Auras and ns.Auras.cdmCDData
            local cdmE = cdmD and cdmD[qid]
            print(P .. "  cdmCDData[" .. label .. "=" .. qid .. "]=" .. (cdmE and ("onCD=" .. tostring(cdmE.onCD)) or "nil"))
            local cvE = _cdViewerState[qid]
            print(P .. "  _cdViewerState[" .. label .. "=" .. qid .. "]=" .. (cvE and
              ("onCD=" .. tostring(cvE.onCD) .. " cdStart=" .. tostring(cvE.cdStart) .. " cdDuration=" .. tostring(cvE.cdDuration))
              or "nil"))
            -- GetSpellCooldownDuration (pas GetSpellCooldown) alimente le swipe reel ; nil ici alors que isActive=true => swipe jamais affiché
            if C_Spell and C_Spell.GetSpellCooldownDuration then
              local okD, durObj = pcall(C_Spell.GetSpellCooldownDuration, qid)
              print(P .. "  GetSpellCooldownDuration[" .. label .. "=" .. qid .. "] ok=" .. tostring(okD)
                .. " durObj=" .. tostring(durObj ~= nil))
            end
          end
        end

        -- CD end time (event-driven)
        local cdEnd = _realCDEndTimes[sid] or _realCDEndTimes[base]
        if cdEnd then
          local rem = cdEnd - GetTime()
          print(P .. "  _realCDEndTimes: end=" .. string.format("%.1f", cdEnd) .. " remaining=" .. string.format("%.1fs", rem) .. (rem > 0 and " (ON CD)" or " (EXPIRED)"))
        else
          print(P .. "  _realCDEndTimes: nil (pas en CD)")
        end

        -- Charges
        if isCharge then
          local chSid = chargeCache[sid] and sid or base
          print(P .. "  charges: estimated=" .. tostring(estimatedCharges[chSid]) .. "/" .. tostring(chargeCache[chSid])
            .. " rechargeTime=" .. tostring(chargeRechargeTime[chSid] and string.format("%.1fs", chargeRechargeTime[chSid]) or "nil")
            .. " timerActive=" .. tostring(chargeTimers[chSid] and true or false))
        end

        -- Regions du slot : quand IsDesaturated() dit false alors que l'icone PARAIT grise, le
        -- grisement vient d'ailleurs -- swipe de cooldown qui assombrit, calque superpose, alpha
        -- reduit, ou une seconde texture d'icone. On enumere tout ce qui est affiche.
        do
          local okReg, regions = pcall(function() return { slot:GetRegions() } end)
          if okReg and regions then
            for ri = 1, #regions do
              local r = regions[ri]
              local okT, oType = pcall(function() return r:GetObjectType() end)
              local okSh, shown = pcall(function() return r:IsShown() end)
              if okT and oType == "Texture" and okSh and shown then
                local okD, ds = pcall(function() return r:IsDesaturated() end)
                local okA, al = pcall(function() return r:GetAlpha() end)
                local okV, vr, vg, vb, va = pcall(function() return r:GetVertexColor() end)
                local okTx, tx = pcall(function() return r:GetTexture() end)
                print(P .. string.format("    region%d %s desat=%s alpha=%s vertex=%s tex=%s",
                  ri, (r == slot.icon) and "[ICON]" or "",
                  okD and tostring(ds) or "?", okA and string.format("%.2f", al or 1) or "?",
                  okV and string.format("%.2f/%.2f/%.2f a=%.2f", vr or 1, vg or 1, vb or 1, va or 1) or "?",
                  okTx and tostring(tx) or "?"))
              end
            end
          end
          -- Le swipe d'un Cooldown assombrit l'icone sans toucher a sa saturation : une duree
          -- residuelle suffit a faire croire a une desaturation qui ne part plus.
          if slot.cooldown then
            local okCdSh, cdShown = pcall(function() return slot.cooldown:IsShown() end)
            local okCdA, cdA = pcall(function() return slot.cooldown:GetAlpha() end)
            local okCdD, cdDrawSwipe = pcall(function() return slot.cooldown:GetDrawSwipe() end)
            print(P .. string.format("    cooldownFrame shown=%s alpha=%s drawSwipe=%s",
              okCdSh and tostring(cdShown) or "?",
              okCdA and string.format("%.2f", cdA or 1) or "?",
              okCdD and tostring(cdDrawSwipe) or "?"))
            -- Piste "le swipe ne s'affiche qu'a 0 charge" : Blizzard ne dessine la recharge d'un
            -- sort a charges que lorsqu'il n'en reste aucune. Si ces temps different entre 1+ et 0
            -- charge, ils donnent le booleen "0 charge" que les compteurs refusent de livrer.
            local okT, st, du = pcall(function()
              local a, b = slot.cooldown:GetCooldownTimes()
              return a, b
            end)
            local okDur, cdDur = pcall(function() return slot.cooldown:GetCooldownDuration() end)
            print(P .. string.format("    cooldownTimes ok=%s start=%s duration=%s | GetCooldownDuration ok=%s val=%s",
              tostring(okT), tostring(okT and st), tostring(okT and du),
              tostring(okDur), tostring(okDur and cdDur)))
          end
          print(P .. string.format("    slotAlpha=%s iconAlpha=%s",
            tostring(select(1, pcall(function() return string.format("%.2f", slot:GetAlpha()) end)) and string.format("%.2f", slot:GetAlpha()) or "?"),
            tostring(slot.icon and string.format("%.2f", slot.icon:GetAlpha()) or "?")))
        end

        print(P .. "    gcdActive=" .. tostring(IsGCDActive()))
        do
          local glog, gcount = PriorityBar.DebugGCDLog()
          print(P .. "    gcdTrueCount=" .. tostring(gcount) .. " (nombre de passes ou le GCD a ete vu actif)")
          for gi = 1, #glog do print(P .. "    gcdLog[" .. gi .. "] " .. tostring(glog[gi])) end
          local nm = GetSpellName(sid)
          local castAt = nm and _lastSuccessTime[nm]
          print(P .. string.format("    everHadRealCD=%s learnedCD=%s sinceCast=%s",
            tostring(_everHadRealCD[sid]), tostring(_learnedCD[sid]),
            castAt and string.format("%.1fs", GetTime() - castAt) or "jamais"))
        end

        -- Ce que la branche "charges" de la desaturation a vu a sa derniere passe.
        print(P .. string.format("    desatCharges: chargeSid=%s zeroState=%s text=%s (type=%s) tonumber=%s cur=%s",
          tostring(slot._dbgChargeSid), tostring(slot._dbgChargeZero),
          tostring(slot._dbgChargeTxt), type(slot._dbgChargeTxt),
          tostring(slot._dbgChargeTxt ~= nil and tonumber(slot._dbgChargeTxt) or nil),
          tostring(slot._dbgChargeCur)))

        -- Visual state
        print(P .. "  visual: desat=" .. tostring(slot.icon:IsDesaturated())
          .. " chargeText=" .. tostring(slot.chargeText and slot.chargeText:IsShown() and slot.chargeText:GetText() or "hidden")
          .. " isHL=" .. tostring(slot._isHighlighted)
          .. " _onCooldown=" .. tostring(slot._onCooldown))
      end
    end
  end

  -- /pbzdbg : diagnostic Z-order (glow caché derrière l'icône). Dump immédiat ; "watch" surveille en continu (0.3s) ; "watch off" arrête.
  local _zdbgWatcher = nil

  local function DumpZOrder(prefix)
    local p = prefix or "|cffff44ff[PB-ZDBG]|r "
    print(p .. "=== Z-ORDER / GLOW HIDE DEBUG === t=" .. string.format("%.1f", GetTime())
          .. " combat=" .. tostring(InCombatLockdown()))

    -- 1) Niveaux de frame + état glow par slot actif
    local anyGlow = false
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot:IsShown() then
        local fl   = slot:GetFrameLevel()
        local ifl  = slot.innerFrame    and slot.innerFrame:GetFrameLevel()    or "?"
        local gcfl = slot.glowContainer and slot.glowContainer:GetFrameLevel() or "?"
        local cdfl = slot.cooldown      and slot.cooldown:GetFrameLevel()      or "?"
        local ovfl = slot._cdOverlay    and slot._cdOverlay:GetFrameLevel()    or "?"
        local gcVis = slot.glowContainer
          and ("|cff" .. (slot.glowContainer:IsVisible() and "00ff00" or "ff4444")
               .. tostring(slot.glowContainer:IsVisible()) .. "|r")
          or "?"

        local glowState
        if slot.isHighlighted then
          anyGlow = true
          if slot._useFlipbook then
            local tex = slot.loopFlipTex
            if tex then
              glowState = string.format("|cff00ff00GLOW(flip)|r shown=%s vis=%s alpha=%.2f playing=%s",
                tostring(tex:IsShown()), tostring(tex:IsVisible()),
                tex:GetAlpha(),
                tostring(slot.loopFlipAG and slot.loopFlipAG:IsPlaying()))
            else
              glowState = "|cff00ff00GLOW|r [loopFlipTex=NIL!]"
            end
          else
            local tex = slot.glow
            if tex then
              glowState = string.format("|cff00ff00GLOW(pulse)|r shown=%s alpha=%.2f playing=%s",
                tostring(tex:IsShown()), tex:GetAlpha(),
                tostring(slot.glowAG and slot.glowAG:IsPlaying()))
            else
              glowState = "|cff00ff00GLOW|r [glow=NIL!]"
            end
          end
          if slot.procStartTex and slot.procStartTex:IsShown() then
            glowState = glowState .. " |cffff6600procStart:visible|r"
          end
        else
          glowState = "none"
        end

        local spellName = slot.currentSpellID
          and string.format("%s(%d)", GetSpellName(slot.currentSpellID) or "??", slot.currentSpellID)
          or "vide"
        print(string.format(p .. "slot%d %-28s fl=%d inner=%s gc=%s(vis=%s) cd=%s ov=%s | %s",
          i, spellName, fl, tostring(ifl), tostring(gcfl), gcVis, tostring(cdfl), tostring(ovfl), glowState))
      end
    end

    -- 2) Détection d'inversions Z-order (glowContainer <= inner d'un autre slot)
    local inversions = {}
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.isHighlighted and slot.glowContainer and slot:IsShown() then
        local gcfl = slot.glowContainer:GetFrameLevel()
        for j = 1, MAX_SLOTS do
          if j ~= i then
            local other = slotFrames[j]
            if other and other.innerFrame and other:IsShown() then
              local oifl = other.innerFrame:GetFrameLevel()
              if gcfl <= oifl then
                local warn = string.format("|cffff0000INVERSION!|r slot%d.glowCont(%d) <= slot%d.inner(%d) — glow caché!",
                  i, gcfl, j, oifl)
                table.insert(inversions, warn)
                print(p .. warn)
              end
            end
          end
        end
        -- glowContainer invisible sans raison ?
        if not slot.glowContainer:IsVisible() then
          local warn = string.format("|cffff0000WARN|r slot%d glowContainer:IsVisible()=false (parent hidden?)", i)
          table.insert(inversions, warn)
          print(p .. warn)
        end
        -- Glow texture invisible malgré isHighlighted=true ?
        local glowTex = slot._useFlipbook and slot.loopFlipTex or slot.glow
        if glowTex and (not glowTex:IsShown() or glowTex:GetAlpha() < 0.05) then
          local warn = string.format("|cffff0000WARN|r slot%d glowTex not visible (shown=%s alpha=%.2f) mais isHighlighted=true",
            i, tostring(glowTex:IsShown()), glowTex:GetAlpha())
          table.insert(inversions, warn)
          print(p .. warn)
        end
      end
    end

    -- 3) Glows Blizzard détectés au tick courant
    local glowed = CollectGlowedSpells()
    local glist = {}
    for sid in pairs(glowed) do
      glist[#glist+1] = string.format("%s(%d)", GetSpellName(sid) or "?", sid)
    end
    print(p .. "Blizzard glows: " .. (#glist > 0 and table.concat(glist, ", ") or "(aucun)"))

    -- 4) Bounds glow textures vs slot icons pour slots en glow
    for i = 1, MAX_SLOTS do
      local slot = slotFrames[i]
      if slot and slot.isHighlighted and slot:IsShown() then
        local glowTex = slot._useFlipbook and slot.loopFlipTex or slot.glow
        if glowTex then
          local gl, gb, gw, gh = glowTex:GetRect()
          local sl2, sb, sw, sh = slot:GetRect()
          if gl then
            print(string.format(p .. "  slot%d glow: x=%.0f y=%.0f %dx%d | slot: x=%.0f y=%.0f %dx%d | dépasse G=%s D=%s H=%s B=%s",
              i, gl, gb, gw or 0, gh or 0, sl2, sb, sw or 0, sh or 0,
              tostring((sl2 or 0) > gl),
              tostring((gl + (gw or 0)) > (sl2 + (sw or 0))),
              tostring((gb + (gh or 0)) > (sb + (sh or 0))),
              tostring(sb > gb)))
          end
        end
      end
    end

    -- Conclusion
    if not anyGlow then
      print(p .. "|cffffff00Aucun slot en glow|r — lance /pbzdbg quand le bug est visible")
    elseif #inversions == 0 then
      print(p .. "|cff00ff00Aucune inversion Z détectée|r —"
        .. " bug probable dans rendering sublayer ou parent chain (voir WARN ci-dessus)")
    end
    print(p .. "=== FIN ===")
    return inversions
  end

  SLASH_PBZDBG1 = "/pbzdbg"
  SlashCmdList["PBZDBG"] = function(msg)
    local arg = msg and strtrim(msg):lower() or ""
    if arg == "watch" then
      if _zdbgWatcher then
        print("|cffff44ff[PB-ZDBG]|r Surveillance déjà active — /pbzdbg watch off pour arrêter")
        return
      end
      local lastAnomalyTime = 0
      _zdbgWatcher = ns.NewTicker(0.3, function()
        for i = 1, MAX_SLOTS do
          local slot = slotFrames[i]
          if slot and slot.isHighlighted and slot.glowContainer and slot:IsShown() then
            local gcfl = slot.glowContainer:GetFrameLevel()
            -- Inversion de frame level ?
            for j = 1, MAX_SLOTS do
              if j ~= i then
                local other = slotFrames[j]
                if other and other.innerFrame and other:IsShown() then
                  if gcfl <= other.innerFrame:GetFrameLevel() then
                    local now = GetTime()
                    if now - lastAnomalyTime > 5 then
                      lastAnomalyTime = now
                      DumpZOrder("|cffff0000[PB-ZDBG AUTO]|r ")
                    end
                    return
                  end
                end
              end
            end
            -- Glow texture invisible malgré isHighlighted ?
            local glowTex = slot._useFlipbook and slot.loopFlipTex or slot.glow
            if glowTex and (not glowTex:IsShown() or glowTex:GetAlpha() < 0.05) then
              local now = GetTime()
              if now - lastAnomalyTime > 5 then
                lastAnomalyTime = now
                DumpZOrder("|cffff0000[PB-ZDBG AUTO]|r ")
              end
              return
            end
          end
        end
      end)
      print("|cffff44ff[PB-ZDBG]|r Surveillance démarrée (check /0.3s). /pbzdbg watch off pour arrêter.")
    elseif arg == "watch off" or arg == "off" then
      if _zdbgWatcher then
        _zdbgWatcher:Cancel()
        _zdbgWatcher = nil
        print("|cffff44ff[PB-ZDBG]|r Surveillance arrêtée.")
      else
        print("|cffff44ff[PB-ZDBG]|r Surveillance n'était pas active.")
      end
    else
      DumpZOrder()
    end
  end
end

-- Style d'un slot depuis les reglages (taille, bordure, glow, minuteur, charges, raccourci). Partage avec l'apercu du GUI.
local function StyleSlot(slot, cfg)
  local size = cfg.iconSize or 34
  slot:SetSize(size, size)
  slot.icon:ClearAllPoints()
  slot.icon:SetAllPoints()

  -- Bordure
  if slot.ApplyBorder then slot.ApplyBorder() end

  -- Glow config (type, couleur, taille)
  if slot.ApplyGlowConfig then slot.ApplyGlowConfig() end

  -- Cooldown swipe + texte
  if slot.cooldown then
    local showSwipe = cfg.showCooldownSwipe ~= false
    local showText  = cfg.showCooldownText  ~= false
    if showSwipe or showText then
      slot.cooldown:Show()
      slot.cooldown:SetDrawSwipe(showSwipe)
      if showSwipe then
        slot.cooldown:SetSwipeColor(0, 0, 0, 0.8)
      end
      slot.cooldown:SetHideCountdownNumbers(not showText)
    else
      slot.cooldown:Clear()
      slot.cooldown:Hide()
    end
    -- Taille et couleur du texte du minuteur
    if showText then
      local cdFontSize = cfg.cooldownFontSize or 14
      local cdColor = cfg.cooldownTextColor or { 1, 1, 1, 1 }
      for _, region in pairs({slot.cooldown:GetRegions()}) do
        if region:IsObjectType("FontString") then
          SetFontSafe(region, cfg.cooldownFont, cdFontSize, "OUTLINE")
          region:SetTextColor(cdColor[1], cdColor[2], cdColor[3], cdColor[4] or 1)
        end
      end
    end
  end

  -- Charges
  if slot.chargeText then
    local pos = cfg.chargePosition or "BOTTOMRIGHT"
    local cx  = cfg.chargeOffsetX or 0
    local cy  = cfg.chargeOffsetY or 0
    slot.chargeText:ClearAllPoints()
    slot.chargeText:SetPoint(pos, slot.innerFrame or slot, pos, cx, cy)
    SetFontSafe(slot.chargeText, cfg.chargeFont, cfg.chargeFontSize or 12, "OUTLINE")
    local cc = cfg.chargeColor or { 1, 1, 1, 1 }
    slot.chargeText:SetTextColor(cc[1], cc[2], cc[3], cc[4] or 1)
    if not cfg.showCharges then slot.chargeText:Hide() end
  end

  -- Raccourci clavier
  if slot.keybindText then
    ns.ApplyKeybindFontString(slot.keybindText, slot.innerFrame or slot, cfg)
    if not cfg.showKeybind then slot.keybindText:Hide() end
  end
end
PriorityBar.StyleSlot = function(slot) StyleSlot(slot, ns.GetCfg("priorityBar") or {}) end

function PriorityBar.ApplySettings()
  if InCombatLockdown() then
    -- Reporter l'application apres le combat
    local f = CreateFrame("Frame")
    f:RegisterEvent("PLAYER_REGEN_ENABLED")
    f:SetScript("OnEvent", function(self)
      self:UnregisterAllEvents()
      PriorityBar.ApplySettings()
    end)
    return
  end

  local cfg = ns.GetCfg("priorityBar") or {}

  for i = 1, MAX_SLOTS do
    if slotFrames[i] then StyleSlot(slotFrames[i], cfg) end
  end

  LayoutSlots()

  -- Re-configurer les slots selon la spec active
  local currentSlots = PriorityBar.GetCurrentSpecSlots()
  PriorityBar.ConfigureSlots(currentSlots)
  -- Reappliquer le mode de visibilite (peut avoir change dans les settings)
  PriorityBar.UpdateVisibility()
end

function PriorityBar.SetEnabled(enabled)
  if enabled then
    StartPolling()
    pbLastVisState = nil
    PriorityBar.UpdateVisibility()
  else
    StopPolling()
    pbLastVisState = false  -- enregistrer l'état caché (évite un UpdateVisibility→AnimatePB flash)
    if pbFadeTicker then pbFadeTicker:Cancel(); pbFadeTicker = nil end
    SafeHideContainers()
  end
end

function PriorityBar.Reset()
  for i = 1, MAX_SLOTS do
    if slotFrames[i] then
      slotFrames[i].isHighlighted = true
      StopSlotGlow(slotFrames[i])
      slotFrames[i]:SetAlpha(1)
      -- Remettre le premier sort
      if slotFrames[i].spellIDs and #slotFrames[i].spellIDs > 0 then
        local defaultID = slotFrames[i].spellIDs[1]
        if C_Spell and C_Spell.GetOverrideSpell then
          local ok, ov = pcall(C_Spell.GetOverrideSpell, defaultID)
          if ok and ov and ov ~= defaultID and ov > 0 then defaultID = ov end
        end
        local tex = GetSpellIcon(defaultID)
        if tex then
          slotFrames[i].icon:SetTexture(tex)
          slotFrames[i].currentSpellID = defaultID
        end
      end
    end
  end
end

function PriorityBar.ToggleDebug()
  debugMode = not debugMode
  print("|cff00b0ff[PriorityBar]|r Debug " .. (debugMode and "ON" or "OFF"))
  for i = 1, MAX_SLOTS do
    local slot = slotFrames[i]
    if slot then
      local spells = {}
      for _, sid in ipairs(slot.spellIDs or {}) do
        spells[#spells + 1] = GetSpellName(sid) .. "(" .. sid .. ")"
      end
      print("  Slot " .. i .. ": " .. (slot.slotName or "?") ..
            " | Current: " .. (slot.currentSpellID and (GetSpellName(slot.currentSpellID) .. "(" .. slot.currentSpellID .. ")") or "none") ..
            " | HL: " .. tostring(slot.isHighlighted) ..
            " | Spells: " .. table.concat(spells, ", "))
    end
  end
  if debugMode then
    print("  Button cache: " .. (next(cachedButtonData) and "OK" or "EMPTY — /reload hors combat"))
    local count = 0
    for _ in pairs(cachedButtonData) do count = count + 1 end
    print("  Cached buttons: " .. count)
    local glowed = CollectGlowedSpells()
    local list = {}
    for sid in pairs(glowed) do
      list[#list + 1] = GetSpellName(sid) .. "(" .. sid .. ")"
    end
    print("  Glowed: " .. (#list > 0 and table.concat(list, ", ") or "(none)"))
  end
end

-- Test : force la visibilite pendant 8 sec
function PriorityBar.Test()
  if InCombatLockdown() then
    print("|cff00b0ff[PB]|r Test: impossible en combat")
    return
  end
  testMode = true
  StopPolling()
  SafeShowContainers()
  print("|cff00b0ff[PB]|r Test: slots visibles pendant 8 sec")

  C_Timer.After(2, function()
    -- Simuler un highlight sur slot 1
    if slotFrames[1] and slotFrames[1].spellIDs and #slotFrames[1].spellIDs > 0 then
      local fakeGlow = { [slotFrames[1].spellIDs[1]] = true }
      UpdateSlot(slotFrames[1], fakeGlow)
      print("|cff00b0ff[PB]|r Test: highlight simule sur slot 1")
    end
  end)

  C_Timer.After(8, function()
    PriorityBar.Reset()
    testMode = false
    StartPolling()
    PriorityBar.UpdateVisibility()
    print("|cff00b0ff[PB]|r Test: fin, reprise du polling")
  end)
end

-- Preset Enhancement Shaman
function PriorityBar.LoadEnhancementPreset()
  local slots = {
    { spellIDs = { 60103 },                             name = "A" },  -- Lava Lash
    { spellIDs = { 188196, 188443 },                    name = "B" },  -- Lightning Bolt, Chain Lightning
    { spellIDs = { 17364, 187874, 197214, 1218090 },    name = "Y" },  -- Stormstrike, Crash Lightning, Sundering, Primordial Storm
    { spellIDs = { 444995, 470057 },                    name = "Z" },  -- Surging Totem, Voltaic Blaze
  }
  PriorityBar.ConfigureSlots(slots)
  if ns.DB and ns.DB.priorityBar then
    ns.DB.priorityBar.slots = slots
  end
  print("|cff00b0ff[PB]|r Enhancement preset loaded!")
  if not InCombatLockdown() then
    PriorityBar.UpdateVisibility()
  end
end

-- Drag
function PriorityBar.EnableDrag(enable)
  if InCombatLockdown() then return end
  -- Module desactive : jamais de drag, ni de rectangle bleu. SetPreview a deja ce garde, mais pas
  -- EnableDrag -- or le panneau appelle les DEUX a l'ouverture, et SetDraggable passe en dernier.
  -- SetupDrag remettait alors container:SetAlpha(1) + dragBg:Show() sur une barre coupee : la hitbox
  -- reapparaissait a chaque ouverture du panneau et ne partait qu'en rebasculant le module.
  -- On retombe sur la branche "disable", qui termine par UpdateVisibility() et remet le bon alpha.
  local cfgDrag = ns.GetCfg("priorityBar") or {}
  if enable and cfgDrag.enabled == false then enable = false end
  dragEnabled = enable

  local function OnDragStop(container, sideName)
    container:StopMovingOrSizing()
    if container.SetUserPlaced then pcall(container.SetUserPlaced, container, false) end
    container._userPlaced = true
    local point, _, _, x, y = container:GetPoint()
    if ns.DB and ns.DB.priorityBar then
      ns.DB.priorityBar[sideName .. "Anchor"] = point
      ns.DB.priorityBar[sideName .. "X"] = x
      ns.DB.priorityBar[sideName .. "Y"] = y
    end
  end

  local function SetupDrag(container, sideName)
    if not container then return end
    if enable then
      container:SetAlpha(1)
      container:EnableMouse(true)
      container:RegisterForDrag("LeftButton")
      if ns.Nudge then ns.Nudge.Attach(container, nil, "priorityBar") end   -- fleches = deplacement au pixel
      container:SetScript("OnDragStart", function(self) self:StartMoving() end)
      container:SetScript("OnDragStop", function(self) OnDragStop(self, sideName) end)
      if not container.dragBg then
        container.dragBg = container:CreateTexture(nil, "BACKGROUND")
        container.dragBg:SetAllPoints()
        container.dragBg:SetColorTexture(0, 0.69, 1, 0.15)
      end
      container.dragBg:Show()
      -- Drag sur les slots enfants aussi
      for i = 1, MAX_SLOTS do
        local slot = slotFrames[i]
        if slot and slot:GetParent() == container then
          slot:RegisterForDrag("LeftButton")
          if ns.Nudge then ns.Nudge.Attach(slot, container, "priorityBar") end   -- fleches = deplacement au pixel
          -- Conteneur relu au drag : un slot change de cote (SetParent de LayoutSlots) sans que le drag soit
          -- rearme ; le conteneur capture ici deplacait alors l'autre cote
          slot:SetScript("OnDragStart", function(s)
            local c = s:GetParent()
            if c == leftContainer or c == rightContainer then c:StartMoving() end
          end)
          slot:SetScript("OnDragStop", function(s)
            local c = s:GetParent()
            if c == leftContainer then OnDragStop(c, "left")
            elseif c == rightContainer then OnDragStop(c, "right") end
          end)
        end
      end
    else
      container:EnableMouse(false)
      container:SetScript("OnDragStart", nil)
      container:SetScript("OnDragStop", nil)
      if container.dragBg then container.dragBg:Hide() end
      for i = 1, MAX_SLOTS do
        local slot = slotFrames[i]
        if slot and slot:GetParent() == container then
          slot:RegisterForDrag()
          slot:SetScript("OnDragStart", nil)
          slot:SetScript("OnDragStop", nil)
        end
      end
    end
  end

  SetupDrag(leftContainer, "left")
  SetupDrag(rightContainer, "right")

  if not enable then
    pbLastVisState = nil
    PriorityBar.UpdateVisibility()
  end
end

function PriorityBar.SetDraggable(on)
  PriorityBar.EnableDrag(on)
end

-- leftContainer/rightContainer sont locales (pas de nom global) : accesseur pour le survol GUI (ModuleHoverOverlay.lua)
function PriorityBar.GetContainers()
  return { left = leftContainer, right = rightContainer }
end

function PriorityBar.SetPreview(on)
  if InCombatLockdown() then return end
  if on then
    -- Ne pas afficher si le GUI cache explicitement la barre
    if pbHiddenForGui then return end
    -- Module desactive : jamais de preview (meme garde que CastBar.SetPreview).
    local cfgPrev = ns.GetCfg("priorityBar") or {}
    if cfgPrev.enabled == false then
      pbLastVisState = nil   -- forcer la reevaluation (l'etat courant peut venir d'un affichage force)
      PriorityBar.UpdateVisibility()
      return
    end
    -- Forcer l'affichage pour la preview (plus de StateDriver à suspendre)
    SafeShowContainers()
    PriorityBar.SetPlaceholders(true)
    -- Enregistrer l'etat force : sans ca, couper la barre ensuite laissait
    -- UpdateVisibility croire qu'elle etait deja cachee (pbLastVisState=false)
    -- et les conteneurs restaient a alpha 1 a l'ecran.
    pbLastVisState = true
  else
    PriorityBar.SetPlaceholders(false)
    for i = 1, MAX_SLOTS do
      if slotFrames[i] then
        slotFrames[i].isHighlighted = true
        StopSlotGlow(slotFrames[i])
      end
    end
    pbLastVisState = nil
    PriorityBar.UpdateVisibility()
  end
end

-- Repasse les conteneurs en positionnement "par reglages". LayoutSlots ne consulte QUE les
-- ancres de la DB (leftAnchor/rightAnchor) -- _userPlaced n'est jamais relu -- donc les effacer
-- est la seule facon de rendre la main aux sliders de decalage apres un drag ou un profil
-- importe avec une position figee.
function PriorityBar.ClearDragPositions()
  if leftContainer then leftContainer._userPlaced = false end
  if rightContainer then rightContainer._userPlaced = false end
  if ns.DB and ns.DB.priorityBar then
    ns.DB.priorityBar.leftAnchor = nil
    ns.DB.priorityBar.leftX = nil
    ns.DB.priorityBar.leftY = nil
    ns.DB.priorityBar.rightAnchor = nil
    ns.DB.priorityBar.rightX = nil
    ns.DB.priorityBar.rightY = nil
  end
end

function PriorityBar.ResetPositions()
  PriorityBar.ClearDragPositions()
  LayoutSlots()
end

-- Gestion per-spec des slots

-- Forever : pas de vraies specialisations, la barre est propre a la CLASSE. La cle de stockage
-- (slotsBySpec / layoutBySpec) est alors "class:<CLASSE>" au lieu d'un specID.
-- Les donnees d'avant (une entree par specID deduit) sont reprises une fois : celle de la spe courante,
-- sinon la premiere spe de la classe qui en avait.
local _pbClassMigrated = {}
local function MigrateSpecDataToClass(key)
  if _pbClassMigrated[key] then return end
  local pb = ns.DB and ns.DB.priorityBar
  if not pb then return end   -- DB pas encore prete : on retentera
  _pbClassMigrated[key] = true
  local Colors = ns.Modules and ns.Modules.Colors
  local cd = Colors and Colors._classKeyMap and Colors._classKeyMap[key:sub(7):lower()]
  if not cd then return end
  for _, tbl in ipairs({ "slotsBySpec", "layoutBySpec" }) do
    pb[tbl] = pb[tbl] or {}
    if pb[tbl][key] == nil then
      local best
      local cur = ns._specID
      if cur and pb[tbl][cur] ~= nil then best = pb[tbl][cur] end
      if best == nil then
        for _, sp in ipairs(cd.specs) do
          if pb[tbl][sp.id] ~= nil then best = pb[tbl][sp.id]; break end
        end
      end
      if best ~= nil then pb[tbl][key] = type(best) == "table" and CopyTable(best) or best end
    end
  end
end

local function GetCurrentSpecID_Internal()
  if ns.IsForever then
    local _, classFile = UnitClass("player")
    if classFile then
      local key = "class:" .. classFile
      MigrateSpecDataToClass(key)
      return key
    end
  end
  if ns.GetSpecialization then
    local specIndex = ns.GetSpecialization()
    if specIndex and specIndex > 0 then
      local ok, specID = pcall(ns.GetSpecializationInfo, specIndex)
      if ok and specID and specID > 0 then return specID end
    end
  end
  return 0
end

GetCurrentLayoutDef = function()
  local specID = GetCurrentSpecID_Internal()
  local id = ns.DB and ns.DB.priorityBar and ns.DB.priorityBar.layoutBySpec
              and ns.DB.priorityBar.layoutBySpec[specID]
  if id then
    for _, def in ipairs(LAYOUT_DEFS) do
      if def.id == id then return def end
    end
  end
  return LAYOUT_DEFS[1]  -- fallback : 2x2
end

function PriorityBar.GetCurrentSpecID()
  return GetCurrentSpecID_Internal()
end

function PriorityBar.GetCurrentSpecLayout()
  local specID = GetCurrentSpecID_Internal()
  return (ns.DB and ns.DB.priorityBar and ns.DB.priorityBar.layoutBySpec
          and ns.DB.priorityBar.layoutBySpec[specID]) or "2x2"
end

function PriorityBar.SetCurrentSpecLayout(id)
  if InCombatLockdown() then return end
  local specID = GetCurrentSpecID_Internal()
  if not ns.DB then ns.DB = {} end
  if not ns.DB.priorityBar then ns.DB.priorityBar = {} end
  if not ns.DB.priorityBar.layoutBySpec then ns.DB.priorityBar.layoutBySpec = {} end
  ns.DB.priorityBar.layoutBySpec[specID] = id
  LayoutSlots()
  local slots = PriorityBar.GetCurrentSpecSlots()
  PriorityBar.ConfigureSlots(slots)
end

-- Recharge le layout et les slots pour la spec active (ex : changement de spé)
function PriorityBar.RefreshLayout()
  LayoutSlots()
  local slots = PriorityBar.GetCurrentSpecSlots()
  PriorityBar.ConfigureSlots(slots)
end

function PriorityBar.GetCurrentSpecSlots()
  local specID = GetCurrentSpecID_Internal()
  local layoutDef = GetCurrentLayoutDef()
  -- Construire la liste ordonnée des noms pour ce layout
  local allNames = {}
  for _, n in ipairs(layoutDef.leftNames)  do allNames[#allNames + 1] = n end
  for _, n in ipairs(layoutDef.rightNames) do allNames[#allNames + 1] = n end

  -- Obtenir la table brute des slots et migrer l'ancien format tableau → map par nom
  local function LoadSlotMap()
    if not (ns.DB and ns.DB.priorityBar and ns.DB.priorityBar.slotsBySpec) then return nil end
    local raw = ns.DB.priorityBar.slotsBySpec[specID]
    if not raw then return nil end
    -- Migration : ancien format tableau {[1]={name=…,spellIDs=…}, …} → map {["A"]={spellIDs=…}, …}
    if raw[1] ~= nil then
      local newMap = {}
      for _, entry in ipairs(raw) do
        if type(entry) == "table" and entry.name then
          newMap[entry.name] = { spellIDs = entry.spellIDs or {} }
        end
      end
      ns.DB.priorityBar.slotsBySpec[specID] = newMap
      return newMap
    end
    return raw
  end

  local slotMap = LoadSlotMap()
  if slotMap then
    local result = {}
    for i, slotName in ipairs(allNames) do
      local data = slotMap[slotName]
      result[i] = { spellIDs = (data and data.spellIDs) or {}, stealth = data and data.stealth, ready = data and data.ready, name = slotName }
    end
    return result, specID
  end
  -- Slots vides avec noms issus du layout
  local empty = {}
  for i, slotName in ipairs(allNames) do
    empty[i] = { spellIDs = {}, name = slotName }
  end
  return empty, specID
end

function PriorityBar.SaveCurrentSpecSlots()
  local specID = GetCurrentSpecID_Internal()
  local layoutDef = GetCurrentLayoutDef()
  local allNames = {}
  for _, n in ipairs(layoutDef.leftNames)  do allNames[#allNames + 1] = n end
  for _, n in ipairs(layoutDef.rightNames) do allNames[#allNames + 1] = n end
  if not ns.DB then ns.DB = {} end
  if not ns.DB.priorityBar then ns.DB.priorityBar = {} end
  if not ns.DB.priorityBar.slotsBySpec then ns.DB.priorityBar.slotsBySpec = {} end
  -- Préserver les données des autres noms de slots (cross-layout persistence)
  local existing = ns.DB.priorityBar.slotsBySpec[specID]
  -- Si encore l'ancien format tableau → vider (la migration se fera au prochain Get)
  if type(existing) ~= "table" or existing[1] ~= nil then existing = {} end
  -- Sauvegarder uniquement les noms du layout actif, sans toucher aux autres
  for i, slotName in ipairs(allNames) do
    local frame = slotFrames[i]
    local ids = frame and (frame._allIDs or frame.spellIDs)
    -- Sorts Camouflage : seulement ceux encore presents dans le slot
    local stealth
    if frame and PBEdit.HasStealth(frame) then
      for _, sid in ipairs(ids) do
        if frame._stealthSet[sid] then stealth = stealth or {}; stealth[sid] = true end
      end
    end
    -- Sorts "Glow si disponible" (Forever) : idem
    local ready
    if frame and frame._readySet then
      for _, sid in ipairs(ids) do
        if frame._readySet[sid] then ready = ready or {}; ready[sid] = true end
      end
    end
    existing[slotName] = { spellIDs = ids and { unpack(ids) } or {}, stealth = stealth, ready = ready }
  end
  ns.DB.priorityBar.slotsBySpec[specID] = existing
  -- Retourner un tableau positionnel (compatible avec le code existant)
  local result = {}
  for i, slotName in ipairs(allNames) do
    result[i] = { spellIDs = existing[slotName].spellIDs, stealth = existing[slotName].stealth, ready = existing[slotName].ready, name = slotName }
  end
  return result
end

--- Marque / demarque un sort du slot comme sort Camouflage (Voleur, Druide)
function PriorityBar.SetSlotSpellStealth(slotIndex, sid, on)
  if InCombatLockdown() then return end
  local slot = slotFrames[slotIndex]
  if not slot then return end
  slot._stealthSet = slot._stealthSet or {}
  slot._stealthSet[sid] = on and true or nil
  if not next(slot._stealthSet) then slot._stealthSet = nil end
  PriorityBar.SetSlotSpells(slotIndex, slot._allIDs or slot.spellIDs or {})
end

--- Forever : marque / demarque un sort du slot "Glow si disponible"
function PriorityBar.SetSlotSpellReady(slotIndex, sid, on)
  if InCombatLockdown() then return end
  local slot = slotFrames[slotIndex]
  if not slot then return end
  slot._readySet = slot._readySet or {}
  slot._readySet[sid] = on and true or nil
  if not next(slot._readySet) then slot._readySet = nil end
  PriorityBar.SetSlotSpells(slotIndex, slot._allIDs or slot.spellIDs or {})
end

function PriorityBar.SetSlotSpells(slotIndex, newSpellIDs)
  if InCombatLockdown() then return end
  local slot = slotFrames[slotIndex]
  if not slot then return end
  slot._allIDs = { unpack(newSpellIDs) }
  -- Sorts Camouflage : on garde le marquage des sorts encore presents
  if slot._stealthSet then
    local keep = {}
    for _, sid in ipairs(slot._allIDs) do if slot._stealthSet[sid] then keep[sid] = true end end
    slot._stealthSet = next(keep) and keep or nil
  end
  if slot._readySet then
    local keep = {}
    for _, sid in ipairs(slot._allIDs) do if slot._readySet[sid] then keep[sid] = true end end
    slot._readySet = next(keep) and keep or nil
  end
  PBEdit.StealthFilter(slot)
  -- Mettre a jour la macro du SecureActionButton (sort affiche d'abord)
  PBEdit.ApplyMacro(slot)
  -- Mettre a jour l'icone et la visibilite du slot
  if #slot.spellIDs > 0 then
    local defaultID = slot.spellIDs[1]
    if C_Spell and C_Spell.GetOverrideSpell then
      local ok, ov = pcall(C_Spell.GetOverrideSpell, defaultID)
      if ok and ov and ov ~= defaultID and ov > 0 then defaultID = ov end
    end
    ClearPlaceholder(slot)
    local tex = GetSpellIcon(defaultID)
    if tex then
      slot.icon:SetTexture(tex)
      slot.currentSpellID = defaultID
    end
    slot._hidden = false
    slot:SetAlpha(1)
    slot:Show()
  elseif PBEdit.HasStealth(slot) then
    -- Que des sorts Camouflage, hors furtivite : masque par l'opacite (cf. SlotHide)
    slot.currentSpellID = nil
    slot._hidden = true
    slot:SetAlpha(0)
    slot:Show()
  else
    ClearSlotCDMSubscription(slot)
    slot.currentSpellID = nil
    ApplyEmptySlot(slot, slotIndex, PanelOpen())
  end
  -- Forcer la mise à jour de visibilité des conteneurs (utile en mode "always")
  pbLastVisState = nil
  PriorityBar.UpdateVisibility()
  RebuildChargeCache()
  RebuildLearnedCache()
  PriorityBar.SaveCurrentSpecSlots()
end

-- Detection de la surbrillance d'aide (Spell Activation Overlay)

-- Retourne la liste des sorts de la spec active (depuis le spellbook)
-- Filtre : uniquement les sorts avec surbrillance d'aide (Spell Activation Overlay)
function PriorityBar.GetSpecSpells()
  local spells = {}
  local seen   = {}

  -- API TWW (C_SpellBook)
  if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
    local ok1, numLines = pcall(C_SpellBook.GetNumSpellBookSkillLines)
    if ok1 and numLines then
      for lineIdx = 1, numLines do
        local ok2, lineInfo = pcall(C_SpellBook.GetSpellBookSkillLineInfo, lineIdx)
        if ok2 and lineInfo and lineInfo.numSpellBookItems then
          -- Ignorer les tabs d'autres specs (off-spec)
          if not lineInfo.offSpecID or lineInfo.offSpecID == 0 then
            local startSlot = lineInfo.itemIndexOffset + 1
            local endSlot   = lineInfo.itemIndexOffset + lineInfo.numSpellBookItems
            for slot = startSlot, endSlot do
              local bank = Enum.SpellBookSpellBank and Enum.SpellBookSpellBank.Player or "spell"
              local ok3, info = pcall(C_SpellBook.GetSpellBookItemInfo, slot, bank)
              if ok3 and info and info.spellID and info.spellID > 0 and not seen[info.spellID]
                and not (ns.REMOVED_SPELLS and ns.REMOVED_SPELLS[info.spellID]) then
                if not info.isPassive then
                  seen[info.spellID] = true
                  local name = info.name
                  local icon = info.iconID
                  if not name and C_Spell and C_Spell.GetSpellName then
                    local ok4, n = pcall(C_Spell.GetSpellName, info.spellID)
                    if ok4 then name = n end
                  end
                  if name then
                    spells[#spells + 1] = { id = info.spellID, name = name, icon = icon }
                  end
                end
              end
            end
          end
        end
      end
    end
  end

  -- Fallback ancienne API (pre-DF)
  if #spells == 0 then
    local ok1, numTabs = pcall(GetNumSpellTabs)
    if ok1 and numTabs then
      for t = 1, numTabs do
        local ok2, _, _, offset, numInTab, _, offspecID = pcall(GetSpellTabInfo, t)
        if ok2 and (not offspecID or offspecID == 0) then
          for i = offset + 1, offset + (numInTab or 0) do
            local ok3, spellType, id = pcall(GetSpellBookItemInfo, i, "spell")
            if ok3 and spellType == "SPELL" and id and id > 0 and not seen[id] then
              seen[id] = true
              local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
              local icon = GetSpellTexture and GetSpellTexture(id)
              if name then
                spells[#spells + 1] = { id = id, name = name, icon = icon }
              end
            end
          end
        end
      end
    end
  end

  -- Sorts supplémentaires par spec (absents du grimoire Blizzard mais présents en rotation)
  -- Chaque entrée : { id, fallbackName, fallbackIcon } — garantit l'affichage même si l'API échoue
  local EXTRA_SPEC_SPELLS = {
    [265] = {
      { id = 30146, fallbackName = "Invocation de gangregarde", fallbackIcon = 136216 },
    },
  }
  -- Résolution du specID courant : priorité ns._specID, fallback API directe
  local currentSpecID = ns._specID
  if not currentSpecID then
    local specIdx = ns.GetSpecialization and ns.GetSpecialization()
    if specIdx then
      local ok, sid2 = pcall(ns.GetSpecializationInfo, specIdx)
      if ok and sid2 then currentSpecID = sid2 end
    end
  end
  if currentSpecID and EXTRA_SPEC_SPELLS[currentSpecID] then
    for _, extra in ipairs(EXTRA_SPEC_SPELLS[currentSpecID]) do
      local sid = extra.id
      if not seen[sid] then
        seen[sid] = true
        local name, icon = extra.fallbackName, extra.fallbackIcon
        -- Tenter de récupérer nom/icône depuis l'API (plus à jour que le fallback)
        if C_Spell and C_Spell.GetSpellInfo then
          local ok, info = pcall(C_Spell.GetSpellInfo, sid)
          if ok and info and info.name then name = info.name; icon = info.iconID end
        end
        if not name or not icon then
          local ok, n, _, ic = pcall(GetSpellInfo, sid)
          if ok then
            if n then name = n end
            if ic then icon = ic end
          end
        end
        spells[#spells + 1] = { id = sid, name = name or ("Spell " .. sid), icon = icon }
      end
    end
  end

  -- Forever : le grimoire ne liste que les sorts appris ; le Gestionnaire de recharge (CDM) connait ceux de la
  -- classe pas encore debloques. On les ajoute (sauf si un rang du meme sort est deja appris, qui garde son ID)
  -- pour pouvoir les placer d'avance : le slot reste masque tant que le sort n'est pas appris.
  if ns.IsForever and C_CooldownViewer and C_CooldownViewer.GetCooldownViewerCategorySet
     and C_CooldownViewer.GetCooldownViewerCooldownInfo and Enum.CooldownViewerCategory then
    local keys = {}
    if ns.SpellIdentityKey then
      for _, e in ipairs(spells) do
        local k = ns.SpellIdentityKey(e.id)
        if k then keys[k] = true end
      end
    end
    for _, catName in ipairs({ "Essential", "Utility" }) do
      local cat = Enum.CooldownViewerCategory[catName]
      local okS, ids = false, nil
      if cat then okS, ids = pcall(C_CooldownViewer.GetCooldownViewerCategorySet, cat, true) end
      if okS and type(ids) == "table" then
        for _, cdID in ipairs(ids) do
          local okI, info = pcall(C_CooldownViewer.GetCooldownViewerCooldownInfo, cdID)
          local sid = okI and type(info) == "table" and (info.spellID or info.overrideSpellID) or nil
          if sid and sid > 0 and not seen[sid] then
            local key = ns.SpellIdentityKey and ns.SpellIdentityKey(sid)
            if not (key and keys[key]) then
              local okN, name = pcall(C_Spell.GetSpellName, sid)
              if okN and name then
                seen[sid] = true
                if key then keys[key] = true end
                local okT, icon = pcall(C_Spell.GetSpellTexture, sid)
                spells[#spells + 1] = { id = sid, name = name, icon = okT and icon or nil }
              end
            end
          end
        end
      end
    end
  end

  -- ns.FoldAccentsLower (Core.lua) : cf. Tactics.lua -- strcmputf8i seul ne
  -- suffisait pas pour ce client (toujours classé après Z).
  table.sort(spells, function(a, b) return ns.FoldAccentsLower(a.name) < ns.FoldAccentsLower(b.name) end)
  -- Un seul choix par sort : sans cela, chaque rang appris ajoute une ligne identique a la liste.
  if ns.IsForever and ns.DedupeSpellRanks then
    spells = ns.DedupeSpellRanks(spells, function(v) return v.id end, function(v, id) v.id = id end)
  end

  return spells
end
