-- CastBar.lua : Barre de cast du joueur
local addonName, ns = ...
local L = ns.L

ns.Modules = ns.Modules or {}
local CastBar = {}
ns.Modules.CastBar = CastBar

-- Constantes visuelles
-- Texture de la barre : cle de config resolue a chaque appel (ns.BAR_TEXTURES),
-- pour que le choix du dropdown s'applique sans /reload.
local function BarTex()
    return ns.ResolveBarTexFromKey((ns.GetCfg("castBar") or {}).barTexture)
end
local DEFAULT_FONT    = ns.FONT_FALLBACK  -- police du jeu (2002), aucune media pack requise
local DARK          = 14/255

local DEFAULTS = {
    enabled       = true,
    locked        = false,
    width         = 260,
    height        = 3,
    point         = "BOTTOM",
    relativePoint = "CENTER",
    x             = 0,
    y             = -120,
    barColor      = { 0.471, 0.392, 0.271, 1 },
    nameSize      = 12,
    nameOffX      = 0,
    nameOffY      = 9,
    nameJustify   = "CENTER",
    timerSize     = 8,
    timerOffX     = 1,
    timerOffY     = 2,
    timerJustify  = "RIGHT",
    colorBySchool = false,
    showIcon      = false,
    iconWidth     = 15,
    iconHeight    = 15,
    iconAnchor    = "LEFT",   -- "LEFT" | "CENTER" | "RIGHT" : cote de la barre
    iconOffX      = 0,
    iconOffY      = 0,
    font      = nil,   -- nil = utilise DEFAULT_FONT (police du jeu)
    timerFont = nil,   -- nil = utilise ns.Media.font (Montserrat)
    timerOutlineStyle = "OUTLINE",
}

-- État courant du cast
local frame = nil

-- Déplacement autorisé uniquement quand le mode déplacer est activé
-- depuis le panel (bouton dédié). Verrouillé par défaut.
local dragUnlocked = false

-- Nom affiche d'un cast : 2e retour de UnitCastingInfo / UnitChannelInfo (celui de la barre Blizzard), repli sur le 1er.
-- Sorts techniques "... - No Text" (ex. "Opening - No Text" sur certains objets, Forever) : nom brut non traduit,
-- remplace par le sort "Ouverture" (6478) localise, sinon prive de son suffixe.
local function CastLabel(name, text)
    local label = name
    if type(text) == "string" and not (issecretvalue and issecretvalue(text)) and text ~= "" then label = text end
    if type(label) == "string" and not (issecretvalue and issecretvalue(label)) and label:find("%- No Text$") then
        local open = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(6478)
        if label:find("^Opening") and open and open ~= "" then return open end
        return (label:gsub("%s*%- No Text$", ""))
    end
    return label
end

-- GUID du cast en attente de PollStart (UnitChannelInfo pas encore disponible).
-- Bloque le Hide de StopCast tant qu'un PollStart est en vol.
local pendingGUID = nil

local state = {
    active     = false,
    channeling = false,
    startTime  = 0,
    endTime    = 0,
    name       = "",
    preview    = false,   -- true quand appelé depuis le GUI
    spellId    = nil,
    spellIcon  = nil,
    castGUID   = nil,     -- GUID du cast actif (anti race-condition STOP après START)
}

-- Helpers
local function Cfg()
    local db = ns.GetCfg("castBar")
    return db or DEFAULTS
end

--- Couleur de remplissage de la barre. Sert de repli lorsque la coloration par ecole de magie n'a
--- trouve aucune correspondance pour le sort en cours -- c'est la seule situation ou cette couleur
--- est visible, le gradient d'ecole ayant la priorite quand il existe.
--- Avec useSpecColor, on prend la nuance "Decorations A" de la spe active plutot que la couleur
--- fixe du profil ; repli sur cette derniere si le module Couleurs ne repond pas.
local function ResolveBarColor(cfg)
    cfg = cfg or Cfg()
    if cfg.useSpecColor then
        local CLR = ns.Modules and ns.Modules.Colors
        local c = CLR and CLR.Get and CLR.Get("powerdotsa")
        if c then return c end
    end
    return cfg.barColor or DEFAULTS.barColor
end

--- Couleur du texte (nom du sort + temps) : ecole de magie du sort (si coche et connue), sinon couleur de la spe
--- (si cochee), sinon couleur choisie. L'ecole prend la teinte claire du degrade, plus lisible sur la barre.
local TEXT_DEFAULT = { 0.792, 0.639, 0.392, 1 }
local SCHOOL_TEXT                          -- defini apres SCHOOL_GRADIENTS
local function ResolveTextColor(spellId)
    local cfg = Cfg()
    -- Reglage reserve, comme la coloration de la barre par ecole (cf. ns.HasHeroicFeatures)
    if cfg.textUseSchoolColor and spellId and SCHOOL_TEXT and ns.HasHeroicFeatures and ns.HasHeroicFeatures() then
        local c = SCHOOL_TEXT(spellId)
        if c then return c end
    end
    if cfg.textUseSpecColor then
        local CLR = ns.Modules and ns.Modules.Colors
        local c = CLR and CLR.Get and CLR.Get("powerdotsa")
        if c then return c end
    end
    return cfg.textColor or TEXT_DEFAULT
end

local function ApplyTextColor(spellId)
    if not frame then return end
    local c = ResolveTextColor(spellId)
    frame.nameTxt:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    -- Temps : ecole du sort (reglage reserve), couleurs thematiques, couleur choisie, sinon celle du nom
    local cfg = Cfg()
    local tc
    if cfg.timerUseSchoolColor and spellId and SCHOOL_TEXT and ns.HasHeroicFeatures and ns.HasHeroicFeatures() then
        tc = SCHOOL_TEXT(spellId)
    end
    if not tc and cfg.timerUseSpecColor then
        local CLR = ns.Modules and ns.Modules.Colors
        tc = CLR and CLR.Get and CLR.Get("powerdotsa")
    end
    tc = tc or cfg.timerColor or c
    if frame.timerTxt then frame.timerTxt:SetTextColor(tc[1], tc[2], tc[3], tc[4] or 1) end
end

-- Icone du sort : a gauche, au milieu ou a droite de la barre (ecart de 4 px hors de la barre), + decalage
local function LayoutIcon()
    if not frame or not frame.icon then return end
    local cfg = Cfg()
    local anchor = cfg.iconAnchor or DEFAULTS.iconAnchor
    local ox, oy = cfg.iconOffX or 0, cfg.iconOffY or 0
    ns.StyleCastIcon(frame.icon, frame.iconBorder, cfg)
    frame.icon:ClearAllPoints()
    if anchor == "RIGHT" then
        frame.icon:SetPoint("LEFT", frame.bgTex, "RIGHT", 4 + ox, oy)
    elseif anchor == "CENTER" then
        frame.icon:SetPoint("CENTER", frame.bgTex, "CENTER", ox, oy)
    else
        frame.icon:SetPoint("RIGHT", frame.bgTex, "LEFT", -4 + ox, oy)
    end
end

local function UpdateIcon()
    if not frame or not frame.icon then return end
    local cfg = Cfg()
    local tex = cfg.showIcon and state.spellIcon
    -- Icone absente (ou 0 en preview) : repli sur la texture du sort
    if cfg.showIcon and (tex == nil or (not (issecretvalue and issecretvalue(tex)) and tex == 0)) then
        tex = state.spellId and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(state.spellId)
    end
    if tex then
        frame.icon:SetTexture(tex)
        frame.icon:Show()
    else
        frame.icon:Hide()
    end
    ns.SyncCastIconBorder(frame.icon, frame.iconBorder, cfg)
end

local function FormatTime(t)
    if t >= 60 then
        return string.format("%d:%02d", math.floor(t / 60), math.floor(t % 60))
    elseif t >= 10 then
        return string.format("%d", math.floor(t))
    else
        return string.format("%.1f", t)
    end
end

-- Couleurs par école de magie (Libs/SpellSchools — spellId → gradient hex)
local function ParseGradient(gradient)
    if not gradient then return nil end
    local lhex, rhex = strsplit(":", gradient)
    rhex = rhex or lhex
    local lr = tonumber(string.sub(lhex,1,2),16) or 0
    local lg = tonumber(string.sub(lhex,3,4),16) or 0
    local lb = tonumber(string.sub(lhex,5,6),16) or 0
    local rr = tonumber(string.sub(rhex,1,2),16) or 0
    local rg = tonumber(string.sub(rhex,3,4),16) or 0
    local rb = tonumber(string.sub(rhex,5,6),16) or 0
    return CreateColor(lr/255, lg/255, lb/255, 1),
           CreateColor(rr/255, rg/255, rb/255, 1)
end

local function ResetBarGradient()
    local tex = frame and frame.bar and frame.bar:GetStatusBarTexture()
    if tex and tex.SetGradient then
        tex:SetGradient("HORIZONTAL", CreateColor(1,1,1,1), CreateColor(1,1,1,1))
    end
end

-- Gradients par école (bitmask → "leftHex:rightHex")
-- 1=Physical 2=Holy 4=Fire 8=Nature 16=Frost 32=Shadow 64=Arcane
local SCHOOL_GRADIENTS = {
    [2]  = "ffc539:ffffcb",  -- Holy
    [4]  = "ff5500:ffc20a",  -- Fire
    [8]  = "4caf50:a5d6a7",  -- Nature
    [16] = "76b9fd:d3fcff",  -- Frost
    [32] = "9c27b0:ce93d8",  -- Shadow
    [64] = "673ab7:b39ddb",  -- Arcane
    -- Combinaisons courantes (bit dominant)
    [6]  = "ff5500:ffc20a",  -- Fire+Holy   → Fire
    [18] = "76b9fd:d3fcff",  -- Frost+Holy  → Frost
    [36] = "9c27b0:ce93d8",  -- Shadow+Holy → Shadow
    [68] = "673ab7:b39ddb",  -- Arcane+Holy → Arcane
    [20] = "ff5500:ffc20a",  -- Fire+Holy+? → Fire
    [80] = "76b9fd:d3fcff",  -- Frost+Shadow → Frost
}

SCHOOL_TEXT = function(spellId)
    local gradient = ns.SpellGradients and ns.SpellGradients[spellId]
    if not gradient then
        local school = ns.SpellSchools and ns.SpellSchools[spellId]
        if school then
            gradient = SCHOOL_GRADIENTS[school]
            if not gradient then
                for _, mask in ipairs({64, 32, 16, 8, 4, 2}) do
                    if bit.band(school, mask) ~= 0 then gradient = SCHOOL_GRADIENTS[mask]; break end
                end
            end
        end
    end
    if not gradient then return nil end
    local _, rhex = strsplit(":", gradient)
    rhex = rhex or gradient
    return { (tonumber(rhex:sub(1, 2), 16) or 255) / 255, (tonumber(rhex:sub(3, 4), 16) or 255) / 255,
             (tonumber(rhex:sub(5, 6), 16) or 255) / 255, 1 }
end

-- Degrade d'ecole d'un sort ("gauche:droite" en hex) : couleur propre au sort, sinon son ecole de magie (fallbackSchool :
-- masque d'ecole si le sort est inconnu des tables). Expose pour l'apercu du GUI, avec ParseGradient / SchoolText.
function CastBar.SchoolGradient(spellId, fallbackSchool)
    local gradient = spellId and ns.SpellGradients and ns.SpellGradients[spellId]
    if gradient then return gradient end
    local school = (spellId and ns.SpellSchools and ns.SpellSchools[spellId]) or fallbackSchool
    if not school then return nil end
    gradient = SCHOOL_GRADIENTS[school]
    if not gradient then
        for _, mask in ipairs({64, 32, 16, 8, 4, 2}) do
            if bit.band(school, mask) ~= 0 then return SCHOOL_GRADIENTS[mask] end
        end
    end
    return gradient
end
CastBar.ParseGradient = ParseGradient

local function ApplyBarColor(spellId, spellName, spellIcon)
    if not frame then return end
    local cfg = Cfg()
    -- Reglage reserve (cf. ns.HasHeroicFeatures), ignore meme si colorBySchool est coche
    if cfg.colorBySchool and spellId and ns.HasHeroicFeatures and ns.HasHeroicFeatures() then
        -- Priorité 1 : gradient ZigiAuras (couleur custom pour le sort)
        local gradient = ns.SpellGradients and ns.SpellGradients[spellId]
        -- Priorité 2 : gradient par école via SpellMisc DBC
        if not gradient then
            local school = ns.SpellSchools and ns.SpellSchools[spellId]
            if school then
                gradient = SCHOOL_GRADIENTS[school]
                -- Si combinaison non listée, isoler le bit le plus haut
                if not gradient then
                    for _, mask in ipairs({64, 32, 16, 8, 4, 2}) do
                        if bit.band(school, mask) ~= 0 then
                            gradient = SCHOOL_GRADIENTS[mask]
                            break
                        end
                    end
                end
            end
        end
        if gradient then
            local tex = frame.bar:GetStatusBarTexture()
            if tex and tex.SetGradient then
                local lc, rc = ParseGradient(gradient)
                frame.bar:SetStatusBarColor(1, 1, 1, 1)
                local ok = pcall(tex.SetGradient, tex, "HORIZONTAL", lc, rc)
                if ok then return end
            end
            -- fallback solide : couleur gauche du gradient
            ResetBarGradient()
            local hex = string.sub(gradient, 1, 6)
            local r = (tonumber(string.sub(hex,1,2),16) or 0)/255
            local g = (tonumber(string.sub(hex,3,4),16) or 0)/255
            local b = (tonumber(string.sub(hex,5,6),16) or 0)/255
            frame.bar:SetStatusBarColor(r, g, b, 1)
            return
        end
    end
    ResetBarGradient()
    local bc = ResolveBarColor(cfg)
    frame.bar:SetStatusBarColor(bc[1], bc[2], bc[3], bc[4] or 1)
end

-- Ticks des sorts canalisés / étapes Evoker augmenté (sources : ElvUI + compléments manuels)
-- spellId → nombre de ticks (sorts canalisés)
local CHANNEL_TICKS = {
    -- Racials
    [291944] = 6,   -- Regeneratin (Zandalari)
    -- Evoker
    [356995] = 3,   -- Disintegrate
    -- Warlock
    [198590] = 4,   -- Drain Soul
    [755]    = 5,   -- Health Funnel
    [234153] = 5,   -- Drain Life
    -- Priest
    [64843]  = 4,   -- Divine Hymn
    [15407]  = 6,   -- Mind Flay
    [48045]  = 6,   -- Mind Sear
    [47757]  = 3,   -- Penance (soin)
    [47758]  = 3,   -- Penance (dps)
    [373129] = 3,   -- Dark Reprimand (dps)
    [400171] = 3,   -- Dark Reprimand (soin)
    [64902]  = 5,   -- Symbol of Hope
    -- Mage
    [5143]   = 4,   -- Arcane Missiles
    [12051]  = 6,   -- Evocation
    [205021] = 5,   -- Ray of Frost
    -- Druid
    [740]    = 4,   -- Tranquility
    -- DK
    [206931] = 3,   -- Blooddrinker
    -- DH
    [198013] = 10,  -- Eye Beam
    [212084] = 10,  -- Fel Devastation
    [473728] = 10,  -- Void Ray
    -- Hunter
    [120360] = 15,  -- Barrage
    [257044] = 7,   -- Rapid Fire
    -- Monk
    [113656] = 4,   -- Fists of Fury
}

local function HideTicks()
    if not frame or not frame.tickLines then return end
    for _, tick in ipairs(frame.tickLines) do
        tick:Hide()
    end
end

local function ShowTicks(numTicks)
    if not frame or not numTicks or numTicks <= 1 then
        HideTicks()
        return
    end
    local cfg = Cfg()
    local w = cfg.width or DEFAULTS.width
    local offset = w / numTicks

    for i = 1, numTicks - 1 do
        local tick = frame.tickLines[i]
        if not tick then
            tick = frame.bar:CreateTexture(nil, "OVERLAY", nil, 7)
            tick:SetColorTexture(0.055, 0.055, 0.055, 1)
            tick:SetWidth(2)
            frame.tickLines[i] = tick
        end
        tick:ClearAllPoints()
        tick:SetPoint("TOP",    frame.bar, "TOPLEFT",    offset * i, 0)
        tick:SetPoint("BOTTOM", frame.bar, "BOTTOMLEFT", offset * i, 0)
        tick:Show()
    end
    for i = numTicks, #frame.tickLines do frame.tickLines[i]:Hide() end
end

-- Ticks positionnés par pourcentage (Evoker augmenté) : stages = fractions par section, cumulées
local function ShowTicksByPercent(stages)
    if not frame or not stages then HideTicks(); return end
    local cfg = Cfg()
    local w = cfg.width or DEFAULTS.width
    local lastOffset = 0
    local n = 0
    for _, section in ipairs(stages) do
        local offset = lastOffset + (w * section)
        lastOffset = offset
        if offset < w - 1 then
            n = n + 1
            local tick = frame.tickLines[n]
            if not tick then
                tick = frame.bar:CreateTexture(nil, "OVERLAY", nil, 7)
                tick:SetColorTexture(1, 1, 1, 0.8)
                tick:SetWidth(2)
                frame.tickLines[n] = tick
            end
            tick:ClearAllPoints()
            tick:SetPoint("TOP",    frame.bar, "TOPLEFT",    offset, 0)
            tick:SetPoint("BOTTOM", frame.bar, "BOTTOMLEFT", offset, 0)
            tick:Show()
        end
    end
    for i = n + 1, #frame.tickLines do frame.tickLines[i]:Hide() end
end

-- Entree : glissement du bas vers le haut + fondu d'opacite. Sortie : fondu seul (pas de glissement).
-- animP : 0 = cache, 1 = affiche ; animTo : cible ; animSlide : avancement du glissement (fige pendant la sortie).
-- Stagger a l'entree seulement : la barre apparait en premier, les textes (nom, temps) la suivent. A la sortie, tout s'efface ensemble.
local ANIM_SLIDE, ANIM_IN, ANIM_OUT, ANIM_STAGGER = 14, 0.35, 0.50, 0.5
local animP, animTo, animSlide = 0, 0, 1
local animDriver = CreateFrame("Frame")

local function PlaceFrame(offsetY)
    local cfg = Cfg()
    frame:ClearAllPoints()
    frame:SetPoint(cfg.point or DEFAULTS.point, UIParent, cfg.relativePoint or DEFAULTS.relativePoint,
        cfg.x or DEFAULTS.x, (cfg.y or DEFAULTS.y) + (offsetY or 0))
end

local function Ease(v)
    if v < 0 then v = 0 elseif v > 1 then v = 1 end
    return 1 - (1 - v) * (1 - v)   -- ease-out
end

-- Opacite par groupe : barre (fond, filet, barre, etincelle, ticks) / textes (nom, temps, et leur anneau SLUG)
local function SetGroupAlpha(eBar, eTxt)
    frame:SetAlpha(1)
    for _, r in ipairs({ frame.bgTex, frame.border, frame.bar, frame.spark, frame.icon, frame.iconBorder }) do r:SetAlpha(eBar) end
    for _, r in ipairs({ frame.nameTxt, frame.timerTxt }) do r:SetAlpha(eTxt) end
    for _, ring in ipairs({ frame.nameTxtSlug or {}, frame.timerTxtSlug or {} }) do
        for _, fs in ipairs(ring) do fs:SetAlpha(eTxt) end
    end
end

-- Fondu d'apparition du nom (texte "Interrompu") quand la barre est deja entierement affichee : sans lui le texte
-- changeait d'un coup. L'animation globale reprend la main des qu'une sortie demarre.
local nameFadeDrv = CreateFrame("Frame")
local function SetNameAlpha(a)
    frame.nameTxt:SetAlpha(a)
    for _, fs in ipairs(frame.nameTxtSlug or {}) do fs:SetAlpha(a) end
end

local function FadeNameIn()
    if not frame or not (animTo == 1 and animP >= 1) then return end
    local t = 0
    SetNameAlpha(0)
    nameFadeDrv:SetScript("OnUpdate", function(self, el)
        if animTo ~= 1 or animP < 1 then self:SetScript("OnUpdate", nil); return end
        t = t + el
        SetNameAlpha(Ease(t / 0.25))
        if t >= 0.25 then self:SetScript("OnUpdate", nil) end
    end)
end

local function ApplyAnim()
    local eBar, eTxt
    if animTo == 1 then
        eBar = Ease(animP / (1 - ANIM_STAGGER))
        eTxt = Ease((animP - ANIM_STAGGER) / (1 - ANIM_STAGGER))
    else
        eBar = Ease(animP)
        eTxt = eBar
    end
    SetGroupAlpha(eBar, eTxt)
    if animTo == 1 then animSlide = eBar end
    PlaceFrame(-ANIM_SLIDE * (1 - animSlide))
end

local function AnimStep(_, el)
    if not frame then animDriver:SetScript("OnUpdate", nil); return end
    if animTo == 1 then animP = math.min(1, animP + el / ANIM_IN) else animP = math.max(0, animP - el / ANIM_OUT) end
    ApplyAnim()
    if animP == animTo then
        animDriver:SetScript("OnUpdate", nil)
        if animTo == 0 then
            frame:Hide()
            SetGroupAlpha(1, 1)
            PlaceFrame(0)
        end
    end
end

-- Affichage anime (rien a faire si deja entierement affiche ; reprend la ou il en est si une sortie est en cours)
local function ShowAnimated()
    if not frame then return end
    nameFadeDrv:SetScript("OnUpdate", nil)
    if animP >= 1 then SetNameAlpha(1) end   -- un fondu de nom interrompu par un nouveau cast ne doit pas laisser le texte pale
    if not frame:IsShown() then
        animP, animSlide = 0, 0
        SetGroupAlpha(0, 0)
        frame:Show()
    end
    animTo = 1
    if animP < 1 then animDriver:SetScript("OnUpdate", AnimStep) end
end

local function HideAnimated()
    if not frame or not frame:IsShown() then return end
    if animTo == 1 and animP >= 1 then animP = 1 end
    animTo = 0
    animDriver:SetScript("OnUpdate", AnimStep)
end

-- Affichage / masquage immediats (reglages, preview rafraichi) : l'etat de l'animation suit
local function SnapAnim(shown)
    animDriver:SetScript("OnUpdate", nil)
    animP, animTo, animSlide = shown and 1 or 0, shown and 1 or 0, 1
    if frame then
        SetGroupAlpha(1, 1)
        PlaceFrame(0)
        if shown then frame:Show() else frame:Hide() end
    end
end

-- Mise à jour du progrès (appelée chaque frame via OnUpdate)
local function UpdateProgress()
    if not frame then return end
    local now = GetTime()

    if state.active then
        local total   = state.endTime - state.startTime
        if total <= 0 then total = 1 end
        local elapsed = now - state.startTime
        local progress

        if state.channeling then
            progress = 1 - (elapsed / total)
        else
            progress = elapsed / total
        end
        progress = math.max(0, math.min(1, progress))

        frame.bar:SetValue(progress)

        -- Spark
        local cfg = Cfg()
        local w   = cfg.width or DEFAULTS.width
        local sparkX = (cfg.fillDir == "RTL") and (1 - progress) * w or progress * w
        frame.spark:ClearAllPoints()
        frame.spark:SetPoint("CENTER", frame.bgTex, "LEFT", sparkX, 0)
        frame.spark:SetShown(not frame._noSpark)

        -- Timer
        local remaining = state.endTime - now
        if remaining < 0 then remaining = 0 end
        if not state.preview then remaining = remaining + (state.extra or 0) end   -- liste de crafts : temps total
        frame.timerTxt:SetText(FormatTime(remaining))

        -- Fin naturelle : masquer sauf en preview (qui boucle)
        if now >= state.endTime then
            if state.preview then
                -- Relancer la simulation en boucle (durée aléatoire 2-4s)
                local dur = 2 + math.random() * 2
                state.startTime = now
                state.endTime   = now + dur
            else
                state.active = false
                state.completed = not state.channeling   -- cast termine : la barre reste pleine pendant le fondu
                HideAnimated()
            end
        end
    end
end

-- File de craft (QoL) : une liste de N crafts garde une barre par objet, mais le timer donne le temps restant de
-- toute la liste. Nombre demande lu en accrochant les fonctions de craft du jeu (cf. fin du fichier).
local craftQ = { left = 0 }
function CastBar.QueueCraft(spellID, num)
    num = tonumber(num) or 1
    craftQ.left = num > 1 and num or 0
    -- DoTradeSkill (Forever) donne un index de recette : le sort est repris au premier cast
    craftQ.spell = spellID
    craftQ.at, craftQ.started = GetTime(), false
end
-- Temps des crafts restants apres celui-ci (0 hors liste ou option coupee)
local function CraftExtra(spellId, dur)
    if craftQ.left <= 0 or Cfg().craftTotal == false or type(dur) ~= "number" or dur <= 0 then return 0 end
    if craftQ.spell ~= spellId then
        -- Premier cast juste apres la demande : on adopte son sort ; sinon c'est un autre sort, la liste est finie
        if craftQ.started or GetTime() - (craftQ.at or 0) > 2 then craftQ.left = 0; return 0 end
        craftQ.spell = spellId
    end
    craftQ.started = true
    return (craftQ.left - 1) * dur
end
function CastBar.CraftEvent(event, spellID)
    if craftQ.left <= 0 or spellID ~= craftQ.spell then return end
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        craftQ.left = craftQ.left - 1
    else
        craftQ.left = 0   -- interrompu / echoue : le jeu abandonne le reste de la liste
    end
end

-- Démarrage / arrêt
local function StartCast(name, startTimeMS, endTimeMS, spellId, spellIcon, castGUID)
    if not frame then return end
    local cfg = Cfg()
    if cfg.enabled == false then return end
    if ns.IsInBlockedState() then return end

    state.active     = true
    state.channeling = false
    state.startTime  = (startTimeMS or 0) / 1000
    state.endTime    = (endTimeMS   or 0) / 1000
    state.name       = name or ""
    state.spellId    = spellId
    state.spellIcon  = spellIcon
    state.castGUID   = castGUID
    state.completed  = false
    state.extra      = CraftExtra(spellId, state.endTime - state.startTime)

    -- Restaurer couleurs normales (au cas où un interrupt était en cours)
    ApplyTextColor(spellId)
    ApplyBarColor(spellId, name, spellIcon)
    -- Ticks : aucun sur un cast normal (l'empower a son propre handler)
    HideTicks()
    UpdateIcon()

    frame.nameTxt:SetText(state.name)
    ShowAnimated()
    UpdateProgress()
end

local function StartChannel(name, startTimeMS, endTimeMS, spellId, spellIcon, castGUID)
    if not frame then return end
    local cfg = Cfg()
    if cfg.enabled == false then return end
    if ns.IsInBlockedState() then return end

    state.active     = true
    state.channeling = true
    state.startTime  = (startTimeMS or 0) / 1000
    state.endTime    = (endTimeMS   or 0) / 1000
    state.name       = name or ""
    state.spellId    = spellId
    state.spellIcon  = spellIcon
    state.castGUID   = castGUID
    state.completed  = false
    state.extra      = 0

    -- Restaurer couleurs normales
    ApplyTextColor(spellId)
    ApplyBarColor(spellId, name, spellIcon)
    -- Ticks pour sorts canalisés (Pénance, Mind Flay, etc.)
    ShowTicks(CHANNEL_TICKS[spellId])
    UpdateIcon()

    frame.nameTxt:SetText(state.name)
    ShowAnimated()
    UpdateProgress()
end

-- delay : 0 pour STOP/FAILED, 0.1 pour CHANNEL_STOP/EMPOWER_STOP afin d'absorber
-- le gap serveur (~50ms) entre CHANNEL_STOP(g1) et CHANNEL_START(g2) lors d'un spam.
local function StopCast(castGUID, delay)
    if not frame then return end
    -- Ignorer ce STOP s'il ne correspond ni au cast actif ni au poll en attente.
    if castGUID then
        if state.castGUID and castGUID ~= state.castGUID then return end
        if not state.castGUID and pendingGUID and castGUID ~= pendingGUID then return end
    end
    -- Annuler le poll en attente s'il appartient à ce cast
    if castGUID and pendingGUID == castGUID then
        pendingGUID = nil
    end
    -- Capturer l'endTime courant : si un nouveau cast démarre, StartChannel/StartCast
    -- le modifiera, et le callback détectera qu'il est obsolète.
    local capturedEndTime = state.endTime
    -- Cast arrive a son terme (pas une canalisation) : la barre reste pleine jusqu'a la fin du fondu
    local keepFull = state.completed or (not state.channeling and state.active and (state.endTime - GetTime()) <= 0.2)
    C_Timer.After(delay or 0, function()
        if not frame then return end
        if pendingGUID   then return end   -- PollStart en cours
        if state.preview then return end
        -- Un nouveau cast a démarré si endTime a changé
        if state.endTime ~= capturedEndTime then return end
        -- Filet de sécurité : le joueur canalise/cast encore côté client
        if UnitChannelInfo("player") then return end
        if UnitCastingInfo("player") then return end
        -- Vrai arrêt
        state.active   = false
        state.castGUID = nil
        if not keepFull then frame.bar:SetValue(0) end
        frame.spark:Hide()
        frame.timerTxt:SetText("")
        HideTicks()
        HideAnimated()
    end)
end

local interruptGen = 0
local FillToFull   -- definie plus bas (partagee avec FinishCast)
local function InterruptCast()
    if not frame then return end
    if state.preview then return end  -- ne pas afficher en preview
    if Cfg().enabled == false then return end  -- module desactive : pas d'"Interrompu" non plus
    state.active = false
    frame.spark:Hide()
    frame.timerTxt:SetText("")
    HideTicks()

    -- Barre rouge figee, texte "Interrompu"
    frame.bar:SetStatusBarColor(0.85, 0.15, 0.10, 1)
    frame.nameTxt:SetText(L["CASTBAR_INTERRUPTED"])
    frame.nameTxt:SetTextColor(0.90, 0.25, 0.15, 1)
    ShowAnimated()
    FadeNameIn()
    FillToFull(0.2, true)   -- la barre rouge se remplit vite, de gauche a droite, avec amorti (comme un cast tres court)

    -- Masquer apres 0.9s : la barre rouge et "Interrompu" s'effacent ENSEMBLE (meme duree de fondu), puis seulement
    -- les couleurs / le texte sont restaures (avant, le texte etait vide d'un coup alors que la barre s'effacait encore).
    interruptGen = interruptGen + 1
    local gen = interruptGen
    C_Timer.After(0.9, function()
        if not frame or gen ~= interruptGen then return end
        if state.active then return end  -- un nouveau cast a demarre
        HideAnimated()
        C_Timer.After(ANIM_OUT + 0.05, function()
            if not frame or gen ~= interruptGen or state.active then return end
            frame.bar:SetValue(0)
            ResetBarGradient()
            local bc2 = ResolveBarColor()
            frame.bar:SetStatusBarColor(bc2[1], bc2[2], bc2[3], bc2[4] or 1)
            frame.nameTxt:SetText("")
            ApplyTextColor(nil)
        end)
    end)
end

-- Cast reussi : la barre n'atteint jamais tout a fait 100 % (le sort part un peu avant la fin de la barre, tolerance de
-- latence) et restait figee a ~95 % pendant le fondu. On la remplit jusqu'au bout, puis le fondu demarre.
local fillDrv = CreateFrame("Frame")
-- dur : duree du remplissage ; eased : amorti (rapide au depart, ralentit en fin), sinon lineaire
FillToFull = function(dur, eased)
    dur = dur or 0.12
    local v0 = frame.bar:GetValue() or 0
    if v0 >= 1 then return end
    local t = 0
    fillDrv:SetScript("OnUpdate", function(self, el)
        if state.active then self:SetScript("OnUpdate", nil); return end   -- un nouveau cast a pris la barre
        t = t + el
        local k = math.min(1, t / dur)
        if eased then k = 1 - (1 - k) * (1 - k) end
        frame.bar:SetValue(v0 + (1 - v0) * k)
        if t >= dur then frame.bar:SetValue(1); self:SetScript("OnUpdate", nil) end
    end)
end

local function FinishCast(castGUID)
    if not frame or state.preview or not state.active or state.channeling then return end
    if castGUID and state.castGUID and castGUID ~= state.castGUID then return end   -- sort instantane lance pendant ce cast
    state.active    = false
    state.completed = true
    frame.spark:Hide()
    frame.timerTxt:SetText("")
    HideTicks()
    FillToFull()
    C_Timer.After(0.12, function()
        if state.active then return end
        HideAnimated()
    end)
end

-- Etincelle : texture, taille (% de la taille de base de la texture) et couleur reglables (reglages de la barre de cast)
local SPARK_TEXTURES = {
    default = { path = "Interface\\CastingBar\\UI-CastingBar-Spark", w = 14, h = 12 },
    line    = { path = "Interface\\Buttons\\WHITE8X8",               w = 2,  h = 12 },
    star    = { path = "Interface\\Cooldown\\star4",                 w = 24, h = 24 },
    burst   = { path = "Interface\\Cooldown\\starburst",             w = 24, h = 24 },
    dot     = { path = nil,                                          w = 8,  h = 8  },   -- nil : disque de l'addon (ns.Media.circle)
}
CastBar.SPARK_KEYS = { "none", "default", "line", "star", "burst", "dot" }
CastBar.SPARK_TEXTURES = SPARK_TEXTURES

local function ApplySpark()
    if not frame or not frame.spark then return end
    local cfg = Cfg()
    frame._noSpark = (cfg.sparkTexture == "none")
    if frame._noSpark then frame.spark:Hide() end
    local t = SPARK_TEXTURES[cfg.sparkTexture or "default"] or SPARK_TEXTURES.default
    local k = (tonumber(cfg.sparkSize) or 100) / 100
    frame.spark:SetTexture(t.path or ns.Media.circle)
    frame.spark:SetSize(t.w * k, t.h * k)
    local c = cfg.sparkColor or { 1, 0.867, 0.710, 1 }
    frame.spark:SetVertexColor(c[1], c[2], c[3], c[4] or 1)
end

-- Création de la barre
local TP_FLIP = { TOP = "BOTTOM", BOTTOM = "TOP", LEFT = "RIGHT", RIGHT = "LEFT" }
-- Texte : ancrage 9 points sur la barre + alignement (bord du texte pose sur l'ancre ; haut / bas : le texte est a
-- l'exterieur de la barre). Sans ancre enregistree, deduite de l'ancien alignement seul (au-dessus de la barre, a gauche
-- / au centre / a droite). Renvoie le point du texte et celui de la barre.
local function TextPoints(anchor, justify)
    justify = justify or "CENTER"
    if not anchor then
        anchor = (justify == "LEFT" and "TOPLEFT") or (justify == "RIGHT" and "TOPRIGHT") or "TOP"
    end
    local v = anchor:match("^TOP") or anchor:match("^BOTTOM") or ""
    local h = (justify == "CENTER") and "" or justify
    local p
    if v ~= "" then
        p = TP_FLIP[v] .. h
    else
        p = (h ~= "" and h) or (TP_FLIP[anchor:match("LEFT$") or anchor:match("RIGHT$") or ""] or "")
    end
    return (p ~= "" and p or "CENTER"), anchor
end

function CastBar.Create(parent)
    if frame then return end

    local cfg = Cfg()
    local w   = cfg.width    or DEFAULTS.width
    local h   = cfg.height   or DEFAULTS.height
    local pt  = cfg.point         or DEFAULTS.point
    local rpt = cfg.relativePoint or DEFAULTS.relativePoint
    local x   = cfg.x        or DEFAULTS.x
    local y   = cfg.y        or DEFAULTS.y
    local bc  = ResolveBarColor(cfg)

    -- Frame racine
    frame = CreateFrame("Frame", "AishCoreCastBar", UIParent)
    frame:SetSize(w, h + 30)   -- marge haute pour le texte nom
    frame:SetFrameStrata("HIGH")
    frame:SetMovable(true)
    frame:EnableMouse(true)
    frame:RegisterForDrag("LeftButton")
    frame:SetClampedToScreen(true)
    if ns.Nudge then ns.Nudge.Attach(frame, nil, "castBars") end   -- fleches = deplacement au pixel
    frame:SetScript("OnDragStart", function(self)
        if not dragUnlocked then return end
        self:StartMoving()
    end)
    frame:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if not ns.DB         then ns.DB = {} end
        if not ns.DB.castBar then ns.DB.castBar = {} end
        -- Sauvegarde point/relativePoint reels (le drag peut changer l'ancrage d'origine)
        local point, _, relativePoint, ox, oy = self:GetPoint(1)
        ns.DB.castBar.point         = point
        ns.DB.castBar.relativePoint = relativePoint
        ns.DB.castBar.x = ox
        ns.DB.castBar.y = oy
        -- dragUnlocked reste true jusqu'au bouton "Terminer" (replacement multiple)
    end)
    frame:SetPoint(pt, UIParent, rpt, x, y)
    frame:Hide()

    -- Fond (sublevel 1)
    local bgTex = frame:CreateTexture(nil, "BACKGROUND", nil, 1)
    bgTex:SetSize(w, h)
    bgTex:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)
    bgTex:SetColorTexture(DARK, DARK, DARK, 1)
    frame.bgTex = bgTex

    -- Bordure (sublevel 0)
    local border = frame:CreateTexture(nil, "BACKGROUND", nil, 0)
    border:SetPoint("TOPLEFT",     bgTex, "TOPLEFT",     -1,  1)
    border:SetPoint("BOTTOMRIGHT", bgTex, "BOTTOMRIGHT",  1, -1)
    border:SetColorTexture(DARK, DARK, DARK, 1)
    frame.border = border

    -- StatusBar de remplissage
    local sb = CreateFrame("StatusBar", nil, frame)
    sb:SetSize(w, h)
    sb:SetPoint("TOPLEFT", bgTex)
    sb:SetStatusBarTexture(BarTex())
    sb:SetMinMaxValues(0, 1)
    sb:SetValue(0)
    sb:SetStatusBarColor(bc[1], bc[2], bc[3], bc[4] or 1)
    sb:SetReverseFill(cfg.fillDir == "RTL")
    frame.bar = sb

    -- Spark
    -- L'etincelle vit dans un cadre au-dessus de la barre : une texture posee directement sur le cadre racine est dessinee
    -- derriere ses cadres enfants, donc derriere le remplissage (StatusBar), quelle que soit sa couche.
    local sparkFrame = CreateFrame("Frame", nil, frame)
    sparkFrame:SetAllPoints(frame)
    sparkFrame:SetFrameLevel(sb:GetFrameLevel() + 5)
    frame.sparkFrame = sparkFrame
    local spark = sparkFrame:CreateTexture(nil, "OVERLAY")
    spark:SetSize(14, 12)
    spark:SetTexture("Interface\\CastingBar\\UI-CastingBar-Spark")
    spark:SetBlendMode("ADD")
    spark:SetVertexColor(1, 0.867, 0.710, 1)
    spark:SetPoint("CENTER", bgTex, "LEFT", 0, 0)
    spark:Hide()
    frame.spark = spark
    ApplySpark()

    -- Icone du sort (dans le cadre de l'etincelle, au-dessus du remplissage quand elle est au milieu)
    local icon = sparkFrame:CreateTexture(nil, "ARTWORK")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:Hide()
    frame.icon = icon
    local iconBorder = CreateFrame("Frame", nil, sparkFrame, "BackdropTemplate")
    iconBorder:SetFrameLevel(sparkFrame:GetFrameLevel() + 1)
    iconBorder:Hide()
    frame.iconBorder = iconBorder
    LayoutIcon()

    -- Pool de ticks (sorts canalisés / étapes empower)
    frame.tickLines = {}

    -- Texte nom du sort (Bebas Neue, au-dessus de la barre)
    local nSize    = cfg.nameSize    or DEFAULTS.nameSize
    local nOffX    = cfg.nameOffX    or DEFAULTS.nameOffX
    local nOffY    = cfg.nameOffY    or DEFAULTS.nameOffY
    local nJustify = cfg.nameJustify or DEFAULTS.nameJustify
    local nSelf, nRel = TextPoints(cfg.nameAnchor, nJustify)
    local nameTxt = frame:CreateFontString(nil, "OVERLAY")
    frame.nameTxtSlug = ns.CreateSlugRing(frame, nameTxt)
    ns.ApplyTextOutlineStyle(nameTxt, frame.nameTxtSlug, DEFAULT_FONT, nSize, cfg.nameOutlineStyle, true)
    nameTxt:SetJustifyH(nJustify)
    nameTxt:SetTextColor(0.792, 0.639, 0.392, 1)
    nameTxt:SetWidth(0)
    nameTxt:SetPoint(nSelf, bgTex, nRel, nOffX, nOffY)
    nameTxt:SetText("")
    frame.nameTxt = nameTxt

    -- Texte timer (Montserrat, au-dessus de la barre)
    local tSize    = cfg.timerSize    or DEFAULTS.timerSize
    local tOffX    = cfg.timerOffX    or DEFAULTS.timerOffX
    local tOffY    = cfg.timerOffY    or DEFAULTS.timerOffY
    local tJustify = cfg.timerJustify or DEFAULTS.timerJustify
    local tSelf, tRel = TextPoints(cfg.timerAnchor, tJustify)
    local timerTxt = frame:CreateFontString(nil, "OVERLAY")
    frame.timerTxtSlug = ns.CreateSlugRing(frame, timerTxt)
    ns.ApplyTextOutlineStyle(timerTxt, frame.timerTxtSlug, ns.Media.font, tSize, cfg.timerOutlineStyle, true)
    timerTxt:SetJustifyH(tJustify)
    timerTxt:SetTextColor(0.847, 0.627, 0.380, 1)
    timerTxt:SetWidth(0)
    timerTxt:SetPoint(tSelf, bgTex, tRel, tOffX, tOffY)
    timerTxt:SetText("")
    frame.timerTxt = timerTxt

    -- OnUpdate pour le progrès fluide
    frame:SetScript("OnUpdate", UpdateProgress)

    -- Événements
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("UNIT_SPELLCAST_START")
    ev:RegisterEvent("UNIT_SPELLCAST_CHANNEL_START")
    ev:RegisterEvent("UNIT_SPELLCAST_EMPOWER_START")
    ev:RegisterEvent("UNIT_SPELLCAST_STOP")
    ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    ev:RegisterEvent("UNIT_SPELLCAST_FAILED")
    ev:RegisterEvent("UNIT_SPELLCAST_INTERRUPTED")
    ev:RegisterEvent("UNIT_SPELLCAST_CHANNEL_STOP")
    ev:RegisterEvent("UNIT_SPELLCAST_EMPOWER_STOP")
    -- Recul : cast retarde par les coups recus (DELAYED), canal raccourci (CHANNEL_UPDATE)
    ev:RegisterEvent("UNIT_SPELLCAST_DELAYED")
    ev:RegisterEvent("UNIT_SPELLCAST_CHANNEL_UPDATE")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:SetScript("OnEvent", function(self, event, unit, castGUID, spellID)
        if unit and unit ~= "player" then return end
        if event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_INTERRUPTED" or event == "UNIT_SPELLCAST_FAILED" then
            CastBar.CraftEvent(event, spellID)
        end

        -- TryStart : tente cast normal, canal, puis fallback C_Spell.
        -- Retourne true si un cast a pu être lancé.
        local function TryStart(g, sid)
            -- Essai 1 : cast normal
            local n, nt, ic, s, e, _, _, _, si = UnitCastingInfo("player")
            if n then pendingGUID = nil; StartCast(CastLabel(n, nt), s, e, si or sid, ic, g); return true end
            -- Essai 2 : canal
            n, nt, ic, s, e, _, _, si = UnitChannelInfo("player")
            if n then pendingGUID = nil; StartChannel(CastLabel(n, nt), s, e, si or sid, ic, g); return true end
            -- Essai 3 : fallback spellID de l'event
            if sid and sid ~= 0 then
                local info = C_Spell and C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(sid)
                local fname = info and info.name
                local ficon = info and info.iconID
                -- Si le nom n'est pas en cache client mais que le sort est dans notre table
                -- CHANNEL_TICKS, on utilise GetSpellInfo (ancienne API) ou "..." en dernier recours
                if not fname and CHANNEL_TICKS[sid] then
                    fname = (GetSpellInfo and GetSpellInfo(sid)) or "..."
                end
                if fname then
                    pendingGUID = nil
                    local now = GetTime()
                    StartChannel(fname, now * 1000, (now + 5) * 1000, sid, ficon, g)
                    return true
                end
            end
            return false
        end

        -- Polling court : réessaie toutes les 50ms jusqu'à 300ms (6 tentatives).
        -- pendingGUID empêche StopCast de cacher la barre tant que le poll tourne.
        local function PollStart(g, sid, attempt)
            attempt = attempt or 0
            -- Abandonner si notre GUID n'est plus le poll actif (écrasé par un nouveau
            -- CHANNEL_START ou annulé par StopCast)
            if pendingGUID ~= g then return end
            -- Abandonner si un cast différent a déjà démarré
            if state.castGUID and state.castGUID ~= g then
                pendingGUID = nil; return
            end
            if TryStart(g, sid) then return end
            if attempt < 6 then
                C_Timer.After(0.05, function()
                    PollStart(g, sid, attempt + 1)
                end)
            else
                -- Abandon : libérer le verrou pour ne pas bloquer
                pendingGUID = nil
            end
        end

        if event == "UNIT_SPELLCAST_CHANNEL_START" then
            local name, txt, icon, startMS, endMS, _, _, sid = UnitChannelInfo("player")
            if name then
                StartChannel(CastLabel(name, txt), startMS, endMS, sid, icon, castGUID)
            else
                local g, si = castGUID, spellID
                pendingGUID = g
                C_Timer.After(0, function() PollStart(g, si) end)
            end

        elseif event == "UNIT_SPELLCAST_START" then
            local name, txt, icon, startMS, endMS, _, _, _, sid = UnitCastingInfo("player")
            if name then
                StartCast(CastLabel(name, txt), startMS, endMS, sid, icon, castGUID)
            else
                local g, si = castGUID, spellID
                pendingGUID = g
                C_Timer.After(0, function() PollStart(g, si) end)
            end

        elseif event == "UNIT_SPELLCAST_EMPOWER_START" then
            local name, _, icon, startMS, endMS, _, _, sid = UnitChannelInfo("player")
            if name then
                StartCast(name, startMS, endMS, sid, icon, castGUID)
                if UnitEmpoweredStagePercentages then
                    local stages = UnitEmpoweredStagePercentages("player")
                    if stages then ShowTicksByPercent(stages) end
                end
            else
                local g, si = castGUID, spellID
                pendingGUID = g
                C_Timer.After(0, function() PollStart(g, si) end)
            end

        elseif event == "UNIT_SPELLCAST_DELAYED" or event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
            -- Recul : nouveaux debut / fin du sort en cours, relus aupres du jeu (la barre ne les lisait qu'au depart)
            if state.active then
                local _, _, _, startMS, endMS
                if state.channeling then
                    _, _, _, startMS, endMS = UnitChannelInfo("player")
                else
                    _, _, _, startMS, endMS = UnitCastingInfo("player")
                end
                if type(startMS) == "number" and type(endMS) == "number"
                   and not (issecretvalue and (issecretvalue(startMS) or issecretvalue(endMS))) then
                    state.startTime = startMS / 1000
                    state.endTime   = endMS / 1000
                    UpdateProgress()
                end
            end

        elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
            FinishCast(castGUID)

        elseif event == "UNIT_SPELLCAST_INTERRUPTED" then
            InterruptCast()

        elseif event == "UNIT_SPELLCAST_STOP"
            or event == "UNIT_SPELLCAST_FAILED" then
            StopCast(castGUID)

        elseif event == "UNIT_SPELLCAST_CHANNEL_STOP"
            or event == "UNIT_SPELLCAST_EMPOWER_STOP" then
            -- delay 0.1s : absorbe le gap entre CHANNEL_STOP et CHANNEL_START lors d'un spam
            StopCast(castGUID, 0.1)

        elseif event == "PLAYER_ENTERING_WORLD" then
            StopCast(nil, 0)
        end
    end)
end

function CastBar.SetDragUnlocked(val)
    dragUnlocked = val and true or false
end

-- ApplySettings : remet à jour dimensions/position/couleurs
-- Barre d'incantation Blizzard du joueur (Retail : PlayerCastingBarFrame ; Forever : CastingBarFrame).
-- Coupee comme oUF : UnregisterAllEvents, l'unite "player" reste en place. Surtout pas SetUnit(nil) : EllesmereUI
-- (RearmBlizzCastBars) reenregistre ses events a la main, et sans unite Blizzard appelle UnitChannelInfo(nil) a
-- chaque chargement (erreur Lua). UnregisterAllEvents lui signale au contraire qu'un autre addon a pris la barre.
-- On ne la rend que si c'est nous qui l'avons coupee, pour ne pas reactiver celle qu'un autre addon a masquee.
local blizzHidden = false
local function BlizzCastBar() return _G.PlayerCastingBarFrame or _G.CastingBarFrame end
local BLIZZ_CAST_EVENTS = {
    "UNIT_SPELLCAST_START", "UNIT_SPELLCAST_CHANNEL_START", "UNIT_SPELLCAST_EMPOWER_START",
    "UNIT_SPELLCAST_STOP", "UNIT_SPELLCAST_CHANNEL_STOP", "UNIT_SPELLCAST_EMPOWER_STOP",
    "UNIT_SPELLCAST_DELAYED", "UNIT_SPELLCAST_CHANNEL_UPDATE", "UNIT_SPELLCAST_EMPOWER_UPDATE",
    "UNIT_SPELLCAST_FAILED", "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_INTERRUPTIBLE", "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
}
local function SilenceBlizzBar(f)
    f:UnregisterAllEvents()
end
-- Rendue comme oUF : events reposes directement (SetUnit("player") ne ferait rien, l'unite n'a pas change)
local function RearmBlizzBar(f)
    local unit = f.unit or "player"
    for _, e in ipairs(BLIZZ_CAST_EVENTS) do pcall(f.RegisterUnitEvent, f, e, unit) end
    pcall(f.RegisterEvent, f, "PLAYER_ENTERING_WORLD")
end
function CastBar.UpdateBlizzardBar()
    local f = BlizzCastBar()
    if not f then return end
    local cfg = Cfg()
    local hide = cfg.enabled ~= false and cfg.hideBlizzard ~= false
    if hide and not f._aishHideHook then
        -- Filet : si Blizzard lui rend une unite (vehicule...), elle se recache ; mode Edition laisse libre
        f._aishHideHook = true
        f:HookScript("OnShow", function(self)
            if not blizzHidden then return end
            local em = _G.EditModeManagerFrame
            if em and em.IsEditModeActive and em:IsEditModeActive() then return end
            self:Hide()
        end)
    end
    if hide and not blizzHidden then
        SilenceBlizzBar(f)
        f:Hide()
        blizzHidden = true
    elseif not hide and blizzHidden then
        RearmBlizzBar(f)
        blizzHidden = false
    end
end

function CastBar.ApplySettings()
    pcall(CastBar.UpdateBlizzardBar)
    if not frame then return end
    ApplySpark()

    local cfg = Cfg()
    local w   = cfg.width    or DEFAULTS.width
    local h   = cfg.height   or DEFAULTS.height
    local pt  = cfg.point         or DEFAULTS.point
    local rpt = cfg.relativePoint or DEFAULTS.relativePoint
    local x   = cfg.x        or DEFAULTS.x
    local y   = cfg.y        or DEFAULTS.y

    frame:SetSize(w, h + 30)

    frame.bgTex:SetSize(w, h)
    frame.bgTex:ClearAllPoints()
    frame.bgTex:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 0, 0)

    frame.bar:SetSize(w, h)
    frame.bar:ClearAllPoints()
    frame.bar:SetPoint("TOPLEFT", frame.bgTex)
    frame.bar:SetStatusBarTexture(BarTex())
    frame.bar:SetReverseFill(cfg.fillDir == "RTL")
    ApplyBarColor(state.spellId, state.name, state.spellIcon)

    LayoutIcon()
    UpdateIcon()

    -- Textes : l'ancre de la boîte de texte suit le justify pour que
    -- LEFT/CENTER/RIGHT soit visuellement cohérent par rapport à la barre.
    local nSize    = cfg.nameSize    or DEFAULTS.nameSize
    local nOffX    = cfg.nameOffX    or DEFAULTS.nameOffX
    local nOffY    = cfg.nameOffY    or DEFAULTS.nameOffY
    local nJustify = cfg.nameJustify or DEFAULTS.nameJustify
    local nSelf, nRel = TextPoints(cfg.nameAnchor, nJustify)
    ns.ApplyTextOutlineStyle(frame.nameTxt, frame.nameTxtSlug, cfg.font or DEFAULT_FONT, nSize, cfg.nameOutlineStyle, true)
    frame.nameTxt:SetJustifyH(nJustify)
    frame.nameTxt:SetWidth(0)
    frame.nameTxt:ClearAllPoints()
    frame.nameTxt:SetPoint(nSelf, frame.bgTex, nRel, nOffX, nOffY)

    local tSize    = cfg.timerSize    or DEFAULTS.timerSize
    local tOffX    = cfg.timerOffX    or DEFAULTS.timerOffX
    local tOffY    = cfg.timerOffY    or DEFAULTS.timerOffY
    local tJustify = cfg.timerJustify or DEFAULTS.timerJustify
    local tSelf, tRel = TextPoints(cfg.timerAnchor, tJustify)
    ns.ApplyTextOutlineStyle(frame.timerTxt, frame.timerTxtSlug, cfg.timerFont or ns.Media.font, tSize, cfg.timerOutlineStyle, true)
    frame.timerTxt:SetJustifyH(tJustify)
    frame.timerTxt:SetWidth(0)
    frame.timerTxt:ClearAllPoints()
    frame.timerTxt:SetPoint(tSelf, frame.bgTex, tRel, tOffX, tOffY)

    -- Position
    frame:ClearAllPoints()
    frame:SetPoint(pt, UIParent, rpt, x, y)

    -- Rafraîchir le preview si actif, sauf module desactive (ne pas forcer Show)
    -- state.preview n'est pas remis a false : re-cocher "Activer" doit la refaire apparaitre
    if state.preview then
        if cfg.enabled == false then
            SnapAnim(false)
        else
            if not frame:IsShown() then SnapAnim(true) end
            -- Forcer le texte pour que les changements d'ancre/justify soient visibles
            frame.nameTxt:SetText(state.name or L["CASTBAR_PREVIEW_SPELL_NAME"])
            frame.timerTxt:SetText(FormatTime(math.max(0, state.endTime - GetTime())))
        end
    end
    -- Couleur du texte : reglages appliques en direct (cast en cours ou apercu)
    ApplyTextColor(state.spellId)
end

-- Preview : affiche la barre avec des données fictives (GUI ouvert)
function CastBar.SetPreview(on)
    if not frame then return end
    if on and ns.GetCfg("castBar").enabled == false then return end -- jamais de preview si desactive
    state.preview = on
    if on then
        state.active     = true
        state.channeling = false
        state.startTime  = GetTime() - 0.9   -- simule 30% écoulé
        state.endTime    = GetTime() + 2.1   -- total 3s
        state.name       = L["CASTBAR_PREVIEW_SPELL_NAME"]
        state.spellId    = 133               -- Fireball : utile pour colorBySchool
        state.spellIcon  = 0
        ApplyTextColor(133)
        ApplyBarColor(133, L["CASTBAR_PREVIEW_SPELL_NAME"], 0)
        UpdateIcon()
        frame.nameTxt:SetText(L["CASTBAR_PREVIEW_SPELL_NAME"])
        frame.timerTxt:SetText("2.1")
        frame.bar:SetValue(0.3)
        frame.spark:Show()
        ShowAnimated()
    else
        -- ne cacher que si aucun vrai cast en cours
        state.spellId   = nil
        state.spellIcon = nil
        if not (UnitCastingInfo("player") or UnitChannelInfo("player")) then
            state.active = false
            frame.bar:SetValue(0)
            frame.spark:Hide()
            frame.nameTxt:SetText("")
            frame.timerTxt:SetText("")
            HideAnimated()
        end
    end
end

-- Fonctions de craft du jeu : nombre d'objets demandes (cf. CastBar.QueueCraft). Retail : le 1er argument est le sort
-- de la recette ; Forever : DoTradeSkill(index, nombre).
do
    local T = C_TradeSkillUI
    for _, fn in ipairs({ "CraftRecipe", "CraftEnchant", "CraftSalvage" }) do
        if T and type(T[fn]) == "function" then
            hooksecurefunc(T, fn, function(spellID, num) CastBar.QueueCraft(spellID, num) end)
        end
    end
    if T and type(T.StopRecast) == "function" then
        hooksecurefunc(T, "StopRecast", function() CastBar.QueueCraft(nil, 0) end)
    end
    if type(DoTradeSkill) == "function" then
        hooksecurefunc("DoTradeSkill", function(_, num) CastBar.QueueCraft(nil, num) end)
    end
end
