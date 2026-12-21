-- Core.lua : Namespace partagé entre tous les fichiers de l'addon
local addonName, ns = ...

-- Table principale de l'addon
ns.addonName    = addonName
ns.addonVersion = C_AddOns.GetAddOnMetadata(addonName, "Version") or "?"

-- Client : un seul code pour Retail et Forever (cf. docs/PLAN_MULTI_CLIENT.md). Forever = build
-- 1.60.x, numero d'interface 16001. Preferer la detection d'une API quand elle existe ; ce
-- drapeau ne sert que quand rien d'autre ne tranche.
ns.CLIENT    = (select(4, GetBuildInfo()) < 20000) and "forever" or "retail"
ns.IsForever = ns.CLIENT == "forever"

-- Interface manette active. Dans ce mode, le FrameControlsManager de Blizzard memorise chaque fenetre
-- ouverte / fermee : si c'est AishCore qui l'ouvre (ShowUIPanel, CloseAllWindows, UIParent:Hide...),
-- son etat devient tainted et SetPreferredGamepadInteractTarget est bloque au clic suivant dans le monde.
function ns.IsGamepadUI()
  local IU = _G.InputUtil
  return (IU and IU.IsGamepadUIEnabled and IU.IsGamepadUIEnabled()) and true or false
end

-- Disponibilite des modules selon le client. Cle = id de categorie du GUI ou nom de module
-- (initiale en minuscule : "Skyriding" -> "skyriding"). Absent de la table = disponible partout.
-- Un module indisponible ne s'enregistre pas (ns.Modules.X reste nil) et disparait du GUI
-- (page Modules, sidebar, recherche, arbre de profils, categories d'Auras).
local MODULE_RULES = {
  skyriding    = function() return not ns.IsForever end,
  rotationHelper = function() return not ns.IsForever end,   -- Bouton de rotation : inutile sur Forever
  -- Fiche personnage : desactivee le temps d'etre refaite (ne marchait pas bien). Repasser a true pour la rouvrir.
  characterArmory = function() return false end,
  -- Herbes et minerais sur la minimap : desactive, ne fonctionne plus (balayage ni icones d'infobulle). true pour le rouvrir.
  minimapNodes = function() return false end,
  cdmLayout    = function() return C_CooldownViewer ~= nil end,
  cdmEssential = function() return C_CooldownViewer ~= nil end,
  cdmUtility   = function() return C_CooldownViewer ~= nil end,
  cdmAppearance = function() return C_CooldownViewer ~= nil end,   -- page commune Essentiels / Utilitaires
  campfire     = function() return ns.IsForever end,   -- feux de camp : Forever seulement
  animCampfire = function() return ns.IsForever end,   -- animations 3D du Camping HUD
}
local _moduleAvail = {}
function ns.IsModuleAvailable(id)
  if type(id) ~= "string" or id == "" then return true end
  local key = id:sub(1, 1):lower() .. id:sub(2)
  local v = _moduleAvail[key]
  if v == nil then
    local rule = MODULE_RULES[key]
    v = (not rule) or (rule() == true)
    _moduleAvail[key] = v
  end
  return v
end

--- Ids des modules indisponibles sur ce client (tries). Ecrits dans AishaddonDB._modulesUnavailable :
-- l'installeur et le packager AishUI s'en servent pour masquer ces elements de l'arbre de profil.
function ns.UnavailableModuleIds()
  local out = {}
  for key in pairs(MODULE_RULES) do
    if not ns.IsModuleAvailable(key) then out[#out + 1] = key end
  end
  table.sort(out)
  return out
end

--- Retire d'une liste les entrees dont le module est indisponible (en place).
-- Une entree est soit l'id lui-meme, soit une table portant l'id dans `field` (defaut "id").
function ns.PruneUnavailable(list, field)
  if type(list) ~= "table" then return list end
  field = field or "id"
  for i = #list, 1, -1 do
    local e = list[i]
    local id = type(e) == "table" and e[field] or e
    if not ns.IsModuleAvailable(id) then table.remove(list, i) end
  end
  return list
end

-- Frames ecoutant PLAYER_SPECIALIZATION_CHANGED : sur Forever l'evenement n'existe pas (la spe est
-- deduite des talents), on le rejoue donc nous-memes vers ces frames (cf. bloc Forever ci-dessous).
local specFrames = {}
function ns.TrackSpecFrame(f, first)
	if first then table.insert(specFrames, 1, f) else specFrames[#specFrames + 1] = f end
end
function ns.FireSpecChanged()
	for _, f in ipairs(specFrames) do
		local h = f:GetScript("OnEvent")
		if h then pcall(h, f, "PLAYER_SPECIALIZATION_CHANGED") end
	end
end

-- Specialisation, version AishCore : TOUT l'addon passe par ns.GetSpecialization / ns.GetSpecializationInfo /
-- ns.GetSpecializationRole, jamais par les globals du jeu. En Retail ce sont les fonctions natives.
-- FOREVER : le personnage n'a PAS de specialisation -- seulement trois arbres de talents. On reconstitue la notion
-- de spe a partir des points investis (l'arbre le plus fourni fait la spe), mais UNIQUEMENT pour AishCore : les
-- globals du jeu ne sont plus remplaces. Remplaces, le Cooldown Manager de Blizzard (qui les appelle pour choisir la
-- disposition de la spe) recevait une spe "retail" inventee et restait vide (barres sans icones, CDM qui ne
-- s'active pas sur le druide, build CDM du paladin jamais verifiable).
ns.GetSpecialization     = _G.GetSpecialization
ns.GetSpecializationInfo = _G.GetSpecializationInfo
ns.GetSpecializationRole = _G.GetSpecializationRole
if ns.IsForever then
	local CSI = C_SpecializationInfo

	-- Ordre des arbres de talents classiques -> specID retail correspondant (cf. ns.SPEC_MAP).
	-- L'ordre des onglets suit celui des specialisations retail pour toutes les classes.
	-- Exception : le druide n'a que trois arbres pour quatre specs retail, "Combat farouche"
	-- couvrant a la fois Farouche et Gardien. Choix retenu : on le rattache a GARDIEN (104),
	-- ce qui lui donne le role tank, l'arc de Fer-poil et le profil de couleurs "Gardien".
	-- Consequence a connaitre : les points de combo du felin sont rattaches a Farouche (103)
	-- cote retail, ils sont donc reactives explicitement pour ce client (cf. UI/SettingsPanel.lua).
	local TALENT_TAB_SPECS = {
		DEATHKNIGHT = { 250, 251, 252 },
		DRUID       = { 102, 104, 105 },
		HUNTER      = { 253, 254, 255 },
		MAGE        = { 62, 63, 64 },
		MONK        = { 268, 269, 270 },
		PALADIN     = { 65, 66, 70 },
		PRIEST      = { 256, 257, 258 },
		ROGUE       = { 259, 260, 261 },
		SHAMAN      = { 262, 263, 264 },
		WARLOCK     = { 265, 266, 267 },
		WARRIOR     = { 71, 72, 73 },
	}

	-- Roles, pour ns.GetSpecializationRole (detection healer/tank ailleurs dans l'addon).
	local SPEC_ROLES = {
		[65] = "HEALER", [256] = "HEALER", [257] = "HEALER", [264] = "HEALER",
		[105] = "HEALER", [270] = "HEALER",
		[66] = "TANK", [73] = "TANK", [250] = "TANK", [104] = "TANK", [268] = "TANK",
	}

	-- Branches de l'arbre de traits. Sur ce client il n'y a qu'un arbre de classe, sans sous-arbres :
	-- les trois branches (Combat elementaire / Amelioration / Restauration) sont exposees comme
	-- "groupes d'affichage", et CHAQUE NOEUD indique a quelle branche il appartient via son champ
	-- groupIDs. Cette liste contient aussi d'autres groupes (rangees, contraintes d'affichage) :
	-- on n'y retient que l'identifiant qui correspond a une branche connue.
	-- Une lecture geometrique (decoupage des colonnes aux plus grands ecarts) sert de dernier
	-- recours, pour le cas ou une classe n'exposerait pas ce rattachement.
	-- Cache du parcours lui-meme. Il a DEUX appelants : DominantTalentTab et
	-- ns.GetSpecializationInfo (qui y cherche le nom et l'icone de la branche). Cacher seulement
	-- le premier laissait le second relancer un scan complet -- ~100 appels C_Traits.GetNodeInfo,
	-- soit ~100 Ko -- a chaque resolution de spe, plusieurs fois par seconde.
	local TRAIT_SCAN_TTL = 60
	local _tbpPoints, _tbpGroups, _tbpAt = nil, nil, -1

	local ComputeTraitBranchPoints
	local function TraitBranchPoints()
		local now = GetTime and GetTime() or 0
		if _tbpAt >= 0 and (now - _tbpAt) < TRAIT_SCAN_TTL then
			return _tbpPoints, _tbpGroups
		end
		_tbpAt = now
		_tbpPoints, _tbpGroups = ComputeTraitBranchPoints()
		return _tbpPoints, _tbpGroups
	end

	function ComputeTraitBranchPoints()
		if not (C_ClassTalents and C_Traits and C_Traits.GetGroupDisplayInfoByTreeID) then return nil end
		local okC, cfgID = pcall(C_ClassTalents.GetActiveConfigID)
		if not okC or not cfgID then return nil end
		local okCfg, cfg = pcall(C_Traits.GetConfigInfo, cfgID)
		if not (okCfg and cfg and cfg.treeIDs and cfg.treeIDs[1]) then return nil end
		local treeID = cfg.treeIDs[1]

		local okG, groups = pcall(C_Traits.GetGroupDisplayInfoByTreeID, treeID)
		if not (okG and type(groups) == "table" and #groups >= 2) then return nil end
		-- orderIndex donne l'ordre d'affichage des branches, qui suit celui des specialisations.
		table.sort(groups, function(a, b) return (a.orderIndex or 0) < (b.orderIndex or 0) end)

		local branchOfGroupID = {}
		for i, g in ipairs(groups) do
			if g.groupID then branchOfGroupID[g.groupID] = i end
		end

		local okN, nodes = pcall(C_Traits.GetTreeNodes, treeID)
		if not (okN and type(nodes) == "table") then return nil end

		local points, matched = {}, false
		local bought, xset = {}, {}
		for _, nodeID in ipairs(nodes) do
			local okI, ni = pcall(C_Traits.GetNodeInfo, cfgID, nodeID)
			if okI and type(ni) == "table" then
				local ranks = tonumber(ni.ranksPurchased) or 0
				local x = tonumber(ni.posX)
				if x then
					xset[x] = true
					if ranks > 0 then bought[#bought + 1] = { x = x, ranks = ranks } end
				end
				if ranks > 0 and type(ni.groupIDs) == "table" then
					for _, gid in ipairs(ni.groupIDs) do
						local branch = branchOfGroupID[gid]
						if branch then
							points[branch] = (points[branch] or 0) + ranks
							matched = true
							break  -- un seul groupe de branche par noeud
						end
					end
				end
			end
		end
		if matched then return points, groups end

		-- Repli geometrique : les branches occupent des blocs de colonnes nettement separes, on
		-- coupe donc aux (#groups - 1) plus grands ecarts. Aucune borne en dur, le nombre de
		-- branches et leurs coordonnees variant d'une classe a l'autre.
		if #bought == 0 then return points, groups end
		local xs = {}
		for x in pairs(xset) do xs[#xs + 1] = x end
		if #xs < #groups then return points, groups end
		table.sort(xs)
		local gaps = {}
		for i = 2, #xs do gaps[#gaps + 1] = { at = i, gap = xs[i] - xs[i - 1] } end
		table.sort(gaps, function(a, b) return a.gap > b.gap end)
		local cuts = {}
		for i = 1, math.min(#groups - 1, #gaps) do cuts[#cuts + 1] = gaps[i].at end
		table.sort(cuts)
		local bounds = {}
		for _, at in ipairs(cuts) do bounds[#bounds + 1] = xs[at] end
		for _, n in ipairs(bought) do
			local branch = 1
			for i = 1, #bounds do
				if n.x >= bounds[i] then branch = i + 1 end
			end
			points[branch] = (points[branch] or 0) + n.ranks
		end
		return points, groups
	end

	-- Branche la plus investie. nil si l'API n'existe pas, ou si aucun point n'est place : mieux vaut
	-- "pas de spe" -- les modules retombent alors sur la couleur de classe -- qu'une spe arbitraire.
	-- Resultat mis en cache : le calcul parcourt tous les noeuds de l'arbre, alors que les appelants
	-- interrogent la spe a chaque rafraichissement d'interface.
	-- TTL long ET invalidation par evenement (cf. plus bas). Il etait a 2 secondes, ce qui
	-- relancait TraitBranchPoints 30 fois par minute : ce parcours appelle C_Traits.GetNodeInfo
	-- sur CHAQUE noeud de l'arbre, et chacun renvoie une table neuve et volumineuse. Une
	-- centaine de noeuds toutes les 2 s, en permanence -- c'est ce qui faisait grimper la
	-- memoire sur ce client, et sur lui seul (retail n'a pas ce bloc).
	-- Les talents ne changent pas tout seuls : le TTL n'est qu'un filet, l'invalidation
	-- evenementielle garde la reactivite immediate.
	local SPEC_CACHE_TTL = 60
	-- Plancher absolu entre deux parcours reels, invalidation comprise. Sans lui, un evenement
	-- bruyant suffit a relancer le scan a chaque appel : c'est exactement ce qui s'est produit
	-- avec SPELLS_CHANGED dans la liste ci-dessous, et la memoire grimpait de ~600 Ko/s.
	local SPEC_SCAN_MIN = 3
	local cachedTab, cachedAt, lastScanAt = nil, -1, -1
	local function DominantTalentTab()
		local now = GetTime and GetTime() or 0
		if cachedAt >= 0 and (now - cachedAt) < SPEC_CACHE_TTL then return cachedTab end
		-- Invalide mais trop tot : on rend la derniere valeur connue plutot que de rescanner.
		if lastScanAt >= 0 and (now - lastScanAt) < SPEC_SCAN_MIN then return cachedTab end
		lastScanAt = now
		cachedAt = now
		cachedTab = nil

		-- Clients a onglets de talents classiques.
		if type(GetNumTalentTabs) == "function" and type(GetTalentTabInfo) == "function" then
			local okN, numTabs = pcall(GetNumTalentTabs)
			if okN and numTabs then
				local bestTab, bestPoints, tied = nil, 0, false
				for i = 1, numTabs do
					local okT, _, _, pointsSpent = pcall(GetTalentTabInfo, i)
					local pts = okT and tonumber(pointsSpent) or 0
					if pts > bestPoints then bestTab, bestPoints, tied = i, pts, false
					elseif pts == bestPoints and pts > 0 then tied = true end
				end
				-- Egalite entre arbres : pas de spe (la spe par defaut des couleurs thematiques prend le relais)
				cachedTab = (not tied) and bestTab or nil
				return cachedTab
			end
		end

		-- Clients a arbre de traits unique (Forever).
		local points, groups = TraitBranchPoints()
		if points and groups then
			local bestBranch, bestPoints, tied = nil, 0, false
			for i = 1, #groups do
				local p = points[i] or 0
				if p > bestPoints then bestBranch, bestPoints, tied = i, p, false
				elseif p == bestPoints and p > 0 then tied = true end
			end
			-- Egalite entre branches (ou aucun point) : pas de spe. La spe par defaut choisie dans les
			-- couleurs thematiques prend alors le relais (cf. ns.GetSpecialization plus bas) -- le dernier
			-- point investi ne tranche plus.
			if tied then bestBranch = nil end
			cachedTab = bestBranch
		end
		return cachedTab
	end
	ns.GetDominantTalentTab = DominantTalentTab
	ns.GetTraitBranchPoints = TraitBranchPoints

	-- Invalidation immediate : sans cela, un point depense mettrait jusqu'a deux secondes a changer
	-- la spe affichee.
	function ns.InvalidateSpecCache()
		cachedAt = -1
		_tbpAt   = -1
	end

	-- Les seuls moments ou la branche dominante peut changer. Sans cela, un TTL long
	-- retarderait l'affichage apres un changement de talents.
	local _specInvEvt = CreateFrame("Frame")
	-- SPELLS_CHANGED est VOLONTAIREMENT absent : il se declenche a chaque changement de forme,
	-- de buff ou de sort appris, donc en continu -- il vidait le cache en permanence.
	for _, e in ipairs({
		"TRAIT_CONFIG_UPDATED", "TRAIT_CONFIG_CREATED", "CONFIG_COMMIT_FAILED",
		"ACTIVE_COMBAT_CONFIG_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED",
		"PLAYER_TALENT_UPDATE", "PLAYER_ENTERING_WORLD",
	}) do
		pcall(_specInvEvt.RegisterEvent, _specInvEvt, e)
	end
	-- Invalide les DEUX caches (dont celui du scan des traits) puis, apres un court delai, rejoue
	-- PLAYER_SPECIALIZATION_CHANGED si la branche dominante a change : sans cela le 1er point de
	-- talent ne colorait rien avant un /reload.
	local lastNotifiedTab, notifyPending = nil, false
	_specInvEvt:SetScript("OnEvent", function(_, event)
		cachedAt, _tbpAt, lastScanAt = -1, -1, -1
		if event == "PLAYER_ENTERING_WORLD" then
			lastNotifiedTab = DominantTalentTab()
			return
		end
		if notifyPending then return end
		notifyPending = true
		C_Timer.After(0.5, function()
			notifyPending = false
			cachedAt, _tbpAt, lastScanAt = -1, -1, -1
			local tab = DominantTalentTab()
			if tab ~= lastNotifiedTab then
				lastNotifiedTab = tab
				ns.FireSpecChanged()
			end
		end)
	end)

	local function TabSpecID(index)
		if not index then return nil end
		local _, classFile = UnitClass("player")
		local list = classFile and TALENT_TAB_SPECS[classFile]
		return list and list[index] or nil
	end
	ns.GetTalentTabSpecID = TabSpecID

	-- Spe par defaut du joueur (cliquee droit dans les couleurs thematiques) -> index d'arbre, ou nil.
	local function DefaultTalentTab()
		local _, classFile = UnitClass("player")
		local list = classFile and TALENT_TAB_SPECS[classFile]
		local col = ns.DB and ns.DB.colors
		local want = col and col.defaultSpec and classFile and col.defaultSpec[classFile:lower()]
		if not (list and want) then return nil end
		for i, specID in ipairs(list) do
			if specID == want then return i end
		end
		return nil
	end

	-- Ce client EXPOSE ns.GetSpecialization et ns.GetSpecializationInfo, mais elles ne decrivent aucune
	-- specialisation reelle : l'ID renvoye (1489) n'appartient a aucune specialisation connue.
	-- Tester leur simple existence ne suffit donc pas.
	-- Critere retenu : l'ID designe-t-il une specialisation que l'addon sait interpreter, c'est-a-dire
	-- presente dans SPEC_MAP ? Surtout PAS "existe-t-il une deuxieme specialisation" : sur ce client
	-- ces index numerotent les BUILDS de talents, dont un seul est actif a la fois -- creer un second
	-- build suffirait a faire croire a de vraies specialisations et desactiverait la detection.
	-- Les fonctions natives restent utilisees des qu'elles sont valides : comportement retail
	-- strictement inchange.
	local rawGetSpecialization     = ns.GetSpecialization
	local rawGetSpecializationInfo = ns.GetSpecializationInfo
	local rawGetSpecializationRole = ns.GetSpecializationRole

	local nativeOK, nativeAt = nil, -1
	local function NativeSpecsAreReal()
		local now = GetTime and GetTime() or 0
		if nativeOK ~= nil and (now - nativeAt) < 5 then return nativeOK end
		nativeAt = now

		-- SPEC_MAP vit dans le sous-namespace Auras et se charge apres ce fichier. Tant qu'elle
		-- manque, on ne tranche pas et on privilegie l'API native : c'est le bon choix sur retail, et
		-- sur ce client la fenetre se referme bien avant le premier appel reel (PLAYER_LOGIN).
		local map = ns.Auras and ns.Auras.SPEC_MAP
		if not map then
			nativeOK = true
			return nativeOK
		end

		nativeOK = false
		if type(rawGetSpecialization) == "function" and type(rawGetSpecializationInfo) == "function" then
			local okIdx, idx = pcall(rawGetSpecialization)
			if okIdx and idx then
				local okId, id = pcall(rawGetSpecializationInfo, idx)
				nativeOK = okId and type(id) == "number" and map[id] ~= nil
			end
		end
		return nativeOK
	end
	ns.NativeSpecsAreReal = NativeSpecsAreReal

	-- Vrai quand la "spe" courante ne vient QUE de la spe par defaut des couleurs thematiques (aucune branche
	-- dominante). Elle sert a colorer, pas a decrire le joueur : les detections de role (tank / soigneur) doivent
	-- l'ignorer, sinon choisir Protection comme spe par defaut ferait traiter un perso sans spe comme un vrai tank.
	function ns.IsSpecDefaulted()
		if NativeSpecsAreReal() then return false end
		return DominantTalentTab() == nil and DefaultTalentTab() ~= nil
	end

	ns.GetSpecialization = function(...)
		if NativeSpecsAreReal() then
			if type(rawGetSpecialization) == "function" then return rawGetSpecialization(...) end
			if CSI and CSI.GetSpecialization then return CSI.GetSpecialization(...) end
		end
		return DominantTalentTab() or DefaultTalentTab()
	end

	ns.GetSpecializationInfo = function(index, ...)
		if NativeSpecsAreReal() then return rawGetSpecializationInfo(index, ...) end
		local specID = TabSpecID(index)
		if not specID then return nil end
		-- Meme ordre de retours que l'API retail : id, nom, description, icone, role.
		local name, icon
		if type(GetTalentTabInfo) == "function" then
			local okT, n, ic = pcall(GetTalentTabInfo, index)
			if okT then name, icon = n, ic end
		else
			local _, groups = TraitBranchPoints()
			local g = groups and groups[index]
			if g then name, icon = g.displayName, g.icon end
		end
		local role = (ns.IsSpecDefaulted() and index == DefaultTalentTab()) and "DAMAGER" or SPEC_ROLES[specID] or "DAMAGER"
		return specID, name, nil, icon, role
	end

	ns.GetSpecializationRole = function(index, ...)
		if NativeSpecsAreReal() and type(rawGetSpecializationRole) == "function" then
			return rawGetSpecializationRole(index, ...)
		end
		local specID = TabSpecID(index)
		if ns.IsSpecDefaulted() and index == DefaultTalentTab() then return specID and "DAMAGER" or nil end
		return specID and (SPEC_ROLES[specID] or "DAMAGER") or nil
	end
end

-- Nombre de specialisations a lister dans les reglages. Sur Forever, GetNumSpecializations compte les builds
-- de talents (1 le plus souvent) : on compte les branches de l'arbre (cf. TALENT_TAB_SPECS).
function ns.GetNumSpecs()
	if ns.IsForever and ns.GetTalentTabSpecID and not (ns.NativeSpecsAreReal and ns.NativeSpecsAreReal()) then
		local n = 0
		while ns.GetTalentTabSpecID(n + 1) do n = n + 1 end
		if n > 0 then return n end
	end
	return GetNumSpecializations and GetNumSpecializations() or 0
end

-- /aishspec : ce que l'addon deduit de tes arbres de talents, et ce que les API repondent.
SLASH_AISHSPEC1 = "/aishspec"
SlashCmdList["AISHSPEC"] = function()
	local P = "|cff00ffff[AishCore spe]|r "
	local _, classFile = UnitClass("player")
	print(P .. "classe=" .. tostring(classFile))
	print(P .. "GetNumTalentTabs=" .. type(GetNumTalentTabs)
		.. "  GetTalentTabInfo=" .. type(GetTalentTabInfo)
		.. "  C_SpecializationInfo=" .. type(C_SpecializationInfo))
	if type(GetNumTalentTabs) == "function" and type(GetTalentTabInfo) == "function" then
		local okN, n = pcall(GetNumTalentTabs)
		print(P .. "nombre d'arbres=" .. tostring(okN and n))
		for i = 1, (okN and n or 0) do
			local okT, name, icon, pts = pcall(GetTalentTabInfo, i)
			print(P .. string.format("  arbre %d : ok=%s nom=%s points=%s icone=%s",
				i, tostring(okT), tostring(name), tostring(pts), tostring(icon)))
		end
	end
	print(P .. "specialisations natives exploitables=" .. tostring(ns.NativeSpecsAreReal and ns.NativeSpecsAreReal())
		.. "  (faux => spe deduite des branches de talents)")
	if ns.GetTraitBranchPoints then
		local pts, groups = ns.GetTraitBranchPoints()
		if pts and groups then
			for i, g in ipairs(groups) do
				print(P .. string.format("  branche %d : %s = %d point(s)", i, tostring(g.displayName), pts[i] or 0))
			end
		end
	end
	local idx = ns.GetSpecialization and ns.GetSpecialization()
	local sid = idx and ns.GetSpecializationInfo and ns.GetSpecializationInfo(idx)
	print(P .. "arbre dominant=" .. tostring(idx) .. "  specID deduit=" .. tostring(sid))
	print(P .. "cle de spe=" .. tostring(ns.Auras and ns.Auras.GetSpecKey and ns.Auras.GetSpecKey()))
	local CLR = ns.Modules and ns.Modules.Colors
	local c = CLR and CLR.Get and CLR.Get("powercircle")
	print(P .. "couleur powercircle=" .. (c and string.format("%.2f/%.2f/%.2f", c[1] or 0, c[2] or 0, c[3] or 0) or "nil"))
end

-- Identite d'un sort, independamment de son rang : nom + icone. Deux rangs la partagent, deux
-- sorts homonymes sans rapport presque jamais. nil si le nom est illisible.
function ns.SpellIdentityKey(id)
  if not id then return nil end
  local name, icon
  if C_Spell then
    if C_Spell.GetSpellName then
      local ok, n = pcall(C_Spell.GetSpellName, id)
      if ok then name = n end
    end
    if C_Spell.GetSpellTexture then
      local ok, t = pcall(C_Spell.GetSpellTexture, id)
      if ok then icon = t end
    end
  end
  if not name then return nil end
  return name .. "\0" .. tostring(icon)
end

-- Regroupement des rangs d'un meme sort. Sur les clients ou les sorts se montent en rang, chaque
-- rang porte son propre spellID tout en designant le meme sort : les listes de selection affichent
-- alors autant de lignes identiques qu'il y a de rangs appris.
-- Critere : meme nom ET meme icone. Le nom seul fusionnerait des sorts sans rapport qui partagent
-- un libelle generique ; deux rangs, eux, ne different que par leurs chiffres.
-- On conserve le spellID le PLUS ELEVE, c'est-a-dire le rang le plus haut : c'est celui que le
-- joueur lance, donc celui dont le cout, la portee et l'utilisabilite sont pertinents.
-- getID permet de traiter aussi bien une liste d'IDs qu'une liste de tables {id=...}.
function ns.DedupeSpellRanks(list, getID, setID)
  if type(list) ~= "table" then return list end
  getID = getID or function(v) return v end

  local SpellKey = ns.SpellIdentityKey

  local out, slotOfKey = {}, {}
  for _, item in ipairs(list) do
    local id = getID(item)
    local key = SpellKey(id)
    if not key then
      -- Nom illisible : on garde l'entree telle quelle plutot que de la perdre.
      out[#out + 1] = item
    else
      local at = slotOfKey[key]
      if not at then
        slotOfKey[key] = #out + 1
        out[#out + 1] = item
      else
        -- Doublon : on garde la position d'origine mais on remonte au rang le plus eleve.
        local keptID = getID(out[at])
        if id and keptID and id > keptID then
          if setID then setID(out[at], id) else out[at] = item end
        end
      end
    end
  end
  return out
end

-- Références vers les modules (remplies par chaque module)
ns.Modules = {}

-- Référence vers la config (remplie par Defaults.lua)
ns.Defaults = {}
ns.DB = {}  -- sera rempli par la SavedVariable au login

-- Sorts retires du jeu (Retail), encore presents dans les donnees du client : jamais proposes ni rediscoverts,
-- et purges des SavedVariables au chargement (auras decouvertes, emplacements de la Barre de rotation).
-- Bloc do : pas de local de plus dans ce chunk.
ns.REMOVED_SPELLS = ns.IsForever and {} or {
  [263165] = true,   -- Torrent du Vide (Pretre Ombre)
}
do
  local function PurgeIDs(list)
    if type(list) ~= "table" then return end
    for i = #list, 1, -1 do
      if ns.REMOVED_SPELLS[list[i]] then table.remove(list, i) end
    end
  end
  local function Purge()
    if not next(ns.REMOVED_SPELLS) then return end
    -- Auras decouvertes : registre du compte, puis copie de chaque profil d'auras
    local aura = type(AishUIAuraDB) == "table" and AishUIAuraDB or nil
    if aura then
      for _, reg in pairs(type(aura.discovery) == "table" and aura.discovery or {}) do
        if type(reg) == "table" then for sid in pairs(ns.REMOVED_SPELLS) do reg[sid] = nil end end
      end
      for _, prof in pairs(type(aura.profiles) == "table" and aura.profiles or {}) do
        local ds = type(prof) == "table" and prof.discoveredSpells
        for _, spells in pairs(type(ds) == "table" and ds or {}) do
          if type(spells) == "table" then for sid in pairs(ns.REMOVED_SPELLS) do spells[sid] = nil end end
        end
      end
    end
    -- Barre de rotation : emplacements sauvegardes par spe, dans chaque profil
    local root = type(AishaddonDB) == "table" and AishaddonDB._profiles or nil
    for _, prof in pairs(type(root) == "table" and root or {}) do
      local bySpec = type(prof) == "table" and type(prof.priorityBar) == "table" and prof.priorityBar.slotsBySpec
      for _, slots in pairs(type(bySpec) == "table" and bySpec or {}) do
        for _, slot in pairs(type(slots) == "table" and slots or {}) do
          if type(slot) == "table" then
            PurgeIDs(slot.spellIDs)
            if type(slot.stealth) == "table" then for sid in pairs(ns.REMOVED_SPELLS) do slot.stealth[sid] = nil end end
            if type(slot.ready) == "table" then for sid in pairs(ns.REMOVED_SPELLS) do slot.ready[sid] = nil end end
          end
        end
      end
    end
  end
  -- ADDON_LOADED d'AishCore : SavedVariables lues, avant les modules (ce cadre est cree en premier)
  local f = CreateFrame("Frame")
  f:RegisterEvent("ADDON_LOADED")
  f:SetScript("OnEvent", function(self, _, name)
    if name ~= addonName then return end
    self:UnregisterEvent("ADDON_LOADED")
    pcall(Purge)
  end)
end

-- Reserve certains reglages (couleurs de cast par ecole, monture Vol Ascendant)
-- aux profils ayant le champ racine kfe2pr_tmtc dans le SavedVariables original.
function ns.HasHeroicFeatures()
  return AishaddonDB ~= nil and AishaddonDB.kfe2pr_tmtc == true
end

-- Marqueur discret sur les screenshots : 2e "." apres le "v" si kfe2pr_tmtc present
function ns.GetVersionString()
  local dots = (ns.HasHeroicFeatures and ns.HasHeroicFeatures()) and ".." or "."
  return "v" .. dots .. tostring(ns.addonVersion or "?")
end

-- Logo de marque : variante "hollow" AishUI sur les versions Ko-fi (cf. HasHeroicFeatures),
-- AishCore sinon. Resolu a l'appel, pas au chargement : AishaddonDB n'existe pas encore
-- quand les fichiers de l'addon sont executes. Ne concerne pas l'icone de minimap.
function ns.GetBrandLogoPath()
  local heroic = ns.HasHeroicFeatures and ns.HasHeroicFeatures()
  return "Interface\\AddOns\\AishCore\\Media\\Logo\\" .. (heroic and "aishui_hollow" or "aishcore_hollow")
end

-- Fond plein place DERRIERE le logo ajoure et teinte avec la couleur "powercircle"
-- du module Couleurs. Une seule image pour les deux variantes : les deux logos
-- partagent la meme silhouette.
function ns.GetBrandLogoBgPath()
  return "Interface\\AddOns\\AishCore\\Media\\Logo\\aishui_hollow_bg"
end

--- Couleur "powercircle" de la spe active, pour teinter ce fond. Blanc si le module
--- Couleurs n'est pas encore charge.
function ns.GetBrandLogoBgColor()
  local CLR = ns.Modules and ns.Modules.Colors
  local c = CLR and CLR.Get and CLR.Get("powercircle")
  return c or { 1, 1, 1, 1 }
end

-- Specialisations qui jouent sur des cibles alliees. Le role Blizzard "HEALER" les
-- couvre toutes sauf Augmentation (1473), classee DAMAGER mais qui cible ses allies.
local HEALER_LIKE_SPECS = { [1473] = true }
ns.HEALER_LIKE_SPECS = HEALER_LIKE_SPECS   -- Augmentation (evocateur) : traitee comme une spe de soin

--- Vrai en spe de soin (ou assimilee, cf. HEALER_LIKE_SPECS).
function ns.IsHealerLikeSpec()
  local idx = ns.GetSpecialization and ns.GetSpecialization()
  if not idx or idx == 0 then return false end
  if ns.GetSpecializationRole and ns.GetSpecializationRole(idx) == "HEALER" then return true end
  local specID = ns._specID
  if not specID and ns.GetSpecializationInfo then
    specID = select(1, ns.GetSpecializationInfo(idx))
  end
  return (specID and HEALER_LIKE_SPECS[specID]) and true or false
end

--- Regle commune du mode de visibilite "Cible uniquement" (Barres de vie, Cercle
--- central, Barre de rotation, Bouton de rotation) :
---   - en combat : visible meme sans cible ;
---   - hors combat : visible seulement si la cible est attaquable ;
---   - hors combat en spe de soin : visible quelle que soit la cible (leur cible
---     naturelle est un allie, la condition "attaquable" les masquerait en permanence).
function ns.ShouldShowForTargetMode()
  if UnitAffectingCombat("player") then return true end
  if ns.IsHealerLikeSpec() then return true end
  return UnitExists("target")
     and not UnitIsDeadOrGhost("target")
     and UnitCanAttack("player", "target") and true or false
end

-- Registre d'evenements internes leger (pub/sub)
local CallbackRegistry = {}
CallbackRegistry.events = {}
ns.CallbackRegistry = CallbackRegistry

function CallbackRegistry:Register(event, func, owner)
  if not self.events[event] then self.events[event] = {} end
  table.insert(self.events[event], { func = func, owner = owner })
end

function CallbackRegistry:Trigger(event, ...)
  if not self.events[event] then return end
  for _, cb in ipairs(self.events[event]) do
    if cb.owner then
      cb.func(cb.owner, ...)
    else
      cb.func(...)
    end
  end
end

-- Champ de bataille ou arene
function ns.InPvPInstance()
  if not IsInInstance then return false end
  local inInst, kind = IsInInstance()
  return inInst and (kind == "pvp" or kind == "arena") or false
end

-- Accesseur config : DB d'abord, sinon Defaults
function ns.GetCfg(key)
  if ns.DB and ns.DB[key] ~= nil then return ns.DB[key] end
  return ns.Defaults[key]
end

-- Interrupteur general des outils QoL (comfort.enabled, page Modules) : coupe aussi le curseur en combat et les
-- herbes / minerais de la minimap, reglages de la meme page.
function ns.QoLEnabled()
  local c = ns.GetCfg("comfort")
  return not (c and c.enabled == false)
end

-- Couleur des cadres de hitbox (survol des modules, page Modules, zone cliquable des barres d'unite) : "cercle de
-- puissance" des Couleurs Thematiques ; avec les couleurs de base (colors.useClassDefaults), le bleu d'origine.
ns.HITBOX_BLUE = { 0.35, 0.75, 1 }
function ns.HitboxColor()
  local C = ns.Modules and ns.Modules.Colors
  if C and C.Get and ns.DB and ns.DB.colors and not ns.DB.colors.useClassDefaults then
    local c = C.Get("powercircle")
    if c and c[1] then return c[1], c[2], c[3] end
  end
  local b = ns.HITBOX_BLUE
  return b[1], b[2], b[3]
end

-- Prefixe une cle "resourceCircle" pour la rendre specifique a la spec active
function ns.SecResSpecKey(baseKey, specID)
  specID = specID or ns._specID
  return specID and ("secRes_" .. specID .. "_" .. baseKey) or baseKey
end

-- Lit un reglage "resourceCircle" spec-specifique, retombe sur la cle plate partagee
function ns.GetSecResCfg(baseKey, specID)
  local cfg = ns.GetCfg("resourceCircle")
  if not cfg then return nil end
  local v = cfg[ns.SecResSpecKey(baseKey, specID)]
  if v == nil then v = cfg[baseKey] end
  return v
end

-- Règle commune "tooltip en combat seulement avec ALT" (PriorityBar + Auras)
function ns.ShouldShowSpellTooltip()
  local cfg = ns.GetCfg("priorityBar")
  if not (cfg and cfg.tooltipAltCombatOnly) then return true end
  if not UnitAffectingCombat("player") then return true end
  return IsAltKeyDown()
end

-- Table de correspondance lettre accentuée -> lettre de base ASCII, pour le tri alphabétique
local ACCENT_FOLD = {
  ["\195\128"]="A", ["\195\129"]="A", ["\195\130"]="A", ["\195\131"]="A", ["\195\132"]="A", ["\195\133"]="A", -- À Á Â Ã Ä Å
  ["\195\135"]="C", -- Ç
  ["\195\136"]="E", ["\195\137"]="E", ["\195\138"]="E", ["\195\139"]="E", -- È É Ê Ë
  ["\195\140"]="I", ["\195\141"]="I", ["\195\142"]="I", ["\195\143"]="I", -- Ì Í Î Ï
  ["\195\145"]="N", -- Ñ
  ["\195\146"]="O", ["\195\147"]="O", ["\195\148"]="O", ["\195\149"]="O", ["\195\150"]="O", -- Ò Ó Ô Õ Ö
  ["\195\153"]="U", ["\195\154"]="U", ["\195\155"]="U", ["\195\156"]="U", -- Ù Ú Û Ü
  ["\195\157"]="Y", -- Ý
  ["\195\160"]="a", ["\195\161"]="a", ["\195\162"]="a", ["\195\163"]="a", ["\195\164"]="a", ["\195\165"]="a", -- à á â ã ä å
  ["\195\167"]="c", -- ç
  ["\195\168"]="e", ["\195\169"]="e", ["\195\170"]="e", ["\195\171"]="e", -- è é ê ë
  ["\195\172"]="i", ["\195\173"]="i", ["\195\174"]="i", ["\195\175"]="i", -- ì í î ï
  ["\195\177"]="n", -- ñ
  ["\195\178"]="o", ["\195\179"]="o", ["\195\180"]="o", ["\195\181"]="o", ["\195\182"]="o", -- ò ó ô õ ö
  ["\195\185"]="u", ["\195\186"]="u", ["\195\187"]="u", ["\195\188"]="u", -- ù ú û ü
  ["\195\189"]="y", -- ý
}

-- Remplace les accents par leur lettre de base + minuscules, pour comparaison ASCII simple
function ns.FoldAccentsLower(str)
  if not str or str == "" then return "" end
  local ok, folded = pcall(string.gsub, str, "\195[\128-\191]", ACCENT_FOLD)
  return string.lower(ok and folded or str)
end

-- Ne rend le conteneur d'auras cliquable que pendant ALT (evite qu'il capte le survol
-- en permanence), sauf pendant un drag actif (frame._aishDragging).
function ns.EnableMouseOnlyOnAlt(frame)
  frame:EnableMouse(IsAltKeyDown())
  local watcher = CreateFrame("Frame")
  watcher:RegisterEvent("MODIFIER_STATE_CHANGED")
  watcher:SetScript("OnEvent", function()
    if frame._aishDragging then return end
    frame:EnableMouse(IsAltKeyDown())
  end)
end

-- Police de repli universelle : 2002.TTF est livree par le client dans TOUTES les
-- locales, donc aucune dependance externe a installer.
ns.FONT_FALLBACK = "Fonts\\2002.TTF"
-- Client chinois : 2002 et Friz n'ont pas tous les glyphes du simplifie, on prend la police du client.
local IS_ZHCN = GetLocale() == "zhCN"
if IS_ZHCN then ns.FONT_FALLBACK = "Fonts\\ARKai_T.ttf" end
local FONT_FALLBACK_NAME = IS_ZHCN and "ARKai (WoW)" or "2002 (WoW)"

-- Chemins media (jamais de police SharedMedia en dur : la media pack peut etre absente)
ns.Media = {
  circle      = "Interface\\AddOns\\AishCore\\Media\\Wheel\\circleflat2.tga",
  font        = ns.FONT_FALLBACK,
  fontGui     = IS_ZHCN and ns.FONT_FALLBACK or "Fonts\\FRIZQT__.TTF",
  fontTitle   = IS_ZHCN and ns.FONT_FALLBACK or "Fonts\\FRIZQT__.TTF",
  -- Texture de repli des StatusBar : native au client, jamais manquante.
  fallbackBar = "Interface\\TargetingFrame\\UI-StatusBar",
}

-- Texture de barre par defaut : "Flat (WoW)" (Interface\\Buttons\\WHITE8X8),
-- native au client donc jamais manquante. Cle de ns.BAR_TEXTURES (cf. plus bas), pas un chemin.
ns.BAR_TEXTURE_DEFAULT = "flat"

-- ============================================================
-- RACCOURCIS CLAVIER DES BARRES D'ACTION
-- Partage par RotationHelper et PriorityBar : retrouve la touche assignee a un sort
-- en le localisant sur une barre d'action.
-- ============================================================

-- Barres Blizzard / ABE, puis barres ElvUI (memes boutons securises, autre nommage).
-- Les prefixes ElvUI sont presents inconditionnellement : sans ElvUI, _G[...] renvoie
-- nil et le scan les ignore, donc la detection des barres classiques reste intacte.
ns.ACTION_BUTTON_PREFIXES = {
  "ActionButton",
  "MultiBarBottomLeftButton",
  "MultiBarBottomRightButton",
  "MultiBarRightButton",
  "MultiBarLeftButton",
  "MultiBar5Button",
  "MultiBar6Button",
  "MultiBar7Button",
}
for bar = 1, 15 do
  ns.ACTION_BUTTON_PREFIXES[#ns.ACTION_BUTTON_PREFIXES + 1] = "ElvUI_Bar" .. bar .. "Button"
end

-- Binding associe a chaque prefixe, utilise seulement en repli quand le FontString
-- HotKey du bouton est vide (texte des raccourcis desactive dans les options).
local ACTION_BUTTON_BINDINGS = {
  ActionButton              = "ACTIONBUTTON",
  MultiBarBottomLeftButton  = "MULTIACTIONBAR1BUTTON",
  MultiBarBottomRightButton = "MULTIACTIONBAR2BUTTON",
  MultiBarRightButton       = "MULTIACTIONBAR3BUTTON",
  MultiBarLeftButton        = "MULTIACTIONBAR4BUTTON",
  MultiBar5Button           = "MULTIACTIONBAR5BUTTON",
  MultiBar6Button           = "MULTIACTIONBAR6BUTTON",
  MultiBar7Button           = "MULTIACTIONBAR7BUTTON",
}

-- GetMacroSpell suit le sort d'une macro mono-sort (healers) -- GetActionInfo seul ne le resout pas.
local GetMacroSpellID = (C_Macro and C_Macro.GetMacroSpell) or GetMacroSpell

--- SpellID porte par un bouton d'action (slot d'action, sinon methode GetSpellID des boutons TWW,
--- sinon macro mono-sort).
function ns.GetActionButtonSpellID(button)
  if not button then return nil end
  local action = button.action
  local aType, aId
  if action and type(action) == "number" then
    local ok
    ok, aType, aId = pcall(GetActionInfo, action)
    if ok and aType == "spell" and aId and aId > 0 then return aId end
  end
  if button.GetSpellID then
    local ok, sid = pcall(button.GetSpellID, button)
    if ok and sid and type(sid) == "number" and sid > 0 then return sid end
  end
  if aType == "macro" and aId and GetMacroSpellID then
    local ok, macroSid = pcall(GetMacroSpellID, aId)
    if ok and macroSid and macroSid > 0 then return macroSid end
  end
  return nil
end

-- Libelles des boutons de souris (minuscules) -> "M4", et des modificateurs -> "C". Remplis au
-- premier appel : les noms KEY_BUTTONn et *_KEY_TEXT dependent de la langue du client.
local _mouseLabels, _modLetters

local function BuildMouseLabels()
  _mouseLabels, _modLetters = {}, {
    c = "C", ctrl = "C", a = "A", alt = "A", s = "S", shift = "S", m = "M", meta = "M",
  }
  for i = 1, 31 do
    local short = "M" .. i
    _mouseLabels["m" .. i] = short
    _mouseLabels["button" .. i] = short
    for _, name in ipairs({ _G["KEY_BUTTON" .. i] or false, _G["KEY_BUTTON" .. i .. "_ABBR"] or false }) do
      if name then _mouseLabels[name:lower()] = short end
    end
  end
  if CTRL_KEY_TEXT then _modLetters[CTRL_KEY_TEXT:lower()] = "C" end
  if ALT_KEY_TEXT then _modLetters[ALT_KEY_TEXT:lower()] = "A" end
  if SHIFT_KEY_TEXT then _modLetters[SHIFT_KEY_TEXT:lower()] = "S" end
end

-- Bouton de souris : "Ctrl-Bouton de souris 4" -> "CM4". Tout autre texte (touche clavier, texte
-- deja compact d'ElvUI, modificateur inconnu) est rendu tel quel.
local function ShortenMouseKeybind(txt)
  if not _mouseLabels then BuildMouseLabels() end
  local lower = txt:lower()
  for label, short in pairs(_mouseLabels) do
    if #label <= #lower and lower:sub(-#label) == label then
      local mods = lower:sub(1, #lower - #label)
      -- Sans separateur devant, le libelle n'est qu'une fin de mot ("Num4")
      if mods == "" then return short end
      if mods:find("[%-%+]$") then
        local out = ""
        for token in mods:gmatch("[^%-%+%s]+") do
          local letter = _modLetters[token]
          if not letter then return txt end
          out = out .. letter
        end
        return out .. short
      end
    end
  end
  return txt
end

--- Texte du raccourci d'un bouton. Le FontString HotKey est prioritaire : deja abrege,
--- correct en page de barre alternative, et il respecte les abreviations d'ElvUI. S'il est
--- vide, on resout le binding -- ElvUI expose son nom exact via keyBoundTarget
--- ("ELVUIBAR2BUTTON1"..., mais "ACTIONBUTTON1" pour sa barre 1).
function ns.GetActionButtonKeybindText(button, prefix, index)
  if not button then return nil end
  if button.HotKey then
    local ok, txt = pcall(button.HotKey.GetText, button.HotKey)
    if ok and txt and txt ~= "" and txt ~= RANGE_INDICATOR then
      return ShortenMouseKeybind(txt)
    end
  end
  local action = button.keyBoundTarget or button.bindingAction
  if not action then
    local base = ACTION_BUTTON_BINDINGS[prefix]
    if base then action = base .. index end
  end
  if type(action) ~= "string" then return nil end
  local key = GetBindingKey(action)
  if not key or key == "" then return nil end
  local abbrev = GetBindingText(key, "KEY_", 1)
  return ShortenMouseKeybind((abbrev ~= "" and abbrev) or key)
end

-- Sort de base d'un ID : l'assistant de rotation renvoie parfois un override (talent,
-- forme, aura) alors que la barre porte le sort de base, et inversement.
local function GetBaseSpell(spellID)
  if not spellID then return nil end
  if FindBaseSpellByID then
    local ok, base = pcall(FindBaseSpellByID, spellID)
    if ok and base and base > 0 then return base end
  end
  return spellID
end

-- INDEX INVERSE spellID -> touche.
--
-- Une seule passe sur les barres construit la table pour TOUS les sorts qui s'y trouvent,
-- au lieu de relancer un balayage complet par sort interroge. Le cout d'une invalidation
-- ne depend donc plus du nombre de sorts affiches : ~280 lectures _G une fois, puis toutes
-- les consultations sont en O(1), y compris les sorts absents des barres (nil immediat,
-- sans rebalayage).
--
-- Priorite aux boutons VISIBLES : avec ElvUI les boutons Blizzard existent toujours mais
-- sont masques, et porteraient un binding different. Une entree issue d'un bouton masque
-- n'est donc jamais ecrasee par une autre, et ne peut jamais ecraser une entree visible.
local _keybindIndex = {}      -- [spellID] = texte de la touche
local _fromVisible  = {}      -- [spellID] = true si l'entree vient d'un bouton visible
local _indexDirty   = true
local _lastBuild    = 0

local function IndexButton(spellID, txt, visible)
  if not spellID then return end
  if _keybindIndex[spellID] and (_fromVisible[spellID] or not visible) then return end
  _keybindIndex[spellID] = txt
  _fromVisible[spellID] = visible or nil
end

local function BuildKeybindIndex()
  wipe(_keybindIndex)
  wipe(_fromVisible)
  local found = 0
  for _, prefix in ipairs(ns.ACTION_BUTTON_PREFIXES) do
    for i = 1, 12 do
      local button = _G[prefix .. i]
      if button then
        local sid = ns.GetActionButtonSpellID(button)
        if sid then
          local txt = ns.GetActionButtonKeybindText(button, prefix, i)
          if txt then
            local visible = button:IsVisible()
            IndexButton(sid, txt, visible)
            -- Le sort de base est indexe en plus : l'assistant de rotation renvoie
            -- parfois un override (talent, forme, aura) la ou la barre porte la base.
            local base = GetBaseSpell(sid)
            if base ~= sid then IndexButton(base, txt, visible) end
            found = found + 1
          end
        end
      end
    end
  end
  _indexDirty = false
  _lastBuild = GetTime()
  -- Index vide : les barres ne sont probablement pas encore creees (login, ElvUI pas
  -- charge). On se remet en "sale" pour retenter, avec un delai plancher pour ne pas
  -- rebalayer a chaque tick sur un personnage aux barres reellement vides.
  if found == 0 then _indexDirty = true end
end

--- Invalide l'index des raccourcis. Appele par les evenements de barre/binding, et
--- directement par les modules qui reagissent aux memes evenements (l'ordre de
--- declenchement entre plusieurs frames n'est pas garanti).
function ns.InvalidateKeybindCache()
  _indexDirty = true
  -- Remet le compteur a zero : le delai plancher ne concerne QUE la retentative d'un
  -- index vide, jamais une invalidation reelle, qui doit etre prise en compte tout de suite.
  _lastBuild = 0
end

do
  local f = CreateFrame("Frame")
  for _, ev in ipairs({
    "UPDATE_BINDINGS", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED",
    "UPDATE_BONUS_ACTIONBAR", "PLAYER_ENTERING_WORLD", "ACTIVE_TALENT_GROUP_CHANGED",
  }) do
    f:RegisterEvent(ev)
  end
  f:SetScript("OnEvent", ns.InvalidateKeybindCache)
end

--- Touche assignee a `spellID`, ou nil si le sort n'est sur aucune barre.
function ns.GetKeybindForSpell(spellID)
  if not spellID then return nil end
  if _indexDirty and (GetTime() - _lastBuild) > 0.5 then
    BuildKeybindIndex()
  end
  local txt = _keybindIndex[spellID]
  if txt then return txt end
  local base = GetBaseSpell(spellID)
  if base ~= spellID then return _keybindIndex[base] end
  return nil
end

--- Applique police/taille/couleur/position d'un FontString de raccourci depuis `cfg`,
--- avec le prefixe de cles `keybind*`. SetFont est protege : un chemin mort (media pack
--- desinstallee, profil importe) interromprait sinon la creation du frame appelant.
function ns.ApplyKeybindFontString(fs, anchorTo, cfg)
  if not fs or not cfg then return end
  local pos = cfg.keybindPosition or "TOP"
  fs:ClearAllPoints()
  fs:SetPoint(pos, anchorTo, pos, cfg.keybindOffsetX or 0, cfg.keybindOffsetY or 0)
  local path = cfg.keybindFont or ns.FONT_FALLBACK
  local size = cfg.keybindFontSize or 12
  if not pcall(fs.SetFont, fs, path, size, "OUTLINE") then
    fs:SetFont(ns.FONT_FALLBACK, size, "OUTLINE")
  end
  local c = cfg.keybindColor or { 1, 1, 1, 1 }
  fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
end


-- Validation des chemins de police. FontString:SetFont() leve une erreur Lua quand le
-- fichier est absent (media pack desinstallee, profil importe d'un autre setup...) : la
-- creation du frame appelant est alors interrompue en plein milieu, d'ou les cascades
-- "attempt to index field 'text' (a nil value)". On teste chaque chemin une seule fois
-- sur un FontString jetable, resultat memorise.
local _fontProbe
local _fontValidCache = {}
function ns.IsFontValid(path)
  if type(path) ~= "string" or path == "" then return false end
  local cached = _fontValidCache[path]
  if cached ~= nil then return cached end
  if not _fontProbe then
    _fontProbe = UIParent:CreateFontString(nil, "BACKGROUND")
    _fontProbe:Hide()
  end
  -- Selon les builds, un asset invalide leve une erreur OU renvoie false : on couvre les deux.
  local ok, ret = pcall(_fontProbe.SetFont, _fontProbe, path, 12, "")
  ok = ok and (ret ~= false)
  -- Seules les reussites sont memorisees : une police pas encore chargee par le jeu est refusee au 1er essai puis
  -- chargee ; memoriser ce refus la remplacait par 2002 jusqu'au /reload
  if ok then _fontValidCache[path] = true end
  return ok
end

--- Retourne `path` s'il est reellement chargeable, sinon la police du jeu (2002).
function ns.SafeFontPath(path)
  if ns.IsFontValid(path) then return path end
  return ns.FONT_FALLBACK
end

--- Normalise la casse des chemins de police dans `tbl` (recursif).
---
--- Cette fonction REMPLACAIT auparavant toute police jugee non chargeable par la police
--- du jeu. C'etait une mauvaise idee : la sonde ns.IsFontValid produit des faux negatifs,
--- et le verdict etait ecrit dans le profil SAUVEGARDE -- une police parfaitement valide
--- pouvait donc etre effacee definitivement du choix de l'utilisateur. On ne touche plus
--- qu'a la casse, ce qui est sans risque et evite un doublon dans les menus. La protection
--- contre un chemin mort reste entiere a l'application (SetFont est enveloppe dans un
--- pcall avec repli, cf. ns.ApplyTextOutlineStyle / ns.ApplyFont).
local BROKEN_2002 = "Fonts" .. string.char(200) .. "2.TTF"
-- Polices par defaut des profils et templates, sans glyphes chinois (cf. FONT_FALLBACK).
local ZHCN_REPLACED = IS_ZHCN and { ["fonts\\2002.ttf"] = true, ["fonts\\frizqt__.ttf"] = true }

function ns.SanitizeFontPaths(tbl, _seen)
  if type(tbl) ~= "table" then return end
  _seen = _seen or {}
  if _seen[tbl] then return end
  _seen[tbl] = true
  local fallbackLower = string.lower(ns.FONT_FALLBACK)
  for k, v in pairs(tbl) do
    local tv = type(v)
    if tv == "table" then
      ns.SanitizeFontPaths(v, _seen)
    elseif tv == "string" and v == BROKEN_2002 then
      -- Valeur ecrite par un defaut mal echappe : un seul antislash dans la source Lua
      -- fait lire \\200 comme un escape decimal (caractere 200), d'ou un chemin
      -- illisible dans les dropdowns et un SetFont en echec. Reparation ciblee : cette
      -- chaine exacte ne peut venir de nulle part ailleurs.
      tbl[k] = ns.FONT_FALLBACK
    elseif tv == "string" and v ~= ns.FONT_FALLBACK and string.lower(v) == fallbackLower then
      -- Meme police, autre casse (vieux profils ecrits avec "Fonts\\2002.ttf") : on
      -- normalise, sinon le dropdown ne retrouve pas la valeur et affiche du vide.
      tbl[k] = ns.FONT_FALLBACK
    elseif tv == "string" and ZHCN_REPLACED and ZHCN_REPLACED[string.lower(v)] then
      tbl[k] = ns.FONT_FALLBACK
    end
  end
end

-- Bar textures (~45)
ns.BAR_TEXTURES = {
    { value = "aish_grad",   text = "Aish Gradient",     path = "Interface\\AddOns\\AishCore\\Media\\Statusbars\\aish_gradient" },
    { value = "aish_grad2",  text = "Aish Gradient 2",   path = "Interface\\AddOns\\AishCore\\Media\\Statusbars\\aish_gradient2" },
    { value = "aish_grad3",  text = "Aish Gradient 3",   path = "Interface\\AddOns\\AishCore\\Media\\Statusbars\\aish_gradient3" },
    { value = "aish_fx",     text = "Aish Effect",       path = "Interface\\AddOns\\AishCore\\Media\\Statusbars\\aish_effect" },
    { value = "aish_fx2",    text = "Aish Effect 2",     path = "Interface\\AddOns\\AishCore\\Media\\Statusbars\\aish_effect2" },
    { value = "toxiui",     text = "ToxiUI Clean",     path = "Interface\\AddOns\\SharedMedia_MyMedia\\statusbar\\ToxiUI-clean.tga", lsm = "ToxiUI-clean", addon = "SharedMedia_MyMedia" },
    { value = "charcoal",   text = "Charcoal",          lsm = "Charcoal" },
    { value = "elvui",      text = "ElvUI Norm1",       lsm = "ElvUI Norm1" },
    { value = "samw00",     text = "Samw00",            lsm = "Samw00" },
    { value = "flat",       text = "Flat (WoW)",        path = "Interface\\Buttons\\WHITE8X8" },
    { value = "statusbar",  text = "StatusBar (WoW)",   path = "Interface\\TargetingFrame\\UI-StatusBar" },
    { value = "aluminium",  text = "Aluminium",         lsm = "Aluminium" },
    { value = "armory",     text = "Armory",            lsm = "Armory" },
    { value = "blizzard",   text = "Blizzard",          path = "Interface\\RaidFrame\\Raid-Bar-Hp-Fill" },
    { value = "cloud",      text = "Cloud",             lsm = "Cloud" },
    { value = "comet",      text = "Comet",             lsm = "Comet" },
    { value = "dabs",       text = "Dabs",              lsm = "Dabs" },
    { value = "darkbottom", text = "DarkBottom",        lsm = "DarkBottom" },
    { value = "diagonal",   text = "Diagonal",          lsm = "Diagonal" },
    { value = "elv_gloss",  text = "ElvUI Gloss",       lsm = "ElvUI Gloss" },
    { value = "elv_melli",  text = "ElvUI Melli",       lsm = "ElvUI Melli" },
    { value = "falcon",     text = "Falcon",            lsm = "Falcon" },
    { value = "glaze",      text = "Glaze",             lsm = "Glaze" },
    { value = "gloss",      text = "Gloss",             lsm = "Gloss" },
    { value = "gradient",   text = "Gradient",          lsm = "Gradient" },
    { value = "litestep",   text = "LiteStep",          lsm = "LiteStep" },
    { value = "lyfe",       text = "Lyfe",              lsm = "Lyfe" },
    { value = "melli",      text = "Melli",             lsm = "Melli" },
    { value = "minimalist", text = "Minimalist",        lsm = "Minimalist" },
    { value = "normtex",    text = "NormTex",           lsm = "normTex" },
    { value = "otravi",     text = "Otravi",            lsm = "Otravi" },
    { value = "outline",    text = "Outline",           lsm = "Outline" },
    { value = "perl",       text = "Perl",              lsm = "Perl" },
    { value = "rain",       text = "Rain",              lsm = "Rain" },
    { value = "round",      text = "Round",             lsm = "Round" },
    { value = "ruben",      text = "Ruben",             lsm = "Ruben" },
    { value = "skullflower",text = "Skullflower",       lsm = "Skullflower" },
    { value = "smooth",     text = "Smooth",            lsm = "Smooth" },
    { value = "smooth_v2",  text = "Smooth v2",         lsm = "Smooth v2" },
    { value = "steel",      text = "Steel",             lsm = "Steel" },
    { value = "striped",    text = "Striped",           lsm = "Striped" },
    { value = "tube",       text = "Tube",              lsm = "Tube" },
    { value = "water",      text = "Water",             lsm = "Water" },
    { value = "wglass",     text = "WGlass",            lsm = "WGlass" },
    { value = "wisps",      text = "Wisps",             lsm = "Wisps" },
}

local function GetLSM()
    local ok, LSM = pcall(function()
        return LibStub and LibStub("LibSharedMedia-3.0", true)
    end)
    return ok and LSM or nil
end

--- Une entree de ns.BAR_TEXTURES est utilisable si LSM sait la resoudre, ou si son
--- `path` est reellement present (bundlee dans AishCore, native au client, ou fournie
--- par un addon declare via `addon` ET charge).
local function BarTexEntryPath(entry, LSM)
    if entry.lsm then
        local p = LSM and LSM:Fetch("statusbar", entry.lsm, true)
        if p then return p end
    end
    if entry.path then
        -- `addon` = media pack tierce : sans elle le fichier n'existe pas, la barre
        -- s'afficherait vide (SetStatusBarTexture echoue en silence).
        if entry.addon and not (C_AddOns and C_AddOns.IsAddOnLoaded
                                and C_AddOns.IsAddOnLoaded(entry.addon)) then
            return nil
        end
        return entry.path
    end
    return nil
end

-- Resout une texture via LSM, avec repli sur la texture native du client.
function ns.ResolveLSMTexture(entry)
    return BarTexEntryPath(entry, GetLSM()) or ns.Media.fallbackBar
end

local function FindBarTexEntry(texKey)
    if not texKey then return nil end
    for _, e in ipairs(ns.BAR_TEXTURES) do
        if e.value == texKey then return e end
    end
    return nil
end

--- Chemin de texture pour une cle de ns.BAR_TEXTURES. Une cle inconnue, ou connue mais
--- devenue introuvable (media pack desinstallee), retombe sur la texture par defaut.
-- Cle "lsm:<nom>" : texture de barre enregistree dans LibSharedMedia par une media pack (SharedMedia_MyMedia...)
-- et absente de la liste ci-dessus (cf. ns.GetBarTextureList).
local LSM_PREFIX = "lsm:"
function ns.ResolveBarTexFromKey(texKey)
    local LSM = GetLSM()
    if type(texKey) == "string" and texKey:sub(1, #LSM_PREFIX) == LSM_PREFIX then
        local p = LSM and LSM:Fetch("statusbar", texKey:sub(#LSM_PREFIX + 1), true)
        if p then return p end
        local def = FindBarTexEntry(ns.BAR_TEXTURE_DEFAULT)
        return (def and BarTexEntryPath(def, LSM)) or ns.Media.fallbackBar
    end
    local entry = FindBarTexEntry(texKey)
    local path = entry and BarTexEntryPath(entry, LSM)
    if path then return path end
    local def = FindBarTexEntry(ns.BAR_TEXTURE_DEFAULT)
    return (def and BarTexEntryPath(def, LSM)) or ns.Media.fallbackBar
end

-- Liste utilisable par les dropdowns : on ecarte les entrees qu'on ne sait pas resoudre.
-- Les textures bundlees dans AishCore sont toujours la ; celles marquees `lsm`
-- n'apparaissent que si LibSharedMedia les fournit -- c'est le bonus pour qui installe
-- une media pack (SharedMedia, SharedMedia_MyMedia, ElvUI...).
local _barTexListCache
local _barTexListLsmCount = -1
function ns.GetBarTextureList()
    local LSM = GetLSM()
    local lsmNames = LSM and LSM:List("statusbar") or {}
    -- Cache invalide des que LSM connait une texture de plus (media pack chargee apres nous)
    if _barTexListCache and _barTexListLsmCount == #lsmNames then return _barTexListCache end
    local out, complete = {}, true
    local seenLsm, seenPath = {}, {}
    for _, e in ipairs(ns.BAR_TEXTURES) do
        local p = BarTexEntryPath(e, LSM)
        if p then
            out[#out + 1] = { value = e.value, text = e.text }
            if e.lsm then seenLsm[e.lsm] = true end
            seenPath[tostring(p):lower():gsub("/", "\\")] = true
        else
            complete = false
        end
    end
    if #out == 0 then
        out[1] = { value = ns.BAR_TEXTURE_DEFAULT, text = "Flat (WoW)" }
    end
    -- Toutes les autres textures de barre connues de LibSharedMedia (SharedMedia_MyMedia, ElvUI...), triees par nom,
    -- sans doublon avec la liste ci-dessus (meme nom LSM ou meme fichier).
    local extra = {}
    for _, name in ipairs(lsmNames) do
        if not seenLsm[name] then
            local p = LSM:Fetch("statusbar", name, true)
            if p and not seenPath[tostring(p):lower():gsub("/", "\\")] then
                extra[#extra + 1] = { value = LSM_PREFIX .. name, text = name }
            end
        end
    end
    table.sort(extra, function(a, b) return a.text:lower() < b.text:lower() end)
    for _, e in ipairs(extra) do out[#out + 1] = e end
    -- LSM peut encore se charger apres nous : on ne met en cache que si la liste est
    -- complete, sinon on reconstruit au prochain appel.
    if complete then _barTexListCache = out; _barTexListLsmCount = #lsmNames end
    return out
end

-- Textures de contour (edgeFile de backdrop) : natives au client, + bordures LibSharedMedia (cle "lsm:<nom>")
ns.BORDER_TEXTURES = {
    { value = "solid",   text = "Solid",           path = "Interface\\Buttons\\WHITE8X8" },
    { value = "tooltip", text = "Tooltip (WoW)",   path = "Interface\\Tooltips\\UI-Tooltip-Border" },
    { value = "dialog",  text = "Dialog (WoW)",    path = "Interface\\DialogFrame\\UI-DialogBox-Border" },
}

function ns.ResolveBorderTex(key)
    local LSM = GetLSM()
    if type(key) == "string" and key:sub(1, #LSM_PREFIX) == LSM_PREFIX then
        local p = LSM and LSM:Fetch("border", key:sub(#LSM_PREFIX + 1), true)
        if p then return p end
    end
    for _, e in ipairs(ns.BORDER_TEXTURES) do
        if e.value == key then return e.path end
    end
    return ns.BORDER_TEXTURES[1].path
end

function ns.GetBorderTextureList()
    local LSM = GetLSM()
    local out = {}
    for _, e in ipairs(ns.BORDER_TEXTURES) do out[#out + 1] = { value = e.value, text = e.text } end
    local extra = {}
    for _, name in ipairs(LSM and LSM:List("border") or {}) do
        if name ~= "None" then extra[#extra + 1] = { value = LSM_PREFIX .. name, text = name } end
    end
    table.sort(extra, function(a, b) return a.text:lower() < b.text:lower() end)
    for _, e in ipairs(extra) do out[#out + 1] = e end
    return out
end

-- Icone de sort des barres de cast (joueur / cible) : taille L x H (recadree sans deformation) et contour.
-- cfg : iconWidth / iconHeight (repli iconSize), iconBorder, iconBorderTexture, iconBorderSize, iconBorderColor.
function ns.StyleCastIcon(icon, border, cfg)
    local w = cfg.iconWidth  or cfg.iconSize or 15
    local h = cfg.iconHeight or cfg.iconSize or 15
    icon:SetSize(w, h)
    local l, r, t, b = 0.08, 0.92, 0.08, 0.92
    if w > h then
        local cut = (0.84 - 0.84 * h / w) / 2; t, b = t + cut, b - cut
    elseif h > w then
        local cut = (0.84 - 0.84 * w / h) / 2; l, r = l + cut, r - cut
    end
    icon:SetTexCoord(l, r, t, b)
    if not border then return end
    if not cfg.iconBorder then border:Hide(); return end
    local size = cfg.iconBorderSize or 1
    local c = cfg.iconBorderColor or { 0, 0, 0, 1 }
    -- Taille explicite, jamais de point sur l'icone : sa texture peut etre secrete (sort de la cible),
    -- son rect le devient et le calcul du Backdrop plante. Placement : ns.AnchorCastIcon.
    border:SetSize(w + 2 * size, h + 2 * size)
    border:SetBackdrop({ edgeFile = ns.ResolveBorderTex(cfg.iconBorderTexture), edgeSize = size })
    border:SetBackdropBorderColor(c[1], c[2], c[3], c[4] or 1)
    border:SetShown(icon:IsShown())
end

-- Place l'icone et son contour a gauche, au milieu ou a droite de la barre (ecart de 4 px hors de la barre).
-- Les deux sont ancres a la barre, independamment l'un de l'autre (cf. StyleCastIcon).
function ns.AnchorCastIcon(icon, border, bar, anchor, ox, oy, cfg)
    local size = cfg.iconBorderSize or 1
    local point, rel, x, pad = "RIGHT", "LEFT", -4 + ox, size
    if anchor == "RIGHT" then
        point, rel, x, pad = "LEFT", "RIGHT", 4 + ox, -size
    elseif anchor == "CENTER" then
        point, rel, x, pad = "CENTER", "CENTER", ox, 0
    end
    icon:ClearAllPoints()
    icon:SetPoint(point, bar, rel, x, oy)
    if border then
        border:ClearAllPoints()
        border:SetPoint(point, bar, rel, x + pad, oy)
    end
end

-- Contour visible seulement avec l'icone (a rappeler apres chaque Show / Hide de l'icone)
function ns.SyncCastIconBorder(icon, border, cfg)
    if border then border:SetShown(icon:IsShown() and cfg.iconBorder and true or false) end
end

-- Filtrage trilineaire (mipmaps) : réduit l'aliasing sur les cercles minifiés
function ns.SetSmoothTexture(texture, path)
  if not texture or not texture.SetTexture then return end
  texture:SetTexture(path, nil, nil, "TRILINEAR")
end

-- ============================================================
-- FOND DE TEXTE (cercle central + cercle de vie hors combat)
-- Petit cache sombre pose sous le texte pour le detacher de l'arc. Il est noir sur un
-- fond noir : invisible tant qu'on ne le regle pas. D'ou ce halo, allume le temps du
-- reglage dans le panneau, qui en revele le contour.
-- ============================================================
local TEXT_BACKDROP_GLOW_RATIO = 1.9   -- diametre du halo / diametre du cache
local TEXT_BACKDROP_GLOW_HOLD  = 2.0   -- secondes d'affichage apres le dernier reglage

--- Halo de reperage, a poser sous le cache (meme frame, sous-niveau inferieur).
function ns.CreateTextBackdropGlow(parent, anchor)
  local glow = parent:CreateTexture(nil, "BACKGROUND", nil, -1)
  ns.SetSmoothTexture(glow, "Interface\\AddOns\\AishCore\\Media\\Wheel\\Circle_Smooth2.tga")
  glow:SetBlendMode("ADD")
  glow:SetDesaturated(true)
  -- Blanc volontairement neutre : le halo doit trancher sur n'importe quelle couleur de
  -- spec, il ne suit donc pas le theme.
  glow:SetVertexColor(1, 1, 1, 1)
  glow:SetPoint("CENTER", anchor, "CENTER", 0, 0)
  glow:Hide()
  return glow
end

function ns.SizeTextBackdropGlow(glow, backdropPx)
  if not glow then return end
  local px = math.max(1, (backdropPx or 0) * TEXT_BACKDROP_GLOW_RATIO)
  glow:SetSize(px, px)
end

-- Minuteurs indexes par texture, table faible : un halo detruit avec son cercle ne
-- retient pas son minuteur.
local _glowTimers = setmetatable({}, { __mode = "k" })

--- Allume le halo, et l'eteint apres un delai sans nouveau reglage.
function ns.FlashTextBackdropGlow(glow)
  if not glow then return end
  glow:Show()
  glow:SetAlpha(0.9)
  local t = _glowTimers[glow]
  if t then t:Cancel() end
  _glowTimers[glow] = C_Timer.NewTimer(TEXT_BACKDROP_GLOW_HOLD, function()
    _glowTimers[glow] = nil
    glow:Hide()
  end)
end

--- Eteint le halo tout de suite (fermeture du panneau, changement de page).
function ns.HideTextBackdropGlow(glow)
  if not glow then return end
  local t = _glowTimers[glow]
  if t then t:Cancel(); _glowTimers[glow] = nil end
  glow:Hide()
end

-- Idem pour une StatusBar : repasse par GetStatusBarTexture() (SetStatusBarTexture n'a pas de filterMode)
function ns.SetSmoothStatusBarTexture(bar, path)
  if not bar then return end
  bar:SetStatusBarTexture(path)
  local tex = bar:GetStatusBarTexture()
  ns.SetSmoothTexture(tex, path)
end

-- Liste shared des fonts disponibles dans les dropdowns de sélection (SettingsPanel)
-- Triée par ordre alphabétique (text)
local _SM = "Interface\\AddOns\\SharedMedia_MyMedia\\font\\"
ns.FONT_LIST = {
  { value = ns.FONT_FALLBACK,                        text = FONT_FALLBACK_NAME              },
  { value = _SM.."AccidentalPresidency.ttf",         text = "Accidental Presidency"         },
  { value = "Fonts\\ARIALN.TTF",                     text = "Arial Narrow (WoW)"            },
  { value = _SM.."BebasNeue-Regular.ttf",            text = "Bebas Neue"                    },
  { value = _SM.."FiraMono-Medium.ttf",              text = "Fira Mono Medium"              },
  { value = _SM.."FiraSans-Black.ttf",               text = "Fira Sans Black"               },
  { value = _SM.."FiraSansCondensed-Black.ttf",      text = "Fira Sans Condensed Black"     },
  { value = _SM.."FiraSansCondensed-Medium.ttf",     text = "Fira Sans Condensed Medium"    },
  { value = _SM.."FiraSans-Medium.ttf",              text = "Fira Sans Medium"              },
  { value = _SM.."Fontin-Bold.ttf",                  text = "Fontin Bold"                   },
  { value = _SM.."Fontin-Italic.ttf",                text = "Fontin Italic"                 },
  { value = _SM.."Fontin-Regular.ttf",               text = "Fontin Regular"                },
  { value = _SM.."Fontin-SmallCaps.ttf",             text = "Fontin Small Caps"             },
  { value = _SM.."FORCED SQUARE.ttf",                text = "Forced Square"                 },
  { value = "Fonts\\FRIZQT__.TTF",                   text = "Friz Quadrata (WoW)"           },
  { value = _SM.."HARRYP__.TTF",                     text = "Harry Potter"                  },
  { value = _SM.."HomespunUPPERCASE.ttf",            text = "Homespun Uppercase"            },
  { value = _SM.."imagine_font.ttf",                 text = "Imagine"                       },
  { value = _SM.."Montserrat.ttf",                   text = "Montserrat"                    },
  { value = _SM.."Montserrat-Bold.ttf",              text = "Montserrat Bold"               },
  { value = _SM.."Montserrat-BoldItalic.ttf",        text = "Montserrat Bold Italic"        },
  { value = _SM.."Montserrat-ExtraLight.ttf",        text = "Montserrat ExtraLight"         },
  { value = _SM.."Montserrat-ExtraLightItalic.ttf",  text = "Montserrat ExtraLight Italic"  },
  { value = _SM.."Montserrat-Medium.ttf",            text = "Montserrat Medium"             },
  { value = _SM.."Montserrat-MediumItalic.ttf",      text = "Montserrat Medium Italic"      },
  { value = _SM.."Montserrat-Regular.ttf",           text = "Montserrat Regular"            },
  { value = _SM.."Montserrat-SemiBold.ttf",          text = "Montserrat SemiBold"           },
  { value = _SM.."Montserrat-SemiBoldItalic.ttf",    text = "Montserrat SemiBold Italic"    },
  { value = "Fonts\\MORPHEUS.ttf",                   text = "Morpheus (WoW)"                },
  { value = _SM.."Nueva Std Cond.ttf",               text = "Nueva Std Condensed"           },
  { value = _SM.."OblikCaps.ttf",                    text = "Oblik Caps"                    },
  { value = _SM.."Oswald-Regular.ttf",               text = "Oswald Regular"                },
  { value = _SM.."PTSansNarrow-Regular.ttf",         text = "PT Sans Narrow"                },
  { value = _SM.."PTSansNarrow-Bold.ttf",            text = "PT Sans Narrow Bold"           },
  { value = _SM.."PTSans-NarrowUppercase.ttf",       text = "PT Sans Narrow Majuscules"     },
  { value = _SM.."Roadway.ttf",                      text = "Roadway"                       },
  { value = "Fonts\\SKURRI.TTF",                     text = "Skurri (WoW)"                  },
  { value = _SM.."TrashHand.TTF",                    text = "Trash Hand"                    },
  { value = _SM.."vibrocentric bd.ttf",              text = "Vibrocentric Bold"             },
  { value = _SM.."vibrocentric bd it.ttf",           text = "Vibrocentric Bold Italic"      },
  { value = _SM.."vibrocentric rg.ttf",              text = "Vibrocentric Regular"          },
  { value = _SM.."vibrocentric rg it.ttf",           text = "Vibrocentric Regular Italic"   },
}

-- Retourne la liste des polices depuis LibSharedMedia-3.0 si disponible,
-- sinon fallback sur la liste hardcodee ci-dessus.
--
-- ATTENTION : ne JAMAIS filtrer cette liste avec ns.IsFontValid(). La sonde produit des
-- faux negatifs (fichier pas encore accessible selon le moment de l'appel, media pack
-- enregistree dans LSM apres nous, SetFont qui renvoie false a chaud) et son resultat est
-- memorise pour toute la session. Une entree ecartee a tort disparaissait donc
-- definitivement du menu : des polices parfaitement installees (Bebas, Montserrat)
-- devenaient introuvables alors que les autres addons les utilisaient sans souci.
-- Appliquer une police cassee est deja sans danger (ApplyTextOutlineStyle et ns.ApplyFont
-- enveloppent SetFont dans un pcall avec repli), donc rien ne justifie de priver
-- l'utilisateur du choix.
local _fontListCache

--- Garantit la presence de la police du jeu dans la liste, meme si LSM ne la declare pas
--- (clients zhCN/zhTW). Purement additif : ne retire jamais aucune entree.
local function WithFallbackFont(list)
    local fallbackLower = string.lower(ns.FONT_FALLBACK)
    for _, entry in ipairs(list) do
        if string.lower(entry.value or "") == fallbackLower then return list end
    end
    table.insert(list, 1, { value = ns.FONT_FALLBACK, text = FONT_FALLBACK_NAME })
    return list
end

function ns.GetFontList()
    if _fontListCache then return _fontListCache end
    local ok, LSM = pcall(function()
        return LibStub and LibStub("LibSharedMedia-3.0", true)
    end)
    if ok and LSM then
        local names = LSM:List("font")
        if names and #names > 0 then
            table.sort(names)
            local list = {}
            for _, name in ipairs(names) do
                list[#list + 1] = { value = LSM:Fetch("font", name), text = name }
            end
            _fontListCache = WithFallbackFont(list)
            return _fontListCache
        end
    end
    -- LSM absent ou vide : liste hardcodee, non mise en cache (retry au prochain appel,
    -- LSM peut encore se charger).
    return WithFallbackFont(ns.FONT_LIST)
end

-- Police "fiable" d'un FontString : passe par un objet Font (SetFontObject) plutot que par SetFont direct, et sur
-- Forever la reapplique apres un court delai. Sur ce client la police d'un autre addon (SharedMedia...) est parfois
-- refusee ou ignoree quand on la pose tout de suite au chargement : le texte restait en 2002 jusqu'a un
-- changement de police manuel. `key` identifie l'objet Font (un par texte).
local _fontObjs = {}
-- `path`/`size` peuvent etre des fonctions : relues a chaque tentative (le profil peut changer apres le login).
ns._fontDebug = {}

-- Garde de police : si un appel exterieur (autre addon, objet Font de repli...) repose une autre police sur un
-- texte suivi, la police voulue est reposee a la frame suivante. L'origine de l'appel est notee pour /aishfont.
local _guarding = false
local function CheckGuard(fs)
  local w = fs._aishWant
  if not w then return end
  local ok, cur = pcall(fs.GetFont, fs)
  if not ok or (cur and cur:lower():gsub("/", "\\") == w[1]:lower():gsub("/", "\\")) then return end
  _guarding = true
  pcall(fs.SetFont, fs, w[1], w[2], w[3])
  _guarding = false
end
local function OnGuardedFont(fs)
  if _guarding or not fs._aishWant then return end
  local d = ns._fontDebug[fs._aishWant.key]
  if d then
    local ok, st = pcall(debugstack, 3, 2, 0)
    if ok and type(st) == "string" and not (issecretvalue and issecretvalue(st)) then d.lastCaller = st:gsub("\n", " / ") end
  end
  C_Timer.After(0, function() CheckGuard(fs) end)
end
function ns.GuardFont(fs, key, path, size, flags)
  if not (fs and type(path) == "string" and size) then return end
  local w = fs._aishWant
  if w then w[1], w[2], w[3], w.key = path, size, flags or "", key
  else
    fs._aishWant = { path, size, flags or "", key = key }
    hooksecurefunc(fs, "SetFont", OnGuardedFont)
    hooksecurefunc(fs, "SetFontObject", OnGuardedFont)
  end
  if not ns._fontDebug[key] then ns._fontDebug[key] = { fs = fs, wanted = path, used = path .. " (garde)", ok = true } end
end

-- Controle periodique (hors combat, toutes les 2 s) : un texte suivi peut retomber en 2002 sans passer par SetFont /
-- SetFontObject (constate en jeu sur le texte du cercle de ressource hors combat, aucun appel exterieur note), donc
-- hors de portee du garde. La police voulue est alors reposee ; /aishfont compte ces reparations silencieuses.
ns.NewTicker(2, function()
  if InCombatLockdown() then return end
  for _, d in pairs(ns._fontDebug) do
    local fs = d.fs
    local w = fs and fs._aishWant
    if w then
      local ok, cur = pcall(fs.GetFont, fs)
      -- Egalite stricte d'abord : la normalisation (lower / gsub) cree des chaines, seulement si elles different
      if ok and cur and cur ~= w[1] and cur:lower():gsub("/", "\\") ~= w[1]:lower():gsub("/", "\\") then
        d.silentFix = (d.silentFix or 0) + 1
        d.silentFrom, d.silentAt = cur, GetTime()
        _guarding = true
        pcall(fs.SetFont, fs, w[1], w[2], w[3])
        _guarding = false
      end
    end
  end
end)

function ns.ApplyFontReliable(fs, key, path, size, flags)
    if not fs then return end
    flags = flags or ""
    local function apply()
        local p = type(path) == "function" and path() or path
        local sz = type(size) == "function" and size() or size
        -- Pose directe d'abord (flags "" explicite, comme les textes qui marchent) ; l'objet Font ne sert que
        -- si le texte ne porte pas la police demandee ensuite.
        if p and fs.SetFont then
            _guarding = true
            pcall(fs.SetFont, fs, p, sz, flags)
            _guarding = false
            ns.GuardFont(fs, key, p, sz, flags)
            local cur = fs:GetFont()
            if cur and cur:lower():gsub("/", "\\") == p:lower():gsub("/", "\\") then
                -- Objet Font de repli pose lors d'une tentative precedente : on l'aligne aussi, sinon il peut
                -- ramener la 2002 par-dessus la pose directe.
                local fo = _fontObjs[key]
                if fo then pcall(fo.SetFont, fo, p, sz, flags) end
                local prev = ns._fontDebug[key]
                ns._fontDebug[key] = { fs = fs, wanted = p, used = p .. " (direct)", ok = true, at = GetTime(),
                                       lastCaller = prev and prev.lastCaller }
                return
            end
        end
        local fo = _fontObjs[key]
        if not fo then fo = CreateFont("AishCoreFont_" .. key); _fontObjs[key] = fo end
        local ok, res = pcall(fo.SetFont, fo, p or ("Fonts\\2002.TTF"), sz, flags)
        local used = p
        if not ok or res == false then
            pcall(fo.SetFont, fo, "Fonts\\2002.TTF", sz, flags)
            used = "Fonts\\2002.TTF (repli)"
        end
        _guarding = true
        fs:SetFontObject(fo)
        _guarding = false
        local prev = ns._fontDebug[key]
        ns._fontDebug[key] = { fs = fs, wanted = p, used = used, ok = ok, res = res, at = GetTime(),
                               lastCaller = prev and prev.lastCaller }
    end
    apply()
    -- Retail aussi : une police d'un autre addon (SharedMedia) peut ne pas etre encore enregistree
    -- au moment du premier appel, selon l'ordre de chargement des addons.
    if C_Timer then
        C_Timer.After(2, apply)
        C_Timer.After(6, apply)
    end
end

-- Filet de securite des polices : sur Retail, une police SharedMedia posee a la connexion est parfois refusee
-- (SetFont renvoie false, le texte garde une police par defaut) alors que la meme commande reussit plus tard.
-- Chaque SetFont venant d'AishCore est memorise (post-hook, jamais de taint) ; apres la connexion et a chaque
-- chargement d'addon, on re-pose la police demandee sur les textes qui ne la portent pas.
do
  local want = setmetatable({}, { __mode = "k" })   -- fs -> { path, size, flags }
  local function norm(p) return (tostring(p):lower():gsub("/", "\\")) end
  local okMeta, meta = pcall(function() return getmetatable(UIParent:CreateFontString(nil, "BACKGROUND")).__index end)
  if okMeta and meta and debugstack then
    local isSecret = issecretvalue or function() return false end
    -- Le crochet voit les SetFont de TOUS les addons (barres de nom, compteurs...) : la pile d'appels (longue chaine) n'est
    -- lue qu'une fois par texte, et le verdict "texte d'AishCore ou non" est memorise. La relire a chaque appel produisait
    -- des centaines de Ko de garbage par seconde, comptes dans la memoire d'AishCore.
    local origin = setmetatable({}, { __mode = "k" })   -- fs -> true (AishCore) / false (autre addon)
    local stats = { calls = 0, stacks = 0 }
    ns._fontHookStats = stats
    local function IsMine(st) return st:lower():gsub("\\", "/"):find("aishcore/", 1, true) ~= nil end
    hooksecurefunc(meta, "SetFont", function(fs, path, size, flags)
      stats.calls = stats.calls + 1
      local o = origin[fs]
      if o == false then return end
      -- Combat : rien a memoriser (polices posees hors combat) et la pile d'appels y est souvent secrete.
      if InCombatLockdown() then return end
      if type(path) ~= "string" or not size or isSecret(path) or isSecret(size) then return end
      if o == nil then
        stats.stacks = stats.stacks + 1
        local ok, st = pcall(debugstack, 2, 10, 0)
        if not (ok and type(st) == "string") or isSecret(st) then return end
        local okF, mine = pcall(IsMine, st)
        if not okF then return end
        origin[fs] = mine and true or false
        if not mine then return end
      end
      local r = want[fs]
      if r then r[1], r[2], r[3] = path, size, flags else want[fs] = { path, size, flags } end
    end)
  end
  local function Sweep()
    for fs, r in pairs(want) do
      -- Texte devenu interdit (cadre securise Blizzard que touche AddonFonts...) : GetFont leve une erreur,
      -- on l'oublie. Le reste passe aussi par pcall : un texte detruit ou protege ne doit jamais casser la boucle.
      local okF, forbidden = pcall(function() return fs.IsForbidden and fs:IsForbidden() end)
      if not okF or forbidden then
        want[fs] = nil
      else
        local ok, cur = pcall(fs.GetFont, fs)
        -- Police secrete (texte lie a une valeur secrete, ex. compteur natif d'aura) : texte oublie, jamais compare
        if not ok or (issecretvalue and issecretvalue(cur)) then
          want[fs] = nil
        else
          local okN, differs = pcall(function() return not cur or norm(cur) ~= norm(r[1]) end)
          if not okN then
            want[fs] = nil
          elseif differs then
            pcall(fs.SetFont, fs, r[1], r[2], r[3])
          end
        end
      end
    end
  end
  local pending
  local function Later(d)
    if pending then return end
    pending = C_Timer.NewTimer(d, function() pending = nil; Sweep() end)
  end
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:RegisterEvent("ADDON_LOADED")
  f:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_ENTERING_WORLD" then
      for _, d in ipairs({ 1.5, 4, 8, 15 }) do C_Timer.After(d, Sweep) end
    else
      Later(0.5)
    end
  end)
  ns.SweepFonts = Sweep
end

-- /aishfont : ce qui est demande, ce qui a ete pose, et la police reellement portee par le texte
SLASH_AISHFONT1 = "/aishfont"
SlashCmdList["AISHFONT"] = function()
    local P = "|cff00ccff[AishCore police]|r "
    local any = false
    for key, d in pairs(ns._fontDebug) do
        any = true
        local cur = d.fs and d.fs.GetFont and select(1, d.fs:GetFont())
        print(P .. string.format("%s : demande=%s | pose=%s | SetFont ok=%s res=%s | texte porte=%s",
            key, tostring(d.wanted), tostring(d.used), tostring(d.ok), tostring(d.res), tostring(cur))
            .. (d.lastCaller and (" | dernier appel exterieur : " .. d.lastCaller) or "")
            .. (d.silentFix and string.format(" | |cffff8800repare %d fois sans appel (trouve %s, il y a %.0f s)|r",
                d.silentFix, tostring(d.silentFrom), GetTime() - (d.silentAt or 0)) or ""))
    end
    if not any then print(P .. "aucun texte suivi.") end
end

-- Style de contour de texte partagé : Fin/Epais (natifs) ou SLUG (anneau de 8 copies noires,
-- plus lisible que OUTLINE a petite taille).
local SLUG_RING_OFFSETS = {
    { -1, -1 }, { 0, -1 }, { 1, -1 },
    { -1,  0 },            { 1,  0 },
    { -1,  1 }, { 0,  1 }, { 1,  1 },
}

-- Construite paresseusement : L n'est pas encore rempli quand Core.lua s'execute
local _textOutlineStylesCache
function ns.GetTextOutlineStyles()
    if _textOutlineStylesCache then return _textOutlineStylesCache end
    if not (ns.L and ns.L["TEXT_OUTLINE_THIN"]) then
        -- L pas encore charge : liste non cachee, retry au prochain appel
        return {
            { value = "OUTLINE",      text = "Fin" },
            { value = "THICKOUTLINE", text = "Epais" },
            { value = "SLUG",         text = "SLUG" },
        }
    end
    _textOutlineStylesCache = {
        { value = "OUTLINE",      text = ns.L["TEXT_OUTLINE_THIN"] },
        { value = "THICKOUTLINE", text = ns.L["TEXT_OUTLINE_THICK"] },
        { value = "SLUG",         text = ns.L["TEXT_OUTLINE_SLUG"] },
    }
    return _textOutlineStylesCache
end

--- Cree 8 FontStrings d'ombre en anneau autour de `target`. Ne fonctionne que si
--- `target` n'est jamais animé directement (anime un frame parent commun a la place).
-- Decalages de l'anneau en PIXELS PHYSIQUES : un decalage de 1 unite d'interface vaut 0,8 ou 1,2 pixel selon
-- l'echelle de l'interface, et le contour devenait flou / baveux. Recalcule a chaque affichage du parent.
local function PlaceSlugRing(ring, target)
    local _, ph = GetPhysicalScreenSize()
    local ok, es = pcall(target.GetEffectiveScale, target)
    local px = (ok and es and es > 0 and ph and ph > 0) and (768 / ph / es) or 1
    for i, fs in ipairs(ring) do
        local off = SLUG_RING_OFFSETS[i]
        fs:ClearAllPoints()
        -- Ancre TOPLEFT+BOTTOMRIGHT (toute la boite, pas juste CENTER) pour reproduire
        -- exactement le meme rendu de glyphe qu'un texte justifie LEFT/RIGHT.
        fs:SetPoint("TOPLEFT", target, "TOPLEFT", off[1] * px, off[2] * px)
        fs:SetPoint("BOTTOMRIGHT", target, "BOTTOMRIGHT", off[1] * px, off[2] * px)
    end
end
ns.PlaceSlugRing = PlaceSlugRing

-- Tous les anneaux crees, pour les replacer quand l'echelle change : au login l'echelle de l'interface est souvent
-- appliquee APRES la creation des textes, et un cadre deja visible ne repasse jamais par OnShow.
local _slugRings = setmetatable({}, { __mode = "k" })   -- ring -> target
local function ReplaceAllSlugRings()
    for ring, target in pairs(_slugRings) do pcall(PlaceSlugRing, ring, target) end
end
do
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_ENTERING_WORLD")
    ev:RegisterEvent("UI_SCALE_CHANGED")
    ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
    ev:SetScript("OnEvent", function()
        ReplaceAllSlugRings()
        C_Timer.After(1, ReplaceAllSlugRings)
    end)
end

function ns.CreateSlugRing(parent, target, layer)
    local ring = {}
    for i in ipairs(SLUG_RING_OFFSETS) do
        local fs = parent:CreateFontString(nil, layer or "ARTWORK")
        fs:SetJustifyH(target:GetJustifyH())
        fs:SetJustifyV(target:GetJustifyV())
        ring[i] = fs
    end
    PlaceSlugRing(ring, target)
    _slugRings[ring] = target
    if parent.HookScript then parent:HookScript("OnShow", function() PlaceSlugRing(ring, target) end) end
    -- Auto-synchronise texte + justification avec `target`
    hooksecurefunc(target, "SetText", function(_, text) ns.SetSlugRingText(ring, text) end)
    hooksecurefunc(target, "SetJustifyH", function(_, justify)
        for _, fs in ipairs(ring) do fs:SetJustifyH(justify) end
    end)
    hooksecurefunc(target, "SetJustifyV", function(_, justify)
        for _, fs in ipairs(ring) do fs:SetJustifyV(justify) end
    end)
    return ring
end

--- Applique le style de contour choisi a `fontString` + son eventuel anneau SLUG `ring`.
--- `applyDefaultShadow` : n'activer que pour les textes qui suivaient déjà la convention
--- d'ombre noire (1,-1)/(0,0,0,1) — l'appelant reste responsable de désactiver sa propre
--- ombre native quand `style == "SLUG"` (sinon elle se cumule avec l'anneau).
function ns.ApplyTextOutlineStyle(fontString, ring, fontPath, size, style, applyDefaultShadow)
    -- style == "" (distinct de nil) : certains menus ont deja leur propre "Aucun contour"
    local flags = "OUTLINE"
    if style == "THICKOUTLINE" then flags = "THICKOUTLINE"
    elseif style == "SLUG" or style == "" then flags = "" end
    local safePath = fontPath or (ns.Media and ns.Media.font) or "Fonts\\FRIZQT__.TTF"
    -- Hauteur <= 0 (ex. GetFont d'une police pas encore chargee) : SetFont leve une erreur
    if type(size) ~= "number" or size <= 0 then size = 12 end
    local ok = pcall(function() fontString:SetFont(safePath, size, flags) end)
    if not ok then fontString:SetFont("Fonts\\FRIZQT__.TTF", size, flags) end
    -- SLUG : jamais d'ombre portee sous l'anneau (meme si l'appelant ne gere pas l'ombre) -- un decalage d'ombre en
    -- unites d'interface tombe entre deux pixels et brouille le contour
    if style == "SLUG" then fontString:SetShadowOffset(0, 0) end
    if applyDefaultShadow then
        if style == "SLUG" then
            fontString:SetShadowOffset(0, 0)
        else
            fontString:SetShadowColor(0, 0, 0, 1)
            fontString:SetShadowOffset(1, -1)
        end
    end
    if ring then
        -- Replace l'anneau a chaque application de style (taille, police) : l'echelle a pu changer depuis sa creation
        pcall(PlaceSlugRing, ring, fontString)
        local slugOn = (style == "SLUG")
        for _, fs in ipairs(ring) do
            local rok = pcall(function() fs:SetFont(safePath, size, "") end)
            if not rok then fs:SetFont("Fonts\\FRIZQT__.TTF", size, "") end
            fs:SetTextColor(0, 0, 0, 1)
            fs:SetShown(slugOn)
        end
    end
end

--- Recopie `text` sur le FontString principal ET chaque copie de l'anneau
--- SLUG (si present) -- a appeler partout ou le texte affiche change.
function ns.SetSlugRingText(ring, text)
    if not ring then return end
    for _, fs in ipairs(ring) do fs:SetText(text) end
end

-- Pose d'une valeur de StatusBar (remplace bar:SetValue(value)).
-- Malgre son nom, cette fonction ne lisse rien : c'est la pose directe. Ses appelants sont
-- les barres qu'il ne FAUT pas interpoler -- quartiers radiaux (100 barres mises a jour
-- ensemble), arcs de stagger et de duree, et tout repoussage de valeur destine a forcer un
-- redraw. Pour une barre qu'on veut lissee, cf. ns.SmoothBarValue juste en dessous.
function ns.SmoothSetValue(bar, value)
  if not bar or value == nil then return end
  pcall(bar.SetValue, bar, value)
end

-- Lissage natif des StatusBar : barres de vie/ressource et arcs des cercles en mode vertical.
-- L'enum vit sous Enum.StatusBarInterpolation, PAS en global : un `StatusBarInterpolation`
-- tout court vaut nil, et l'interpolation passe alors silencieusement a la trappe.
local _INTERP = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut

function ns.SmoothBarValue(bar, value)
  if not bar then return end
  -- Pas de test `value == nil` : la valeur peut etre un secret number (vie en combat), sur
  -- lequel toute comparaison leve. Un nil est de toute facon rattrape par le pcall.
  if _INTERP then
    if pcall(bar.SetValue, bar, value, _INTERP) then return end
    -- Client qui n'accepte pas l'argument d'interpolation : on ne le retente plus, sinon
    -- chaque barre paierait un pcall rate par frame -- et la valeur ne serait jamais posee.
    _INTERP = nil
  end
  pcall(bar.SetValue, bar, value)
end

-- Utilitaire : deep copy d'une table
function ns.DeepCopy(src)
  if type(src) ~= "table" then return src end
  local copy = {}
  for k, v in pairs(src) do
    copy[k] = ns.DeepCopy(v)
  end
  return copy
end

-- Utilitaire : fusion de deux tables (defaults + saved), sans écraser les valeurs existantes
function ns.MergeDefaults(saved, defaults)
  if type(defaults) ~= "table" then return saved end
  if type(saved) ~= "table" then return ns.DeepCopy(defaults) end
  for k, v in pairs(defaults) do
    if saved[k] == nil then
      saved[k] = ns.DeepCopy(v)
    elseif type(v) == "table" and type(saved[k]) == "table" then
      ns.MergeDefaults(saved[k], v)
    end
  end
  return saved
end

-- Retourne true si le joueur est dans un état bloquant l'affichage (véhicule ou battle pet)
-- GC incremental etale sur plusieurs frames (un "collect" complet = micro freeze). Utilise apres le
-- chargement, a la fermeture du GUI et en periode calme : la memoire Lua affichee reste proche de la
-- memoire reellement utile au lieu de gonfler de garbage jusqu'au prochain cycle.
local _gcFrame
function ns.IncrementalGC(maxFrames, stepSize)
  if _gcFrame and _gcFrame._running then return end
  if not _gcFrame then _gcFrame = CreateFrame("Frame") end
  _gcFrame._running = true
  local frames, limit, size = 0, maxFrames or 600, stepSize or 150
  _gcFrame:SetScript("OnUpdate", function(self)
    frames = frames + 1
    if frames > limit or InCombatLockdown() or collectgarbage("step", size) then
      self:SetScript("OnUpdate", nil)
      self._running = false
    end
  end)
end

do
  -- Apres le chargement (pic de garbage du parsing des fichiers), puis toutes les 15 s hors combat
  local f = CreateFrame("Frame")
  f:RegisterEvent("PLAYER_ENTERING_WORLD")
  f:SetScript("OnEvent", function()
    C_Timer.After(4, function() ns.IncrementalGC(900) end)
    if not f._ticker then
      f._ticker = ns.NewTicker(15, function()
        if not InCombatLockdown() then ns.IncrementalGC(120) end
      end)
    end
  end)
end

function ns.IsInBlockedState()
  if UnitInVehicle and UnitInVehicle("player") then return true end
  if C_PetBattles and C_PetBattles.IsInBattle and C_PetBattles.IsInBattle() then return true end
  return false
end

-- Flag Skyriding : mis à jour par Modules/Skyriding.lua, utilisé par ShouldShow() pour s'effacer en vol
ns.skyridingActive = false

-- Flag "en instance" (donjon/raid) : mis en cache au chargement plutôt que d'appeler
-- IsInInstance() à chaque ShouldShow(). Sert à l'option "Toujours actif en instance".
ns.inInstance = false
local _instEvt = CreateFrame("Frame")
_instEvt:RegisterEvent("PLAYER_ENTERING_WORLD")
_instEvt:SetScript("OnEvent", function()
  local inInst, instType = IsInInstance()
  ns.inInstance = inInst and (instType == "party" or instType == "raid") or false
end)

-- Détection des "secret values" (anti-taint) : toute arithmétique/comparaison dessus plante l'addon
local _issecretvalue = issecretvalue
function ns.IsSecret(value)
  return _issecretvalue and _issecretvalue(value) or false
end

-- frame:IsMouseOver() renvoie un booleen secret (patch 12.0) : on recalcule le survol
-- via curseur vs rect du frame, en renonçant si ces valeurs sont elles-mêmes secrètes.
function ns.IsFrameMouseOver(f)
  if not f or not f:IsShown() then return false end
  local scale = f:GetEffectiveScale()
  local cx, cy = GetCursorPosition()
  local left, bottom, width, height = f:GetRect()
  if ns.IsSecret(scale) or ns.IsSecret(cx) or ns.IsSecret(cy)
     or ns.IsSecret(left) or ns.IsSecret(bottom) or ns.IsSecret(width) or ns.IsSecret(height) then
    return false
  end
  if not left or not scale or scale == 0 then return false end
  cx, cy = cx / scale, cy / scale
  return cx >= left and cx <= left + width and cy >= bottom and cy <= bottom + height
end

-- Bibliothèque d'easing générique (formules standard, cf. easings.net)
-- ns.Ease(family, kind, t) : t dans [0,1] -> progression easée. Retombe sur Cubic/Out si inconnu.
ns.Easing = {
  Linear = {
    In    = function(t) return t end,
    Out   = function(t) return t end,
    InOut = function(t) return t end,
  },
  Sine = {
    In    = function(t) return 1 - math.cos((t * math.pi) / 2) end,
    Out   = function(t) return math.sin((t * math.pi) / 2) end,
    InOut = function(t) return -(math.cos(math.pi * t) - 1) / 2 end,
  },
  Quad = {
    In    = function(t) return t * t end,
    Out   = function(t) return 1 - (1 - t) * (1 - t) end,
    InOut = function(t)
      if t < 0.5 then return 2 * t * t end
      return 1 - ((-2 * t + 2) ^ 2) / 2
    end,
  },
  Cubic = {
    In    = function(t) return t ^ 3 end,
    Out   = function(t) return 1 - (1 - t) ^ 3 end,
    InOut = function(t)
      if t < 0.5 then return 4 * t ^ 3 end
      return 1 - ((-2 * t + 2) ^ 3) / 2
    end,
  },
  Quart = {
    In    = function(t) return t ^ 4 end,
    Out   = function(t) return 1 - (1 - t) ^ 4 end,
    InOut = function(t)
      if t < 0.5 then return 8 * t ^ 4 end
      return 1 - ((-2 * t + 2) ^ 4) / 2
    end,
  },
  Quint = {
    In    = function(t) return t ^ 5 end,
    Out   = function(t) return 1 - (1 - t) ^ 5 end,
    InOut = function(t)
      if t < 0.5 then return 16 * t ^ 5 end
      return 1 - ((-2 * t + 2) ^ 5) / 2
    end,
  },
  Expo = {
    In    = function(t) if t <= 0 then return 0 end; if t >= 1 then return 1 end; return 2 ^ (10 * t - 10) end,
    Out   = function(t) if t <= 0 then return 0 end; if t >= 1 then return 1 end; return 1 - 2 ^ (-10 * t) end,
    InOut = function(t)
      if t <= 0 then return 0 end
      if t >= 1 then return 1 end
      if t < 0.5 then return (2 ^ (20 * t - 10)) / 2 end
      return (2 - 2 ^ (-20 * t + 10)) / 2
    end,
  },
  Circ = {
    In    = function(t) return 1 - math.sqrt(1 - t ^ 2) end,
    Out   = function(t) return math.sqrt(1 - (t - 1) ^ 2) end,
    InOut = function(t)
      if t < 0.5 then return (1 - math.sqrt(1 - (2 * t) ^ 2)) / 2 end
      return (math.sqrt(1 - (-2 * t + 2) ^ 2) + 1) / 2
    end,
  },
}

function ns.Ease(family, kind, t)
  if t <= 0 then return 0 end
  if t >= 1 then return 1 end
  local fam = ns.Easing[family] or ns.Easing.Cubic
  local fn  = fam[kind] or fam.Out
  return fn(t)
end

-- Utilitaire : animation stagger générique pour un ensemble d'éléments.
-- Chaque item : { element, delay, duration, ease, easeType, slideX, slideY,
-- scaleX, scaleY, opacity, homePoint, homeRelTo, homeRelPoint, homeX, homeY,
-- homeW, homeH } ; seul `element` est obligatoire, le reste retombe sur le
-- comportement historique (Cubic/Out, scale 0.1->1, pas de slide, fondu 0<->1).
-- home* : géométrie pré-calculée par l'appelant, pour slide/scale sans jamais
-- appeler GetPoint/GetSize (recommandé en combat, où ces lectures peuvent être secrètes).
-- scaleX/scaleY non-uniformes utilisent SetSize (SetScale est uniforme) via ns.SmoothSetValue
-- pour réappliquer le crop de texture des StatusBars (SetValue seul ne suffit pas).
local function RefreshCrop(element)
  if element.GetValue and element.SetValue then
    ns.SmoothSetValue(element, element:GetValue())
  end
end

function ns.AnimateStagger(elements, shouldShow, duration, staggerInterval, onComplete)
  duration = duration or 0.35
  staggerInterval = staggerInterval or 0.04
  local startTime = GetTime()

  -- État capturé au lancement de CETTE animation (pas mis en cache entre appels)
  local homeState = {}
  for _, item in ipairs(elements) do
    if item.element then
      local st = {}
      -- Géométrie pré-calculée par l'appelant si fournie (zéro lecture GetPoint/GetSize,
      -- important en combat où ces valeurs peuvent être secrètes et bloquer tout calcul).
      if (item.slideX and item.slideX ~= 0) or (item.slideY and item.slideY ~= 0) then
        if item.homePoint then
          st.point, st.relTo, st.relPoint, st.x, st.y = item.homePoint, item.homeRelTo, item.homeRelPoint, item.homeX, item.homeY
        elseif item.element.GetPoint then
          local point, relTo, relPoint, x, y = item.element:GetPoint(1)
          -- Filet de sécurité : si secret, abandonne le slide pour cet élément plutôt que de crasher
          if point and not ns.IsSecret(point) and not ns.IsSecret(x) and not ns.IsSecret(y) then
            st.point, st.relTo, st.relPoint, st.x, st.y = point, relTo, relPoint, x, y
          end
        end
      end
      if item.scaleX and item.scaleY and item.scaleX ~= item.scaleY then
        if item.homeW then
          st.w, st.h = item.homeW, item.homeH
        elseif item.element.GetSize then
          local w, h = item.element:GetSize()
          if not ns.IsSecret(w) and not ns.IsSecret(h) then
            st.w, st.h = w, h
          end
        end
      end
      homeState[item] = st
    end
  end

  if shouldShow then
    for _, item in ipairs(elements) do
      if item.element then
        item.element:SetAlpha(item.opacity or 0)
        local sx = item.scaleX or 0.1
        local sy = item.scaleY or 0.1
        local st = homeState[item]
        if st.w then
          item.element:SetSize(st.w * sx, st.h * sy)
          RefreshCrop(item.element)
        elseif item.element.SetScale then
          item.element:SetScale(sx)
        end
      end
    end
  end

  local ticker
  ticker = ns.NewTicker(0.016, function()
    local elapsed = GetTime() - startTime

    for _, item in ipairs(elements) do
      if item.element then
        local st = homeState[item]
        local itemDuration = item.duration or duration
        local elementElapsed = elapsed - (item.delay or 0)
        if elementElapsed >= 0 then
          local elementProgress = math.min(elementElapsed / itemDuration, 1)
          local easeProgress = ns.Ease(item.ease or "Cubic", item.easeType or "Out", elementProgress)
          local opacity = item.opacity or 0
          local startAlpha = shouldShow and opacity or 1
          local endAlpha   = shouldShow and 1 or opacity
          item.element:SetAlpha(startAlpha + (endAlpha - startAlpha) * easeProgress)

          local sx, sy = item.scaleX or 0.1, item.scaleY or 0.1
          local startScale = shouldShow and sx or 1
          local endScale   = shouldShow and 1 or sx
          if st.w then
            local startScaleY = shouldShow and sy or 1
            local endScaleY   = shouldShow and 1 or sy
            local curX = startScale  + (endScale  - startScale)  * easeProgress
            local curY = startScaleY + (endScaleY - startScaleY) * easeProgress
            item.element:SetSize(st.w * curX, st.h * curY)
            RefreshCrop(item.element)
          elseif item.element.SetScale then
            item.element:SetScale(startScale + (endScale - startScale) * easeProgress)
          end

          if st.point then
            local slideX, slideY = item.slideX or 0, item.slideY or 0
            local fromX = shouldShow and (st.x + slideX) or st.x
            local toX   = shouldShow and st.x or (st.x + slideX)
            local fromY = shouldShow and (st.y + slideY) or st.y
            local toY   = shouldShow and st.y or (st.y + slideY)
            item.element:ClearAllPoints()
            item.element:SetPoint(st.point, st.relTo, st.relPoint,
              fromX + (toX - fromX) * easeProgress, fromY + (toY - fromY) * easeProgress)
          end
        elseif not shouldShow then
          item.element:SetAlpha(1)
          if st.w then
            item.element:SetSize(st.w, st.h)
            RefreshCrop(item.element)
          elseif item.element.SetScale then
            item.element:SetScale(1)
          end
          if st.point then
            item.element:ClearAllPoints()
            item.element:SetPoint(st.point, st.relTo, st.relPoint, st.x, st.y)
          end
        end
      end
    end

    local maxDelay = 0
    for _, item in ipairs(elements) do
      local itemTotal = (item.delay or 0) + (item.duration or duration) - duration
      if itemTotal > maxDelay then maxDelay = itemTotal end
    end

    if elapsed >= duration + maxDelay then
      ticker:Cancel()
      for _, item in ipairs(elements) do
        if item.element then
          local st = homeState[item]
          if shouldShow then
            item.element:SetAlpha(1)
          end
          -- Taille/scale reviennent à leur valeur de repos quelle que soit la direction
          -- (sinon un hide laisse l'élément figé à son échelle "hors écran" au show suivant)
          if st.w then
            item.element:SetSize(st.w, st.h)
            RefreshCrop(item.element)
          elseif item.element.SetScale then
            item.element:SetScale(1)
          end
          if st.point then
            item.element:ClearAllPoints()
            item.element:SetPoint(st.point, st.relTo, st.relPoint, st.x, st.y)
          end
        end
      end
      if onComplete then onComplete() end
    end
  end)

  return ticker
end

-- Zone de repos etendue : IsResting() (auberge, capitale) ou village sur (sous-zone de Data/TownAreas.lua).
-- Village refuse si la zone est hostile ; sans verdict du jeu (zone contestee, royaume PvE), une zone de notre
-- faction suffit (Mulgore), sinon le maitre de vol le plus proche (<= 600 m) doit etre de notre faction ou
-- neutre (Hammerfall en Arathi n'est pas sur pour l'Alliance). Recalcule aux
-- changements de zone ; ns.OnRestAreaChanged(fn) previent les modules quand l'etat bascule.
do
  local townNames, inTown, last
  local listeners = {}
  local FACTION_OF_NODE = { [1] = "Horde", [2] = "Alliance" }

  local function TownNames()
    if townNames then return townNames end
    townNames = {}
    if not (C_Map and C_Map.GetAreaInfo) then return townNames end
    for _, id in ipairs(ns.TownAreaIDs or {}) do
      local ok, name = pcall(C_Map.GetAreaInfo, id)
      if ok and type(name) == "string" and name ~= "" then townNames[name] = true end
    end
    for name in pairs(ns.TownWMONames or {}) do townNames[name] = true end
    return townNames
  end

  local zoneFactions
  local function ZoneFaction(zone)
    if not zoneFactions then
      zoneFactions = {}
      if not (C_Map and C_Map.GetAreaInfo) then return nil end
      for fac, ids in pairs(ns.TownZoneFaction or {}) do
        for _, id in ipairs(ids) do
          local ok, name = pcall(C_Map.GetAreaInfo, id)
          if ok and type(name) == "string" and name ~= "" then zoneFactions[name] = fac end
        end
      end
    end
    return zoneFactions[zone]
  end

  -- Zone contestee : faction du maitre de vol le plus proche du joueur (<= 600 m), nil si aucun. Remonte
  -- aux cartes parentes tant que la carte courante n'a pas de maitre de vol (interieur de batiment).
  local function NearestNodeFaction()
    if not (C_Map.GetBestMapForUnit and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap) then return nil end
    local mapID = C_Map.GetBestMapForUnit("player")
    for _ = 1, 4 do
      if not mapID or mapID == 0 then return nil end
      local pos = C_Map.GetPlayerMapPosition(mapID, "player")
      local w, h = C_Map.GetMapWorldSize(mapID)
      local nodes = C_TaxiMap.GetTaxiNodesForMap(mapID)
      if pos and w and h and w > 0 and nodes and #nodes > 0 then
        local px, py = pos:GetXY()
        local best, bestD = nil, 600
        for _, n in ipairs(nodes) do
          local np = n.position
          if np then
            local d = math.sqrt(((np.x - px) * w) ^ 2 + ((np.y - py) * h) ^ 2)
            if d <= bestD then best, bestD = n.faction or 0, d end
          end
        end
        return best
      end
      local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mapID)
      mapID = info and info.parentMapID
    end
    return nil
  end

  -- Verdict par village (zone contestee), garde pour la session : loin du maitre de vol, ou sur la carte
  -- d'un batiment (sans maitre de vol), le village restait sinon "non sur" au moindre changement de sous-zone
  local verdicts, lastZone = {}, nil

  local function ComputeTown()
    if IsInInstance() then return false end
    local names = TownNames()
    local sub, mini = GetSubZoneText(), GetMinimapZoneText()
    local town = (sub and names[sub] and sub) or (mini and names[mini] and mini)
    if not town then return false end
    local pvp = GetZonePVPInfo and GetZonePVPInfo()
    if pvp == "friendly" or pvp == "sanctuary" then return true end
    if pvp == "hostile" or pvp == "arena" or pvp == "combat" then return false end
    local zone = tostring((GetRealZoneText or GetZoneText)())
    local zoneFaction = ZoneFaction(zone)
    if zoneFaction and zoneFaction == UnitFactionGroup("player") then return true end
    local key = zone .. "|" .. town
    local ok, fac = pcall(NearestNodeFaction)
    if not ok or fac == nil then
      -- Sous-zone voisine du meme village (deja sur, meme zone) : herite du verdict
      if verdicts[key] == nil and inTown and lastZone == zone then verdicts[key] = true end
      if verdicts[key] then lastZone = zone end
      return verdicts[key] == true
    end
    local owner = FACTION_OF_NODE[fac]
    verdicts[key] = owner == nil or owner == UnitFactionGroup("player")
    if verdicts[key] then lastZone = zone end
    return verdicts[key]
  end

  function ns.IsRestArea()
    if IsResting() then return true end
    return inTown == true
  end

  -- Village / capitale de la liste (sans IsResting)
  function ns.IsInTown() return inTown == true end

  function ns.OnRestAreaChanged(fn) listeners[#listeners + 1] = fn end

  -- /aish rest : ce que voit ComputeTown a l'endroit du joueur
  function ns.RestAreaDebug()
    local names, n = TownNames(), 0
    for _ in pairs(names) do n = n + 1 end
    local sub, mini, zone = GetSubZoneText(), GetMinimapZoneText(), GetZoneText()
    local ok, fac = pcall(NearestNodeFaction)
    local ok2, v = pcall(ComputeTown)
    print("|cff00b0ff[AishCore]|r rest : IsResting=" .. tostring(IsResting()) .. " inTown=" .. tostring(inTown)
      .. " IsRestArea=" .. tostring(ns.IsRestArea()))
    print("  zone=" .. tostring(zone) .. " sub=" .. tostring(sub) .. " (" .. tostring(names[sub]) .. ") mini="
      .. tostring(mini) .. " (" .. tostring(names[mini]) .. ")")
    print("  pvp=" .. tostring(GetZonePVPInfo and GetZonePVPInfo()) .. " node=" .. tostring(ok) .. "/" .. tostring(fac)
      .. " ComputeTown=" .. tostring(ok2) .. "/" .. tostring(v))
    print("  noms=" .. n .. " ids=" .. #(ns.TownAreaIDs or {}) .. " wmo=" .. tostring(ns.TownWMONames ~= nil)
      .. " locale=" .. GetLocale() .. " forever=" .. tostring(ns.IsForever))
  end

  local f = CreateFrame("Frame")
  for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ZONE_CHANGED", "ZONE_CHANGED_INDOORS", "ZONE_CHANGED_NEW_AREA",
                       "PLAYER_UPDATE_RESTING" }) do
    f:RegisterEvent(e)
  end
  f:SetScript("OnEvent", function()
    local ok, v = pcall(ComputeTown)
    inTown = ok and v or false
    local now = ns.IsRestArea()
    if now ~= last then
      last = now
      for _, fn in ipairs(listeners) do pcall(fn, now) end
    end
  end)
end

-- Souris selon la visibilite reelle : une frame cachee par alpha 0 (pas par Hide) garde la souris active,
-- capte le clic droit et bloque la camera. ns.MouseFollowsVisibility(frame) : souris active seulement si la
-- frame est visible ET d'alpha effectif non nul (verifie toutes les 0,25 s). Frames NON securisees uniquement.
do
  local tracked = {}
  local ticker
  function ns.MouseFollowsVisibility(frame)
    if not frame or tracked[frame] then return end
    tracked[frame] = true
    if ticker then return end
    ticker = C_Timer.NewTicker(0.25, function()
      for f in pairs(tracked) do
        local on = f:IsVisible() and f:GetEffectiveAlpha() > 0.05
        if f._aishMouseOn ~= on and not (f:IsProtected() and InCombatLockdown()) then
          f._aishMouseOn = on
          f:EnableMouse(on)
        end
      end
    end)
  end
end

-- Curseur d'action : pendant le survol, notre icone prend la place du pointeur, pour signaler l'action d'un clic.
-- SetCursor ne prend que des images des donnees du jeu (fichier d'addon = carre noir) : le vrai curseur passe
-- sur une tuile de carte 32 px entierement transparente (methode de l'addon Glint) et l'icone suit la souris,
-- coin haut-gauche = pointe. Le client remet son curseur (ResetCursor des boutons, CURSOR_CHANGED) : vide aussitot.
-- Curseur logiciel pendant le survol (le curseur materiel ignore l'alpha), cf. SoftCursor.
-- Aucune image vide chargee : repli sur un badge a cote du pointeur.
-- ns.ShowCursorBadge(owner, key) : actif tant que la souris reste sur `owner` ; ns.HideCursorBadge(owner).
do
  -- Icones extraites des donnees Retail (absentes de Forever) : fichiers de l'addon, 128 px
  local DIR = "Interface\\AddOns\\AishCore\\Media\\Cursor\\"
  ns.CURSOR_BADGES = {
    professions = DIR .. "Professions",  -- atlas Cursor_WorkOrders_128 (pointe du curseur comprise)
    -- Masquer : oeil barre de la transmogrification (atlas du jeu), sinon fichier de l'addon
    hide        = { atlas = "transmog-icon-hidden", file = DIR .. "Hide" },
    interact    = DIR .. "Interact",     -- atlas Cursor_Interact_128 : clic droit sur la hitbox d'un module
    preview     = DIR .. "Preview",      -- atlas Cursor_EngineerSkin_128 : clic droit dans un apercu de page
    track       = DIR .. "Track",        -- atlas Cursor_Track_128 : clic = marqueur sur la carte
  }
  local CURSOR_PX = { [0] = 32, 48, 64, 96, 128 }   -- CVar cursorSizePreferred (-1 = auto -> 32)
  -- Images 32 px transparentes presentes sur Retail comme sur Forever ; la premiere qui se charge reste
  local EMPTIES = {
    "Interface\\WorldMap\\Talador\\Gulrok4",
    "Interface\\AdventureMap\\Shadowlands\\Torghast\\TG93_Floor_MM\\C30",
  }
  local empty, misses, replaced = 1, 0, false
  local badge, owner, cur, hooked, SoftCursor

  -- Curseur vide ; false si aucune image n'a pu servir (SetCursor peut refuser le temps du chargement)
  local function PutEmpty()
    local img = EMPTIES[empty]
    if not img then return false end
    SoftCursor(true)
    if SetCursor(img) then misses = 0; return true end
    misses = misses + 1
    if misses >= 120 then empty, misses = empty + 1, 0 end
    return false
  end

  -- Taille du curseur du jeu, convertie en unites d'UI
  local function CursorSize(self)
    local px = CURSOR_PX[tonumber(GetCVar and GetCVar("cursorSizePreferred") or "") or -1] or 32
    local _, physH = GetPhysicalScreenSize()
    local unit = self:GetEffectiveScale() * ((physH and physH > 0) and physH / 768 or 1)
    return px / unit
  end

  -- Curseur materiel : l'alpha de l'image est ignore (carre noir). Curseur logiciel (CVar HardwareCursor = 0)
  -- le temps du survol seulement ; le reglage du joueur est garde dans AishaddonDB (rendu meme apres un crash).
  SoftCursor = function(on)
    if not (C_CVar and C_CVar.GetCVar and C_CVar.SetCVar) then return end
    local db = type(AishaddonDB) == "table" and AishaddonDB or nil
    if on then
      local now = C_CVar.GetCVar("HardwareCursor")
      if now and now ~= "0" then
        if db and db._hwCursor == nil then db._hwCursor = now end
        C_CVar.SetCVar("HardwareCursor", "0")
      end
    elseif db and db._hwCursor ~= nil then
      C_CVar.SetCVar("HardwareCursor", db._hwCursor)
      db._hwCursor = nil
    end
  end
  local restore = CreateFrame("Frame")
  restore:RegisterEvent("PLAYER_LOGIN")
  restore:RegisterEvent("PLAYER_LOGOUT")
  restore:SetScript("OnEvent", function() pcall(SoftCursor, false) end)

  local function Release()
    owner = nil
    if badge then badge:Hide() end
    if replaced then replaced = false; ResetCursor() end
    SoftCursor(false)
  end

  -- Remet le curseur vide (le client vient de remettre le sien)
  local busy
  local function Again()
    if busy or not (owner and badge and badge:IsShown() and EMPTIES[empty]) then return end
    if GetCursorInfo() or (SpellIsTargeting and SpellIsTargeting()) then return end
    busy = true
    replaced = PutEmpty() or replaced
    busy = false
  end

  local function Follow(self)
    if not (owner and owner:IsVisible() and owner:IsMouseOver()) then
      Release()
      return
    end
    local x, y = GetCursorPosition()
    local s = self:GetEffectiveScale()
    self:ClearAllPoints()
    local size = replaced and cur or math.max(24, cur * 0.85)
    if self:GetWidth() ~= size or self._ratioDone ~= self.ratio then
      self:SetSize(size, size)
      -- Image non carree (atlas) : proportions gardees, calee en haut a gauche
      local r = self.ratio or 1
      self.tex:ClearAllPoints()
      self.tex:SetPoint("TOPLEFT")
      self.tex:SetSize(r >= 1 and size or size * r, r >= 1 and size / r or size)
      self._ratioDone = r
    end
    if replaced then
      -- A la place du pointeur : coin haut-gauche sur la pointe
      self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s - 1, y / s + 1)
    else
      -- Repli : sous la pointe, a droite du dessin du curseur
      self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s + cur * 0.45, y / s - cur * 0.5)
    end
  end

  function ns.ShowCursorBadge(o, key)
    local d = ns.CURSOR_BADGES[key]
    if not (o and d) then return end
    if not badge then
      badge = CreateFrame("Frame", nil, UIParent)
      badge:SetFrameStrata("TOOLTIP")
      badge:SetFrameLevel(250)
      badge:EnableMouse(false)
      badge.tex = badge:CreateTexture(nil, "OVERLAY")
      badge.tex:SetAllPoints()
      badge:SetScript("OnUpdate", Follow)
      badge:Hide()
    end
    if not hooked then
      hooked = true
      hooksecurefunc("ResetCursor", Again)
      badge:RegisterEvent("CURSOR_CHANGED")
      badge:SetScript("OnEvent", Again)
    end
    owner = o
    cur = CursorSize(badge)
    if type(d) == "table" then
      local okA = d.atlas and C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(d.atlas)
      if okA then
        badge.tex:SetAtlas(d.atlas, false)
        local w, h = okA.width, okA.height
        badge.ratio = (type(w) == "number" and type(h) == "number" and h > 0) and w / h or 1
      else
        badge.tex:SetTexture(d.file); badge.tex:SetTexCoord(0, 1, 0, 1)
        badge.ratio = 1
      end
    else
      badge.ratio = 1
      badge.tex:SetTexture(d)
      badge.tex:SetTexCoord(0, 1, 0, 1)   -- coordonnees laissees par un atlas
    end
    badge:Show()
    -- Pas de curseur vide si un objet est tenu ou un sort attend sa cible
    busy = true
    replaced = not (GetCursorInfo() or (SpellIsTargeting and SpellIsTargeting())) and PutEmpty() or false
    busy = false
    Follow(badge)
  end

  function ns.HideCursorBadge(o)
    if not owner or (o and o ~= owner) then return end
    Release()
  end

  -- Curseur `key` au survol de `btn` (frames non securisees : HookScript OnEnter / OnLeave). Hooks poses a l'image
  -- suivante : les pages appellent SetScript("OnEnter") apres la creation, ce qui effacerait un hook immediat.
  function ns.AttachCursor(btn, key)
    if not btn or not btn.HookScript or btn._aishCursor then return end
    btn._aishCursor = key
    C_Timer.After(0, function()
      btn:HookScript("OnEnter", function(self) ns.ShowCursorBadge(self, self._aishCursor) end)
      btn:HookScript("OnLeave", function(self) ns.HideCursorBadge(self) end)
    end)
  end
end
