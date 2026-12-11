-- Modules/ExtraBars.lua : "Extra Barres". Jusqu'à 5 barres d'objets remplies automatiquement par tags
-- (potions, flacons, nourriture, objets ouvrables...). Implémentation originale : les tags sont déduits
-- des informations du jeu (classe / sous-classe d'objet, objet invoqué, butin, quête), pas de listes
-- d'objets figées, sauf les rares cas que le jeu ne distingue pas (pierres de soins).
-- Réglages : ns.DB.extraBars.bars[1..5] (cf. ExtraBarDefaults dans Config/Defaults.lua).
--
-- Boutons sécurisés (SecureActionButtonTemplate, type "item") : leurs attributs, leur nombre et leur
-- disposition ne changent QU'HORS COMBAT ; en combat, seuls les compteurs et cooldowns sont mis à jour
-- et le reste est rejoué à PLAYER_REGEN_ENABLED. Raccourcis clavier : Bindings.xml (CLICK sur les
-- boutons nommés AishCoreExtraBar<i>Button<j>, 12 par barre).
local addonName, ns = ...
local L = ns.L

ns.Modules = ns.Modules or {}
local ExtraBars = {}
ns.Modules.ExtraBars = ExtraBars

local NUM_BARS, MAX_BUTTONS, NUM_BINDINGS = 5, 24, 12
local PLACEHOLDER_ICON = 134400 -- point d'interrogation
local DEFAULT_FONT = ns.FONT_FALLBACK
ExtraBars.NUM_BARS = NUM_BARS

-- Tags -------------------------------------------------------------------------------------------
-- Sous-classes de Enum.ItemClass.Consumable (valeurs stables depuis Dragonflight)
local CONSUMABLE = Enum.ItemClass and Enum.ItemClass.Consumable or 0
-- scroll = 4 : "Parchemin" (anciens clients / Forever), complete par STAT_SCROLLS ci-dessous
local SUB = { explosive = 0, potion = 1, elixir = 2, flask = 3, scroll = 4, food = 5, enhancement = 6, bandage = 7, vantus = 9 }

-- Parchemins de caracteristiques (Agilite, Intelligence, Protection, Endurance, Force ; rangs I a IX) : seuls les
-- rangs d'origine sont en sous-categorie "Parchemin" sur Forever ; les rangs suivants, et tous en Retail, sont en
-- "Autre" (8). Reconnus par leur ID, independant de la langue.
local STAT_SCROLLS = {}
for _, id in ipairs({
  3012, 1477, 4425, 10309, 27498, 33457, 43463, 43464, 63303,          -- Agilite
  955, 2290, 4419, 10308, 27499, 33458, 37091, 37092, 63305,           -- Intelligence
  3013, 1478, 4421, 10305, 27500, 33459, 43467, 43468, 63308, 116411,  -- Protection
  1180, 1711, 4422, 10307, 27502, 33461, 37093, 37094, 63306,          -- Endurance
  954, 2289, 4426, 10310, 27503, 33462, 43465, 43466, 63304,           -- Force
}) do STAT_SCROLLS[id] = true end

-- Classes d'objets jamais classees en Gadgets (cf. ItemTags)
local GADGET_EXCLUDED_CLASS = {}
-- (Tradegoods / Reagent : composants d'artisanat, ex. "Utiliser : combine 10 particules...")
-- Valeurs de repli si Enum.ItemClass manque (Forever)
local ITEM_CLASS_FALLBACK = { Weapon = 2, Armor = 4, Recipe = 9, Tradegoods = 7, Reagent = 5 }
for k, def in pairs(ITEM_CLASS_FALLBACK) do
  local v = Enum.ItemClass and Enum.ItemClass[k] or def
  GADGET_EXCLUDED_CLASS[v] = true
end

-- Composant d'artisanat d'une autre classe (marque "Composant d'artisanat" : 17e retour de GetItemInfo)
local reagentCache = {}
local function IsCraftingReagent(itemID)
  local c = reagentCache[itemID]
  if c ~= nil then return c end
  local get = C_Item and C_Item.GetItemInfo or GetItemInfo
  if not get(itemID) then return false end   -- pas encore en cache : retente plus tard
  c = select(17, get(itemID)) == true
  reagentCache[itemID] = c
  return c
end

-- Pierres de soins : rien ne les distingue des autres consommables dans les catégories du jeu
-- Retail : 5512, 224464 (demoniaque). Forever : un objet par rang (mineure, inferieure, normale, superieure,
-- majeure), et deux de plus par rang avec le talent Pierre de soins amelioree.
local HEALTHSTONES = { [5512] = true, [224464] = true,
  [19004] = true, [19005] = true, [5511] = true, [19006] = true, [19007] = true, [5509] = true, [19008] = true,
  [19009] = true, [5510] = true, [19010] = true, [19011] = true, [9421] = true, [19012] = true, [19013] = true }

-- Ordre d'affichage des tags (et de la grille de la page de réglages)
ExtraBars.TAGS = {
  "potion", "healthstone", "flask", "elixir", "scroll", "food", "conjured", "vantus",
  "enhancement", "bandage", "explosive", "knowledge", "openable", "quest", "trinket", "teleport", "gadget",
}

-- Icône représentative de chaque tag : aperçu dans le GUI quand les sacs ne contiennent rien
ExtraBars.TAG_ICONS = {
  potion      = "Interface\\Icons\\INV_Potion_54",
  healthstone = "Interface\\Icons\\INV_Stone_04",
  flask       = "Interface\\Icons\\INV_Potion_62",
  elixir      = "Interface\\Icons\\INV_Potion_32",
  scroll      = "Interface\\Icons\\INV_Scroll_02",
  food        = "Interface\\Icons\\INV_Misc_Food_15",
  conjured    = "Interface\\Icons\\INV_Misc_Food_73CinnamonRoll",
  vantus      = "Interface\\Icons\\INV_Misc_Rune_01",
  enhancement = "Interface\\Icons\\INV_Stone_SharpeningStone_05",
  bandage     = "Interface\\Icons\\INV_Misc_Bandage_15",
  explosive   = "Interface\\Icons\\INV_Misc_Bomb_05",
  knowledge   = "Interface\\Icons\\INV_Misc_Book_11",
  openable    = "Interface\\Icons\\INV_Box_02",
  quest       = "Interface\\Icons\\INV_Misc_Note_01",
  trinket     = "Interface\\Icons\\INV_Jewelry_Talisman_07",
  teleport    = "Interface\\Icons\\Spell_Arcane_TeleportStormWind",
  gadget      = "Interface\\Icons\\INV_Gizmo_02",
}

-- Libellés des tags suivis par une barre, dans l'ordre des tags ("Potions, Élixirs")
function ExtraBars.TagsLabel(bc, sep)
  local out = {}
  for _, tag in ipairs(ExtraBars.TAGS) do
    if bc and bc.tags and bc.tags[tag] then out[#out + 1] = L["EXTRABARS_TAG_" .. tag:upper()] end
  end
  return table.concat(out, sep or ", ")
end

-- Nom d'une barre avec ses tags : "Barre 1 - Potions, Flacons & fioles"
function ExtraBars.BarName(i, bc)
  local name = string.format(L["EXTRABARS_BAR_N"], i)
  local tags = ExtraBars.TagsLabel(bc)
  return tags ~= "" and (name .. " - " .. tags) or name
end

-- Sort "Utiliser :" de l'objet pas encore chargé (Retail) : la ligne de l'infobulle est absente ou incomplète,
-- le résultat ne doit pas être mis en cache. Chargement demandé, SPELL_DATA_LOAD_RESULT relance le tri.
local pendingSpells = {}
local function UseSpellReady(itemID)
  if not (C_Spell and C_Spell.IsSpellDataCached and C_Spell.RequestLoadSpellData) then return true end
  local ok, _, spellID = pcall(C_Item.GetItemSpell, itemID)
  if ok and spellID and not C_Spell.IsSpellDataCached(spellID) then
    pendingSpells[spellID] = true
    C_Spell.RequestLoadSpellData(spellID)
    return false
  end
  return true
end

-- Objets invoqués (nourriture de mage...) : ligne "Objet invoqué" de l'infobulle, mise en cache
local conjuredCache = {}
local function IsConjured(itemID)
  local c = conjuredCache[itemID]
  if c ~= nil then return c end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
  if not (ok and data and data.lines) then return false end -- pas encore en cache : retenté plus tard
  -- Infobulle d'un objet pas encore chargé : incomplète, ne pas mettre le résultat en cache
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
    C_Item.RequestLoadItemDataByID(itemID)
    return false
  end
  if not UseSpellReady(itemID) then return false end
  c = false
  for _, line in ipairs(data.lines) do
    if line.leftText == ITEM_CONJURED then c = true; break end
  end
  conjuredCache[itemID] = c
  return c
end

-- Boissons (mana sans vie dans l'infobulle) : ecartees de la nourriture pour un personnage sans mana
local drinkCache = {}
local function IsDrinkOnly(itemID)
  local c = drinkCache[itemID]
  if c ~= nil then return c end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
  if not (ok and data and data.lines) then return false end -- pas encore en cache : retenté plus tard
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
    C_Item.RequestLoadItemDataByID(itemID)
    return false
  end
  if not UseSpellReady(itemID) then return false end
  local body = ""
  for i, line in ipairs(data.lines) do
    local t = line.leftText
    if i > 1 and type(t) == "string" and not (issecretvalue and issecretvalue(t)) then body = body .. " " .. t:lower() end
  end
  local function Has(words)
    for _, w in ipairs(words) do
      if type(w) == "string" and w ~= "" and body:find(w:lower(), 1, true) then return true end
    end
    return false
  end
  c = Has({ _G.MANA, "mana" }) and not Has({ _G.HEALTH, "health", "points de vie" })
  drinkCache[itemID] = c
  return c
end

local function HasMana()
  local mana = Enum and Enum.PowerType and Enum.PowerType.Mana or 0
  return (UnitPowerMax("player", mana) or 0) > 0
end

-- Objets de connaissance de métier (traités, carnets, objets à étudier) : leur ligne "Utiliser :"
-- parle de la connaissance du métier. Mot-clé par langue du client, cherché dans cette seule ligne
-- (le texte d'ambiance entre guillemets ne compte pas).
local KNOWLEDGE_WORD = ({
  frFR = "connaissance", deDE = "wissen", esES = "conocimiento", esMX = "conocimiento",
  itIT = "conoscenza", ptBR = "conhecimento", ruRU = "знани", koKR = "지식", zhCN = "知识", zhTW = "知識",
})[GetLocale()] or "knowledge"
local knowledgeCache = {}
local function IsKnowledge(itemID)
  local c = knowledgeCache[itemID]
  if c ~= nil then return c end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
  if not (ok and data and data.lines) then return false end -- pas encore en cache : retenté plus tard
  -- Infobulle d'un objet pas encore chargé : incomplète, ne pas mettre le résultat en cache
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
    C_Item.RequestLoadItemDataByID(itemID)
    return false
  end
  if not UseSpellReady(itemID) then return false end
  c = false
  local use = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and text:sub(1, #use) == use and text:lower():find(KNOWLEDGE_WORD, 1, true) then
      c = true
      break
    end
  end
  knowledgeCache[itemID] = c
  return c
end

-- Ameliorations d'arme que le client ne range pas en "Amelioration d'objet" (Forever : pierres a aiguiser, pierres de
-- poids, huiles = "Consommable : autre") : leur ligne "Utiliser :" parle de l'arme. Mot-cle par langue du client.
local WEAPON_WORD = ({
  frFR = "arme", deDE = "waffe", esES = "arma", esMX = "arma", itIT = "arma", ptBR = "arma",
  ruRU = "оруж", koKR = "무기", zhCN = "武器", zhTW = "武器",
})[GetLocale()] or "weapon"
-- Le mot doit COMMENCER un mot ("l'arme", "une arme", "armes"), sinon "réarmez" passerait pour une arme.
-- Debut de mot : debut de ligne, ou caractere precedent ni lettre ni octet UTF-8 (lettre accentuee, cyrillique),
-- sauf l'apostrophe typographique (E2 80 99). Langues sans espaces (coreen, chinois) : pas de controle.
local NO_WORD_BOUNDARY = ({ koKR = true, zhCN = true, zhTW = true })[GetLocale()]
local function StartsWord(low, word)
  if NO_WORD_BOUNDARY then return low:find(word, 1, true) ~= nil end
  local from = 1
  while true do
    local s = low:find(word, from, true)
    if not s then return false end
    if s == 1 or low:sub(s - 3, s - 1) == "\226\128\153" then return true end
    local b = low:byte(s - 1)
    if b < 128 and not string.char(b):find("%a") then return true end
    from = s + 1
  end
end

local weaponEnhCache = {}
local function IsWeaponEnhancement(itemID)
  local c = weaponEnhCache[itemID]
  if c ~= nil then return c end
  -- Recettes (formule d'enchantement d'arme : "Utiliser : Vous apprend a enchanter... une arme") : jamais
  local _, _, _, _, _, classID = C_Item.GetItemInfoInstant(itemID)
  local RECIPE = Enum and Enum.ItemClass and Enum.ItemClass.Recipe or 9
  if classID == RECIPE then
    weaponEnhCache[itemID] = false
    return false
  end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
  if not (ok and data and data.lines) then return false end -- pas encore en cache : retenté plus tard
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
    C_Item.RequestLoadItemDataByID(itemID)
    return false
  end
  if not UseSpellReady(itemID) then return false end
  c = false
  local use = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and text:sub(1, #use) == use and StartsWord(text:lower(), WEAPON_WORD) then
      c = true
      break
    end
  end
  weaponEnhCache[itemID] = c
  return c
end

-- Teleportations (bagues du Kirin Tor, capes, tabards...) : leur ligne "Utiliser :" parle de teleportation, ou
-- renvoie aupres d'un maitre de vol. Mots-cles par langue du client. Les pierres de foyer ("Vous renvoie a...")
-- n'en parlent pas : reconnues par leur ID.
local TELEPORT_WORDS = ({
  frFR = { "téléport", "maître de vol" }, deDE = { "teleport", "flugmeister" },
  esES = { "teletransport", "maestro de vuelo" }, esMX = { "teletransport", "maestro de vuelo" },
  itIT = { "teletrasport", "maestro di volo" }, ptBR = { "teleport", "mestre de voo" },
  ruRU = { "телепорт", "распорядител" }, koKR = { "순간이동" }, zhCN = { "传送" }, zhTW = { "傳送" },
})[GetLocale()] or { "teleport", "flight master" }
local HEARTHSTONE_IDS = {
  [6948] = true,     -- Pierre de foyer
  [110560] = true,   -- Pierre de foyer de fief
  [140192] = true,   -- Pierre de foyer de Dalaran
}
local teleportCache = {}
local function IsTeleport(itemID)
  if HEARTHSTONE_IDS[itemID] then return true end
  local c = teleportCache[itemID]
  if c ~= nil then return c end
  local ok, data = pcall(C_TooltipInfo.GetItemByID, itemID)
  if not (ok and data and data.lines) then return false end -- pas encore en cache : retenté plus tard
  if C_Item.IsItemDataCachedByID and not C_Item.IsItemDataCachedByID(itemID) then
    C_Item.RequestLoadItemDataByID(itemID)
    return false
  end
  if not UseSpellReady(itemID) then return false end
  c = false
  local use = ITEM_SPELL_TRIGGER_ONUSE or "Use:"
  for _, line in ipairs(data.lines) do
    local text = line.leftText
    if type(text) == "string" and text:sub(1, #use) == use then
      local low = text:lower()
      for _, w in ipairs(TELEPORT_WORDS) do
        if low:find(w, 1, true) then c = true; break end
      end
      if c then break end
    end
  end
  teleportCache[itemID] = c
  return c
end

-- Utilise aussi par les Buffs manquants (pierres a aiguiser / huiles a appliquer sur l'arme)
function ExtraBars.IsWeaponEnhancementItem(itemID) return IsWeaponEnhancement(itemID) end

local function HasUseSpell(itemID)
  local ok, spellName = pcall(C_Item.GetItemSpell, itemID)
  return ok and spellName ~= nil
end

-- Coffre encore verrouille (crochetage requis) : ligne "Verrouille(e)" (LOCKED) dans l'infobulle de l'objet du sac.
-- Elle disparait une fois le coffre crochete.
local function IsLockedBox(bag, slot)
  if not (LOCKED and C_TooltipInfo and C_TooltipInfo.GetBagItem) then return false end
  local ok, data = pcall(C_TooltipInfo.GetBagItem, bag, slot)
  if not (ok and data and data.lines) then return false end
  for _, line in ipairs(data.lines) do
    if line.leftText == LOCKED then return true end
  end
  return false
end

-- Tags d'un objet du sac (bag, slot) : table [tag] = true
local function ItemTags(itemID, bag, slot)
  local tags = {}
  if HEALTHSTONES[itemID] then tags.healthstone = true end
  local info = C_Container.GetContainerItemInfo(bag, slot)
  if info and info.hasLoot then tags.openable = true end
  local quest = C_Container.GetContainerItemQuestInfo(bag, slot)
  if quest and (quest.isQuestItem or quest.questID) and HasUseSpell(itemID) then tags.quest = true end
  if HasUseSpell(itemID) and IsKnowledge(itemID) then tags.knowledge = true end
  local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(itemID)
  if classID == CONSUMABLE and HasUseSpell(itemID) then
    local typed = false
    for tag, sub in pairs(SUB) do
      if subClassID == sub then tags[tag] = true; typed = true end
    end
    if STAT_SCROLLS[itemID] then tags.scroll = true; typed = true end
    if tags.food and IsConjured(itemID) then tags.conjured = true; tags.food = nil end
    -- Boisson sans mana : aucune categorie (ni Gadgets par defaut)
    if (tags.food or tags.conjured) and not HasMana() and IsDrinkOnly(itemID) then
      tags.food, tags.conjured = nil, nil
      return tags
    end
    -- Sous-categorie non reconnue ("autre") mais amelioration d'arme d'apres l'infobulle : Huiles & pierres
    -- (sous-categorie 0 comprise : "Explosifs & appareils" en Retail, simple "autre" sur Forever)
    if (not typed or subClassID == SUB.explosive) and not tags.healthstone and IsWeaponEnhancement(itemID) then
      tags.enhancement = true
      tags.explosive = nil
    end
    if tags.healthstone then tags.potion = nil end
  end
  -- Teleportations : toutes classes d'objets (une bague ou une cape du sac s'equipe au clic)
  if not next(tags) and HasUseSpell(itemID) and IsTeleport(itemID) then tags.teleport = true end
  -- Gadgets : tout objet utilisable du sac qu'aucune autre categorie ne prend. Hors armes / armures (bijoux et
  -- equipements a "Utiliser" ne s'utilisent qu'equipes) et recettes (apprises une fois).
  if not next(tags) and HasUseSpell(itemID) and not GADGET_EXCLUDED_CLASS[classID] and not IsCraftingReagent(itemID) then
    tags.gadget = true
  end
  return tags
end

-- Configuration ----------------------------------------------------------------------------------
local function Cfg() return ns.GetCfg("extraBars") or {} end
local function BarCfg(i)
  local c = Cfg()
  return c.bars and c.bars[i]
end
ExtraBars.BarCfg = BarCfg

-- Réglages copiables d'une barre à l'autre : tout sauf l'activation, les tags et la position
local NOT_COPIED = { enabled = true, tags = true, blacklist = true, whitelist = true, x = true, y = true }
function ExtraBars.CopySettings(from, to)
  local src, dst = BarCfg(from), BarCfg(to)
  if not (src and dst) or from == to then return end
  for k, v in pairs(src) do
    if not NOT_COPIED[k] then dst[k] = type(v) == "table" and CopyTable(v) or v end
  end
end

-- Blacklist propre à chaque barre : bc.blacklist[itemID] = true
function ExtraBars.Blacklist(bc)
  if not bc then return {} end
  bc.blacklist = bc.blacklist or {}
  return bc.blacklist
end

-- Whitelist propre a chaque barre : bc.whitelist[itemID] = true. Un objet de la whitelist present dans les sacs
-- est affiche quels que soient les tags coches (objets que la detection automatique rate : pierres a aiguiser...),
-- en tete de barre. La blacklist reste prioritaire.
function ExtraBars.Whitelist(bc)
  if not bc then return {} end
  bc.whitelist = bc.whitelist or {}
  return bc.whitelist
end

-- Ancienne blacklist commune (ns.DB.extraBars.blacklist) : recopiée dans chaque barre, une fois
local function MigrateBlacklist()
  local c = ns.DB and ns.DB.extraBars
  local old = c and c.blacklist
  if not old then return end
  for _, bc in ipairs(c.bars or {}) do
    local bl = ExtraBars.Blacklist(bc)
    for id in pairs(old) do bl[id] = true end
  end
  c.blacklist = nil
end

-- Scan des sacs commun a toutes les barres : { itemID, tags } par objet (un exemplaire par itemID), refait seulement
-- quand bagGen change. bagItems : objets des sacs et equipes, filtre de GET_ITEM_INFO_RECEIVED (cf. evenements).
local bagGen = 0
local bagItems = {}
local scanGen, scanList = -1, nil
local scanHash, scanLockbox   -- empreinte des sacs au dernier scan, coffre verrouille present (cf. BagsChanged)

-- Empreinte des sacs et de l'equipement (itemID par emplacement), sans allocation
local function BagHash()
  local h = 0
  for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      h = (h * 31 + (C_Container.GetContainerItemID(bag, slot) or 0) + slot) % 2147483647
    end
  end
  for invSlot = 1, 19 do h = (h * 31 + (GetInventoryItemID("player", invSlot) or 0)) % 2147483647 end
  return h
end

-- BAG_UPDATE_DELAYED / PLAYER_EQUIPMENT_CHANGED tombent aussi sans changement (changement de zone...) : rescan
-- seulement si un objet a change de place. Coffre verrouille dans les sacs : toujours (crochete, il garde son itemID).
local function BagsChanged()
  if not scanList or scanLockbox then return true end
  return BagHash() ~= scanHash
end
local function ScanBags()
  if scanGen == bagGen and scanList then return scanList end
  local list, seen = {}, {}
  local lockbox = false
  wipe(bagItems)
  for bag = 0, (NUM_TOTAL_EQUIPPED_BAG_SLOTS or 5) do
    for slot = 1, C_Container.GetContainerNumSlots(bag) do
      local itemID = C_Container.GetContainerItemID(bag, slot)
      if itemID then bagItems[itemID] = true end
      -- Coffre verrouille : ecarte sans marquer l'objet, un exemplaire deja crochete plus loin reste pris
      local info = itemID and not seen[itemID] and C_Container.GetContainerItemInfo(bag, slot)
      if info and info.hasLoot and IsLockedBox(bag, slot) then lockbox = true; itemID = nil end
      if itemID and not seen[itemID] then
        seen[itemID] = true
        list[#list + 1] = { itemID = itemID, tags = ItemTags(itemID, bag, slot) }
      end
    end
  end
  for invSlot = 1, 19 do
    local itemID = GetInventoryItemID("player", invSlot)
    if itemID then bagItems[itemID] = true end
  end
  scanGen, scanList = bagGen, list
  scanHash, scanLockbox = BagHash(), lockbox
  return list
end

-- Collecte des objets d'une barre : liste { itemID, invSlot? }, dans l'ordre des tags
local function Collect(bc)
  local blacklist = ExtraBars.Blacklist(bc)
  local whitelist = ExtraBars.Whitelist(bc)
  local wanted = bc and bc.tags or {}
  local rank, entries, seen = {}, {}, {}
  for i, tag in ipairs(ExtraBars.TAGS) do if wanted[tag] then rank[tag] = i end end

  local function Add(entry, tags, forced)
    local best = forced and 0 or nil   -- whitelist : toujours affiche, en tete
    for tag in pairs(tags) do
      if rank[tag] and (not best or rank[tag] < best) then best = rank[tag] end
    end
    if best then entry.rank = best; entries[#entries + 1] = entry end
  end

  for _, e in ipairs(ScanBags()) do
    local itemID = e.itemID
    if not blacklist[itemID] then
      seen[itemID] = true
      Add({ itemID = itemID }, e.tags, whitelist[itemID])
    end
  end
  -- Equipement porte utilisable (bijoux, mais aussi casque, bague, cape... a effet "Utiliser") ; un objet porte de la
  -- whitelist est affiche meme sans ce tag. Les objets qui teleportent (hors bijoux) restent dans leur categorie.
  for invSlot = 1, 19 do
    local itemID = GetInventoryItemID("player", invSlot)
    local forced = itemID and whitelist[itemID]
    if itemID and (wanted.trinket or forced) and not seen[itemID] and not blacklist[itemID] and HasUseSpell(itemID)
       and (forced or invSlot == 13 or invSlot == 14 or not (wanted.teleport and IsTeleport(itemID))) then
      seen[itemID] = true
      Add({ invSlot = invSlot, itemID = itemID }, { trinket = true }, forced)
    end
  end
  -- Equipement porte qui teleporte (bague, cape, tabard...) ; les bijoux equipes restent dans leur categorie
  if wanted.teleport then
    for invSlot = 1, 19 do
      local itemID = GetInventoryItemID("player", invSlot)
      if itemID and invSlot ~= 13 and invSlot ~= 14 and not seen[itemID] and not blacklist[itemID]
         and HasUseSpell(itemID) and IsTeleport(itemID) then
        seen[itemID] = true
        Add({ invSlot = invSlot, itemID = itemID }, { teleport = true })
      end
    end
  end
  table.sort(entries, function(a, b)
    if a.rank ~= b.rank then return a.rank < b.rank end
    if a.invSlot or b.invSlot then return (a.invSlot or 0) < (b.invSlot or 0) end
    return a.itemID > b.itemID
  end)
  return entries
end

-- Cache du scan des sacs : invalidé par les events de sacs / équipement / données d'objet
-- (bagGen) ou un changement de tags. Sans lui, chaque tick d'un slider du GUI re-scannait
-- tous les sacs pour les 5 barres (+ l'aperçu) : chute de FPS et RAM qui s'envole.
local collectCache = setmetatable({}, { __mode = "k" }) -- [bc] = { gen, sig, entries }
local function TagSig(bc)
  local t = bc and bc.tags
  if not t then return "" end
  local sig = ""
  for _, tag in ipairs(ExtraBars.TAGS) do
    if t[tag] then sig = sig .. tag .. "," end
  end
  return sig
end
local function CollectCached(bc)
  if not bc then return Collect(bc) end
  local c, sig = collectCache[bc], TagSig(bc)
  if c and c.gen == bagGen and c.sig == sig then return c.entries end
  local entries = Collect(bc)
  collectCache[bc] = { gen = bagGen, sig = sig, entries = entries }
  return entries
end
ExtraBars.Collect = CollectCached

function ExtraBars.SetBlacklisted(bc, itemID, on)
  if not bc then return end
  ExtraBars.Blacklist(bc)[itemID] = on and true or nil
  bagGen = bagGen + 1
  ExtraBars.Layout()
end

function ExtraBars.SetWhitelisted(bc, itemID, on)
  if not bc then return end
  ExtraBars.Whitelist(bc)[itemID] = on and true or nil
  bagGen = bagGen + 1
  ExtraBars.Layout()
end

-- Apparence d'un bouton (partagée avec l'aperçu du GUI) ------------------------------------------
-- Coordonnées de texture : rognage optionnel des bords, puis recadrage au ratio du bouton pour que
-- l'icône ne soit jamais déformée sur un bouton non carré.
function ExtraBars.IconTexCoord(w, h, zoom)
  local l, r, t, b = 0, 1, 0, 1
  if zoom ~= false then l, r, t, b = 0.08, 0.92, 0.08, 0.92 end
  if w > h then
    local cut = ((b - t) - (b - t) * h / w) / 2
    t, b = t + cut, b - cut
  elseif h > w then
    local cut = ((r - l) - (r - l) * w / h) / 2
    l, r = l + cut, r - cut
  end
  return l, r, t, b
end

-- Crée les régions visuelles d'un bouton (secure = bouton d'action réel, sinon aperçu du GUI)
function ExtraBars.CreateVisual(parent, name, secure)
  local b = CreateFrame(secure and "Button" or "Frame", name, parent, secure and "SecureActionButtonTemplate" or nil)
  b.icon = b:CreateTexture(nil, "ARTWORK")
  b.icon:SetAllPoints()
  b.border = CreateFrame("Frame", nil, b, "BackdropTemplate")
  b.border:SetPoint("TOPLEFT", -1, 1)
  b.border:SetPoint("BOTTOMRIGHT", 1, -1)
  b.border:SetBackdrop({ edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  b.cooldown = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
  b.cooldown:SetAllPoints()
  b.cooldown:SetDrawEdge(false)
  -- Textes sur un calque AU-DESSUS du balayage du cooldown (sinon recouverts). L'anneau "SLUG"
  -- (ARTWORK) reste sous le texte (OVERLAY) : à l'envers, il noircissait tout le chiffre.
  b.textFrame = CreateFrame("Frame", nil, b)
  b.textFrame:SetAllPoints()
  b.textFrame:SetFrameLevel(b.cooldown:GetFrameLevel() + 2)
  b.count = b.textFrame:CreateFontString(nil, "OVERLAY")
  b.countSlug = ns.CreateSlugRing(b.textFrame, b.count, "ARTWORK")
  b.hotkey = b.textFrame:CreateFontString(nil, "OVERLAY")
  b.hotkeySlug = ns.CreateSlugRing(b.textFrame, b.hotkey, "ARTWORK")
  return b
end

local function StyleText(fs, ring, bc, prefix)
  ns.ApplyTextOutlineStyle(fs, ring, bc[prefix .. "Font"] or DEFAULT_FONT, bc[prefix .. "Size"] or 12,
    bc[prefix .. "Outline"] or "OUTLINE", true)
  fs:SetTextColor(unpack(bc[prefix .. "Color"] or { 1, 1, 1, 1 }))
  local pt = bc[prefix .. "Point"] or "BOTTOMRIGHT"
  fs:ClearAllPoints()
  fs:SetPoint(pt, fs:GetParent(), pt, bc[prefix .. "OffsetX"] or 0, bc[prefix .. "OffsetY"] or 0)
end

-- Arrière-plan de barre (réelle ou aperçu) ----------------------------------------------------------
-- 9-slice maison : les coins gardent bgEdge px quelle que soit la forme de la barre, donc un bord
-- flou ou grunge reste régulier sur une barre très large. `cut` = part de la texture dans un coin.
local BG_DIR = "Interface\\AddOns\\AishCore\\Media\\UI\\"
ExtraBars.BG_TEXTURES = {
  { value = "solid",      file = "Interface\\Buttons\\WHITE8x8",       cut = 0.25 },
  { value = "soft",       file = BG_DIR .. "ExtraBarSoft.tga",       cut = 0.25 },
  { value = "grunge",     file = BG_DIR .. "IconGrungeMask.png",     cut = 0.3 },
  { value = "grungeSoft", file = BG_DIR .. "ExtraBarGrungeSoft.tga", cut = 0.3 },
}
local BG_BY_KEY = {}
for _, d in ipairs(ExtraBars.BG_TEXTURES) do BG_BY_KEY[d.value] = d end
local BG_EDGE_FILE = "Interface\\Buttons\\WHITE8x8"
local BG_UV = { 0, 0, 0, 0 }

local function CreateBackground(holder)
  local bg = CreateFrame("Frame", nil, holder, "BackdropTemplate")
  bg:SetFrameLevel(holder:GetFrameLevel()) -- les boutons (niveau +1) passent devant
  bg.parts = {}
  for k = 1, 9 do bg.parts[k] = bg:CreateTexture(nil, "BACKGROUND") end
  bg.edge = CreateFrame("Frame", nil, bg, "BackdropTemplate")
  bg.edge:SetAllPoints()
  holder.__bg = bg
  return bg
end

-- `w`, `h` : taille du contenu (grille de boutons) ; `show` = false force le masquage (barre vide)
function ExtraBars.StyleBackground(holder, bc, w, h, show)
  local bg = holder.__bg
  if not (bc and bc.bgEnabled and show ~= false) then
    if bg then bg:Hide() end
    return
  end
  bg = bg or CreateBackground(holder)
  local px, py = bc.bgPadX or 6, bc.bgPadY or 6
  local bw, bh = w + 2 * px, h + 2 * py
  bg:ClearAllPoints()
  bg:SetPoint("TOPLEFT", holder, "TOPLEFT", -px, py)
  bg:SetSize(bw, bh)

  local def = BG_BY_KEY[bc.bgTexture] or BG_BY_KEY.soft
  local e = math.max(0, math.min(bc.bgEdge or 16, bw / 2, bh / 2))
  local c = def.cut
  local xs, ys = { 0, e, bw - e, bw }, { 0, e, bh - e, bh }
  BG_UV[1], BG_UV[2], BG_UV[3], BG_UV[4] = 0, c, 1 - c, 1
  local col = bc.bgColor or { 0, 0, 0, 0.6 }
  -- bgFlipH / bgFlipV : image en miroir (variation des textures des Barres d'action), chaque morceau prend
  -- le morceau oppose de la texture, retourne
  local fh, fv = bc.bgFlipH, bc.bgFlipV
  local k = 0
  for row = 1, 3 do
    for cl = 1, 3 do
      k = k + 1
      local t = bg.parts[k]
      local tw, th = xs[cl + 1] - xs[cl], ys[row + 1] - ys[row]
      if tw < 0.5 or th < 0.5 then
        t:Hide()
      else
        t:SetTexture(def.file)
        local sc, sr = fh and (4 - cl) or cl, fv and (4 - row) or row
        local l, r, tp, bt = BG_UV[sc], BG_UV[sc + 1], BG_UV[sr], BG_UV[sr + 1]
        if fh then l, r = r, l end
        if fv then tp, bt = bt, tp end
        t:SetTexCoord(l, r, tp, bt)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", bg, "TOPLEFT", xs[cl], -ys[row])
        t:SetSize(tw, th)
        t:SetVertexColor(col[1], col[2], col[3], col[4] or 1)
        t:Show()
      end
    end
  end

  local bs = bc.bgBorderSize or 0
  if bs > 0 then
    -- bgBorderPixel : epaisseur en pixels physiques, contour net (saisie du tchat)
    if bc.bgBorderPixel and ns.SetPixelBackdrop then
      ns.SetPixelBackdrop(bg.edge, bs)
      bg.edge.__size = nil
    elseif bg.edge.__size ~= bs or bg.edge.__pxEdge then
      bg.edge:SetBackdrop({ edgeFile = BG_EDGE_FILE, edgeSize = bs })
      bg.edge.__size, bg.edge.__pxEdge = bs, nil
    end
    bg.edge:SetBackdropBorderColor(unpack(bc.bgBorderColor or { 0, 0, 0, 1 }))
    bg.edge:Show()
  else
    bg.edge:Hide()
  end
  bg:Show()
end

-- Taille, icône, bordure, cooldown et textes d'un bouton (réel ou aperçu)
function ExtraBars.StyleButton(b, bc, w, h)
  w, h = w or bc.buttonWidth or 32, h or bc.buttonHeight or 32
  b:SetSize(w, h)
  b.icon:SetTexCoord(ExtraBars.IconTexCoord(w, h, bc.iconZoom))
  b.border:SetShown(bc.showBorder ~= false)
  b.border:SetBackdropBorderColor(unpack(bc.borderColor or { 0, 0, 0, 1 }))
  b.cooldown:SetHideCountdownNumbers(bc.showCooldownNumbers == false)
  b.cooldown:SetSwipeColor(0, 0, 0, bc.swipeAlpha or 0.7)
  local cdText = b.cooldown.GetCountdownFontString and b.cooldown:GetCountdownFontString()
  if cdText then
    -- Le compte à rebours natif ne connaît pas l'anneau "SLUG" : contour simple à la place
    local outline = bc.cooldownOutline == "THICKOUTLINE" and "THICKOUTLINE" or "OUTLINE"
    pcall(cdText.SetFont, cdText, bc.cooldownFont or DEFAULT_FONT, bc.cooldownSize or 12, outline)
    cdText:SetTextColor(unpack(bc.cooldownColor or { 1, 1, 1, 1 }))
  end
  StyleText(b.count, b.countSlug, bc, "count")
  b.count:SetShown(bc.showCount ~= false)
  StyleText(b.hotkey, b.hotkeySlug, bc, "keybind")
  b.hotkey:SetShown(bc.showKeybind ~= false)
end

-- Raccourcis clavier ---------------------------------------------------------------------------------
_G.BINDING_HEADER_AISHCOREEXTRABARS = "AishCore - " .. L["SETTINGS_CAT_EXTRA_BARS"]
for i = 1, NUM_BARS do
  for j = 1, NUM_BINDINGS do
    _G["BINDING_NAME_CLICK AishCoreExtraBar" .. i .. "Button" .. j .. ":LeftButton"] =
      string.format(L["EXTRABARS_BINDING_NAME"], i, j)
  end
end

-- Texte court d'un raccourci : "SHIFT-F" -> "SF", "BUTTON4" -> "M4"
function ExtraBars.ShortKey(key)
  if not key then return "" end
  key = key:gsub("SHIFT%-", "S"):gsub("CTRL%-", "C"):gsub("ALT%-", "A"):gsub("META%-", "M")
  key = key:gsub("BUTTON", "M"):gsub("MOUSEWHEELUP", "MWU"):gsub("MOUSEWHEELDOWN", "MWD")
  key = key:gsub("NUMPAD", "N"):gsub("SPACE", "Spc")
  return key
end

local function KeybindText(i, j)
  if j > NUM_BINDINGS then return "" end
  return ExtraBars.ShortKey(GetBindingKey("CLICK AishCoreExtraBar" .. i .. "Button" .. j .. ":LeftButton"))
end

-- Boutons ----------------------------------------------------------------------------------------
local bars = {}
local pendingLayout = false
local dragUnlocked = false

local function CreateButton(bar, i, j)
  local b = ExtraBars.CreateVisual(bar, "AishCoreExtraBar" .. i .. "Button" .. j, true)
  b:RegisterForClicks("AnyUp", "AnyDown")
  b.barIndex, b.buttonIndex = i, j
  local hl = b:CreateTexture(nil, "HIGHLIGHT")
  hl:SetAllPoints()
  hl:SetColorTexture(1, 1, 1, 0.15)
  b:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    if ns.TooltipKind then ns.TooltipKind(self, "spell") end   -- type d'infobulle (Modules/Tooltips.lua)
    if self.invSlot then GameTooltip:SetInventoryItem("player", self.invSlot)
    elseif self.itemID then GameTooltip:SetItemByID(self.itemID) end
    GameTooltip:Show()
  end)
  b:SetScript("OnLeave", function() GameTooltip:Hide() end)
  return b
end

-- Transition d'opacite a l'apparition / disparition d'une barre (visibilite combat / hors combat / blesse) -----
-- Le pilote d'etat securise affiche et cache la barre d'un coup (seule facon de le faire en combat). On
-- accroche donc OnShow (fondu d'entree) et OnHide (fantome non securise qui s'estompe a la place de la barre).
local VIS_FADE_IN, VIS_FADE_OUT = 0.2, 0.25
local fadeJobs = {}
local fadeDriver = CreateFrame("Frame")
fadeDriver:Hide()
fadeDriver:SetScript("OnUpdate", function(self)
  local now = GetTime()
  for obj, j in pairs(fadeJobs) do
    local p = (now - j.t0) / j.dur
    if p >= 1 then
      fadeJobs[obj] = nil
      obj:SetAlpha(j.to)
      if j.done then j.done(obj) end
    else
      obj:SetAlpha(j.from + (j.to - j.from) * p)
    end
  end
  if not next(fadeJobs) then self:Hide() end
end)
local function StartFade(obj, from, to, dur, done)
  fadeJobs[obj] = { t0 = GetTime(), dur = dur, from = from, to = to, done = done }
  obj:SetAlpha(from)
  fadeDriver:Show()
end

-- Copie visuelle (icones seulement) de la barre qui vient de se cacher, estompee puis masquee
local function SpawnGhost(bar, alpha)
  local g = bar._ghost
  if not g then
    g = CreateFrame("Frame", nil, UIParent)
    g:EnableMouse(false)
    g.tex = {}
    bar._ghost = g
  end
  g:SetFrameStrata(bar:GetFrameStrata())
  g:SetFrameLevel(bar:GetFrameLevel())
  g:SetSize(bar:GetWidth(), bar:GetHeight())
  g:ClearAllPoints()
  local pt, rel, rp, x, y = bar:GetPoint(1)
  if not pt then return end
  g:SetPoint(pt, rel, rp, x, y)
  local n = 0
  for _, b in ipairs(bar.buttons) do
    if b:IsShown() and b.icon then  -- drapeau propre du bouton : reste vrai quand c'est le parent qui se cache
      n = n + 1
      local t = g.tex[n]
      if not t then t = g:CreateTexture(nil, "ARTWORK"); g.tex[n] = t end
      t:SetTexture(b.icon:GetTexture())
      t:SetTexCoord(b.icon:GetTexCoord())
      t:SetSize(b:GetWidth(), b:GetHeight())
      local bp, _, brp, bx, by = b:GetPoint(1)
      t:ClearAllPoints()
      t:SetPoint(bp or "TOPLEFT", g, brp or "TOPLEFT", bx or 0, by or 0)
      t:Show()
    end
  end
  for k = n + 1, #g.tex do g.tex[k]:Hide() end
  if n == 0 then g:Hide(); return end
  g:Show()
  StartFade(g, alpha, 0, VIS_FADE_OUT, function(o) o:Hide() end)
end

local function GetBar(i)
  local bar = bars[i]
  if bar then return bar end
  bar = CreateFrame("Frame", "AishCoreExtraBar" .. i, UIParent, "SecureHandlerStateTemplate")
  bar:SetSize(1, 1)
  bar:SetMovable(true)
  bar:SetClampedToScreen(true)
  bar.buttons = {}
  -- Poignée de déplacement (affichée seulement quand le placement est déverrouillé)
  bar.mover = CreateFrame("Frame", nil, bar, "BackdropTemplate")
  bar.mover:SetAllPoints()
  bar.mover:SetFrameLevel(bar:GetFrameLevel() + 20)
  bar.mover:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  bar.mover:SetBackdropColor(0.2, 0.6, 1, 0.25)
  bar.mover:SetBackdropBorderColor(0.35, 0.75, 1, 0.9)
  bar.mover.label = bar.mover:CreateFontString(nil, "OVERLAY")
  bar.mover.label:SetFont(DEFAULT_FONT, 11, "OUTLINE")
  bar.mover.label:SetPoint("BOTTOM", bar.mover, "TOP", 0, 3)
  bar.mover:EnableMouse(true)
  bar.mover:RegisterForDrag("LeftButton")
  if ns.Nudge then ns.Nudge.Attach(bar.mover, bar, "extraBars") end   -- fleches = deplacement au pixel
  bar.mover:SetScript("OnDragStart", function() if not InCombatLockdown() then bar:StartMoving() end end)
  bar.mover:SetScript("OnDragStop", function()
    bar:StopMovingOrSizing()
    local bc = BarCfg(i)
    if not bc then return end
    local cx, cy = bar:GetCenter()
    local ux, uy = UIParent:GetCenter()
    local scale = bar:GetEffectiveScale() / UIParent:GetEffectiveScale()
    -- x = coordonnee du POINT D'ANCRAGE de la barre (bord gauche, bord droit ou centre), y = centre
    local a = bc.anchor or "CENTER"
    local px = (a == "LEFT" and bar:GetLeft()) or (a == "RIGHT" and bar:GetRight()) or cx
    bc.x = math.floor(px * scale - ux + 0.5)
    bc.y = math.floor(cy * scale - uy + 0.5)
    bar:ClearAllPoints()
    bar:SetPoint(a, UIParent, "CENTER", bc.x, bc.y)
  end)
  bar.mover:Hide()

  bar:HookScript("OnShow", function(self)
    if dragUnlocked or self._skipFade then return end
    -- Le fantome de la disparition precedente s'efface net
    if self._ghost then fadeJobs[self._ghost] = nil; self._ghost:Hide() end
    local target = self:GetAlpha()
    if target <= 0.01 then return end
    self._fading = true
    StartFade(self, 0, target, VIS_FADE_IN, function(b) b._fading = nil end)
  end)
  bar:HookScript("OnHide", function(self)
    fadeJobs[self] = nil
    self._fading = nil
    self._combatEnded = nil
    if dragUnlocked or self._skipFade then return end
    local bc = self.__cfg
    if not bc then return end
    local alpha = self:GetAlpha()
    -- Opacite de repos pour la prochaine apparition (un fondu interrompu laisserait une valeur partielle)
    self:SetAlpha(bc.mouseover and (bc.mouseoverAlpha or 0) or (bc.alpha or 1))
    if alpha > 0.01 then SpawnGhost(self, alpha) end
  end)

  bars[i] = bar
  return bar
end

function ExtraBars.GetBarFrame(i) return bars[i] end

-- Change l'ancrage d'une barre SANS la deplacer a l'ecran : x est converti vers le nouveau point d'ancrage.
function ExtraBars.SetAnchor(i, newAnchor)
  local bc = BarCfg(i)
  if not bc then return end
  local old = bc.anchor or "CENTER"
  if old == newAnchor then return end
  local bar = bars[i]
  local w = (bar and bar:GetWidth()) or 0
  local cx = (old == "LEFT" and (bc.x or 0) + w / 2) or (old == "RIGHT" and (bc.x or 0) - w / 2) or (bc.x or 0)
  bc.x = math.floor((newAnchor == "LEFT" and cx - w / 2) or (newAnchor == "RIGHT" and cx + w / 2) or cx + 0.5)
  bc.anchor = newAnchor
end

-- Bandages : pas de cooldown d'objet, c'est le debuff "Bandage appliqué récemment" qui bloque la
-- réutilisation. On affiche sa durée sur l'icône (option bandageCooldown de la barre).
local RECENTLY_BANDAGED = 11196
local BANDAGE_SUB = SUB.bandage

local function IsBandage(b)
  if b._bandageFor ~= b.itemID then
    b._bandageFor = b.itemID
    local _, _, _, _, _, classID, subClassID = C_Item.GetItemInfoInstant(b.itemID)
    b._isBandage = (classID == CONSUMABLE and subClassID == BANDAGE_SUB) or false
    -- Sort du bandage : sert a reperer sa pose en combat (cf. OnBandageChannel)
    local okS, _, sid = pcall(C_Item.GetItemSpell, b.itemID)
    b._bandageSpell = okS and sid or nil
  end
  return b._isBandage
end

-- Debuff connu : en combat, sa lecture echoue (valeurs secretes) et le swipe retombait sur le cooldown de l'objet
-- (nul), d'ou un timer efface en entrant en combat. On retient donc sa fin, lue hors combat ou deduite de la pose.
local BANDAGE_DEBUFF_DUR = 60
local bandageStart, bandageDur = 0, 0

-- true si le swipe du debuff a ete pose
local function ShowBandageCooldown(b)
  local bc = b.__bc
  if bc and bc.bandageCooldown == false then return false end
  local okA, aura = pcall(C_UnitAuras.GetPlayerAuraBySpellID, RECENTLY_BANDAGED)
  if okA and aura then
    pcall(function()   -- valeurs lisibles (hors combat) : memorisees
      if aura.duration > 0 then bandageStart, bandageDur = aura.expirationTime - aura.duration, aura.duration end
    end)
    -- Objet de duree natif (valeurs secretes en combat), sinon calcul depuis l'expiration
    if C_UnitAuras.GetAuraDuration and aura.auraInstanceID then
      local okD, dur = pcall(C_UnitAuras.GetAuraDuration, "player", aura.auraInstanceID)
      if okD and dur and pcall(b.cooldown.SetCooldownFromDurationObject, b.cooldown, dur) then return true end
    end
    if pcall(function() b.cooldown:SetCooldown(aura.expirationTime - aura.duration, aura.duration) end) then return true end
  end
  -- Debuff illisible (combat) mais connu et pas encore termine : on garde son timer
  if bandageDur > 0 and GetTime() < bandageStart + bandageDur then
    pcall(b.cooldown.SetCooldown, b.cooldown, bandageStart, bandageDur)
    return true
  end
  return false
end

-- Compteurs et cooldowns : non protégés, mis à jour aussi en combat
local function RefreshButtonState(b)
  if not b.itemID then return end
  if b.invSlot then
    b.count:SetText("")
    local start, duration = GetInventoryItemCooldown("player", b.invSlot)
    pcall(b.cooldown.SetCooldown, b.cooldown, start or 0, duration or 0)
  else
    local count = C_Item.GetItemCount(b.itemID, false, true) or 0
    b.count:SetText(count > 1 and count or "")
    b.icon:SetDesaturated(count == 0)
    if IsBandage(b) and ShowBandageCooldown(b) then return end
    local start, duration = C_Container.GetItemCooldown(b.itemID)
    pcall(b.cooldown.SetCooldown, b.cooldown, start or 0, duration or 0)
  end
end

local function RefreshStates()
  for _, bar in pairs(bars) do
    for _, b in ipairs(bar.buttons) do
      if b:IsShown() then RefreshButtonState(b) end
    end
  end
end

local function RefreshKeybinds()
  for i, bar in pairs(bars) do
    for j, b in ipairs(bar.buttons) do b.hotkey:SetText(KeybindText(i, j)) end
  end
end

-- Grille : colonnes / rangées pour n boutons
function ExtraBars.GridSize(bc, n)
  local per = math.max(1, math.min(bc.buttonsPerRow or 12, math.max(n, 1)))
  local lines = math.max(1, math.ceil(n / per))
  if bc.vertical then return lines, per, per end
  return per, lines, per
end

-- Position (colonne, rangée) du bouton idx depuis le coin de départ
function ExtraBars.GridCell(bc, idx, cols, rows, per)
  local major, minor = (idx - 1) % per, math.floor((idx - 1) / per)
  local col, row
  if bc.vertical then col, row = minor, major else col, row = major, minor end
  local corner = bc.startCorner or "TOPLEFT"
  if corner:find("RIGHT") then col = cols - 1 - col end
  if corner:find("BOTTOM") then row = rows - 1 - row end
  return col, row
end

-- Blesse : meme notion que le cercle de vie hors combat (HealthCircle.IsPlayerInjured). En combat
-- la barre est affichee de toute facon, ce verdict ne sert qu'hors combat.
local function PlayerInjured()
  local HC = ns.Modules and ns.Modules.HealthCircle
  return HC and HC.IsPlayerInjured and HC.IsPlayerInjured() or false
end

local function VisibilityDriver(bc)
  local base = "[petbattle][vehicleui] hide; "
  if bc.visibility == "injured" then
    return base .. "[combat] show; " .. (PlayerInjured() and "show" or "hide")
  end
  if bc.visibility == "combat" then return base .. "[combat] show; hide" end
  -- "Hors combat" : jamais cachee par le pilote (une barre cachee ne se survole plus) ; en combat elle passe a
  -- l'opacite 0 et le survol la fait reapparaitre (cf. HoverLow)
  if bc.visibility == "nocombat" then return base .. "show" end
  return base .. "show"
end

-- Barres "en combat seulement" : le pilote d'etat securise ([combat] = UnitAffectingCombat) ne les cache que
-- quelques secondes APRES la fin reelle du combat (le drapeau de combat traine). On les estompe donc des la
-- sortie de verrou (PLAYER_REGEN_ENABLED) par l'opacite seule (non protegee) ; le pilote finit par les cacher,
-- et une reprise de combat les ramene a leur opacite normale.
local inCombat = InCombatLockdown() and true or false

-- Opacite basse du survol, ou nil si la barre n'est pas en mode survol : barre "hors combat" en combat (0),
-- sinon l'option Survol
local function HoverLow(bc)
  if bc.visibility == "nocombat" and inCombat then return 0 end
  if bc.mouseover then return bc.mouseoverAlpha or 0 end
end

local StartHover
local function FadeCombatBars(ended)
  if dragUnlocked then return end
  for _, bar in pairs(bars) do
    local bc = bar.__cfg
    if bc and bc.visibility == "nocombat" and bar:IsShown() then
      if ended then
        -- Fin du combat : retour a l'opacite normale (le mode Survol garde la main sur la sienne)
        if not bc.mouseover then
          bar._fading = true
          StartFade(bar, bar:GetAlpha(), bc.alpha or 1, VIS_FADE_IN, function(b) b._fading = nil end)
        end
      else
        StartHover()
      end
    end
    if bc and bc.visibility == "combat" and bar:IsShown() then
      if ended then
        if not bar._combatEnded then
          bar._combatEnded = true
          bar._fading = true
          StartFade(bar, bar:GetAlpha(), 0, VIS_FADE_OUT, function(b) b._fading = nil end)
        end
      elseif bar._combatEnded then
        bar._combatEnded = nil
        local rest = bc.mouseover and (bc.mouseoverAlpha or 0) or (bc.alpha or 1)
        bar._fading = true
        StartFade(bar, bar:GetAlpha(), rest, VIS_FADE_IN, function(b) b._fading = nil end)
      end
    end
  end
end

-- Mode "blesse ou en combat" : reevalue hors combat quand la vie change (le pilote de visibilite
-- ne sait pas tester la vie, il est reenregistre avec la valeur courante).
local function RefreshInjuredVisibility()
  if InCombatLockdown() or dragUnlocked then return end
  for _, bar in pairs(bars) do
    local bc = bar.__cfg
    if bc and bc.visibility == "injured" then
      local injured = PlayerInjured()
      if bar._injured ~= injured then
        bar._injured = injured
        RegisterStateDriver(bar, "visibility", VisibilityDriver(bc))
      end
    end
  end
end

-- Le verdict "blesse" expire sans evenement (delai sans variation de vie) : reverifier apres.
local function CheckInjuredSoon()
  RefreshInjuredVisibility()
  local cfg = ns.GetCfg("healthCircle")
  C_Timer.After(((cfg and cfg.hideDelay) or 1.5) + 0.2, RefreshInjuredVisibility)
end

-- Reconstruit une barre (hors combat uniquement)
local function LayoutBar(i)
  local bc = BarCfg(i)
  local bar = GetBar(i)
  local enabled = Cfg().enabled ~= false and bc and bc.enabled
  if not enabled then
    UnregisterStateDriver(bar, "visibility")
    bar._skipFade = true
    bar:Hide()
    bar._skipFade = nil
    if bar._ghost then fadeJobs[bar._ghost] = nil; bar._ghost:Hide() end
    return
  end

  local entries = CollectCached(bc)
  local shown = math.min(#entries, math.min(MAX_BUTTONS, bc.maxButtons or 12))
  -- Placement déverrouillé : une barre vide reste visible (un emplacement) pour pouvoir la déplacer
  local slots = (dragUnlocked and shown == 0) and 1 or shown
  local w, h, gap = bc.buttonWidth or 32, bc.buttonHeight or 32, bc.spacing or 4
  local cols, rows, per = ExtraBars.GridSize(bc, slots)

  for j = 1, math.max(shown, #bar.buttons) do
    local b = bar.buttons[j]
    local e = entries[j]
    if j <= shown then
      if not b then b = CreateButton(bar, i, j); bar.buttons[j] = b end
      b.itemID, b.invSlot = e.itemID, e.invSlot
      b.__bc = bc
      b:SetAttribute("type", "item")
      b:SetAttribute("item", e.invSlot and tostring(e.invSlot) or ("item:" .. e.itemID))
      b.icon:SetTexture(C_Item.GetItemIconByID(e.itemID) or PLACEHOLDER_ICON)
      ExtraBars.StyleButton(b, bc, w, h)
      b.hotkey:SetText(KeybindText(i, j))
      local col, row = ExtraBars.GridCell(bc, j, cols, rows, per)
      b:ClearAllPoints()
      b:SetPoint("TOPLEFT", bar, "TOPLEFT", col * (w + gap), -row * (h + gap))
      b:Show()
      RefreshButtonState(b)
    elseif b then
      b.itemID, b.invSlot = nil, nil
      b:SetAttribute("item", nil)
      b:Hide()
    end
  end

  local gw, gh = math.max(1, cols * w + (cols - 1) * gap), math.max(1, rows * h + (rows - 1) * gap)
  bar:SetSize(gw, gh)
  ExtraBars.StyleBackground(bar, bc, gw, gh, shown > 0 or dragUnlocked)
  bar:ClearAllPoints()
  -- Le point d'ancrage reste fixe : la barre grandit vers la droite (LEFT), la gauche (RIGHT) ou des deux cotes
  bar:SetPoint(bc.anchor or "CENTER", UIParent, "CENTER", bc.x or 0, bc.y or 0)
  bar.mover.label:SetText(ExtraBars.BarName(i, bc))
  bar.mover:SetShown(dragUnlocked)
  -- En mode survol, l'opacité appartient au fondu : la remettre à fond ferait clignoter la barre
  if (not bc.mouseover or dragUnlocked) and not bar._combatEnded then bar:SetAlpha(bc.alpha or 1) end
  bar.__cfg = bc
  if dragUnlocked then
    UnregisterStateDriver(bar, "visibility")
    bar:Show()
  else
    bar._injured = PlayerInjured()
    RegisterStateDriver(bar, "visibility", VisibilityDriver(bc))
  end
end

function ExtraBars.Layout()
  if InCombatLockdown() then pendingLayout = true; return end
  pendingLayout = false
  for i = 1, NUM_BARS do pcall(LayoutBar, i) end
end

-- Survol : fondu vers l'opacité cible (SetAlpha n'est pas protégé, fonctionne en combat).
-- Apparition rapide, disparition plus douce ; durées pour un fondu complet, en secondes.
local FADE_IN, FADE_OUT = 0.15, 0.4
local hoverFrame = CreateFrame("Frame")
local function UpdateHover(_, elapsed)
  local any = false
  for _, bar in pairs(bars) do
    local bc = bar.__cfg
    local low = bc and HoverLow(bc)
    if low and bar:IsShown() and not dragUnlocked and not bar._combatEnded then
      any = true
      local full = bc.alpha or 1
      local target = bar:IsMouseOver() and full or low
      local cur = bar:GetAlpha()
      if not bar._fading and cur ~= target then
        local span = math.max(math.abs(full - low), 0.01)
        local step = span * elapsed / (target > cur and FADE_IN or FADE_OUT)
        if math.abs(target - cur) <= step then
          cur = target
        elseif target > cur then
          cur = cur + step
        else
          cur = cur - step
        end
        bar:SetAlpha(cur)
      end
    end
  end
  if not any then
    hoverFrame:SetScript("OnUpdate", nil)
    hoverFrame.on = false
  end
end
StartHover = function()
  if hoverFrame.on then return end
  hoverFrame.on = true
  hoverFrame:SetScript("OnUpdate", UpdateHover)
end

function ExtraBars.ApplySettings()
  MigrateBlacklist()
  ExtraBars.Layout()
  for _, bar in pairs(bars) do
    if bar.__cfg and HoverLow(bar.__cfg) then StartHover(); break end
  end
end

-- Placement : affiche les poignées et toutes les barres actives (même vides) pour les déplacer
function ExtraBars.SetDragUnlocked(val)
  dragUnlocked = val and true or false
  ExtraBars.Layout()
end
function ExtraBars.IsDragUnlocked() return dragUnlocked end

-- Événements ---------------------------------------------------------------------------------------
local layoutQueued = false
local function QueueLayout()
  if layoutQueued then return end
  layoutQueued = true
  C_Timer.After(0.2, function() layoutQueued = false; ExtraBars.Layout() end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("BAG_UPDATE_DELAYED")
ev:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
ev:RegisterEvent("GET_ITEM_INFO_RECEIVED")
if C_Spell and C_Spell.RequestLoadSpellData then ev:RegisterEvent("SPELL_DATA_LOAD_RESULT") end
ev:RegisterEvent("BAG_UPDATE_COOLDOWN")
ev:RegisterUnitEvent("UNIT_AURA", "player")
ev:RegisterEvent("SPELL_UPDATE_COOLDOWN")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("UPDATE_BINDINGS")
ev:RegisterUnitEvent("UNIT_HEALTH", "player")
ev:RegisterUnitEvent("UNIT_MAXHEALTH", "player")
-- Bandage pose : le debuff commence avec la canalisation (lisible meme en combat, contrairement a l'aura)
ev:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
ev:SetScript("OnEvent", function(_, event, arg1, _, spellID)
  -- Sort d'un objet chargé : seuls ceux demandés par le tri relancent le scan (l'event vaut pour tout le client)
  if event == "SPELL_DATA_LOAD_RESULT" then
    if not pendingSpells[arg1] then return end
    pendingSpells[arg1] = nil
  end
  -- Donnees d'objet arrivees : event de tout le client (changement de zone : equipement des joueurs, PNJ...),
  -- seul un objet des sacs ou porte relance le scan
  if event == "GET_ITEM_INFO_RECEIVED" and scanList and not bagItems[arg1] then return end
  if event == "UNIT_SPELLCAST_CHANNEL_START" then
    if issecretvalue and issecretvalue(spellID) then return end
    for _, bar in pairs(bars) do
      for _, b in ipairs(bar.buttons) do
        if b.itemID and IsBandage(b) and b._bandageSpell == spellID then
          bandageStart, bandageDur = GetTime(), BANDAGE_DEBUFF_DUR
          RefreshStates()
          return
        end
      end
    end
    return
  end
  if event == "BAG_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_COOLDOWN" or event == "UNIT_AURA" then
    RefreshStates()
  elseif event == "UPDATE_BINDINGS" then
    RefreshKeybinds()
  elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
    CheckInjuredSoon()
  elseif event == "PLAYER_REGEN_DISABLED" then
    inCombat = true
    FadeCombatBars(false)
  elseif event == "PLAYER_REGEN_ENABLED" then
    inCombat = false
    FadeCombatBars(true)
    if pendingLayout then ExtraBars.Layout() end
    CheckInjuredSoon()
  elseif event == "PLAYER_ENTERING_WORLD" then
    ExtraBars.ApplySettings()
    -- Au chargement, la vie "change" (0 -> vie actuelle) : verdict "blesse" vrai quelques secondes, et aucun
    -- UNIT_HEALTH ne viendra le corriger a pleine vie -> reverifier une fois son delai ecoule
    CheckInjuredSoon()
  else
    -- Sacs / équipement / données d'objet arrivées : en combat, seuls les compteurs bougent
    if (event == "BAG_UPDATE_DELAYED" or event == "PLAYER_EQUIPMENT_CHANGED") and not BagsChanged() then
      RefreshStates()
      return
    end
    bagGen = bagGen + 1
    if InCombatLockdown() then pendingLayout = true; RefreshStates() else QueueLayout() end
  end
end)
