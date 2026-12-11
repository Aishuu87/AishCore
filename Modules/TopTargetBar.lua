-- Modules/TopTargetBar.lua
-- Barre de cible détaillée (haut d'écran) + cible de la cible
local addonName, ns = ...
local L = ns.L

ns.Modules = ns.Modules or {}
local TopTargetBar = {}
ns.Modules.TopTargetBar = TopTargetBar

-- Constantes
-- Texture de la barre : cle de config resolue a chaque appel (ns.BAR_TEXTURES),
-- pour que le choix du dropdown s'applique sans /reload.
local function BarTex()
    return ns.ResolveBarTexFromKey((ns.GetCfg("topTargetBar") or {}).barTexture)
end
local DEFAULT_FONT    = ns.FONT_FALLBACK  -- police du jeu (2002), aucune media pack requise
local DEFAULT_HP_FONT = ns.FONT_FALLBACK
local DARK          = 14 / 255   -- #0e0e0e

-- Couleurs (identiques aux conditions WA)
local CLASS_COLORS = {
    DEATHKNIGHT = { 0.769, 0.122, 0.231 },
    DEMONHUNTER = { 0.639, 0.188, 0.788 },
    DRUID       = { 1.000, 0.490, 0.039 },
    EVOKER      = { 0.094, 0.412, 0.345 },
    HUNTER      = { 0.663, 0.824, 0.443 },
    MAGE        = { 0.251, 0.780, 0.922 },
    MONK        = { 0.000, 1.000, 0.588 },
    PALADIN     = { 0.961, 0.549, 0.729 },
    PRIEST      = { 1.000, 1.000, 1.000 },
    ROGUE       = { 1.000, 0.961, 0.412 },
    SHAMAN      = { 0.000, 0.439, 0.871 },
    WARLOCK     = { 0.529, 0.529, 0.929 },
    WARRIOR     = { 0.780, 0.612, 0.431 },
}

-- Couleur des PNJ selon leur réaction envers le joueur
--   reaction == 4 → neutre, > 4 → amical, < 4 → hostile
local REACTION_COLORS = {
    neutral  = { 0.855, 0.773, 0.361 },
    friendly = { 0.294, 0.686, 0.298 },
    hostile  = { 0.780, 0.251, 0.251 },
}

-- Couleurs de difficulté de niveau (texte de niveau)
-- Paliers de difficulte (memes valeurs que Platynator / couleurs Blizzard de quete)
local LEVEL_COLORS = {
    skull   = { 1.00, 0.10, 0.10 },   -- impossible (rouge)
    hard    = { 1.00, 0.50, 0.25 },   -- tres difficile (orange)
    normal  = { 1.00, 0.82, 0.00 },   -- difficile (jaune)
    easy    = { 0.25, 0.75, 0.25 },   -- standard (vert)
    trivial = { 0.50, 0.50, 0.50 },   -- trivial (gris)
}

-- Couleurs des barres de ressource par type de puissance (fallback si PowerBarColor absent)
local POWER_COLORS = {
    MANA         = { 0.00, 0.45, 1.00 },
    RAGE         = { 0.78, 0.25, 0.25 },
    FOCUS        = { 1.00, 0.55, 0.20 },
    ENERGY       = { 1.00, 0.82, 0.00 },
    COMBO_POINTS = { 1.00, 0.82, 0.00 },
    RUNES        = { 0.55, 0.55, 0.55 },
    RUNIC_POWER  = { 0.00, 0.82, 1.00 },
    SOUL_SHARDS  = { 0.50, 0.32, 0.55 },
    LUNAR_POWER  = { 0.30, 0.52, 0.90 },
    HOLY_POWER   = { 0.95, 0.90, 0.60 },
    MAELSTROM    = { 0.00, 0.50, 1.00 },
    CHI          = { 0.71, 0.90, 0.78 },
    INSANITY     = { 0.40, 0.00, 0.80 },
    FURY         = { 0.79, 0.26, 0.99 },
    PAIN         = { 1.00, 0.61, 0.00 },
    ESSENCE      = { 0.00, 0.78, 0.87 },
}

-- Helpers couleur
local function GetUnitColor(unit)
    if UnitIsPlayer(unit) then
        -- Indexation CLASS_COLORS[classFile] dans le pcall : classFile peut etre une valeur secrete (cf. UnitBars.lua)
        local ok, color = pcall(function()
            local classFile = select(2, UnitClass(unit))
            return classFile and CLASS_COLORS[classFile]
        end)
        if ok and color then return color end
        -- UnitClass inaccessible (valeur privee/secrete) : repli sur "allie" visible plutot que DARK (sinon nom/barre invisibles)
        return REACTION_COLORS.friendly
    end
    local ok, reaction = pcall(function() return UnitReaction(unit, "player") end)
    if ok and reaction then
        -- UnitReaction peut retourner un nombre prive en raid : le detainter avant toute comparaison
        local r = tonumber(tostring(reaction)) or 0
        if     r == 4 then return REACTION_COLORS.neutral
        elseif r  > 4 then return REACTION_COLORS.friendly
        else               return REACTION_COLORS.hostile
        end
    end
    -- UnitReaction inaccessible (valeur privee en instance/raid) : supposer hostile (DARK rendrait le nom invisible)
    return REACTION_COLORS.hostile
end

local function GetPowerBarColor(unit)
    -- Meme precaution que GetUnitColor : indexation par powerToken dans le pcall (peut etre secrete)
    local ok, color = pcall(function()
        local powerToken = select(2, UnitPowerType(unit))
        if not powerToken then return nil end
        -- Privilégier le tableau officiel Blizzard (contient les couleurs localisées)
        if PowerBarColor and PowerBarColor[powerToken] then
            local c = PowerBarColor[powerToken]
            return { c.r or 1, c.g or 0.82, c.b or 0 }
        end
        return POWER_COLORS[powerToken]
    end)
    if ok and color then return color end
    return { 1.00, 0.82, 0.00 }  -- jaune (énergie) par défaut
end

-- Palier de difficulte d'un PNJ ("Trivial" / "Easy" / "Normal" / "Hard" / "Skull" = gris / vert / jaune / orange / rouge),
-- comme Platynator : difficulte relative du client (Retail / Forever), sinon ecart de niveau (seuils Blizzard).
-- nil : unite absente.
local function GetDifficultyTier(unit)
    if not UnitExists(unit) then return nil end
    local api, E = C_PlayerInfo and C_PlayerInfo.GetContentDifficultyCreatureForPlayer, Enum and Enum.RelativeContentDifficulty
    if api and E then
        local ok, t = pcall(function()
            local d = api(unit)
            if     d == E.Trivial    then return "Trivial"
            elseif d == E.Easy       then return "Easy"
            elseif d == E.Fair       then return "Normal"
            elseif d == E.Difficult  then return "Hard"
            elseif d == E.Impossible then return "Skull"
            end
        end)
        if ok and t then return t end
    end
    -- tonumber(tostring()) necessaire pour detainter les valeurs privees TWW (tonumber seul ne suffit pas)
    local ok1, lvl  = pcall(function() return tonumber(tostring(UnitLevel(unit))) or 0 end)
    local ok2, plvl = pcall(function() return tonumber(tostring(UnitEffectiveLevel and UnitEffectiveLevel("player") or UnitLevel("player"))) or 0 end)
    if not ok1 then lvl = 0 end
    if not ok2 then plvl = 0 end
    if lvl == -1 then return "Skull" end
    local diff = lvl - plvl
    if diff >= 5 then return "Skull"
    elseif diff >= 3 then return "Hard"
    elseif diff >= -2 then return "Normal"
    elseif -diff <= ((GetQuestGreenRange and GetQuestGreenRange()) or 8) then return "Easy"
    end
    return "Trivial"
end

-- Reaction d'une unite : "Hostile" / "Neutral" / "Friendly" (illisible, valeur privee en instance : hostile)
local function GetReactionKind(unit)
    local ok, reaction = pcall(function() return UnitReaction(unit, "player") end)
    if ok and reaction then
        local r = tonumber(tostring(reaction)) or 0
        if r == 4 then return "Neutral" elseif r > 4 then return "Friendly" end
    end
    return "Hostile"
end

local TIER_COLOR = { Trivial = "trivial", Easy = "easy", Normal = "normal", Hard = "hard", Skull = "skull" }
local REACT_COLOR = { Hostile = "hostile", Neutral = "neutral", Friendly = "friendly" }

-- Couleur d'un element ("Level" / "Name" / "Bar") selon les cases diff<Elem> / react<Elem> lues par get(prop) ;
-- couleurs diffColor<Palier> / reactColor<Reaction>. Difficulte prioritaire sur la reaction. Joueurs : couleur de
-- classe. nil = aucune case cochee (couleur par defaut de l'element). preview : unite absente, palier "Skull" /
-- reaction "Hostile" pour l'apercu.
local function ResolveUnitColor(unit, elem, get, preview)
    local diffOn, reactOn = get("diff" .. elem), get("react" .. elem)
    if not (diffOn or reactOn) then return nil end
    local exists = UnitExists(unit)
    if not exists and not preview then return nil end
    if exists and UnitIsPlayer(unit) then return GetUnitColor(unit) end
    if diffOn then
        local t = exists and GetDifficultyTier(unit) or "Skull"
        if t then return get("diffColor" .. t) or LEVEL_COLORS[TIER_COLOR[t]] end
    end
    local r = exists and GetReactionKind(unit) or (type(preview) == "string" and preview or "Hostile")
    return get("reactColor" .. r) or REACTION_COLORS[REACT_COLOR[r]]
end

-- Reglage de la Top Target (defaut si absent)
local function TTBGet(prop)
    local db = ns.GetCfg("topTargetBar")
    local v = db and db[prop]
    if v == nil then
        local d = ns.Defaults and ns.Defaults.topTargetBar
        v = d and d[prop]
    end
    return v
end

-- Couleur du nom / de la barre : case Difficulte / Reaction cochee, sinon classe (joueurs) ou gris clair (PNJ)
local NPC_PLAIN = { 0.85, 0.85, 0.85 }
local function ElemColor(unit, elem, preview)
    local c = ResolveUnitColor(unit, elem, TTBGet, preview)
    if c then return c end
    if UnitExists(unit) and UnitIsPlayer(unit) then return GetUnitColor(unit) end
    return NPC_PLAIN
end

-- Couleur du niveau (barre du joueur : pas de reglage propre)
local function GetLevelColor(unit)
    if UnitIsPlayer(unit) then return GetUnitColor(unit) end
    return LEVEL_COLORS[TIER_COLOR[GetDifficultyTier(unit) or "Normal"]]
end

-- Séparateur bullet (U+2022), échappé en décimal Lua
local BULLET = "\226\128\162"

-- Retourne le préfixe de niveau : "70 • ", "RARE • 70 • ", "??? • ", etc.
local function GetLevelPrefix(unit)
    local ok1, lvl = pcall(function() return tonumber(tostring(UnitLevel(unit))) or 0 end)
    local classif = UnitClassification(unit) or ""
    if not ok1 then lvl = 0 end
    local sep = " " .. BULLET .. " "
    if     lvl == -1              then return "???" .. sep
    elseif classif == "worldboss" then return "\226\152\133" .. sep
    elseif classif == "rareelite" then return L["TOPTARGET_LABEL_RAREELITE"] .. sep .. lvl .. sep
    elseif classif == "rare"      then return L["TOPTARGET_LABEL_RARE"] .. sep .. lvl .. sep
    elseif classif == "elite"     then return lvl .. "+" .. sep
    else                               return lvl .. sep
    end
end

-- Partages avec UnitBars (niveau devant le nom de la barre de cible)
TopTargetBar.GetLevelColor  = GetLevelColor
TopTargetBar.GetLevelPrefix = GetLevelPrefix
TopTargetBar.ResolveUnitColor = ResolveUnitColor

local function AbbreviateNumber(n)
    -- n est un nombre propre (fourni par Blizzard C via OnValueChanged), comparaisons >= sures
    n = tonumber(n) or 0
    if     n >= 1e9 then return string.format("%.1fG", n / 1e9)
    elseif n >= 1e6 then return string.format("%.1fM", n / 1e6)
    elseif n >= 1e3 then return string.format("%.0fK", n / 1e3)
    else                 return string.format("%.0f",  n)
    end
end

-- Encode une couleur RGB (0-1 floats) + texte en escape color WoW
local function Colorize(r, g, b, text)
    return string.format("|cff%02x%02x%02x%s|r", r * 255, g * 255, b * 255, text)
end

-- Cache HP mis à jour par le hook TargetFrame.HealthBar (valeurs propres du C engine).
-- Utilisé pour SetMinMaxValues/SetValue de notre barre de vie.
local _hp = {
    target       = { cur = 0, max = 1 },
    targettarget = { cur = 0, max = 1 },
}

-- État des frames
local f_target      = nil
local f_tt          = nil
local ttbPreviewMode = false  -- panel settings ouvert → noms de test

-- Enregistre les StateDrivers de visibilité sur f_target et f_tt (appelé après Create() et à chaque ApplySettings()).
-- RegisterStateDriver appelle SetAttribute, bloqué en combat : on diffère.
local pendingDriverUpdate = false

-- ElvUI : masquer la barre de cible ElvUI via alpha (SetAlpha jamais bloqué), pcall silencieux si absent
local function ApplyElvUITargetAlpha()
    local db = ns.GetCfg("topTargetBar")
    local alpha = (db and db.enabled == false) and 0 or 1
    local candidates = { "ElvUF_Target", "oUF_ElvUI_target" }
    for _, name in ipairs(candidates) do
        local f = _G[name]
        if f and f.SetAlpha then
            pcall(f.SetAlpha, f, alpha)
        end
    end
end

local function SetTTBVisibilityDrivers()
    if not f_target then return end
    if InCombatLockdown() then
        pendingDriverUpdate = true
        return
    end
    pendingDriverUpdate = false
    local db       = ns.GetCfg("topTargetBar")
    local disabled = db and db.enabled == false
    -- Le TTB reste visible en véhicule : on n'exclut que les pet battles.
    local blocked  = C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle()
    if disabled or blocked then
        RegisterStateDriver(f_target, "visibility", "hide")
        -- nameFrame et hpFrame sont parentés à UIParent → masquer explicitement
        if f_target.nameFrame then f_target.nameFrame:Hide() end
        if f_target.hpFrame   then f_target.hpFrame:Hide()   end
        if f_tt then RegisterStateDriver(f_tt, "visibility", "hide") end
    elseif ttbPreviewMode then
        -- Apercu GUI (panneau ouvert) : affichage force, meme sans cible reelle.
        -- Sans cette branche, re-cocher "Activer" pendant que le panneau est
        -- ouvert retombait sur le driver [@target,exists] et l'apercu ne
        -- revenait pas (il n'est arme qu'au OnShow du panneau).
        RegisterStateDriver(f_target, "visibility", "show")
        if f_target.nameFrame then f_target.nameFrame:Show() end
        if f_target.hpFrame   then f_target.hpFrame:Show()   end
        if f_tt then
            local showTT = not (db and db.showTargetOfTarget == false)
            RegisterStateDriver(f_tt, "visibility", showTT and "show" or "hide")
        end
    else
        RegisterStateDriver(f_target, "visibility", "[@target,exists] show; hide")
        if f_tt then
            local showTT = not (db and db.showTargetOfTarget == false)
            if showTT then
                RegisterStateDriver(f_tt, "visibility", "[@targettarget,exists] show; hide")
            else
                RegisterStateDriver(f_tt, "visibility", "hide")
            end
        end
    end
    -- Appliquer alpha sur la barre ElvUI (désactivé = 0, actif = 1)
    ApplyElvUITargetAlpha()
end

-- Création : barre target principale (WA : 525×2 px, centré horizontalement en haut d'écran)
local function CreateTargetBar()
    -- Frame conteneur (530×35 → TOP ancré sur WorldFrame pour coller au bord physique)
    local f = CreateFrame("Button", "AishCoreTopTarget", UIParent, "SecureUnitButtonTemplate")
    f:SetSize(530, 35)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForClicks("AnyUp")
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(false)   -- permet de coller au bord physique
    f:SetAttribute("unit",   "target")
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")

    -- Position par défaut — ancre sur WorldFrame pour 0 = bord physique exact
    local db  = ns.GetCfg("topTargetBar")
    local ox  = (db and db.x) or 0
    local oy  = (db and db.y) or 0
    f:SetPoint("TOP", WorldFrame, "TOP", ox, oy)

    -- Drag : disponible seulement quand le panel est ouvert et hors combat
    if ns.Nudge then ns.Nudge.Attach(f, nil, "unitBars") end   -- fleches = deplacement au pixel
    f:HookScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        local panel = _G["AishCoreSettingsPanel"]
        if not panel or not panel:IsShown() then return end
        self._dragging = true
        self:StartMoving()
    end)
    f:HookScript("OnDragStop", function(self)
        if not self._dragging then return end
        self._dragging = false
        self:StopMovingOrSizing()
        local pt, _, rpt, x, y = self:GetPoint(1)
        local cfg = ns.DB and ns.DB.topTargetBar
        if cfg then cfg.x = x; cfg.y = y end
    end)

    -- Fond sombre — taille indépendante du conteneur (depuis DB)
    local bgfW  = (db and db.bgW)  or 530
    local bgfH  = (db and db.bgH)  or 35
    local bgfOX = (db and db.bgOX) or 0
    local bgfOY = (db and db.bgOY) or 0
    local bgFull = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bgFull:SetSize(bgfW, bgfH)
    bgFull:SetPoint("CENTER", f, "CENTER", bgfOX, bgfOY)
    bgFull:SetColorTexture(DARK, DARK, DARK, 1)
    f.bgFull = bgFull

    -- Barre de vie — taille et offset depuis DB
    local db2  = ns.GetCfg("topTargetBar")
    local bw   = (db2 and db2.barW)  or 525
    local bh   = (db2 and db2.barH)  or 2
    local box  = (db2 and db2.barOX) or 0
    local boy  = (db2 and db2.barOY) or -22

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(bw, bh)
    bar:SetPoint("TOP", f, "TOP", box, boy)
    bar:SetStatusBarTexture(BarTex())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetStatusBarColor(DARK, DARK, DARK, 1)

    -- Fond de la barre (1px de border tout autour)
    local barBg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    barBg:SetPoint("TOPLEFT",     bar, "TOPLEFT",     -1,  1)
    barBg:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT",  1, -1)
    barBg:SetColorTexture(DARK, DARK, DARK, 1)

    f.bar   = bar
    f.barBg = barBg

    -- Barre de ressource (énergie / mana / rage…) — masquée par défaut
    local powerBar = CreateFrame("StatusBar", nil, f)
    powerBar:SetSize(bw, bh)
    powerBar:SetPoint("TOP", f, "TOP", box, boy)
    powerBar:SetStatusBarTexture(BarTex())
    powerBar:SetMinMaxValues(0, 1)
    powerBar:SetValue(0)
    powerBar:SetStatusBarColor(1, 0.82, 0, 1)
    powerBar:Hide()

    local powerBarBg = f:CreateTexture(nil, "BACKGROUND", nil, 0)
    powerBarBg:SetPoint("TOPLEFT",     powerBar, "TOPLEFT",     -1,  1)
    powerBarBg:SetPoint("BOTTOMRIGHT", powerBar, "BOTTOMRIGHT",  1, -1)
    powerBarBg:SetColorTexture(DARK, DARK, DARK, 1)
    powerBarBg:Hide()

    f.powerBar   = powerBar
    f.powerBarBg = powerBarBg

    -- Texte Nom + Niveau : Frame indépendante parentée UIParent (SetText sur un FontString enfant d'un SecureUnitButtonTemplate est ignoré si tainté)
    local nox  = (db2 and db2.nameOX) or 0
    local noy  = (db2 and db2.nameOY) or -5

    local nameFrame = CreateFrame("Frame", "AishCoreTopTargetNameFrame", UIParent)
    nameFrame:SetSize(420, 30)
    nameFrame:SetFrameStrata("MEDIUM")
    nameFrame:SetFrameLevel(f:GetFrameLevel() + 2)
    nameFrame:SetPoint("TOP", f, "TOP", nox, noy)
    nameFrame:Hide()

    local nameTxt = nameFrame:CreateFontString(nil, "OVERLAY")
    nameTxt:SetFont((db2 and db2.nameFont) or DEFAULT_FONT, 15, "")
    nameTxt:SetJustifyH("CENTER")
    nameTxt:SetAlpha(1)
    nameTxt:SetShadowColor(0, 0, 0, 1)
    nameTxt:SetShadowOffset(1, -1)
    nameTxt:SetWidth(420)
    -- Ancrer en TOP comme l'ancien FontString direct, pas en CENTER du nameFrame.
    nameTxt:SetPoint("TOP", nameFrame, "TOP", 0, 0)
    f.nameFrame = nameFrame
    f.nameTxt   = nameTxt

    -- Texte HP : Frame indépendante parentée UIParent (aucun clip/strate du SecureUnitButtonTemplate ne la cache), visibilité gérée dans UpdateTarget
    local hox     = (db2 and db2.hpOX)       or 5
    local hoy     = (db2 and db2.hpOY)       or -19
    local hpts    = (db2 and db2.hpFontSize) or 10
    local hanchor = (db2 and db2.hpAnchor)   or "LEFT"

    local hpFrame = CreateFrame("Frame", "AishCoreTopTargetHP", UIParent)
    hpFrame:SetSize(bgfW, 20)
    -- Strate de la barre (pas TOOLTIP : passait devant les infobulles), au-dessus de ses decorations (niveau +5 / +6)
    hpFrame:SetFrameStrata("MEDIUM")
    hpFrame:SetFrameLevel(f:GetFrameLevel() + 20)
    hpFrame:SetPoint(hanchor, bgFull, hanchor, hox, hoy)

    local hpTxt = hpFrame:CreateFontString(nil, "OVERLAY")
    if not hpTxt:SetFont((db2 and db2.hpFont) or DEFAULT_HP_FONT, hpts, "") then
        hpTxt:SetFont("Fonts\\FRIZQT__.TTF", hpts, "")
    end
    hpTxt:SetJustifyH(hanchor)
    hpTxt:SetAlpha(1)
    hpTxt:SetShadowColor(0, 0, 0, 1)
    hpTxt:SetShadowOffset(1, -1)
    hpTxt:SetWidth(300)
    hpTxt:SetPoint(hanchor, hpFrame, hanchor, 0, 0)
    hpFrame:Hide()   -- caché par défaut comme f
    f.hpFrame = hpFrame
    f.hpTxt   = hpTxt

    -- Décoration élite : ornement centré sur le bas du fond, par-dessus les barres (cf. UpdateEliteDeco)
    local deco = CreateFrame("Frame", nil, f)
    deco:SetFrameLevel(bar:GetFrameLevel() + 5)
    deco:SetSize(76, 24)
    deco:SetPoint("CENTER", bgFull, "BOTTOM", 0, -2)
    deco.tex = deco:CreateTexture(nil, "OVERLAY")
    deco.tex:SetAllPoints(deco)
    deco:Hide()
    f.deco = deco

    -- Mode JcJ : icone de la cible JcJ (cf. UpdatePvP), au-dessus des barres
    local pvp = CreateFrame("Frame", nil, f)
    pvp:SetFrameLevel(bar:GetFrameLevel() + 6)
    pvp:SetAllPoints(f)
    pvp.tex = pvp:CreateTexture(nil, "OVERLAY")
    if pvp.tex.SetSnapToPixelGrid then pvp.tex:SetSnapToPixelGrid(false); pvp.tex:SetTexelSnappingBias(0) end
    pvp.tex:Hide()
    f.pvp = pvp

    f:Hide()
    return f
end

-- Création : barre TargetTarget (125×24 BG + barre 124×1.7 + nom)
local function CreateTargetTargetBar()
    -- Conteneur 125×24 cliquable (SecureUnitButtonTemplate)
    local f = CreateFrame("Button", "AishCoreTopTargetTarget", UIParent, "SecureUnitButtonTemplate")
    f:SetSize(125, 24)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForClicks("AnyUp")
    f:RegisterForDrag("LeftButton")
    f:SetClampedToScreen(false)   -- même logique : sans marge forcée
    f:SetAttribute("unit",   "targettarget")
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")

    local db  = ns.GetCfg("topTargetBar")
    local ttx = (db and db.ttx) or 0
    local tty = (db and db.tty) or -75
    f:SetPoint("CENTER", UIParent, "TOP", ttx, tty)

    if ns.Nudge then ns.Nudge.Attach(f, nil, "unitBars") end   -- fleches = deplacement au pixel
    f:HookScript("OnDragStart", function(self)
        if InCombatLockdown() then return end
        local panel = _G["AishCoreSettingsPanel"]
        if not panel or not panel:IsShown() then return end
        self._dragging = true
        self:StartMoving()
    end)
    f:HookScript("OnDragStop", function(self)
        if not self._dragging then return end
        self._dragging = false
        self:StopMovingOrSizing()
        local pt, _, rpt, x, y = self:GetPoint(1)
        local cfg = ns.DB and ns.DB.topTargetBar
        if cfg then cfg.ttx = x; cfg.tty = y end
    end)

    -- Fond sombre noir TT — taille indépendante
    local ttbgW  = (db and db.ttBgW)  or 125
    local ttbgH  = (db and db.ttBgH)  or 24
    local ttbgOX = (db and db.ttBgOX) or 0
    local ttbgOY = (db and db.ttBgOY) or 0
    local bgTex = f:CreateTexture(nil, "BACKGROUND", nil, -1)
    bgTex:SetSize(ttbgW, ttbgH)
    bgTex:SetPoint("CENTER", f, "CENTER", ttbgOX, ttbgOY)
    bgTex:SetColorTexture(DARK, DARK, DARK, 1)
    f.bgTex = bgTex

    -- Bordure 1px
    local border = f:CreateTexture(nil, "BACKGROUND", nil, -2)
    border:SetPoint("TOPLEFT",     f, "TOPLEFT",     -1,  1)
    border:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT",  1, -1)
    border:SetColorTexture(DARK, DARK, DARK, 1)

    -- Barre de vie — taille et offset depuis DB
    local db2   = ns.GetCfg("topTargetBar")
    local tbw   = (db2 and db2.ttBarW)  or 124
    local tbh   = (db2 and db2.ttBarH)  or 1.7
    local tbox  = (db2 and db2.ttBarOX) or 0
    local tboy  = (db2 and db2.ttBarOY) or -10.161

    local bar = CreateFrame("StatusBar", nil, f)
    bar:SetSize(tbw, tbh)
    bar:SetPoint("CENTER", f, "CENTER", tbox, tboy)
    bar:SetStatusBarTexture(BarTex())
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(0)
    bar:SetStatusBarColor(DARK, DARK, DARK, 1)

    -- Nom — offset depuis DB
    local tnox  = (db2 and db2.ttNameOX) or 0
    local tnoy  = (db2 and db2.ttNameOY) or 0.860

    local nameTxt = f:CreateFontString(nil, "OVERLAY")
    nameTxt:SetFont((db2 and db2.nameFont) or DEFAULT_FONT, 12, "")
    nameTxt:SetJustifyH("CENTER")
    nameTxt:SetAlpha(1)
    nameTxt:SetShadowColor(0, 0, 0, 1)
    nameTxt:SetShadowOffset(1, -1)
    nameTxt:SetWidth(109)
    nameTxt:SetPoint("CENTER", f, "CENTER", tnox, tnoy)

    f.bar     = bar
    f.nameTxt = nameTxt

    f:Hide()
    return f
end

-- Mises à jour (textes + couleurs uniquement — la visibilité est gérée par RegisterStateDriver dans SetTTBVisibilityDrivers).
-- Fonctions pré-allouées pour pcall (évite 4 closures par appel, plusieurs/sec en combat), accèdent à f_target/f_tt via upvalue.
local function _UpdateTargetColor()
    local c = ElemColor("target", "Bar", ttbPreviewMode)
    f_target.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    if f_target.hpTxt then f_target.hpTxt:SetTextColor(c[1], c[2], c[3], 1) end
    if f_target.hpFrame and not f_target.hpFrame:IsShown() then f_target.hpFrame:Show() end
    -- Barre de ressource : mettre à jour la couleur selon le type de puissance
    if f_target.powerBar and f_target.powerBar:IsShown() then
        local pc = GetPowerBarColor("target")
        f_target.powerBar:SetStatusBarColor(pc[1], pc[2], pc[3], 1)
    end
end
local function _UpdateTargetName()
    if not f_target then return end
    if not f_target.nameTxt then
        TopTargetBar._lastNameErr = "nameTxt nil"
        return
    end
    -- Mode preview : pas de cible réelle → noms de test
    if ttbPreviewMode and not UnitExists("target") then
        if f_target.nameFrame then f_target.nameFrame:Show() end
        local nc = ElemColor("target", "Name", true)
        local lc = ResolveUnitColor("target", "Level", TTBGet, true) or nc
        f_target.nameTxt:SetText(string.format("|cff%02x%02x%02x90 \226\128\162 |r|cff%02x%02x%02x%s|r",
            math.floor(lc[1]*255), math.floor(lc[2]*255), math.floor(lc[3]*255),
            math.floor(nc[1]*255), math.floor(nc[2]*255), math.floor(nc[3]*255), L["TOPTARGET_PREVIEW_NAME"]))
        return
    end
    if f_target.nameFrame then f_target.nameFrame:Show() end
    -- UnitName retourne une secret string en raid : jamais de # ou sub() dessus, SetText (C-side) l'accepte directement (meme approche qu'UnitBars)
    local rawName = UnitName("target")
    f_target.nameTxt:SetText(rawName or "")
    -- Colorisation via string.format %s uniquement : concatener une secret string echoue toujours
    local _ok, _result = pcall(function()
        local nc  = ElemColor("target", "Name")
        local lc  = ResolveUnitColor("target", "Level", TTBGet) or nc
        local lvl = GetLevelPrefix("target")
        return string.format("|cff%02x%02x%02x%s|r|cff%02x%02x%02x%s|r",
            math.floor(lc[1]*255), math.floor(lc[2]*255), math.floor(lc[3]*255), lvl,
            math.floor(nc[1]*255), math.floor(nc[2]*255), math.floor(nc[3]*255), rawName or "")
    end)
    TopTargetBar._lastNameErr = not _ok and _result or nil
    if _ok and _result then
        f_target.nameTxt:SetText(_result)
    else
        -- Fallback : nom brut + couleur hostile fixe (rouge) si tout échoue
        local hostile = REACTION_COLORS.hostile
        f_target.nameTxt:SetText(string.format("|cff%02x%02x%02x%s|r",
            math.floor(hostile[1]*255), math.floor(hostile[2]*255), math.floor(hostile[3]*255),
            rawName or ""))
    end
end
local function _UpdateTTColor()
    local c = ElemColor("targettarget", "Bar", ttbPreviewMode and "Friendly")
    f_tt.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
end
local function _UpdateTTName()
    -- Mode preview : pas de cible de la cible réelle → noms de test
    if ttbPreviewMode and not UnitExists("targettarget") then
        if not f_tt then return end
        local nc = ElemColor("targettarget", "Name", "Friendly")
        f_tt.nameTxt:SetText(string.format("|cff%02x%02x%02x%s|r",
            math.floor(nc[1]*255), math.floor(nc[2]*255), math.floor(nc[3]*255), L["TOPTARGET_PREVIEW_TT_NAME"]))
        return
    end
    local rawName = UnitName("targettarget")
    local _ok2, _result2 = pcall(function()
        local nc = ElemColor("targettarget", "Name")
        return string.format("|cff%02x%02x%02x%s|r",
            math.floor(nc[1]*255), math.floor(nc[2]*255), math.floor(nc[3]*255), rawName or "")
    end)
    if _ok2 and _result2 then
        f_tt.nameTxt:SetText(_result2)
    else
        local hostile = REACTION_COLORS.hostile
        f_tt.nameTxt:SetText(string.format("|cff%02x%02x%02x%s|r",
            math.floor(hostile[1]*255), math.floor(hostile[2]*255), math.floor(hostile[3]*255),
            rawName or ""))
    end
end

-- Décoration élite : argent pour rare / rare élite, or pour élite / boss mondial (option "Décoration élite")
local DECO_PATH = "Interface\\AddOns\\" .. addonName .. "\\Media\\UI\\"
local DECO_TEX = { rare = "silverdetailtop", rareelite = "silverdetailtop", elite = "golddetailtop", worldboss = "golddetailtop" }
local function _DecoKey()
    local c = UnitClassification("target")
    if issecretvalue and issecretvalue(c) then return nil end
    return DECO_TEX[c]
end
local function UpdateEliteDeco()
    local d = f_target and f_target.deco
    if not d then return end
    local db = ns.GetCfg("topTargetBar")
    local key
    if not (db and (db.enabled == false or db.eliteDeco == false)) then
        if UnitExists("target") then
            local ok, k = pcall(_DecoKey)
            key = ok and k or nil
        elseif ttbPreviewMode then
            key = "golddetailtop"
        end
    end
    if key then
        d.tex:SetTexture(DECO_PATH .. key .. ".png")
        d:Show()
    else
        d:Hide()
    end
end

-- Mode JcJ (meme rendu que les barres d'unite, sans le remplacement des points) : icone des epees quand la cible est
-- JcJ, embleme Alliance / Horde avec pvpFaction (epees si faction illisible ou neutre). Placement libre sur le fond
-- (pvpAnchor + pvpX / pvpY). Reglages par prefixe, pvp (epees) ou pvpF (emblemes) : Size, Rotation, Alpha, ColorMode
-- ("themed" = couleur de la barre de vie, "custom" = <prefixe>Color, "original" = blanc), Color.
local PVP_TEX   = DECO_PATH .. "pvp_swords.png"
local PVP_RATIO = 46 / 43   -- largeur / hauteur du fichier
local PVP_FACTION_ATLAS = { Alliance = "AllianceEmblem", Horde = "HordeEmblem" }
local pvpPreview = false    -- bouton "Apercu JcJ" du GUI, coupe a sa fermeture
local pvpActive  = false    -- dernier etat lisible (valeur secrete : etat garde)

local function TargetPvPFlag()
    local ok, v = pcall(function()
        return UnitIsPVP("target") or (UnitIsPVPFreeForAll and UnitIsPVPFreeForAll("target")) or false
    end)
    if not ok or (issecretvalue and issecretvalue(v)) then return nil end
    return v and true or false
end

-- "Alliance" / "Horde", nil sinon (apercu : faction du joueur)
local function TargetPvPFaction(preview)
    local f
    if preview then
        f = UnitFactionGroup("player")
    else
        local ok, v = pcall(UnitFactionGroup, "target")
        if ok and not (issecretvalue and issecretvalue(v)) then f = v end
    end
    local atlas = f and PVP_FACTION_ATLAS[f]
    if not (atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atlas)) then return nil end
    return f
end

local function UpdatePvP()
    local icon = f_target and f_target.pvp
    if not icon then return end
    local t = icon.tex
    local db = ns.GetCfg("topTargetBar") or {}
    local exists = UnitExists("target")
    local preview = pvpPreview and ttbPreviewMode
    local active = false
    if db.enabled ~= false and db.pvpShow then
        if preview then
            active = true
        elseif exists then
            local s = TargetPvPFlag()
            if s == nil then active = pvpActive else active = s end
        end
    end
    pvpActive = active
    if not active then t:Hide(); return end

    local faction = db.pvpFaction and TargetPvPFaction(preview)
    local pre = faction and "pvpF" or "pvp"
    local atlas = faction and PVP_FACTION_ATLAS[faction]
    local size = db[pre .. "Size"] or 18
    local ratio = PVP_RATIO
    if atlas then
        local info = C_Texture.GetAtlasInfo(atlas)
        ratio = (info and info.height and info.height > 0) and info.width / info.height or 1
        t:SetAtlas(atlas)
    else
        t:SetTexture(PVP_TEX)
        t:SetTexCoord(0, 1, 0, 1)
    end
    -- Rotation 0 / 90 / 180 / 270 : a 90 et 270, largeur et hauteur echangees (texture non deformee)
    local deg = tonumber(db[pre .. "Rotation"]) or 0
    local tw, th = size * ratio, size
    if deg == 90 or deg == 270 then tw, th = th, tw end
    t:SetRotation(math.rad(deg))
    t:SetSize(tw, th)
    local anchor = db.pvpAnchor or "LEFT"
    t:ClearAllPoints()
    t:SetPoint("CENTER", f_target.bgFull, anchor, db.pvpX or 0, db.pvpY or 0)

    local mode = db[pre .. "ColorMode"]
    local c
    if mode == "custom" then c = db[pre .. "Color"]
    elseif mode == "original" then c = { 1, 1, 1 }
    else c = ElemColor("target", "Bar", true) end
    c = c or { 1, 1, 1 }
    t:SetVertexColor(c[1], c[2], c[3], db[pre .. "Alpha"] or 1)
    t:Show()
end

--- Apercu du mode JcJ (bouton de la page Top Target), tant que le GUI est ouvert
function TopTargetBar.SetPvPPreview(on)
    pvpPreview = on and true or false
    UpdatePvP()
end
function TopTargetBar.IsPvPPreview() return pvpPreview end

local function UpdateTarget()
    UpdateEliteDeco()
    UpdatePvP()
    if not f_target then return end
    local _db = ns.GetCfg("topTargetBar")
    if _db and _db.enabled == false then
        if f_target.hpFrame then f_target.hpFrame:Hide() end
        ApplyElvUITargetAlpha()
        return
    end
    if not UnitExists("target") then
        -- Mode preview (panel ouvert, pas de vraie cible) : ne pas masquer, sinon chaque reglage change fait disparaitre nameFrame/hpFrame
        if not ttbPreviewMode then
            if f_target.nameFrame then f_target.nameFrame:Hide() end
            if f_target.hpFrame   then f_target.hpFrame:Hide()   end
        end
        return
    end
    -- S'assurer que nameFrame est visible avant les updates (peut avoir ete cache par un UpdateTarget precedent)
    if f_target.nameFrame then f_target.nameFrame:Show() end
    pcall(_UpdateTargetColor)
    pcall(_UpdateTargetName)
end

local function UpdateTargetTarget()
    if not f_tt then return end
    if not UnitExists("targettarget") then return end
    pcall(_UpdateTTColor)
    pcall(_UpdateTTName)
end

-- Pré-alloué pour C_Timer.After sur les events rares (PLAYER_TARGET_CHANGED etc.)
local function _DoUpdateBoth() UpdateTarget(); UpdateTargetTarget() end

-- Helpers pour accrocher la barre HP normalisée de TargetFrame (TWW). Chemin trouvé via /ttbscan : children[2][1][1][2] (StatusBar anonyme, valeurs 0-1 jamais taintées).
local function FindTargetHealthBarInTree()
    if not TargetFrame then return nil end
    local c2 = select(2, TargetFrame:GetChildren())
    if not c2 then return nil end
    local c21 = select(1, c2:GetChildren())
    if not c21 then return nil end
    local c211 = select(1, c21:GetChildren())
    if not c211 then return nil end
    local bar = select(2, c211:GetChildren())
    if bar and bar:GetObjectType() == "StatusBar" then return bar end
    return nil
end

local function FindToTHealthBarInTree()
    local tot = (TargetFrame and TargetFrame.TargetFrameToT)
             or _G["TargetFrameToT"]
    if not tot then return nil end
    for i = 1, tot:GetNumChildren() do
        local c = select(i, tot:GetChildren())
        if c and c:GetObjectType() == "StatusBar" then return c end
    end
    return nil
end

-- Debug : /aish ttb debug
function TopTargetBar.Debug()
  local P = function(s) print("|cff00b0ff[TTB Debug]|r " .. s) end
  local unit = "target"
  if not UnitExists(unit) then P("Pas de cible."); return end

  -- 1. Etat de f_target et nameTxt
  P("f_target=" .. tostring(f_target ~= nil))
  if f_target then
    P("nameTxt=" .. tostring(f_target.nameTxt ~= nil))
    if f_target.nameTxt then
      P("nameTxt:GetText()=" .. tostring(f_target.nameTxt:GetText()))
      P("nameTxt:IsShown()=" .. tostring(f_target.nameTxt:IsShown()))
      P("nameTxt:GetAlpha()=" .. tostring(f_target.nameTxt:GetAlpha()))
    end
    P("f_target:IsShown()=" .. tostring(f_target:IsShown()))
  end

  -- 2. UnitName : tester si c'est une private string
  local rawName = UnitName(unit)
  P("UnitName type=" .. type(rawName) .. " val=" .. tostring(rawName))
  -- Tenter une concatenation (echoue sur private string)
  local okConcat, nameStr = pcall(function() return "" .. (rawName or "") end)
  P("concat ok=" .. tostring(okConcat) .. " result=" .. tostring(nameStr))
  -- Tenter SetText direct
  if f_target and f_target.nameTxt then
    local okSet, errSet = pcall(function() f_target.nameTxt:SetText(rawName or "???") end)
    P("SetText(rawName) ok=" .. tostring(okSet) .. (not okSet and " err=" .. tostring(errSet) or ""))
    P("GetText apres SetText=" .. tostring(f_target.nameTxt:GetText()))
    -- Tenter avec une string Lua pure
    local okSet2, errSet2 = pcall(function() f_target.nameTxt:SetText("TEST_NOM") end)
    P("SetText('TEST_NOM') ok=" .. tostring(okSet2) .. (not okSet2 and " err=" .. tostring(errSet2) or ""))
    P("GetText apres TEST=" .. tostring(f_target.nameTxt:GetText()))
  end

  -- 3. UnitReaction
  local ok2, react = pcall(function() return UnitReaction(unit, "player") end)
  P("UnitReaction ok=" .. tostring(ok2) .. " val=" .. tostring(react))

  if TopTargetBar._lastNameErr then
    P("Dernier err styling: " .. tostring(TopTargetBar._lastNameErr))
  end

  -- 4. Forcer UpdateTarget et relire EN CAPTURANT L'ERREUR
  pcall(_UpdateTargetColor)
  local _nok, _nerr = pcall(_UpdateTargetName)
  P("pcall(_UpdateTargetName): ok=" .. tostring(_nok) .. (not _nok and " ERR=" .. tostring(_nerr) or ""))
  if f_target and f_target.nameTxt then
    P("GetText APRES update=" .. tostring(f_target.nameTxt:GetText()))
  end
  if TopTargetBar._lastNameErr then
    P("lastNameErr=" .. tostring(TopTargetBar._lastNameErr))
  end
  P("nameFrame=" .. tostring(f_target and f_target.nameFrame ~= nil) ..
    " shown=" .. tostring(f_target and f_target.nameFrame and f_target.nameFrame:IsShown()))
  P("Fait.")
end

-- Interface publique
function TopTargetBar.GetTargetFrame()
    return f_target
end

-- Polices des textes (nom, vie, nom TT) : reappliquees apres le premier chargement, ou un fichier de police pas
-- encore charge par le client laisse le FontString sur la police de repli.
local function ApplyFonts()
    local db = ns.GetCfg("topTargetBar")
    if f_target then
        f_target.nameTxt:SetFont((db and db.nameFont) or DEFAULT_FONT, 15, "")
        if f_target.hpTxt then
            local hpts = (db and db.hpFontSize) or 10
            if not f_target.hpTxt:SetFont((db and db.hpFont) or DEFAULT_HP_FONT, hpts, "") then
                f_target.hpTxt:SetFont("Fonts\\FRIZQT__.TTF", hpts, "")
            end
            -- Texte deja affiche : le re-ecrire pour qu'il soit redessine avec la nouvelle police
            local t = f_target.hpTxt:GetText()
            if t then f_target.hpTxt:SetText(""); f_target.hpTxt:SetText(t) end
        end
    end
    if f_tt then f_tt.nameTxt:SetFont((db and db.nameFont) or DEFAULT_FONT, 12, "") end
end

function TopTargetBar.Create()
    if f_target then
        -- Déjà créé (PLAYER_ENTERING_WORLD multiple) : juste réappliquer les settings
        TopTargetBar.ApplySettings()
        return
    end
    f_target = CreateTargetBar()
    f_tt     = CreateTargetTargetBar()
    SetTTBVisibilityDrivers()
    UpdateTarget()
    UpdateTargetTarget()
    -- Premier login : le fichier de police peut arriver apres la creation (OK apres /reload, deja en cache)
    C_Timer.After(1, ApplyFonts)
    C_Timer.After(5, ApplyFonts)

    -- Visibilité quand le panel de config s'ouvre
    C_Timer.After(0, function()
        local panel = _G["AishCoreSettingsPanel"]
        if panel then
            panel:HookScript("OnShow", function()
                -- Module desactive : aucune preview. Le garde ne couvrait auparavant que les
                -- RegisterStateDriver ci-dessous, et tout le reste du bloc s'executait quand meme --
                -- ttbPreviewMode passait a true, _UpdateTargetName reecrivait un nom de test et
                -- hpFrame:Show() + hpTxt "75K" reaffichaient la vie. Comme nameFrame/hpFrame sont
                -- parentes a UIParent (cf. SetTTBVisibilityDrivers), le masquage fait a la
                -- desactivation etait purement et simplement annule a l'ouverture du panneau.
                local cfg = ns.GetCfg("topTargetBar")
                if cfg and cfg.enabled == false then return end

                -- Preview : forcer l'affichage + noms de test
                if not InCombatLockdown() then
                    RegisterStateDriver(f_target, "visibility", "show")
                    if f_tt then RegisterStateDriver(f_tt, "visibility", "show") end
                end
                ttbPreviewMode = true
                UpdateEliteDeco()
                pcall(_UpdateTargetName)
                pcall(_UpdateTTName)
                -- Barre HP à 75 % pour la preview
                if f_target then
                    f_target.bar:SetMinMaxValues(0, 1)
                    f_target.bar:SetValue(0.75)
                    if f_target.hpFrame then f_target.hpFrame:Show() end
                    if f_target.hpTxt   then f_target.hpTxt:SetText(TopTargetBar.PreviewHPText()) end
                    -- Barre de ressource a 60% pour la preview (sinon vide/a
                    -- 0 tant qu'aucune vraie cible n'existe, cf. _TickTargetPower).
                    if f_target.powerBar then
                        f_target.powerBar:SetMinMaxValues(0, 1)
                        f_target.powerBar:SetValue(0.6)
                    end
                end
                if f_tt then
                    f_tt.bar:SetMinMaxValues(0, 1)
                    f_tt.bar:SetValue(0.5)
                end
            end)
            panel:HookScript("OnHide", function()
                ttbPreviewMode = false
                pvpPreview = false
                SetTTBVisibilityDrivers()
                UpdateTarget()
                UpdateTargetTarget()
            end)
        end
    end)

    -- Hook sur la StatusBar normalisée (0-1) de TargetFrame pour mettre à jour la barre de vie. Pas de texte HP (secret number).
    C_Timer.After(3, function()
        local hbar = FindTargetHealthBarInTree()
        -- Fonctions pré-allouées pour les hooks OnValueChanged (évite une closure inline à chaque changement de HP)
        local function _ApplyTargetBarValue(v)
            f_target.bar:SetMinMaxValues(0, 1); ns.SmoothBarValue(f_target.bar, v)
        end
        local function _ApplyTTBarValue(v)
            f_tt.bar:SetMinMaxValues(0, 1); ns.SmoothBarValue(f_tt.bar, v)
        end

        if hbar then
            hbar:HookScript("OnValueChanged", function(self, value)
                if not f_target then return end
                _hp.target.cur = value; _hp.target.max = 1
                pcall(_ApplyTargetBarValue, value)
            end)
        end

        local totbar = FindToTHealthBarInTree()
        if totbar then
            totbar:HookScript("OnValueChanged", function(self, value)
                if not f_tt then return end
                _hp.targettarget.cur = value; _hp.targettarget.max = 1
                pcall(_ApplyTTBarValue, value)
            end)
        end
    end)
end

-- Abréviation des HP (taint-safe) : AbbreviateNumbers (C-function) accepte les secret numbers, breakpoints localisés par défaut ("K", "M", etc.)
local function ShortenHP(value)
    if AbbreviateNumbers then
        local ok, str = pcall(AbbreviateNumbers, value)
        if ok and str then return str end
    end
    -- Fallback : essayer via pcall un formatage Lua classique
    local ok2, str2 = pcall(AbbreviateNumber, value)
    if ok2 and str2 then return str2 end
    return ""
end

-- Texte HP selon le mode choisi ("value" = vie actuelle abregee, "pct" = pourcentage).
-- UnitHealthPercent est C-side : accepte la vie secrete, format('%d') aussi.
local function GetTargetHPText()
    local db = ns.GetCfg("topTargetBar")
    if db and db.hpMode == "pct" then
        local ok, pct
        if UnitHealthPercent and CurveConstants then
            ok, pct = pcall(UnitHealthPercent, "target", false, CurveConstants.ScaleTo100)
        else
            -- Client sans vie secrete (Forever) : calcul direct
            ok, pct = pcall(function()
                local m = UnitHealthMax("target")
                return (m and m > 0) and (UnitHealth("target") / m * 100) or 0
            end)
        end
        if ok and pct then
            local okF, s = pcall(string.format, "%d%%", pct)
            if okF and s then return s end
        end
        return ""
    end
    return ShortenHP(UnitHealth("target"))
end

-- Texte HP de l'apercu GUI (barre figee a 75 %).
function TopTargetBar.PreviewHPText()
    local db = ns.GetCfg("topTargetBar")
    return (db and db.hpMode == "pct") and "75%" or "75K"
end

-- ── Apercu du GUI (page Barres de vie) : copie non securisee de la barre et de la cible de la cible ──────────
-- Meme geometrie que ApplySettings ; la cible de la cible est placee par rapport au conteneur de la cible.
local function HexText(c, text)
    return string.format("|cff%02x%02x%02x%s|r", math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255), text)
end

function TopTargetBar.CreatePreview(parent)
    local p = CreateFrame("Frame", nil, parent)
    local t = CreateFrame("Frame", nil, p)
    t:SetSize(530, 35)
    t.bgFull = t:CreateTexture(nil, "BACKGROUND", nil, -1)
    t.bgFull:SetColorTexture(DARK, DARK, DARK, 1)
    t.bar = CreateFrame("StatusBar", nil, t)
    t.bar:SetMinMaxValues(0, 1); t.bar:SetValue(0.75)
    t.barBg = t:CreateTexture(nil, "BACKGROUND", nil, 0)
    t.barBg:SetColorTexture(DARK, DARK, DARK, 1)
    t.barBg:SetPoint("TOPLEFT", t.bar, "TOPLEFT", -1, 1)
    t.barBg:SetPoint("BOTTOMRIGHT", t.bar, "BOTTOMRIGHT", 1, -1)
    t.powerBar = CreateFrame("StatusBar", nil, t)
    t.powerBar:SetMinMaxValues(0, 1); t.powerBar:SetValue(0.6)
    t.powerBarBg = t:CreateTexture(nil, "BACKGROUND", nil, 0)
    t.powerBarBg:SetColorTexture(DARK, DARK, DARK, 1)
    t.powerBarBg:SetPoint("TOPLEFT", t.powerBar, "TOPLEFT", -1, 1)
    t.powerBarBg:SetPoint("BOTTOMRIGHT", t.powerBar, "BOTTOMRIGHT", 1, -1)
    local over = CreateFrame("Frame", nil, t)
    over:SetAllPoints(t)
    over:SetFrameLevel(t.bar:GetFrameLevel() + 5)
    t.nameTxt = over:CreateFontString(nil, "OVERLAY")
    t.nameTxt:SetJustifyH("CENTER")
    t.nameTxt:SetShadowColor(0, 0, 0, 1)
    t.nameTxt:SetShadowOffset(1, -1)
    t.nameTxt:SetWidth(420)
    t.hpTxt = over:CreateFontString(nil, "OVERLAY")
    t.hpTxt:SetShadowColor(0, 0, 0, 1)
    t.hpTxt:SetShadowOffset(1, -1)
    t.deco = over:CreateTexture(nil, "OVERLAY")
    t.deco:SetSize(76, 24)
    t.deco:SetPoint("CENTER", t.bgFull, "BOTTOM", 0, -2)
    t.pvp = over:CreateTexture(nil, "OVERLAY", nil, 2)
    p.target = t

    local tt = CreateFrame("Frame", nil, p)
    tt.bgTex = tt:CreateTexture(nil, "BACKGROUND", nil, -1)
    tt.bgTex:SetColorTexture(DARK, DARK, DARK, 1)
    tt.bar = CreateFrame("StatusBar", nil, tt)
    tt.bar:SetMinMaxValues(0, 1); tt.bar:SetValue(0.5)
    local ttOver = CreateFrame("Frame", nil, tt)
    ttOver:SetAllPoints(tt)
    ttOver:SetFrameLevel(tt.bar:GetFrameLevel() + 2)
    tt.nameTxt = ttOver:CreateFontString(nil, "OVERLAY")
    tt.nameTxt:SetJustifyH("CENTER")
    tt.nameTxt:SetShadowColor(0, 0, 0, 1)
    tt.nameTxt:SetShadowOffset(1, -1)
    tt.nameTxt:SetWidth(109)
    p.tot = tt
    return p
end

--- part : "target" (barre de la cible seule) ou "tot" (cible de la cible seule)
function TopTargetBar.StylePreview(p, part)
    local G = TTBGet
    local t, tt = p.target, p.tot
    local tex = BarTex()
    -- Cible
    local bgW, bgH, bgOX, bgOY = G("bgW") or 530, G("bgH") or 35, G("bgOX") or 0, G("bgOY") or 0
    t:ClearAllPoints()
    t:SetPoint("TOP", p, "TOP", 0, 0)
    t.bgFull:SetSize(bgW, bgH)
    t.bgFull:ClearAllPoints()
    t.bgFull:SetPoint("CENTER", t, "CENTER", bgOX, bgOY)
    local bw, bh, box, boy = G("barW") or 525, G("barH") or 2, G("barOX") or 0, G("barOY") or -22
    local showPower = G("showPowerBar")
    t.bar:SetSize(bw, bh)
    t.bar:SetStatusBarTexture(tex)
    t.bar:ClearAllPoints()
    t.bar:SetPoint("TOP", t, "TOP", box, showPower and (boy + bh + 1) or boy)
    local c = ElemColor("target", "Bar", true)
    t.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    t.powerBar:SetShown(showPower and true or false)
    t.powerBarBg:SetShown(showPower and true or false)
    if showPower then
        t.powerBar:SetSize(bw, bh)
        t.powerBar:SetStatusBarTexture(tex)
        t.powerBar:ClearAllPoints()
        t.powerBar:SetPoint("TOP", t, "TOP", box, boy)
        local pc = POWER_COLORS.ENERGY
        t.powerBar:SetStatusBarColor(pc[1], pc[2], pc[3], 1)
    end
    -- Nom + niveau
    t.nameTxt:SetFont(G("nameFont") or DEFAULT_FONT, 15, "")
    t.nameTxt:ClearAllPoints()
    t.nameTxt:SetPoint("TOP", t, "TOP", G("nameOX") or 0, G("nameOY") or -5)
    local nc = ElemColor("target", "Name", true)
    local lc = ResolveUnitColor("target", "Level", TTBGet, true) or nc
    t.nameTxt:SetText(HexText(lc, "90 " .. BULLET .. " ") .. HexText(nc, L["TOPTARGET_PREVIEW_NAME"]))
    -- Texte de vie
    local anchor = G("hpAnchor") or "LEFT"
    if not t.hpTxt:SetFont(G("hpFont") or DEFAULT_HP_FONT, G("hpFontSize") or 10, "") then
        t.hpTxt:SetFont("Fonts\\FRIZQT__.TTF", G("hpFontSize") or 10, "")
    end
    t.hpTxt:SetJustifyH(anchor)
    t.hpTxt:ClearAllPoints()
    t.hpTxt:SetPoint(anchor, t.bgFull, anchor, G("hpOX") or 5, G("hpOY") or -19)
    t.hpTxt:SetTextColor(c[1], c[2], c[3], 1)
    t.hpTxt:SetText(TopTargetBar.PreviewHPText())
    -- Decoration elite
    if G("eliteDeco") ~= false then
        t.deco:SetTexture(DECO_PATH .. "golddetailtop.png")
        t.deco:Show()
    else
        t.deco:Hide()
    end
    -- Mode JcJ (bouton "Apercu JcJ")
    local pv = t.pvp
    if G("pvpShow") and pvpPreview then
        local faction = G("pvpFaction") and TargetPvPFaction(true)
        local pre = faction and "pvpF" or "pvp"
        local atlas = faction and PVP_FACTION_ATLAS[faction]
        local size, ratio = G(pre .. "Size") or 18, PVP_RATIO
        if atlas then
            local info = C_Texture.GetAtlasInfo(atlas)
            ratio = (info and info.height and info.height > 0) and info.width / info.height or 1
            pv:SetAtlas(atlas)
        else
            pv:SetTexture(PVP_TEX)
            pv:SetTexCoord(0, 1, 0, 1)
        end
        local deg = tonumber(G(pre .. "Rotation")) or 0
        local w, h = size * ratio, size
        if deg == 90 or deg == 270 then w, h = h, w end
        pv:SetRotation(math.rad(deg))
        pv:SetSize(w, h)
        pv:ClearAllPoints()
        pv:SetPoint("CENTER", t.bgFull, G("pvpAnchor") or "LEFT", G("pvpX") or 0, G("pvpY") or 0)
        local mode = G(pre .. "ColorMode")
        local pc = (mode == "custom" and G(pre .. "Color")) or (mode == "original" and { 1, 1, 1 }) or c
        pv:SetVertexColor(pc[1], pc[2], pc[3], G(pre .. "Alpha") or 1)
        pv:Show()
    else
        pv:Hide()
    end
    -- Cible de la cible : apercu a part (centree), montree meme si elle est masquee en jeu
    local showTT = part == "tot"
    t:SetShown(not showTT)
    tt:SetShown(showTT)
    local ttW, ttH = G("ttBgW") or 125, G("ttBgH") or 24
    tt:SetSize(125, 24)
    tt:ClearAllPoints()
    tt:SetPoint("CENTER", p, "CENTER", 0, 0)
    tt.bgTex:SetSize(ttW, ttH)
    tt.bgTex:ClearAllPoints()
    tt.bgTex:SetPoint("CENTER", tt, "CENTER", G("ttBgOX") or 0, G("ttBgOY") or 0)
    tt.bar:SetSize(G("ttBarW") or 124, G("ttBarH") or 1.7)
    tt.bar:SetStatusBarTexture(tex)
    tt.bar:ClearAllPoints()
    tt.bar:SetPoint("CENTER", tt, "CENTER", G("ttBarOX") or 0, G("ttBarOY") or -10.161)
    local tc = ElemColor("targettarget", "Bar", "Friendly")
    tt.bar:SetStatusBarColor(tc[1], tc[2], tc[3], 1)
    tt.nameTxt:SetFont(G("nameFont") or DEFAULT_FONT, 12, "")
    tt.nameTxt:ClearAllPoints()
    tt.nameTxt:SetPoint("CENTER", tt, "CENTER", G("ttNameOX") or 0, G("ttNameOY") or 0.860)
    tt.nameTxt:SetText(HexText(ElemColor("targettarget", "Name", "Friendly"), L["TOPTARGET_PREVIEW_TT_NAME"]))
    -- Encombrement, pour la mise a l'echelle de l'apercu
    if showTT then
        p:SetSize(math.max(125, ttW + 2 * math.abs(G("ttBgOX") or 0)) + 4, math.max(24, ttH + 2 * math.abs(G("ttBgOY") or 0)) + 30)
        return
    end
    local w = math.max(530, bgW + 2 * math.abs(bgOX), bw + 2 * math.abs(box))
    local bottom = math.min(-35, -17.5 + bgOY - bgH / 2)
    p:SetSize(w, -bottom + 4)
end

-- Ticker barre de vie : UnitHealth() retourne un "secret number" non convertible en string, mais SetMinMaxValues/SetValue l'acceptent via pcall.
-- Fonctions pré-allouées pour pcall : évite de créer une closure à chaque tick (10/sec)
local function _TickTargetHP()
    local cur = UnitHealth("target")
    local max = UnitHealthMax("target")
    f_target.bar:SetMinMaxValues(0, max)
    ns.SmoothBarValue(f_target.bar, cur)
    if f_target.hpTxt then
        local txt = GetTargetHPText()
        f_target.hpTxt:SetText(txt)
        if f_target.hpFrame and not f_target.hpFrame:IsShown() then
            f_target.hpFrame:Show()
        end
    end
end
local function _TickTTHP()
    local cur = UnitHealth("targettarget")
    local max = UnitHealthMax("targettarget")
    f_tt.bar:SetMinMaxValues(0, max)
    ns.SmoothBarValue(f_tt.bar, cur)
end
local function _TickTargetPower()
    if not f_target.powerBar or not f_target.powerBar:IsShown() then return end
    local cur = UnitPower("target")
    local max = UnitPowerMax("target")
    -- Retail : max peut etre un secret number, toute comparaison leve (et le pcall du ticker avalait l'erreur :
    -- la barre ne bougeait jamais). On ne teste la valeur que si elle est lisible.
    if not (issecretvalue and issecretvalue(max)) and (not max or max <= 0) then max = 1 end
    f_target.powerBar:SetMinMaxValues(0, max)
    ns.SmoothBarValue(f_target.powerBar, cur)
end

ns.NewTicker(0.1, function()
    if f_target and f_target:IsShown() and UnitExists("target") then
        pcall(_TickTargetHP)
        pcall(_TickTargetPower)
    end
    if f_tt and f_tt:IsShown() and UnitExists("targettarget") then
        pcall(_TickTTHP)
    end
end)

--- Cache (on=true) ou restaure (on=false) la barre cible pour l'onglet Animations 3D.
--- Utilise SetAlpha pour éviter tout conflit avec les StateDrivers sécurisés.
function TopTargetBar.SetGuiHidden(on)
    local a = on and 0 or 1
    if f_target     then f_target:SetAlpha(a)               end
    if f_target and f_target.nameFrame then f_target.nameFrame:SetAlpha(a) end
    if f_target and f_target.hpFrame   then f_target.hpFrame:SetAlpha(a)   end
    if f_tt         then f_tt:SetAlpha(a)                   end
end

function TopTargetBar.ApplySettings()
    local db = ns.GetCfg("topTargetBar")
    UpdateEliteDeco()
    -- Couleurs de difficulte / reaction : reglages relus tout de suite
    if f_target and (UnitExists("target") or ttbPreviewMode) then
        pcall(_UpdateTargetColor); pcall(_UpdateTargetName)
    end
    if f_tt and (UnitExists("targettarget") or ttbPreviewMode) then
        pcall(_UpdateTTColor); pcall(_UpdateTTName)
    end

    -- Module désactivé → StateDriver "hide" (sécurisé en combat)
    -- Module activé → StateDriver normal (géré en fin de fonction)

    if f_target then
        -- Conteneur — ancré sur WorldFrame
        local ox  = (db and db.x) or 0
        local oy  = (db and db.y) or 0
        f_target:ClearAllPoints()
        f_target:SetPoint("TOP", WorldFrame, "TOP", ox, oy)

        -- Fond noir
        local bgfW  = (db and db.bgW)  or 530
        local bgfH  = (db and db.bgH)  or 35
        local bgfOX = (db and db.bgOX) or 0
        local bgfOY = (db and db.bgOY) or 0
        f_target.bgFull:SetSize(bgfW, bgfH)
        f_target.bgFull:ClearAllPoints()
        f_target.bgFull:SetPoint("CENTER", f_target, "CENTER", bgfOX, bgfOY)

        -- Barre de vie
        local bw  = (db and db.barW)  or 525
        local bh  = (db and db.barH)  or 2
        local box = (db and db.barOX) or 0
        local boy = (db and db.barOY) or -22
        local showPower   = db and db.showPowerBar
        -- Quand la barre de ressource est active, la barre de vie remonte de (bh+1) px
        local healthBarOY = showPower and (boy + bh + 1) or boy
        f_target.bar:SetSize(bw, bh)
        f_target.bar:SetStatusBarTexture(BarTex())
        f_target.bar:ClearAllPoints()
        f_target.bar:SetPoint("TOP", f_target, "TOP", box, healthBarOY)
        f_target.barBg:ClearAllPoints()
        f_target.barBg:SetPoint("TOPLEFT",     f_target.bar, "TOPLEFT",     -1,  1)
        f_target.barBg:SetPoint("BOTTOMRIGHT", f_target.bar, "BOTTOMRIGHT",  1, -1)

        -- Barre de ressource
        if f_target.powerBar then
            if showPower then
                f_target.powerBar:SetSize(bw, bh)
                f_target.powerBar:SetStatusBarTexture(BarTex())
                f_target.powerBar:ClearAllPoints()
                f_target.powerBar:SetPoint("TOP", f_target, "TOP", box, boy)
                f_target.powerBarBg:ClearAllPoints()
                f_target.powerBarBg:SetPoint("TOPLEFT",     f_target.powerBar, "TOPLEFT",     -1,  1)
                f_target.powerBarBg:SetPoint("BOTTOMRIGHT", f_target.powerBar, "BOTTOMRIGHT",  1, -1)
                if UnitExists("target") then
                    local pc = GetPowerBarColor("target")
                    f_target.powerBar:SetStatusBarColor(pc[1], pc[2], pc[3], 1)
                end
                f_target.powerBar:Show()
                f_target.powerBarBg:Show()
            else
                f_target.powerBar:Hide()
                f_target.powerBarBg:Hide()
            end
        end

        -- Texte nom/niveau — repositionner nameFrame (le FontString est centré dedans)
        local nox = (db and db.nameOX) or 0
        local noy = (db and db.nameOY) or -5
        f_target.nameTxt:SetFont((db and db.nameFont) or DEFAULT_FONT, 15, "")
        if f_target.nameFrame then
            f_target.nameFrame:ClearAllPoints()
            f_target.nameFrame:SetPoint("TOP", f_target, "TOP", nox, noy)
        end

        -- Texte HP
        local hox     = (db and db.hpOX)       or 5
        local hoy     = (db and db.hpOY)       or -19
        local hpts    = (db and db.hpFontSize) or 10
        local hanchor = (db and db.hpAnchor)   or "LEFT"
        if f_target.hpFrame then
            local bgfW = (db and db.bgW) or 530
            f_target.hpFrame:SetSize(bgfW, 20)
            f_target.hpFrame:ClearAllPoints()
            f_target.hpFrame:SetPoint(hanchor, f_target.bgFull, hanchor, hox, hoy)
        end
        if f_target.hpTxt then
            local _hpFont = (db and db.hpFont) or DEFAULT_HP_FONT
            if not f_target.hpTxt:SetFont(_hpFont, hpts, "") then
                f_target.hpTxt:SetFont("Fonts\\FRIZQT__.TTF", hpts, "")
            end
            f_target.hpTxt:SetJustifyH(hanchor)
            f_target.hpTxt:ClearAllPoints()
            f_target.hpTxt:SetPoint(hanchor, f_target.hpFrame, hanchor, 0, 0)
        end
    end

    if f_tt then
        -- Conteneur
        local ttx = (db and db.ttx) or 0
        local tty = (db and db.tty) or -75
        f_tt:ClearAllPoints()
        f_tt:SetPoint("CENTER", UIParent, "TOP", ttx, tty)

        -- Fond noir TT
        local ttbgW  = (db and db.ttBgW)  or 125
        local ttbgH  = (db and db.ttBgH)  or 24
        local ttbgOX = (db and db.ttBgOX) or 0
        local ttbgOY = (db and db.ttBgOY) or 0
        f_tt.bgTex:SetSize(ttbgW, ttbgH)
        f_tt.bgTex:ClearAllPoints()
        f_tt.bgTex:SetPoint("CENTER", f_tt, "CENTER", ttbgOX, ttbgOY)

        -- Barre de vie TT
        local tbw  = (db and db.ttBarW)  or 124
        local tbh  = (db and db.ttBarH)  or 1.7
        local tbox = (db and db.ttBarOX) or 0
        local tboy = (db and db.ttBarOY) or -10.161
        f_tt.bar:SetSize(tbw, tbh)
        f_tt.bar:SetStatusBarTexture(BarTex())
        f_tt.bar:ClearAllPoints()
        f_tt.bar:SetPoint("CENTER", f_tt, "CENTER", tbox, tboy)

        -- Texte nom TT
        local tnox = (db and db.ttNameOX) or 0
        local tnoy = (db and db.ttNameOY) or 0.860
        f_tt.nameTxt:SetFont((db and db.nameFont) or DEFAULT_FONT, 12, "")
        f_tt.nameTxt:ClearAllPoints()
        f_tt.nameTxt:SetPoint("CENTER", f_tt, "CENTER", tnox, tnoy)
    end

    UpdateTarget()
    UpdateTargetTarget()
    SetTTBVisibilityDrivers()

    -- Force le re-rendu immédiat de la frame HP pour que la preview GUI soit à jour sans changer de cible
    local _dbE = ns.GetCfg("topTargetBar")
    if f_target and f_target.hpFrame and UnitExists("target")
    and not (_dbE and _dbE.enabled == false) then
        local txt = GetTargetHPText()
        if f_target.hpTxt then
            f_target.hpTxt:SetText("")
            f_target.hpTxt:SetText(txt)
        end
        f_target.hpFrame:Hide()
        f_target.hpFrame:Show()
    elseif ttbPreviewMode and f_target and f_target.hpTxt then
        f_target.hpTxt:SetText(TopTargetBar.PreviewHPText())
    end
end

-- Événements
local evtFrame = CreateFrame("Frame")
-- UNIT_HEALTH / UNIT_MAXHEALTH retirés : mis à jour par le hook OnValueChanged sur TargetFrame.HealthBar
evtFrame:RegisterUnitEvent("UNIT_FACTION",      "target", "targettarget")
evtFrame:RegisterUnitEvent("UNIT_NAME_UPDATE",   "target", "targettarget")
evtFrame:RegisterUnitEvent("UNIT_DISPLAYPOWER", "target")
evtFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
evtFrame:RegisterEvent("UNIT_TARGET")
evtFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
evtFrame:RegisterEvent("PLAYER_REGEN_ENABLED")  -- fin de combat : update visibility
evtFrame:RegisterEvent("UNIT_ENTERED_VEHICLE")
evtFrame:RegisterEvent("UNIT_EXITED_VEHICLE")
evtFrame:RegisterEvent("PET_BATTLE_OPENING_START")
evtFrame:RegisterEvent("PET_BATTLE_CLOSE")

evtFrame:SetScript("OnEvent", function(self, event, arg1)
    if not f_target then return end

    if event == "PLAYER_TARGET_CHANGED" then
        C_Timer.After(0, _DoUpdateBoth)
        return
    end

    if event == "UNIT_TARGET" and arg1 == "target" then
        C_Timer.After(0, UpdateTargetTarget)
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(0, _DoUpdateBoth)
        return
    end

    if event == "PLAYER_REGEN_ENABLED" then
        C_Timer.After(0, _DoUpdateBoth)
        if pendingDriverUpdate then
            C_Timer.After(0, SetTTBVisibilityDrivers)
        end
        return
    end

    if event == "UNIT_ENTERED_VEHICLE" or event == "UNIT_EXITED_VEHICLE"
    or event == "PET_BATTLE_OPENING_START" or event == "PET_BATTLE_CLOSE" then
        SetTTBVisibilityDrivers()
        return
    end

    if event == "UNIT_DISPLAYPOWER" and arg1 == "target" then
        -- Type de puissance changé (ex: métamorphose, forme aquatique…) → recalculer couleur
        C_Timer.After(0, UpdateTarget)
        return
    end

    if event == "UNIT_FACTION" then
        -- Seul UNIT_FACTION change les couleurs (réaction/classe) ; les HP sont déjà gérés par le hook OnValueChanged
        if     arg1 == "target"       then C_Timer.After(0, UpdateTarget)
        elseif arg1 == "targettarget" then C_Timer.After(0, UpdateTargetTarget)
        end
        return
    end

    if event == "UNIT_NAME_UPDATE" then
        -- Nom résolu en asynchrone (NPCs spawnés en cours d'encounter, nouveau raid).
        if     arg1 == "target"       then C_Timer.After(0, UpdateTarget)
        elseif arg1 == "targettarget" then C_Timer.After(0, UpdateTargetTarget)
        end
        return
    end
end)

-- Ticker : mise à jour visibilité + couleurs toutes les 500ms (rattrape un event manqué : cible morte, sortie combat, transition de zone)
ns.NewTicker(0.5, function()
    if not f_target then return end
    -- UnitExists plutôt que IsVisible() : ce dernier peut être false si un parent est temporairement masqué
    if not UnitExists("target") then return end
    UpdateTarget()
    UpdateTargetTarget()
end)
