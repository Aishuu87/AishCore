-- AishUIAura/Core/Init.lua
-- Orchestrateur : DB, état global, helpers de spé, scan dispatch, slash commands
-- Les modules CDM hooks / whitelist / animation / events sont dans Core/*.lua
local addonName, _addon = ...; _addon.Auras = _addon.Auras or {}; local ns = _addon.Auras

-- Upvalues (règle perf #15 : mise en cache locale des globales)
local wipe, pcall, type, math = wipe, pcall, type, math
local tonumber, tostring, string = tonumber, tostring, string

-- État global
ns._inCombat  = false
ns.auraData   = {}
ns.renderFrames = {}

-- Registre des flags de session ns._* (écrits/lus par les fichiers listés) :
--   _inCombat, _whitelistBuilt, _playerScanPending, _cdmRescanPending [Core/Scan]
--   _equipmentPreview, _equipment3DPreview, _aishPreviewOn, _aishPanelPoint [toggles preview UI]
--   _selectedFx3dSpell, _selectedFx3dLayerIdx, _selectedFx3dTab [Menu Effects, session uniquement]
--   _modelFlat [cache modèles 3D], _rebuildCurrentMenu [hook rebuild SettingsPanel]
-- Tout nouveau flag ns._* doit être ajouté ici avec son owner (à terme, migrer vers ns.state).

-- Effects 3D : flag composite `effectsEnabled` (DB) AND NOT `_effectsSuspended` (runtime).
-- Modèles GPU-intensive (jusqu'à 24 rendus 3D/frame en raid) : option auto-disable, mise à
-- jour par RefreshEffectsSuspension sur PLAYER_ENTERING_WORLD / ZONE_CHANGED.
ns._effectsSuspended = false

function ns.EffectsActive()
    -- Module "Effets 3D Auras" masqué de l'UI (voir CATEGORIES dans SettingsPanel.lua) :
    -- on force la désactivation tout en gardant le code intact pour une réactivation future.
    if true then return false end
    if not ns.db or not ns.db.effectsEnabled then return false end
    return not ns._effectsSuspended
end

function ns.RefreshEffectsSuspension()
    local db = ns.db; if not db then return end
    local shouldSuspend = false
    if db.effects3DAutoDisableInRaid then
        -- IsInInstance retourne le type : "raid", "party", "pvp", "arena", "scenario", "none"
        local ok, _, instType = pcall(IsInInstance)
        if ok and instType == "raid" then shouldSuspend = true end
    end
    if ns._effectsSuspended ~= shouldSuspend then
        ns._effectsSuspended = shouldSuspend
        -- Force un rebuild léger pour que les FX3D se cachent/réapparaissent
        if ns.RebuildDisplay then pcall(ns.RebuildDisplay) end
    end
end

-- ns.Try(tag, fn, ...) : wrapper pcall silencieux, remplacement direct de pcall(function() ... end).
function ns.Try(tag, fn, ...)
    local ok, err = pcall(fn, ...)
    return ok, err
end

-- Helpers de spécialisation. Clé = "CLASSE_SPE" uniquement (pas de nom/royaume) : la liste vit dans
-- le profil, partagé entre personnages, donc une liste "Auras à tracker" configurée sur un personnage
-- doit être retrouvée par tout autre personnage de la même classe/spé utilisant ce profil. Ancien format (nom-realm
-- inclus) migré une fois vers ce format par MigrateSpecKeys (cf. ns.InitDB).
-- Chemin chaud (scans, tickers) : ni closure ni concatenation par appel. Cle memorisee par specID / classe.
local _specKeyCache = {}

local function ResolveSpecID()
    -- Globals d'abord : ils portent la spe deduite des branches de talents sur un client sans
    -- vraies specialisations (cf. Core.lua). Dans l'autre ordre, la cle de spe restait nulle
    -- et les listes d'auras par spec ne se chargeaient jamais.
    local gS = _addon.GetSpecialization or (C_SpecializationInfo and C_SpecializationInfo.GetSpecialization)
    local gI = _addon.GetSpecializationInfo or (C_SpecializationInfo and C_SpecializationInfo.GetSpecializationInfo)
    if not gS or not gI then return nil end
    return gI(gS())
end

function ns.GetSpecKey()
    -- Forever : pas de vraies specialisations, la liste "Auras a tracker" est par CLASSE (cle "CLASSE_ALL"),
    -- disponible des le niveau 1 -- sans attendre qu'une branche de talents soit choisie.
    if _addon.IsForever then
        local _, classFile = UnitClass("player")
        if not classFile then return nil end
        local key = _specKeyCache[classFile]
        if not key then key = classFile .. "_ALL"; _specKeyCache[classFile] = key end
        return key
    end
    local ok, specID = pcall(ResolveSpecID)
    if not ok or not specID then return nil end
    local key = _specKeyCache[specID]
    if key == nil then
        local m = ns.SPEC_MAP and ns.SPEC_MAP[specID]
        key = m and (m.class .. "_" .. m.spec) or false
        _specKeyCache[specID] = key
    end
    return key or nil
end

-- Mode admin ("Auras à tracker") : adminOverrides[spellID] = { source="debuff"|"buff"|"totem"
-- (reclassification manuelle, prioritaire sur l'auto-découverte), deleted=true (masque le sort, cf.
-- Tactics.lua) }. Stockage GLOBAL (pas par spec) car un spellID désigne le même sort partout, et
-- COMPTE (pas par profil) comme le classement des auras découvertes (cf. Core/Profiles.lua).
-- Objectif final : brouillon à exporter (ns.ExportAdminOverrides) puis intégrer en dur -- un addon
-- ne peut pas réécrire ses .lua, donc ce SavedVariables reste une étape intermédiaire.
function ns.GetAdminOverrides(create)
    local raw = AishUIAuraDB; if not raw then return nil end
    if create and type(raw.adminOverrides) ~= "table" then raw.adminOverrides = {} end
    return raw.adminOverrides
end

-- Forever : un override "source" vaut pour tous les rangs du sort (homonymes, Data/SpellHomonyms.lua). Sans
-- ca, seul le rang classe en mode admin etait corrige : Immolation rang 3 (1094), rebascule en "buff" par
-- le CDM, perdait sa grille cible. Table construite une fois ; un rang garde son propre override s'il en a un.
local _foreverExpanded
local function ForeverOverrides()
    local base = ns.SpellClassificationOverridesForever
    if not base then return nil end
    if _foreverExpanded then return _foreverExpanded end
    local t, hom = {}, _addon.SpellHomonyms or {}
    for id, o in pairs(base) do
        if o.source then
            for _, rank in ipairs(hom[id] or {}) do
                if not base[rank] and not t[rank] then t[rank] = { source = o.source } end
            end
        end
    end
    for id, o in pairs(base) do t[id] = o end
    _foreverExpanded = t
    return t
end

function ns.ApplyAdminOverrides(spells)
    if not spells then return end
    -- Baseline codée en dur (SpellClassificationOverrides.lua) pour tous, puis override
    -- personnel du joueur (ns.GetAdminOverrides, /aishadmin) par-dessus qui garde le dernier mot.
    -- Table propre a Forever appliquee apres la commune (cf. SpellClassificationOverrides.lua).
    -- Sans table construite a chaque appel (chemin chaud, cf. GetSpecSpells)
    for pass = 1, 2 do
        local hardcoded = (pass == 1) and ns.SpellClassificationOverrides
                          or (_addon.IsForever and ForeverOverrides())
        if hardcoded then
            for spellID, o in pairs(hardcoded) do
                local info = spells[spellID]
                if info then
                    if o.source then info.source = o.source end
                    if o.deleted then info._adminDeleted = true end
                end
            end
        end
    end
    local ov = ns.GetAdminOverrides()
    if not ov then return end
    for spellID, o in pairs(ov) do
        local info = spells[spellID]
        if info then
            -- Debuff sur soi (ns.SelfDebuffSpells) : reste cote joueur, un ancien classement "debuff" l'enverrait sur la cible
            if o.source and not (ns.SelfDebuffSpells and ns.SelfDebuffSpells[spellID]) then info.source = o.source end
            -- o.deleted est toujours un booléen explicite ici (jamais nil, cf. SetAdminDeletedOverride) :
            -- même décoché (false), ce choix doit prévaloir sur une suppression codée en dur ci-dessus.
            if o.deleted ~= nil then info._adminDeleted = o.deleted or nil end
        end
    end
end

function ns.SetAdminSourceOverride(spellID, source)
    local ov = ns.GetAdminOverrides(true); if not ov then return end
    local o = ov[spellID]
    if not o then o = {}; ov[spellID] = o end
    o.source = source
end

function ns.SetAdminDeletedOverride(spellID, deleted)
    local ov = ns.GetAdminOverrides(true); if not ov then return end
    local o = ov[spellID]
    if not o then o = {}; ov[spellID] = o end
    -- Booléen explicite (jamais nil) : distingue "jamais touché" (clé absente) de "explicitement
    -- décoché" (false), pour qu'annuler une suppression hardcodée (SpellClassificationOverrides) tienne.
    o.deleted = deleted and true or false
end

-- info.name est un CACHE, pose une seule fois a la decouverte (CDMHooks.lua::AutoDiscoverSpell) dans la
-- langue du client de ce moment-la, et plus jamais rafraichi : une DB peuplee sous client francais
-- affichait donc des libelles francais sur un client anglais, definitivement, et sur tous les persos du
-- compte (les cles de spe sont CLASSE_SPE depuis MigrateSpecKeys). On resynchronise sur GetSpellName().
-- On conserve le nom stocke quand le client ne connait pas (encore) le sort : GetSpellName renvoie nil
-- tant que le cache client n'est pas chaud, et un libelle perime vaut mieux qu'un trou.
-- ATTENTION : info.name n'est pas qu'un libelle. Whitelist.lua s'en sert pour la cle de fusion des
-- homonymes (info.name + separateur + HomonymFamily), et ns.ApplyPreset pour apparier ses regles par nom.
-- ns.Presets est vide a ce jour, mais tout preset ajoute plus tard devra lister ses alias par langue.
local _LiveSpellName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
function ns.RefreshSpellNames(spells)
    if not spells then return 0 end
    local changed = 0
    for spellID, info in pairs(spells) do
        if type(info) == "table" then
            local ok, live = pcall(_LiveSpellName, spellID)
            if ok and type(live) == "string" and live ~= "" and live ~= info.name then
                info.name = live
                changed = changed + 1
            end
        end
    end
    return changed
end

-- Une seule resynchro par cle de spe et par passage : GetSpecSpells est un chemin chaud (appele a chaque
-- scan), balayer 40 a 100 sorts a chaque appel serait du gaspillage. ns.InvalidateSpellNameCache() remet
-- le compteur a zero sur PLAYER_ENTERING_WORLD / changement de spe, moments ou le cache de sorts du
-- client est chaud -- c'est ce qui rattrape un premier passage trop precoce ou GetSpellName renvoyait nil.
local _namesSyncedForKey = {}
function ns.InvalidateSpellNameCache()
    wipe(_namesSyncedForKey)
end

-- Forever : fusionne les anciennes listes par spe ("CLASSE_SPE") dans la liste de classe ("CLASSE_ALL"), une
-- seule fois par classe et par profil. Un sort deja present dans la liste de classe n'est jamais ecrase.
local function MergeSpecListsIntoClass(key)
    local db = ns.db
    if not (db and db.discoveredSpells) then return end
    local class = key:match("^(.-)_ALL$")
    if not class then return end
    db._classListsMerged = db._classListsMerged or {}
    if db._classListsMerged[class] then return end
    db._classListsMerged[class] = true
    local target = db.discoveredSpells[key] or {}
    db.discoveredSpells[key] = target
    local names = {}
    for k in pairs(db.discoveredSpells) do
        if k ~= key and type(k) == "string" and k:find("^" .. class .. "_") then names[#names + 1] = k end
    end
    table.sort(names)
    for _, k in ipairs(names) do
        for sid, info in pairs(db.discoveredSpells[k]) do
            if target[sid] == nil and type(info) == "table" then target[sid] = ns.DeepCopy(info) end
        end
    end
end

-- Forever : cases CDM de groupe (aura jamais posee sous l'ID de la case) -> sorts membres dont le buff
-- represente la case. Lu aussi par Scan.lua (repli de la case de groupe).
ns.CDM_GROUP_MEMBERS = {
    [1324056] = { 13165, 13163, 5118, 13159, 20043, 13161, 34074, 61846 },  -- Aspects (Faucon, Singe, Guepard, Meute, Nature, Bete, Vipere, Faucon-dragon)
}

-- Sort connu du joueur, tous rangs confondus (repli par nom : le rang appris peut avoir un autre ID)
local function KnowsSpell(id)
    if IsPlayerSpell and IsPlayerSpell(id) then return true end
    if IsSpellKnown and IsSpellKnown(id) then return true end
    local n = _LiveSpellName(id)
    if not n then return false end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, n)
        return ok and info ~= nil
    end
    return GetSpellInfo and GetSpellInfo(n) ~= nil or false
end

-- Forever : une entree propre par membre connu d'une case de groupe (sans attendre la case), pour suivre
-- chaque Aspect separement (le CDM ne connait que la case). Destinations a false, comme une decouverte.
local function AddGroupMemberEntries(spells)
    for _, members in pairs(ns.CDM_GROUP_MEMBERS) do
        for _, id in ipairs(members) do
            if spells[id] == nil and KnowsSpell(id) then
                local n = _LiveSpellName(id)
                if n then
                    local d = ns.NewSpellEntry()
                    d.name = n
                    ns.ApplyAutoColor(d, AishUIAuraDB and AishUIAuraDB.activeProfile, id)
                    d.priority = id
                    d.source = "buff"
                    d.destinations = { iconlist=false, circlebars=false, icons=false, freebars=false, totems=false }
                    spells[id] = d
                end
            end
        end
    end
end

-- Forever : totems reconnus par nom (talent sans case CDM). L'ID ne sert qu'a lire le nom localise ; l'entree
-- prend l'ID du sort appris. Ligne masquee (_unlearned) tant que le talent n'est pas pris.
ns.TOTEM_SPELLS_BY_NAME = {
    1293241, -- Invocation de faucon (talent Chasseur)
}

local function KnownIDByName(name)
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, name)
        return ok and info and info.spellID or nil
    end
    local id = GetSpellInfo and select(7, GetSpellInfo(name))
    return id
end

local function AddNamedTotemEntries(spells)
    local changed = false
    for _, ref in ipairs(ns.TOTEM_SPELLS_BY_NAME) do
        local n = _LiveSpellName(ref)
        if n then
            local id = KnownIDByName(n)
            if id and spells[id] == nil then
                local d = ns.NewSpellEntry()
                d.name = n
                ns.ApplyAutoColor(d, AishUIAuraDB and AishUIAuraDB.activeProfile, id)
                d.priority = id
                d.destinations = { iconlist=false, circlebars=false, icons=false, freebars=false, totems=false }
                spells[id] = d
                changed = true
            end
            for _, info in pairs(spells) do
                if type(info) == "table" and info.name == n then
                    if info.source ~= "totem" then info.source = "totem"; changed = true end
                    local un = (id == nil) or nil
                    if info._unlearned ~= un then info._unlearned = un; changed = true end
                end
            end
        end
    end
    return changed
end

-- Talent pris / retire en cours de session
if _addon.IsForever then
    local f = CreateFrame("Frame")
    f:RegisterEvent("SPELLS_CHANGED")
    f:SetScript("OnEvent", function()
        local key = ns.db and ns.GetSpecKey and ns.GetSpecKey()
        local spells = key and ns.db.discoveredSpells and ns.db.discoveredSpells[key]
        if spells and AddNamedTotemEntries(spells) and ns.BuildWhitelist then pcall(ns.BuildWhitelist) end
    end)
end

function ns.GetSpecSpells()
    local key = ns.GetSpecKey()
    if not key or not ns.db then return nil end
    if not ns.db.discoveredSpells then ns.db.discoveredSpells = {} end
    if _addon.IsForever then MergeSpecListsIntoClass(key) end
    if ns.PullDiscoveryKey then ns.PullDiscoveryKey(key) end   -- sorts du registre compte, spe par spe
    if not ns.db.discoveredSpells[key] then ns.db.discoveredSpells[key] = {} end
    local spells = ns.db.discoveredSpells[key]
    ns.ApplyAdminOverrides(spells)
    if not _namesSyncedForKey[key] then
        _namesSyncedForKey[key] = true
        ns.RefreshSpellNames(spells)
        if _addon.IsForever then AddGroupMemberEntries(spells); AddNamedTotemEntries(spells) end
        -- Entrées ajoutées hors ns.NewSpellEntry (import, copie) : repose ns.SPELL_MT
        for _, info in pairs(spells) do
            if type(info) == "table" and getmetatable(info) ~= ns.SPELL_MT then setmetatable(info, ns.SPELL_MT) end
        end
    end
    return spells, key
end

-- /aishsourcelist : liste les sorts classés source="debuff" (cf. CDMHooks.lua::InitCDMHooks) pour
-- la spec courante, pour repérer les auto-buffs mal classifiés (ex: Rapidité de la nature/378081).
SLASH_AISHSOURCELIST1 = "/aishsourcelist"
SlashCmdList["AISHSOURCELIST"] = function()
    local P = "|cff00ffff[AishCore]|r "
    local spells, key = ns.GetSpecSpells()
    if not spells then
        print(P .. "GetSpecSpells() indisponible.")
        return
    end
    print(P .. string.format("Spec courante : %s", tostring(key)))
    local n = 0
    for spellID, info in pairs(spells) do
        if info.source == "debuff" then
            n = n + 1
            local name = (GetSpellName and GetSpellName(spellID)) or info.name or "?"
            print(P .. string.format("  %d (%s)", spellID, tostring(name)))
        end
    end
    print(P .. string.format("Total : %d sort(s) classe(s) \"debuff\".", n))
end

-- Init DB
-- Migration v3.9 : renommage des clés internes des 4 renders (debuffs/buffs/cooldowns/procs →
-- noms sémantiques), exécutée une seule fois au chargement si les vieilles clés existent encore.
local _RENDER_KEY_MAP = { debuffs="iconlist", buffs="freebars", cooldowns="circlebars", procs="icons" }
local _ENABLED_KEY_MAP = {
    debuffsEnabled="iconlistEnabled", buffsEnabled="freebarsEnabled",
    cooldownsEnabled="circlebarsEnabled", procsEnabled="iconsEnabled",
}

local function MigrateRenderKeys(raw)
    -- 1. Clés de premier niveau (sections de config render)
    for old, new in pairs(_RENDER_KEY_MAP) do
        if raw[old] ~= nil and raw[new] == nil then
            raw[new] = raw[old]
        end
        raw[old] = nil
    end
    -- 1b. Flags enabled correspondants
    for old, new in pairs(_ENABLED_KEY_MAP) do
        if raw[old] ~= nil and raw[new] == nil then
            raw[new] = raw[old]
        end
        raw[old] = nil
    end
    -- 2. Clés destinations dans chaque sort découvert
    if raw.discoveredSpells then
        for _, specSpells in pairs(raw.discoveredSpells) do
            for _, info in pairs(specSpells) do
                local dest = rawget(info, "destinations") -- rawget : cf. ns.SPELL_MT
                if dest then
                    for old, new in pairs(_RENDER_KEY_MAP) do
                        if dest[old] ~= nil then
                            if dest[new] == nil then dest[new] = dest[old] end
                            dest[old] = nil
                        end
                    end
                end
            end
        end
    end
end

-- Migration : InitCDMHooks (CDMHooks.lua) étiquette tout sort découvert via un viewer
-- Essentiel/Utilitaire comme source="debuff", ce qui est faux pour les sorts qui s'octroient
-- un buff à eux-mêmes (Blizzard ne distingue pas les deux au niveau du viewer). Corrige une
-- bonne fois les sorts concernés (378081, 2825, 61295) déjà découverts sur tous les personnages ;
-- le hook auto-correcteur dans CDMHooks.lua::SetAuraInstanceInfo évite que ça se reproduise.
local _MISCLASSIFIED_SELF_BUFFS = { [378081] = true, [2825] = true, [61295] = true }
local function MigrateMisclassifiedSelfBuffSource(raw)
    if not raw or not raw.discoveredSpells then return end
    for _, specSpells in pairs(raw.discoveredSpells) do
        for spellID, info in pairs(specSpells) do
            if _MISCLASSIFIED_SELF_BUFFS[spellID] and info.source == "debuff" then
                info.source = "buff"
            end
        end
    end
end

-- Migration : Totems.lua::OnTotemSlotChanged reclassifie un sort en source="totem" à la pose
-- (PLAYER_TOTEM_UPDATE) mais ne nettoyait jusqu'ici jamais ses destinations existantes : plusieurs
-- vrais totems restaient traqués sur iconlist/circlebars/freebars/icons depuis avant leur
-- reclassification, invisibles/impossibles à décocher dans l'UI mais actifs -- chaque pose faisait
-- apparaître des barres fantômes en plus de la barre totem attendue. Fix en place côté Totems.lua
-- pour le futur ; ceci nettoie une bonne fois les entrées déjà corrompues sur tous les personnages/spés.
local function MigrateOrphanedTotemDestinations(raw)
    if not raw or not raw.discoveredSpells then return end
    for _, specSpells in pairs(raw.discoveredSpells) do
        for _, info in pairs(specSpells) do
            if info.source == "totem" and info.destinations then
                info.destinations.iconlist = false
                info.destinations.circlebars = false
                info.destinations.freebars = false
                info.destinations.icons = false
            end
        end
    end
end

-- Migration : ns.GetSpecKey() incluait auparavant nom-royaume ("Perso-Royaume_CLASSE_SPE"),
-- fragmentant par personnage une DB déjà partagée tout le compte. Nouveau format : "CLASSE_SPE"
-- seul. Fusionne additivement (n'écrase jamais une entrée déjà présente) le contenu de chaque
-- ancienne clé vers sa nouvelle clé, puis supprime les anciennes clés (mesuré : ~52% de
-- discoveredSpells sur une DB réelle, fusion sans perte). Exposée sur ns (pas locale, idempotente)
-- pour être réutilisée par Prof:Import (Profiles.lua) ; ns.InitDB pose son propre flag one-shot.
function ns.MigrateSpecKeys(raw)
    if not raw or not raw.discoveredSpells then return end

    local validKeys = {}
    for _, m in pairs(ns.SPEC_MAP) do
        validKeys[m.class .. "_" .. m.spec] = true
    end

    -- Copie des clés avant mutation : la boucle peut créer de nouvelles clés cibles dans
    -- raw.discoveredSpells, ce qu'un pairs() en cours d'itération ne garantit pas de gérer.
    local existingKeys = {}
    for key in pairs(raw.discoveredSpells) do existingKeys[#existingKeys + 1] = key end

    for _, key in ipairs(existingKeys) do
        if not validKeys[key] then
            for suffix in pairs(validKeys) do
                if key:sub(-(#suffix + 1)) == ("_" .. suffix) then
                    local specSpells = raw.discoveredSpells[key]
                    if not raw.discoveredSpells[suffix] then raw.discoveredSpells[suffix] = {} end
                    local target = raw.discoveredSpells[suffix]
                    for sid, info in pairs(specSpells) do
                        if target[sid] == nil then target[sid] = info end
                    end
                    -- Fusion terminee (additive, aucune perte) : la clé
                    -- source ne sert plus jamais à rien -- supprimée.
                    raw.discoveredSpells[key] = nil
                    break
                end
            end
        end
    end
end

-- Checkup mémoire : nettoyage one-shot distinct de _specKeyMigratedV1 (déjà consommé), nécessaire
-- pour se redéclencher sur les comptes déjà migrés. Nettoie aussi profiles[*].discoveredSpells :
-- ce champ n'est jamais lu depuis un profil (Prof:InitDB/SetActive et Prof:Export utilisent tous
-- la référence partagée db.discoveredSpells) mais reste sérialisé en double sur disque -- 100% mort.
local function CleanupDeadDBBloat(raw)
    if not raw then return end
    pcall(ns.MigrateSpecKeys, raw)
    if raw.profiles then
        for _, prof in pairs(raw.profiles) do
            if type(prof) == "table" then prof.discoveredSpells = nil end
        end
    end
end

-- Bulk glow par défaut : bascule le glow de toutes les spés déjà enregistrées dans le profil
-- "Default" (db.defaultGlowBySpec, cf. GetDefaultGlowCfg dans Tactics.lua) sur idx=6 ("Assist White")
-- /alpha=0.6, sans toucher couleur/échelle/proc. Met aussi à jour les clés "seed" defaultGlowIdx/Alpha
-- pour couvrir les spés jamais ouvertes. One-shot (raw._defaultGlowBulkSetV1), profil "Default" only.
local function BulkSetDefaultGlow(raw)
    if not raw or not raw.profiles then return end
    local profile = raw.profiles["Default"]
    if type(profile) ~= "table" then return end
    profile.defaultGlowIdx = 6
    profile.defaultGlowAlpha = 0.6
    if type(profile.defaultGlowBySpec) == "table" then
        for _, cfg in pairs(profile.defaultGlowBySpec) do
            if type(cfg) == "table" then
                cfg.idx = 6
                cfg.alpha = 0.6
            end
        end
    end
end

-- Bulk animation proc par défaut (complément de BulkSetDefaultGlow) : le glow en boucle et
-- l'animation proc (defaultProcGlowIdx/cfg.procIdx) sont deux réglages séparés, ce dernier
-- restait à 1 ("Aucun") pour toute spé non personnalisée. Bascule sur idx=75 ("Proc: White Short"
-- dans ns.GLOW_DEFS). Même portée que BulkSetDefaultGlow (profil "Default", flag one-shot distinct).
local function BulkSetDefaultProcGlow(raw)
    if not raw or not raw.profiles then return end
    local profile = raw.profiles["Default"]
    if type(profile) ~= "table" then return end
    profile.defaultProcGlowIdx = 75
    if type(profile.defaultGlowBySpec) == "table" then
        for _, cfg in pairs(profile.defaultGlowBySpec) do
            if type(cfg) == "table" then
                cfg.procIdx = 75
            end
        end
    end
end

-- Racine d'AishUIAuraDB : on ne garde que les données de compte, tout le reste vit dans profiles[*].
local _ROOT_KEEP = { profiles = true, activeProfile = true, discovery = true, adminOverrides = true,
                     discoveredSpells = true }
-- Anciens noms de renders restés dans les profils (MigrateRenderKeys ne passait que sur la racine)
local _LEGACY_PROFILE_KEYS = {
    "flow", "flowEnabled", "instinct", "instinctEnabled", "sense", "senseEnabled",
    "wargear", "wargearEnabled", "wargearSlots",
}
local function PurgeRootSettings(raw)
    for k in pairs(raw) do
        if not _ROOT_KEEP[k] and not (type(k) == "string" and k:sub(1, 1) == "_") then
            raw[k] = nil
        end
    end
    if type(raw.profiles) ~= "table" then return end
    for _, prof in pairs(raw.profiles) do
        if type(prof) == "table" then
            MigrateRenderKeys(prof)
            for _, k in ipairs(_LEGACY_PROFILE_KEYS) do prof[k] = nil end
        end
    end
end

function ns.InitDB()
    -- Le profil Auras actif suit le profil AishCore (cf. Core/Profiles.lua) : ce handler ADDON_LOADED
    -- passe AVANT celui d'AishCore.lua (ordre du .toc), on resout donc le profil AishCore ici.
    if not _addon._activeProfileName and _addon.Profiles and _addon.Profiles.InitDB then
        pcall(_addon.Profiles.InitDB)
    end
    if not AishUIAuraDB then AishUIAuraDB = {} end
    local raw = AishUIAuraDB
    -- Migration des anciennes clés avant tout MergeDefaults
    MigrateRenderKeys(raw)
    if not raw._specKeyMigratedV1 then
        ns.MigrateSpecKeys(raw)
        raw._specKeyMigratedV1 = true
    end
    -- Nouveau flag distinct de _specKeyMigratedV1 (déjà consommé) : nécessaire pour redéclencher
    -- le nettoyage une fois sur les comptes déjà migrés. cf. CleanupDeadDBBloat.
    if not raw._dbCleanupV1 then
        CleanupDeadDBBloat(raw)
        raw._dbCleanupV1 = true
    end
    if not raw._defaultGlowBulkSetV1 then
        BulkSetDefaultGlow(raw)
        raw._defaultGlowBulkSetV1 = true
    end
    if not raw._defaultProcGlowBulkSetV1 then
        BulkSetDefaultProcGlow(raw)
        raw._defaultProcGlowBulkSetV1 = true
    end
    if not raw._misclassifiedSelfBuffSourceV1 then
        MigrateMisclassifiedSelfBuffSource(raw)
        raw._misclassifiedSelfBuffSourceV1 = true
    end
    if not raw._orphanedTotemDestinationsV1 then
        MigrateOrphanedTotemDestinations(raw)
        raw._orphanedTotemDestinationsV1 = true
    end
    local db = ns.Profiles and ns.Profiles:InitDB() or ns.MergeDefaults(raw, ns.Defaults)
    -- Réglages à la racine : reliquat d'avant les profils, plus jamais lus (ns.db = profil actif).
    -- Après Profiles:InitDB, dont les migrations lisent encore raw.discoveredSpells.
    if db ~= raw and not raw._rootPurgeV1 then
        PurgeRootSettings(raw)
        raw._rootPurgeV1 = true
    end
    db.addonVersion = ns.ADDON_VERSION
    if not db.discoveredSpells then db.discoveredSpells = {} end
    -- Les champs absents (destinations, glow, glowIdx...) sont fournis par ns.SPELL_MT (cf. Defaults.lua).
    for _, specSpells in pairs(db.discoveredSpells) do
        for _, info in pairs(specSpells) do
            -- Migration _glowCustom (feature glow par défaut) : verrouille (true) tout sort qui avait
            -- déjà un glow actif pour ne jamais écraser un réglage utilisateur ; sinon suit le défaut.
            -- rawget : jamais retiré par la compaction, absent = sort antérieur à la feature.
            if rawget(info, "_glowCustom") == nil then info._glowCustom = (info.glow == true) end
        end
    end
    ns.db = db
end


-- Scan / dispatch de rebuild
function ns.ScanAuras()
    if not ns._whitelistBuilt then ns.BuildWhitelist() end
    if ns.Scan then ns.Try("Scan:Run", ns.Scan.Run, ns.Scan) end
    -- Scan.Run ne réveille l'animDriver que si de vraies auras sont actives ; le mode aperçu
    -- (fausses barres via ns._previewBars) n'en a aucune donc ne le réveille jamais de lui-même.
    -- Sans cet appel explicite, le spark de la fausse barre resterait créé mais jamais ancré.
    if ns._previewBars and ns.WakeAnimDriver then ns.WakeAnimDriver() end
end

function ns.InitAllRenders()
    if not ns.db or not ns.db.enabled then return end
    -- Chaque render:Init() recrée ses conteneurs, avec des appels protégés en combat (ex:
    -- SetPropagateMouseClicks -- confirmé en jeu : ADDON_ACTION_BLOCKED en plein pull après reload).
    -- On diffère tout le cycle au prochain PLAYER_REGEN_ENABLED (cf. Events.lua) plutôt que
    -- de laisser chaque render planter un à un.
    if InCombatLockdown and InCombatLockdown() then
        ns._pendingRenderInit = true
        return
    end
    if ns.db.useNativeCDM then
        for _, rf in pairs(ns.renderFrames) do
            if rf and rf.container then
                if rf.rows then for _, r in ipairs(rf.rows) do r:Hide() end end
                rf.container:Hide()
            end
        end
        return
    end
    for _, render in pairs(ns.RenderRegistry) do
        if render.Init then pcall(function() render:Init() end) end
    end
end

function ns.RebuildDisplay() ns.InitAllRenders(); ns.ScanAuras() end

-- Colorisation de barre avec dégradé (SetGradient sur StatusBarTexture). Helpers top-level pour
-- ApplyBarColor (appelé à chaque scan/Update render) : évite 2 closures pcall par appel.
local function _SetBarGradient(tex, r, g, b, gr, gg, gb)
    if tex.SetGradient then
        tex:SetGradient("HORIZONTAL", CreateColor(r, g, b, 1), CreateColor(gr, gg, gb, 1))
    end
end

local function _ResetBarGradient(tex)
    if tex.SetGradient then
        tex:SetGradient("HORIZONTAL", CreateColor(1, 1, 1, 1), CreateColor(1, 1, 1, 1))
    end
end

function ns.ApplyBarColor(bar, renderKey, aura)
    if not bar then return end
    local cfg = ns.db and ns.db[renderKey]
    local r, g, b = ns.barColor[1], ns.barColor[2], ns.barColor[3]

    -- Priorité 1 : couleur/gradient par sort (render Buffs uniquement, menu "Couleur par sort").
    -- Storage : ns.db.buffs.spellGradients[spellID] = {r1,g1,b1,r2,g2,b2,gradEnabled}.
    -- gradEnabled=true → gradient (r1,g1,b1)→(r2,g2,b2), sinon couleur fixe (r1,g1,b1).
    -- Flag _spellGradientActive pour qu'ApplyUrgencyColor n'écrase pas le SetGradient à chaque tick.
    if renderKey == "freebars" and aura and aura.spellID
       and cfg and cfg.spellGradients and cfg.spellGradients[aura.spellID] then
        local sg = cfg.spellGradients[aura.spellID]
        local r1, g1, b1 = sg[1] or 1, sg[2] or 1, sg[3] or 1
        if sg[7] == true then
            -- Gradient : flag actif, ApplyUrgencyColor doit skip pour cette barre
            local r2, g2, b2 = sg[4] or r1*0.3, sg[5] or g1*0.3, sg[6] or b1*0.3
            bar:SetStatusBarColor(1, 1, 1, 1)
            local tex = bar:GetStatusBarTexture()
            if tex then pcall(_SetBarGradient, tex, r1, g1, b1, r2, g2, b2) end
            bar._spellGradientActive = true
        else
            -- Couleur fixe : la curve d'urgence peut teinter normalement a partir de cette couleur,
            -- donc pas de flag bypass. ApplyUrgencyColor recevra la bonne base via cR/cG/cB
            -- (cf. Animation.lua AnimateRender).
            local tex = bar:GetStatusBarTexture()
            if tex then pcall(_ResetBarGradient, tex) end
            bar:SetStatusBarColor(r1, g1, b1)
            bar._spellGradientActive = false
        end
        return
    end

    -- Pas d'override par sort : reset le flag
    bar._spellGradientActive = false

    -- PRIORITE 2 : couleur du render override la couleur globale
    if cfg and cfg.barColorR ~= nil then r, g, b = cfg.barColorR, cfg.barColorG or g, cfg.barColorB or b end
    -- PRIORITE 3 : couleur du sort override celle du render (sauf si le render a une couleur explicite)
    if not (cfg and cfg.barColorR ~= nil) and ns.db and ns.db.useSpellColors and aura and aura.spellColor then
        r, g, b = aura.spellColor[1], aura.spellColor[2], aura.spellColor[3]
    end
    -- Mode dégradé render (override "global" pour ce render)
    if cfg and cfg.gradientEnabled then
        local gr = cfg.gradientR2 or r*0.3
        local gg = cfg.gradientG2 or g*0.3
        local gb = cfg.gradientB2 or b*0.3
        bar:SetStatusBarColor(1, 1, 1, 1)
        local tex = bar:GetStatusBarTexture()
        if tex then pcall(_SetBarGradient, tex, r, g, b, gr, gg, gb) end
    else
        -- Reset du dégradé s'il était actif
        local tex = bar:GetStatusBarTexture()
        if tex then pcall(_ResetBarGradient, tex) end
        bar:SetStatusBarColor(r, g, b)
    end
end

-- Commandes slash
SLASH_AISHUIAURA1 = "/aa"
SLASH_AISHUIAURA2 = "/aishaura"
SlashCmdList["AISHUIAURA"] = function(msg)
    if _addon.SettingsPanel then
        _addon.SettingsPanel:Toggle()
    end
end

-- Rappel reload : message chat après modification de modèles 3D. Blizzard ne libère jamais un
-- .m2 chargé (PlayerModel:SetModel) avant un /reload complet -- la RAM monte progressivement.
-- Pas de StaticPopup : ce système partage des slots avec les popups Blizzard natifs
-- (QUIT_GAME_DIALOG, CAMP, LOGOUT) et hérite parfois leur callback protégé → ADDON_ACTION_FORBIDDEN.
-- D'où un simple message chat persistant.
function ns.ShowReloadPrompt()
    if not ns._fx3dDirty then return end
    -- On affiche une seule fois par session pour ne pas spammer.
    if ns._reloadHintShown then return end
    ns._reloadHintShown = true

    -- Couleur or de la charte AishUI
    local g = (ns.THEME and ns.THEME.gold) or { 0.78, 0.62, 0.30 }
    local goldHex = string.format("%02x%02x%02x",
        math.floor(g[1] * 255), math.floor(g[2] * 255), math.floor(g[3] * 255))

    print(string.format(
        "|cff%s[AishUI]|r Modèles 3D modifiés. Un |cffffff00/reload|r est recommandé pour libérer la mémoire des anciens modèles.",
        goldHex))
end
