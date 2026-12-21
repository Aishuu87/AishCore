-- Modules/TooltipPanel.lua : infobulles redessinees (concepteur). Les lignes de l'infobulle de Blizzard sont lues,
-- classees par element (nom, niveau d'objet, stats, cout, description, niveau d'unite...), puis dessinees dans un
-- panneau d'AishCore selon un gabarit (Data/TooltipTemplates.lua, ou celui modifie dans le concepteur).
-- Types : objets (+ comparaisons), sorts / auras, unites. Notes : docs/TOOLTIP_DESIGNER.md.
-- La vraie infobulle reste affichee mais transparente (alpha 0) : garee, le jeu la ferme. Repli sur elle des qu'une
-- valeur lue est secrete, qu'une erreur survient, ou touche "infobulle Blizzard" enfoncee.
local addonName, ns = ...

local TP = {}
ns.TooltipPanel = TP
local L = ns.L

local WHITE   = "Interface\\Buttons\\WHITE8x8"
local CIRCLE  = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"
local MEDIA   = "Interface\\AddOns\\AishCore\\Media\\UI\\"
local DOT     = " \194\183 "

local function TTm() return ns.Modules and ns.Modules.Tooltips end
local function Cfg() return ns.GetCfg("tooltips") or {} end
local function Sec(v) return ns.IsSecret(v) end

-------------------------------------------------------------------------------------------------------------------
-- Types d'infobulles pris en charge
-------------------------------------------------------------------------------------------------------------------
TP.KINDS = { "item", "spell", "unit", "mount", "toy", "pet", "petAbility" }
-- Collection (montures, jouets, mascottes) : trois types independants (gabarit propre), une seule activation
local ENABLE_KEY = { item = "designItems", spell = "designSpells", unit = "designUnits", mount = "designCollection",
  toy = "designCollection", pet = "designCollection", petAbility = "designCollection" }
TP.COLLECTION = {
  { key = "mount", label = "TTD_SUB_MOUNT", need = "C_MountJournal" },
  { key = "toy",   label = "TTD_SUB_TOY",   need = "C_ToyBox" },
  { key = "pet",   label = "TTD_SUB_PET",   need = "C_PetJournal" },
  { key = "petAbility", label = "TTD_SUB_PETABILITY", need = "C_PetBattles" },
}
function TP.IsCollection(kind) return kind == "mount" or kind == "toy" or kind == "pet" or kind == "petAbility" end
function TP.CollectionTabs()
  local out = {}
  for _, t in ipairs(TP.COLLECTION) do if _G[t.need] then out[#out + 1] = t end end
  return out
end
TP.ENABLE_KEY = ENABLE_KEY

local KIND_OF
-- Macro (bouton d'action avec une macro) : le jeu montre l'infobulle du sort ou de l'objet de #showtooltip
local function IsMacroType(t)
  local E = Enum and Enum.TooltipDataType
  return E and E.Macro ~= nil and t ~= nil and not Sec(t) and t == E.Macro
end
local function MacroKind(data)
  local dl = data and data.lines
  if Sec(dl) or type(dl) ~= "table" then return "spell" end
  local first = dl[1]
  local ty = type(first) == "table" and first.type
  local LTE = Enum and Enum.TooltipDataLineType
  if ty ~= nil and not Sec(ty) and LTE and LTE.ItemName ~= nil and ty == LTE.ItemName then return "item" end
  return "spell"
end
-- Macro : sort / objet reel (icone, couleur d'ecole, ID) ; le data.id d'une macro est son numero
local function MacroTarget(data)
  local idx = data and data.id
  if Sec(idx) or type(idx) ~= "number" then return end
  local okS, sp = pcall(GetMacroSpell or function() end, idx)
  if okS and type(sp) == "number" and not Sec(sp) then return "spell", sp end
  local okI, _, link = pcall(GetMacroItem or function() end, idx)
  if okI and type(link) == "string" and not Sec(link) then return "item", tonumber(link:match("item:(%d+)")) end
end
TP.IsMacroType, TP.MacroTarget = IsMacroType, MacroTarget

local function KindOf(t, data)
  if t == nil or Sec(t) then return nil end
  if IsMacroType(t) then return MacroKind(data) end
  if not KIND_OF then
    KIND_OF = {}
    local E = Enum and Enum.TooltipDataType or {}
    if E.Item ~= nil then KIND_OF[E.Item] = "item" end
    if E.Spell ~= nil then KIND_OF[E.Spell] = "spell" end
    if E.UnitAura ~= nil then KIND_OF[E.UnitAura] = "spell" end
    if E.Unit ~= nil then KIND_OF[E.Unit] = "unit" end
    -- Collection : jouet (lu comme un objet), monture (journal, liens : lue comme un sort), types a part
    if E.Toy ~= nil then KIND_OF[E.Toy] = "toy" end
    if E.Mount ~= nil then KIND_OF[E.Mount] = "mount" end
    -- Codex des mascottes (SetCompanionPet) : modele construit depuis C_PetJournal
    if E.CompanionPet ~= nil then KIND_OF[E.CompanionPet] = "pet" end
  end
  local k = KIND_OF[t]
  -- Journal des montures, barres d'action : la monture arrive comme le sort d'invocation -> type Monture
  if k == "spell" and type(data) == "table" and C_MountJournal and C_MountJournal.GetMountFromSpell then
    local id = data.id
    if type(id) == "number" and not Sec(id) then
      local ok, mid = pcall(C_MountJournal.GetMountFromSpell, id)
      if ok and mid ~= nil and not Sec(mid) then return "mount" end
    end
  end
  return k
end

function TP.Enabled(kind)
  local c = Cfg()
  if c.enabled ~= true then return false end
  if kind then return c[ENABLE_KEY[kind]] == true end
  for _, k in ipairs(TP.KINDS) do if c[ENABLE_KEY[k]] == true then return true end end
  return false
end

local function Copy(t)
  if type(t) ~= "table" then return t end
  local o = {}
  for k, v in pairs(t) do o[k] = Copy(v) end
  return o
end
TP.Copy = Copy

-- Gabarit pret d'apres sa cle (nil : celui choisi dans le profil)
function TP.Preset(kind, key)
  local list = ns.TooltipTemplates or {}
  key = key or Cfg().designPreset or "aish"
  for _, t in ipairs(list) do
    if t.key == key and t[kind] then return t[kind] end
  end
  return list[1] and list[1][kind]
end

-- Gabarit d'un type : celui du profil (concepteur), sinon le gabarit pret choisi
function TP.Template(kind)
  local c = Cfg()
  local own = c.designTemplates and c.designTemplates[kind]
  if type(own) == "table" and type(own.blocks) == "table" then return own end
  return TP.Preset(kind) or { blocks = {} }
end

-- Champs de l'objet cree d'une recette (liste en retrait du concepteur ; "other" = lignes non reconnues)
TP.RECIPE_SUBS = { "name", "ilvl", "itemType", "binding", "unique", "slot", "damage", "dps", "armor", "stats", "socket",
  "enchant", "equip", "use", "craftInfo", "setName", "setItem", "setBonus", "require", "transmog", "hint", "flavor",
  "other" }

-- Recettes : disposition propre (ordre, zones, separateurs, colonnes, champs masques, espaces) dans
-- tpl.recipeBlocks ; les reglages des champs restent ceux du gabarit d'objet (partages). Un champ de la liste des
-- recettes ne stocke que sa disposition ; tout le reste est lu / ecrit dans le champ du meme nom de tpl.blocks.
local LAYOUT = { zone = true, inCols = true, stackPrev = true, sameLine = true, align = true, hidden = true, spaceBefore = true,
  spaceAfter = true }
TP.LAYOUT = LAYOUT
function TP.RecipeView(tpl)
  if not tpl or tpl._recipe then return tpl end
  tpl.blocks = tpl.blocks or {}
  if type(tpl.recipeBlocks) ~= "table" then
    -- 1re fois : copie de la disposition commune
    local rb = {}
    for _, b in ipairs(tpl.blocks) do
      if b.divider then rb[#rb + 1] = Copy(b)
      elseif b.el then
        local e = { el = b.el }
        for k in pairs(LAYOUT) do e[k] = Copy(rawget(b, k)) end
        rb[#rb + 1] = e
      end
    end
    tpl.recipeBlocks = rb
  end
  local main = {}
  for _, b in ipairs(tpl.blocks) do if b.el and not main[b.el] then main[b.el] = b end end
  -- Champ ajoute au gabarit depuis (nouvelle version) : ajoute a la fin, avec sa disposition commune
  local have = {}
  for _, e in ipairs(tpl.recipeBlocks) do if rawget(e, "el") then have[rawget(e, "el")] = true end end
  for _, b in ipairs(tpl.blocks) do
    if b.el and not have[b.el] then
      have[b.el] = true
      tpl.recipeBlocks[#tpl.recipeBlocks + 1] = { el = b.el, zone = rawget(b, "zone"), hidden = rawget(b, "hidden") }
    end
  end
  -- Champs aux reglages propres aux Recettes (_own) : copie des reglages communs a la 1re fois, puis independants
  local OWN = { require = true }
  local mt = {
    __index = function(t, k)
      if LAYOUT[k] or rawget(t, "_own") then return nil end
      local m = main[rawget(t, "el")]
      return m and m[k]
    end,
    __newindex = function(t, k, v)
      local m = main[rawget(t, "el")]
      if LAYOUT[k] or k == "el" or not m or rawget(t, "_own") then rawset(t, k, v) else m[k] = v end
    end,
  }
  for _, e in ipairs(tpl.recipeBlocks) do
    local el = rawget(e, "el")
    if el and OWN[el] and not rawget(e, "_own") then
      local m = main[el]
      if m then
        for k, v in pairs(m) do
          if k ~= "el" and not LAYOUT[k] and rawget(e, k) == nil then rawset(e, k, Copy(v)) end
        end
      end
      rawset(e, "_own", true)
    end
    if el then setmetatable(e, mt) end
  end
  return setmetatable({ blocks = tpl.recipeBlocks, _recipe = true }, { __index = tpl, __newindex = tpl })
end

-------------------------------------------------------------------------------------------------------------------
-- Texte
-------------------------------------------------------------------------------------------------------------------
local function Plain(s)
  s = s:gsub("|[cC][%x ][%x ][%x ][%x ][%x ][%x ][%x ][%x ]", ""):gsub("|cn[^:]*:", ""):gsub("|[rR]", ""):gsub("|T.-|t", "")
       :gsub("|A.-|a", ""):gsub("|H.-|h", ""):gsub("|h", ""):gsub("|n", " ")
  return (s:gsub("^%s+", ""):gsub("%s+$", ""))
end

-- Majuscules sans casser les codes (couleur, texture, lien)
local function Caps(s)
  local saved = {}
  local function keep(m) saved[#saved + 1] = m; return "\001" .. #saved .. "\002" end
  s = s:gsub("|c[%x ][%x ][%x ][%x ][%x ][%x ][%x ][%x ]", keep):gsub("|cn[^:]*:", keep):gsub("|T.-|t", keep):gsub("|A.-|a", keep)
       :gsub("|H.-|h", keep):gsub("|[rnh]", keep)
  s = s:upper()
  -- upper() du jeu : Latin-1 (e accent...) seulement. Latin etendu A (oe "œ", "ÿ"...) passe a la main : minuscule =
  -- code impair (pair entre U+0139-0148 et U+0179-017E), majuscule = code precedent
  s = s:gsub("\195\191", "\197\184")   -- ÿ -> Ÿ
  s = s:gsub("([\196\197])([\128-\191])", function(a, b)
    local cp = (a:byte() - 192) * 64 + (b:byte() - 128)
    if cp == 0x131 or cp == 0x138 or cp == 0x149 or cp == 0x17F then return a .. b end
    local even = (cp >= 0x139 and cp <= 0x148) or (cp >= 0x179 and cp <= 0x17E)
    if (cp % 2 == 0) == even then
      cp = cp - 1
      return string.char(192 + math.floor(cp / 64), 128 + cp % 64)
    end
    return a .. b
  end)
  return (s:gsub("\001(%d+)\002", function(k) return saved[tonumber(k)] end))
end

local function Hex(c)
  return string.format("|cff%02x%02x%02x", math.floor((c[1] or 1) * 255 + 0.5), math.floor((c[2] or 1) * 255 + 0.5),
    math.floor((c[3] or 1) * 255 + 0.5))
end

-- Chaine de format du jeu ("Item Level %d") -> motif Lua ancre, mis en cache
local patCache = {}
local function Pat(name)
  local p = patCache[name]
  if p ~= nil then return p or nil end
  local fmt = _G[name]
  if type(fmt) ~= "string" or fmt == "" then patCache[name] = false; return nil end
  local s = Plain(fmt):gsub("\194\160", " "):gsub("\226\128\175", " ")
  -- Pluriel "|4charge:charges;" -> debut commun des deux formes ("charge"), suivi de lettres ; jamais "n'importe
  -- quel mot" (sinon "%2$s %1$d |4emplacement:emplacements;" des sacs prenait "+3254 Endurance")
  local plur = {}
  s = s:gsub("|4([^:;]*):([^;]*);", function(a, b)
    local n = 0
    while n < #a and n < #b and a:sub(n + 1, n + 1) == b:sub(n + 1, n + 1) do n = n + 1 end
    plur[#plur + 1] = a:sub(1, n)
    return "\004"
  end)
  s = s:gsub("%%%%", "\003"):gsub("|2%s*", "\005")
  s = s:gsub("%%%d*%$?[%-%+ #0]*%d*%.?%d*([dsfgi])", function(k) return k == "s" and "\001" or "\002" end)
  s = s:gsub("([%(%)%.%[%]%*%+%-%?%^%$%%])", "%%%1")
  -- Espaces souples : "Qualite : |A..|a" devient "Qualite :" une fois l'icone retiree (espace final rogne)
  s = s:gsub("%s+", "%%s*")
  s = s:gsub("\001", function() return "(.-)" end)
  s = s:gsub("\002", function() return "([%-%d%., \194\160]+)" end)
  s = s:gsub("\003", function() return "%%" end)
  local pi = 0
  s = s:gsub("\004", function()
    pi = pi + 1
    local w = plur[pi] or ""
    if w == "" then return "%S+" end
    return (w:gsub("([%(%)%.%[%]%*%+%-%?%^%$%%])", "%%%1")) .. "%S*"
  end):gsub("\005", function() return ".-" end)
  p = "^" .. s .. "$"
  patCache[name] = p
  return p
end
local function Match(text, name)
  local p = Pat(name)
  if p then return (text:gsub("\194\160", " "):gsub("\226\128\175", " ")):match(p) end
end
local function Starts(text, g)
  if type(g) ~= "string" or g == "" then return false end
  g = Plain(g)
  return g ~= "" and text:sub(1, #g) == g
end
local function StartsG(text, name) return Starts(text, _G[name]) end
local function MatchAny(text, names)
  for _, n in ipairs(names) do if Match(text, n) then return true end end
  return false
end

local function IsRed(c) return c and c[1] > 0.9 and c[2] < 0.35 and c[3] < 0.35 end
local function IsYellow(c) return c and c[1] > 0.9 and c[2] > 0.7 and c[3] < 0.35 end

local LT = (Enum and Enum.TooltipDataLineType) or {}
local function IsLT(t, name)
  local v = LT[name]
  return v ~= nil and t == v
end

-------------------------------------------------------------------------------------------------------------------
-- Lecture des lignes de l'infobulle (texte, couleur, type de ligne du jeu). Valeur secrete (temps de recharge
-- des charges en combat...) : cette ligne / partie seule est ignoree ; nil seulement si le titre est secret (sinon
-- l'infobulle repassait a Blizzard a chaque rafraichissement : clignotement)
-------------------------------------------------------------------------------------------------------------------
-- name1 : nom de remplacement si la 1re ligne est secrete (sorts : nom d'apres l'ID). Nombre de lignes secret
-- (sorts a charges, Midnight) : lignes affichees comptees une a une.
-- Valeurs secretes (Midnight : noms d'ennemis en instance, charges des sorts...) : illisibles mais affichables.
-- La ligne garde un texte de remplacement unique (largeur pour la mise en page, "|r" en nombre variable pour le
-- distinguer) ; au rendu, la vraie valeur est posee telle quelle dans une police a part (TP.SecretOverlay), jamais
-- lue ni transformee. Une valeur secrete ne fait plus rendre toute l'infobulle a Blizzard.
TP.SECRET = {}
-- words : plusieurs mots (description : la place de quelques lignes est reservee)
function TP.SecretHolder(v, w, words)
  TP.secretSeen = true
  local k = words and string.rep(string.rep("M", w) .. " ", words) or string.rep("M", w)
  repeat k = k .. "|r" until TP.SECRET[k] == nil
  TP.SECRET[k] = v
  return k
end
-- Meme cle d'un rendu a l'autre (memes lignes dans le meme ordre) : rafraichissement sans nouveau rendu
-- Texte secret vide ? true / false d'apres une mesure lisible (largeur, hauteur, nombre de lignes) ; nil : inconnu
TP.SECRET_UNK = {}
function TP.SecretEmpty(fs)
  for _, m in ipairs({ "GetUnboundedStringWidth", "GetStringWidth", "GetStringHeight", "GetNumLines" }) do
    if fs[m] then
      local ok, w = pcall(fs[m], fs)
      if ok and type(w) == "number" and not Sec(w) then return w <= 0 end
    end
  end
  return nil
end
function TP.SecretRefresh(p, model)
  for i = 1, p.nsfs or 0 do
    local v = TP.SECRET[p.sfsKey[i]]
    if v ~= nil and p.sfsCaps and p.sfsCaps[i] then
      local ok, up = pcall(string.upper, v)
      if ok and up ~= nil then v = up end
    end
    if v ~= nil then p.sfs[i]:SetText(v) end
  end
  if p._portTex and model.portrait then pcall(SetPortraitTexture, p._portTex, model.portrait) end
end
-- caps : majuscules tentees sur la valeur secrete (string.upper sans la lire ; refuse -> telle quelle)
function TP.SecretOverlay(p, fs, key, caps)
  local v = TP.SECRET[key]
  if caps then
    local ok, up = pcall(string.upper, v)
    if ok and up ~= nil then v = up end
  end
  p.sfs, p.sfsKey, p.sfsCaps = p.sfs or {}, p.sfsKey or {}, p.sfsCaps or {}
  p.nsfs = (p.nsfs or 0) + 1
  p.sfsKey[p.nsfs], p.sfsCaps[p.nsfs] = key, caps and true or false
  local f = p.sfs[p.nsfs]
  if not f then
    f = p:CreateFontString(nil, "ARTWORK")
    p.sfs[p.nsfs] = f
  end
  local font, size, flags = fs:GetFont()
  if font then f:SetFont(font, size, flags) end
  f:SetShadowOffset(fs:GetShadowOffset())
  f:SetShadowColor(fs:GetShadowColor())
  f:SetTextColor(fs:GetTextColor())
  f:ClearAllPoints()
  f:SetAllPoints(fs)
  f:SetJustifyH(fs:GetJustifyH())
  f:SetJustifyV("TOP")
  f:SetWordWrap(not fs.CanWordWrap or fs:CanWordWrap())
  f:SetText(v)
  f:Show()
  fs:SetText(" ")
end

-- Texte compare sans couleurs, espaces, ponctuation ni chiffres ("- Geoseigneur : 5/10" ~ "Geoseigneur 5/10")
function TP.Loose(s)
  if type(s) ~= "string" or Sec(s) then return "" end
  return (Plain(s):gsub("\194\160", ""):lower():gsub("[^%a\128-\255]", ""))
end
-- Addon d'origine des lignes ajoutees (titre par addon du champ "Lignes d'autres addons") : AddLine / AddDoubleLine
-- suivis ; 1er dossier d'addon de la pile d'appel, Blizzard_* sautes. AishCore en premier = ligne a nous (une ligne
-- de Blizzard demandee par un addon, ex. SetBagItem depuis un sac, est une ligne de donnees : jamais "extras").
-- (aucun local de plus : fichier a la limite des 200)
TP.SRC = { line = setmetatable({}, { __mode = "k" }),   -- infobulle -> { [n de ligne] = dossier }
  tracked = setmetatable({}, { __mode = "k" }), title = {}, isAddon = {} }

function TP.SRC.Track(tt)
  local lineSrc = TP.SRC.line
  if not TP.Enabled() then return end
  local n = tt:NumLines()
  if Sec(n) or type(n) ~= "number" or n < 1 then return end
  -- Appel direct (via pcall, le 1er niveau lu serait cette fonction : AishCore -> ligne prise pour la notre)
  local st = debugstack(2, 16, 0)
  -- Pile secrete (valeurs secretes dans la pile : survol rapide d'une unite) : origine inconnue
  if Sec(st) or type(st) ~= "string" then return end
  local S = TP.SRC
  -- Chemin de chaque niveau (formats variables : [string "@Interface/AddOns/X/f.lua"], [Interface/AddOns/X/f.lua],
  -- X/f.lua:12, ...ns/X/f.lua tronque) : 1er segment qui est un addon charge
  for ln in st:gmatch("[^\n]+") do
    local path = ln:match('^%[string "@?(.-)"%]') or ln:match("^%[(.-)%]") or ln:match("^(.-%.[lx][um][al]):%d")
    if path and path ~= "C" and not path:find("TooltipPanel.lua", 1, true) then
      path = path:gsub("\\", "/")
      local seg = path:match("^(.*)/[^/]*$") or ""
      for f in seg:gmatch("[^/]+") do
        local isA = S.isAddon[f]
        if not isA then
          -- (vrai seul mis en cache : addon charge a la demande plus tard)
          local okL, v = pcall((C_AddOns and C_AddOns.IsAddOnLoaded) or IsAddOnLoaded, f)
          isA = okL and v and not f:find("^%.") and true or false
          if isA then S.isAddon[f] = true end
        end
        if isA then
          if f:find("^Blizzard_") then break end   -- niveau de Blizzard : suivant
          if f == addonName then return end
          local t = lineSrc[tt]
          if not t then t = {}; lineSrc[tt] = t end
          t[n] = f
          return
        end
      end
    end
  end
  -- Aucun addon dans la pile : ligne ajoutee par l'interface de Blizzard (arbre de talents...), pas "autres addons"
  local t = lineSrc[tt]
  if not t then t = {}; lineSrc[tt] = t end
  t[n] = "_blizz"
end

function TP.TrackSources(tt)
  local S = TP.SRC
  if not tt or S.tracked[tt] then return end
  S.tracked[tt] = true
  hooksecurefunc(tt, "AddLine", S.Track)
  hooksecurefunc(tt, "AddDoubleLine", S.Track)
  tt:HookScript("OnTooltipCleared", function(self)
    local t = S.line[self]
    if t then wipe(t) end
  end)
end
for _, n in ipairs({ "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
  if _G[n] then TP.TrackSources(_G[n]) end
end

function TP.LineSources(tt)
  local t = TP.SRC.line[tt]
  return t and next(t) and t or nil
end

-- Nom affiche d'un addon : Title du .toc sans codes couleur / textures, sinon dossier
function TP.SourceTitle(folder)
  if folder == "_pv" then return L["TTD_PV_ADDON"] end   -- apercu du concepteur
  local t = TP.SRC.title[folder]
  if t then return t end
  local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
  local ok, v = pcall(get, folder, "Title")
  t = ok and type(v) == "string" and v or ""
  t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("|A.-|a", "")
  t = t:gsub("^%s+", ""):gsub("%s+$", "")
  if t == "" then t = folder end
  TP.SRC.title[folder] = t
  return t
end

local function NativeLines(tt, data, name1)
  local name = tt:GetName()
  if not name then return end
  local n = tt:NumLines()
  if Sec(n) then
    n = 0
    for i = 1, 60 do
      local f = _G[name .. "TextLeft" .. i]
      if not f then break end
      local okS, sh = pcall(f.IsShown, f)
      if not okS or (not Sec(sh) and not sh) then break end
      n = i
    end
  end
  if not n or n == 0 then return end
  -- Donnees du jeu par ligne : numero de ligne (lineIndex, comme PrettyTooltip) d'abord, texte exact sinon. Le texte
  -- affiche peut differer de la donnee (objectifs de quete, effets reecrits par un addon) : type de ligne garde
  local known, byIdx, looseKnown, price, hasData, hadSecret = {}, {}, {}, nil, false, false
  local dl = type(data) == "table" and data.lines
  if dl ~= nil and not Sec(dl) and type(dl) == "table" then
    for _, ln in ipairs(dl) do
      if not Sec(ln) and type(ln) == "table" and not Sec(ln.leftText) and not Sec(ln.type) then
        local lt, ty = ln.leftText, ln.type
        hasData = true
        if type(lt) == "string" and lt ~= "" then
          known[lt] = ln
          local k = TP.Loose(lt)
          if k ~= "" and not looseKnown[k] then looseKnown[k] = ln end
        end
        local li = ln.lineIndex
        if type(li) == "number" and not Sec(li) then byIdx[li] = ln end
        if ty ~= nil and IsLT(ty, "SellPrice") then
          local p = ln.price
          if not Sec(p) and type(p) == "number" then price = p end
        end
      end
    end
  end
  local out = {}
  local srcs = TP.LineSources(tt)
  wipe(TP.SECRET)
  wipe(TP.SECRET_UNK)
  TP.secretSeen = false
  for i = 1, n do
    local fl, fr = _G[name .. "TextLeft" .. i], _G[name .. "TextRight" .. i]
    if fl then
      local l = fl:GetText()
      if Sec(l) then
        local empty = i > 1 and TP.SecretEmpty(fl)
        if i == 1 and type(name1) == "string" and name1 ~= "" then l = name1
        elseif empty then l = ""   -- ligne vide mais secrete (titre absent) : pas de place
        else
          l = TP.SecretHolder(l, i == 1 and 20 or 14)
          if empty == nil then TP.SECRET_UNK[l] = true end
        end
        hadSecret = true
      end
      local r
      if fr and fr:IsShown() then
        r = fr:GetText()
        if Sec(r) then r = TP.SecretHolder(r, 8); hadSecret = true elseif r == "" then r = nil end
      end
      l = l or ""
      -- Couleurs en majuscule ("|CFF88aaff", sites rituels) : en minuscule, seule forme reconnue ici
      l = l:gsub("|C(%x%x%x%x%x%x%x%x)", "|c%1"):gsub("|R", "|r")
      if r then r = r:gsub("|C(%x%x%x%x%x%x%x%x)", "|c%1"):gsub("|R", "|r") end
      local pl = Plain(l)
      if pl:match("^%s*$") and not r then   -- ligne vide (ou d'espaces : Classic)
        out[#out + 1] = { blank = true }
      else
        local lr, lg, lb = fl:GetTextColor()
        if Sec(lr) or Sec(lg) or Sec(lb) then lr, lg, lb = 1, 1, 1 end
        local rc
        if r then
          local a, b, c = fr:GetTextColor()
          if Sec(a) or Sec(b) or Sec(c) then a, b, c = 1, 1, 1 end
          rc = { a, b, c }
        end
        -- Donnee au meme numero : gardee si son texte correspond (lettres seules), sinon recherche par texte
        local bi = byIdx[i]
        if bi and not (type(bi.leftText) == "string" and TP.Loose(bi.leftText) == TP.Loose(l)) then bi = nil end
        local lk = TP.Loose(l)
        local kl = bi or known[l] or (lk ~= "" and looseKnown[lk]) or nil
        local ty = kl and kl.type
        if kl and ty == nil then ty = true end
        out[#out + 1] = { l = l, r = r, pl = pl, lc = { lr, lg, lb }, rc = rc, kl = kl, ty = ty, src = srcs and srcs[i] }
      end
    end
  end
  return out, price, hasData, hadSecret
end

local function Money(copper)
  if type(copper) ~= "number" or copper <= 0 then return nil end
  if GetMoneyString then return GetMoneyString(copper, true) end
  if C_CurrencyInfo and C_CurrencyInfo.GetCoinTextureString then return C_CurrencyInfo.GetCoinTextureString(copper) end
end

local function AddOurs(model, el, label, value)
  local T = TTm()
  local lbl = T and T.LBL or { 0.62, 0.62, 0.62 }
  model.lines[#model.lines + 1] = { el = el, l = label, r = value, lc = { lbl[1], lbl[2], lbl[3] }, rc = { 1, 1, 1 } }
end

-- Libelles des lignes ajoutees par Modules/Tooltips.lua (unites, sorts)
local function OurLabel(pl)
  local map = {
    { "TOOLTIP_TARGET", "target" }, { "TOOLTIP_ROLE", "role" }, { "TOOLTIP_SPEC", "specInfo" }, { "TOOLTIP_HERO", "hero" },
    { "TOOLTIP_ILVL", "ilvlInfo" }, { "TOOLTIP_MPLUS", "mplus" }, { "TOOLTIP_MOUNT", "mount" },
    { "TOOLTIP_NPC_ID", "id" }, { "TOOLTIP_SPELL_ID", "id" },
    { "TOOLTIP_ITEM_ID", "id" },
  }
  for _, m in ipairs(map) do
    local s = L[m[1]]
    if type(s) == "string" and s ~= "" and pl:sub(1, #s) == s then return m[2] end
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Objets
-------------------------------------------------------------------------------------------------------------------
local SETS
local function Sets()
  if SETS then return SETS end
  local function Build(names)
    local t = {}
    for _, n in ipairs(names) do
      local v = _G[n]
      if type(v) == "string" and v ~= "" then t[Plain(v)] = true end
    end
    return t
  end
  SETS = {
    compare = Build({ "CURRENTLY_EQUIPPED", "EQUIPPED", "ITEM_COMPARISON_CURRENTLY_EQUIPPED" }),
    bind = Build({ "ITEM_BIND_ON_PICKUP", "ITEM_BIND_ON_EQUIP", "ITEM_BIND_ON_USE", "ITEM_BIND_TO_ACCOUNT",
      "ITEM_BIND_TO_BNETACCOUNT", "ITEM_BIND_TO_ACCOUNT_UNTIL_EQUIP", "ITEM_ACCOUNTBOUND", "ITEM_ACCOUNTBOUND_UNTIL_EQUIP",
      "ITEM_BNETACCOUNTBOUND", "ITEM_SOULBOUND", "ITEM_BIND_QUEST", "ITEM_WARBOUND", "ITEM_WARBOUND_UNTIL_EQUIP",
      "ITEM_NO_DROP" }),
    unique = Build({ "ITEM_UNIQUE", "ITEM_UNIQUE_EQUIPPABLE" }),
    known = Build({ "ITEM_SPELL_KNOWN" }),
    questStart = Build({ "ITEM_STARTS_QUEST" }),
    charges = Build({ "ITEM_SPELL_CHARGES_NONE" }),
    itemType = Build({ "PROFESSIONS_USED_IN_COOKING", "TOY", "ITEM_COSMETIC", "ITEM_CONJURED" }),
    setBonus = Build({ "ITEM_SET_BONUS_NO_VALID_SPEC", "ITEM_SET_LEGACY_INACTIVE_BONUS" }),
    slot = Build({ "INVTYPE_HEAD", "INVTYPE_NECK", "INVTYPE_SHOULDER", "INVTYPE_BODY", "INVTYPE_CHEST", "INVTYPE_ROBE",
      "INVTYPE_WAIST", "INVTYPE_LEGS", "INVTYPE_FEET", "INVTYPE_WRIST", "INVTYPE_HAND", "INVTYPE_FINGER",
      "INVTYPE_TRINKET", "INVTYPE_CLOAK", "INVTYPE_WEAPON", "INVTYPE_SHIELD", "INVTYPE_2HWEAPON",
      "INVTYPE_WEAPONMAINHAND", "INVTYPE_WEAPONOFFHAND", "INVTYPE_HOLDABLE", "INVTYPE_RANGED", "INVTYPE_RANGEDRIGHT",
      "INVTYPE_THROWN", "INVTYPE_RELIC", "INVTYPE_TABARD", "INVTYPE_BAG", "INVTYPE_QUIVER", "INVTYPE_AMMO",
      "INVTYPE_PROFESSION_TOOL", "INVTYPE_PROFESSION_GEAR" }),
    socket = Build({ "EMPTY_SOCKET_RED", "EMPTY_SOCKET_YELLOW", "EMPTY_SOCKET_BLUE", "EMPTY_SOCKET_META",
      "EMPTY_SOCKET_PRISMATIC", "EMPTY_SOCKET_NO_COLOR", "EMPTY_SOCKET_COGWHEEL", "EMPTY_SOCKET_HYDRAULIC",
      "EMPTY_SOCKET_DOMINATION", "EMPTY_SOCKET_CYPHER", "EMPTY_SOCKET_TINKER", "EMPTY_SOCKET_PRIMORDIAL",
      "EMPTY_SOCKET_FRAGRANCE", "EMPTY_SOCKET_SINGINGSEA", "EMPTY_SOCKET_SINGINGTHUNDER", "EMPTY_SOCKET_SINGINGWIND" }),
    transmog = Build({ "TRANSMOGRIFY_TOOLTIP_APPEARANCE_UNKNOWN", "TRANSMOGRIFY_TOOLTIP_APPEARANCE_KNOWN",
      "TRANSMOGRIFY_TOOLTIP_ITEM_UNKNOWN_APPEARANCE_KNOWN", "TRANSMOGRIFY_STYLE_UNCOLLECTED", "TRANSMOGRIFIED_HEADER" }),
    faction = Build({ "FACTION_ALLIANCE", "FACTION_HORDE", "PVP" }),
  }
  return SETS
end

local ITEM_PATS = {
  { "ITEM_LEVEL", "ilvl" }, { "ITEM_LEVEL_ALT", "ilvl" },
  { "ITEM_UPGRADE_TOOLTIP_FORMAT_STRING", "upgrade" }, { "ITEM_UPGRADE_TOOLTIP_FORMAT", "upgrade" },
  { "ITEM_UNIQUE_MULTIPLE", "unique" }, { "ITEM_LIMIT_CATEGORY", "unique" }, { "ITEM_LIMIT_CATEGORY_MULTIPLE", "unique" },
  { "PROFESSIONS_CRAFTING_QUALITY", "quality" },
  { "ITEM_COOLDOWN_TIME", "itemCd" }, { "ITEM_COOLDOWN_TIME_DAYS", "itemCd" }, { "ITEM_COOLDOWN_TIME_HOURS", "itemCd" },
  { "ITEM_COOLDOWN_TIME_MIN", "itemCd" }, { "ITEM_COOLDOWN_TIME_SEC", "itemCd" }, { "ITEM_COOLDOWN_TOTAL", "itemCd" },
  { "ITEM_COOLDOWN_TOTAL_DAYS", "itemCd" }, { "ITEM_COOLDOWN_TOTAL_HOURS", "itemCd" }, { "ITEM_COOLDOWN_TOTAL_MIN", "itemCd" },
  { "ITEM_COOLDOWN_TOTAL_SEC", "itemCd" },
  { "ITEM_SPELL_CHARGES", "charges" },
  { "ITEM_DURATION_DAYS", "duration" }, { "ITEM_DURATION_HOURS", "duration" }, { "ITEM_DURATION_MIN", "duration" },
  { "ITEM_DURATION_SEC", "duration" },
  { "ITEM_PET_KNOWN", "known" },
  { "DAMAGE_TEMPLATE", "damage" }, { "DAMAGE_TEMPLATE_WITH_SCHOOL", "damage" }, { "PLUS_DAMAGE_TEMPLATE", "damage" },
  { "PLUS_DAMAGE_TEMPLATE_WITH_SCHOOL", "damage" }, { "SINGLE_DAMAGE_TEMPLATE", "damage" },
  { "DPS_TEMPLATE", "dps" },
  { "ARMOR_TEMPLATE", "armor" }, { "SHIELD_BLOCK_TEMPLATE", "armor" },
  { "DURABILITY_TEMPLATE", "durability" },
  { "ITEM_MIN_LEVEL", "require" }, { "ITEM_REQ_SKILL", "require" }, { "ITEM_MIN_SKILL", "require" },
  { "ITEM_CLASSES_ALLOWED", "require" }, { "ITEM_RACES_ALLOWED", "require" }, { "ITEM_REQ_REPUTATION", "require" },
  { "ITEM_REQ_SPECIALIZATION", "require" },
  { "ENCHANTED_TOOLTIP_LINE", "enchant" },
  { "ITEM_CREATED_BY", "crafter" }, { "ITEM_WRAPPED_BY", "crafter" },
  { "ITEM_SOCKET_BONUS", "socket" },
  { "TRANSMOGRIFIED_ENCHANT", "transmog" },
  { "EQUIPMENT_SETS", "eqSets" },
  { "ITEM_ENCHANT_TIME_LEFT_DAYS", "enchant" }, { "ITEM_ENCHANT_TIME_LEFT_HOURS", "enchant" },
  { "ITEM_ENCHANT_TIME_LEFT_MIN", "enchant" }, { "ITEM_ENCHANT_TIME_LEFT_SEC", "enchant" },
}
local REQ_TYPES = { "RestrictedRaceClass", "RestrictedFaction", "RestrictedSkill", "RestrictedPVPMedal",
  "RestrictedReputation", "RestrictedSpellKnown", "RestrictedLevel", "RestrictedArena", "RestrictedBg",
  "UsageRequirement" }

local function Strip(x) return (x:gsub("^%s+", ""):gsub("%s+$", "")) end

-- Textes libres du gabarit (libelles, intitules des separateurs, cellules) : un mot connu, ecrit dans n'importe
-- quelle langue ("Encheres", "Value", "Comparatif"), est affiche dans la langue du client (L["TTD_W_*"]). Seul le
-- texte hors codes (%v, %l, %1...) est compare, en entier, sans casse ni accents ; le reste n'est jamais touche.
do
  local GLOSSARY = {
    COMPARE   = { "comparatif", "comparaison", "comparison", "compare" },
    AUCTION   = { "encheres", "enchere", "auction", "auctions", "hotel des ventes", "auction house" },
    VENDOR    = { "vendeur", "marchand", "vendor", "merchant" },
    VALUE     = { "valeur", "value" },
    SELLPRICE = { "prix de vente", "sell price", "prix", "price" },
    CREATES   = { "cree", "creates", "created", "fabrique", "crafts" },
    REQUIRES  = { "necessite", "requiert", "requires", "required", "prerequis", "requirements" },
    COOLDOWN  = { "recharge", "temps de recharge", "cooldown" },
    REAGENTS  = { "composants", "reactifs", "reagents", "materials", "materiaux" },
    STATS     = { "caracteristiques", "statistiques", "stats", "attributes" },
    SET       = { "ensemble", "set", "item set" },
    EFFECTS   = { "effets", "effet", "effects", "effect" },
    USE       = { "utilisation", "use", "usage" },
    LEVEL     = { "niveau", "level" },
    DURABILITY = { "durabilite", "durability" },
    TARGET    = { "cible", "target" },
    DAMAGE    = { "degats", "damage" },
    GAINS     = { "gains", "gain" },
    LOSSES    = { "pertes", "perte", "losses", "loss" },
    CRAFTED   = { "fabrique par", "crafted by", "cree par", "created by" },
    SOURCE    = { "source", "origine", "origin" },
  }
  local BASE = { ["\160"] = "a", ["\161"] = "a", ["\162"] = "a", ["\164"] = "a", ["\167"] = "c", ["\168"] = "e",
    ["\169"] = "e", ["\170"] = "e", ["\171"] = "e", ["\174"] = "i", ["\175"] = "i", ["\180"] = "o", ["\182"] = "o",
    ["\185"] = "u", ["\187"] = "u", ["\188"] = "u" }
  local function Fold(s)
    -- pas de lower() : selon la locale, il touche aussi les octets UTF-8 (\195 -> \227)
    s = s:gsub("[A-Z]", function(c) return string.char(c:byte() + 32) end):gsub("\195([\128-\158])", function(c) return "\195" .. string.char(c:byte() + 32) end)
    s = s:gsub("\195([\160-\191])", function(c) return BASE[c] or ("\195" .. c) end)
    return (s:gsub("[\226][\128][\153]", "'"):gsub("%s+", " "))
  end
  local index, cache = nil, {}
  local function Word(core)
    if not index then
      index = {}
      for k, list in pairs(GLOSSARY) do for _, w in ipairs(list) do index[w] = k end end
    end
    local k = index[Fold(core)]
    local s = k and L["TTD_W_" .. k]
    if type(s) ~= "string" or s == "TTD_W_" .. k then return nil end
    -- tout en majuscules a l'origine : garde
    if not core:find("[a-z]") and not core:find("\195[\160-\191]") and #core > 1 then s = Caps(s) end
    return s
  end
  -- Morceau de texte (entre deux codes) : coeur = du 1er au dernier caractere de lettre, ponctuation autour gardee
  local function Chunk(t)
    local a = t:find("[%a\128-\255]")
    if not a then return t end
    local b = #t
    while b > a and not t:sub(b, b):find("[%a\128-\255]") do b = b - 1 end
    local w = Word(t:sub(a, b))
    return w and (t:sub(1, a - 1) .. w .. t:sub(b + 1)) or t
  end
  function TP.LocText(s)
    if type(s) ~= "string" or s == "" or Sec(s) then return s end
    local c = cache[s]
    if c then return c end
    local out, pos = {}, 1
    for a, code, b in s:gmatch("()(%%[%a%d])()") do
      out[#out + 1] = Chunk(s:sub(pos, a - 1))
      out[#out + 1] = code
      pos = b
    end
    out[#out + 1] = Chunk(s:sub(pos))
    c = table.concat(out)
    cache[s] = c
    return c
  end
end

local ClassifyItem0
local function Near(c, r, g, b)
  return c and math.abs((c[1] or 0) - r) < 0.03 and math.abs((c[2] or 0) - g) < 0.03 and math.abs((c[3] or 0) - b) < 0.03
end
-- Debut d'une chaine du jeu (jusqu'a son 1er %) ; lignes d'artisanat (composants optionnels, finitions, decor)
local CRAFT_INFO = { "PROFESSIONS_MODIFIED_CRAFTING_REAGENT_DESCRIPTION", "PROFESSIONS_MODIFIED_CRAFTING_REAGENT_USABLE_WITH",
  "PROFESSIONS_FINISHING_CRAFTING_REAGENT_DESCRIPTION", "HOUSING_DECOR_FIRST_ACQUISITION_FORMAT",
  "HOUSING_DECOR_FIRST_ACQUISITION_AVAILABLE" }
local function PrefixAny(pl, names)
  for _, n in ipairs(names) do
    local g = _G[n]
    if type(g) == "string" then
      local pre = Plain(g):match("^(.-)%%") or Plain(g)
      pre = pre:gsub("[%s:]+$", "")
      if #pre >= 4 and pl:sub(1, #pre) == pre then return true end
    end
  end
end
-- Recette, apres l'objet fabrique : la 1re ligne non reconnue = composants (Classic n'ecrit pas "Composants :")
-- "Equipe :" / "Equiper :" / "Equip:" : mot du jeu sans sa derniere lettre, suivi de lettres puis ":"
-- (formes fixes en plus : la chaine du jeu de Forever n'a pas toujours cette forme)
function TP.IsEquipLine(pl)
  if type(pl) ~= "string" then return false end
  if TP.equipPats == nil then
    local pats = { "^%s*[Ee]quip[%a\128-\255]*[%s\194\160]*:", "^%s*\195\137quip[%a\128-\255]*[%s\194\160]*:",
      "^%s*Anlegen[%s\194\160]*:" }
    local g = type(ITEM_SPELL_TRIGGER_ONEQUIP) == "string" and Plain(ITEM_SPELL_TRIGGER_ONEQUIP) or ""
    local word = g:match("^%s*([^%s:\194]+)")
    local stem = word and word:gsub("[\128-\191]*$", ""):gsub("[%z\1-\127\192-\255][\128-\191]*$", "")
    if stem and #stem >= 3 then pats[#pats + 1] = "^%s*" .. stem:gsub("%p", "%%%0") .. "[%a\128-\255]*[%s\194\160]*:" end
    TP.equipPats = pats
  end
  for _, pat in ipairs(TP.equipPats) do if pl:find(pat) then return true end end
  return false
end

-- Champs du haut de l'infobulle (avant eux seulement, une ligne bleue sans type = type d'objet)
local EARLY = { compare = true, name = true, difficulty = true, ilvl = true, upgrade = true, quality = true, binding = true,
  unique = true, itemType = true, questStart = true }
local function ClassifyItem(x, st, hasData)
  local el = ClassifyItem0(x, st, hasData)
  if not EARLY[el] then st.late = true end
  if el == "other" and st.recipe and st.recipeDone and not st.reagentsTaken then
    st.reagentsTaken = true
    return "reagents"
  end
  return el
end
-- Ligne "Enchere" d'Auctionator (libelle exact, suivi ou non du nombre de la pile " x20") : suffixe, sinon nil.
-- "Moyenne des ventes", "Age de la vente" : autres libelles, non repris.
function TP.AuctionSuffix(pl)
  local a = rawget(_G, "AUCTIONATOR_L_AUCTION")
  if type(a) ~= "string" or a == "" or type(pl) ~= "string" or Sec(pl) then return nil end
  a = Plain(a)
  if a == "" or pl:sub(1, #a) ~= a then return nil end
  local rest = pl:sub(#a + 1)
  if rest == "" then return "" end
  local n = rest:match("^%s*x(%d+)%s*$")
  return n and (" x" .. n) or nil
end

-- Valeur aux encheres lue par l'API des addons (Auctionator, sinon TSM DBMarket) : ligne de l'addon absente
-- (option d'infobulle coupee dans l'addon) ou addon sans ligne reconnue
-- Somme d'un addon ("125 or 40 pa 00 pc") : pieces de cuivre a zero retirees, puis l'argent s'il est a zero aussi
-- (125 or 00 pa 00 pc -> 125 or). Texte secret ou sans icone de piece : inchange.
function TP.TrimMoney(r)
  if type(r) ~= "string" or Sec(r) then return r end
  local function Cut(s, icon)
    local a, b = s:find("%s*%f[%d]0+%s*|T[^|]-" .. icon .. "[^|]-|t%s*$")
    if not a or a == 1 then return s, false end
    return s:sub(1, a - 1), true
  end
  local tail = r:match("|r%s*$") or ""
  local body = r:sub(1, #r - #tail)
  local cut
  body, cut = Cut(body, "CopperIcon")
  if cut then body = Cut(body, "SilverIcon") end
  return body .. tail
end

-- Somme ecrite par un addon ("3 [or] 10 [pa] 00 [pc]") -> cuivre ; nil si aucune icone de piece ou texte secret
function TP.ParseMoney(r)
  if type(r) ~= "string" or Sec(r) then return nil end
  local t = r:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
  local mult = { Gold = 10000, Silver = 100, Copper = 1 }
  local total, found = 0, false
  for num, kind in t:gmatch("(%d[%d%.,\194\160 ]*)|T[^|]-UI%-(%a+)Icon[^|]-|t") do
    local n = tonumber((num:gsub("%D", "")))
    if n and mult[kind] then total, found = total + n * mult[kind], true end
  end
  if found then return total end
  -- Format texte (TSM, Auctioneer... : "12g 34s 56c", symboles du client "po / pa / pc") : la somme seule, rien
  -- d'autre dans le texte (sinon "Recharge 5s" serait pris pour une somme)
  local sym = {}
  for _, e in ipairs({ { "g", "GOLD_AMOUNT_SYMBOL", 10000 }, { "s", "SILVER_AMOUNT_SYMBOL", 100 }, { "c", "COPPER_AMOUNT_SYMBOL", 1 } }) do
    sym[e[1]] = e[3]
    local g = rawget(_G, e[2])
    if type(g) == "string" and g ~= "" and not Sec(g) then sym[g:lower()] = e[3] end
  end
  t = t:gsub("|T.-|t", ""):gsub("\194\160", " "):lower()
  local rest = t
  for num, s in t:gmatch("(%d[%d%.,]*)%s*([%a\128-\255]+)") do
    local n = tonumber((num:gsub("%D", "")))
    if not (n and sym[s]) then return nil end
    total, found = total + n * sym[s], true
  end
  if not found then return nil end
  rest = rest:gsub("%d[%d%.,]*%s*[%a\128-\255]+", ""):gsub("[%s,]", "")
  return rest == "" and total or nil
end

function TP.AuctionPrice(tt, id)
  local ok, _, link = pcall(tt.GetItem, tt)
  if not ok or type(link) ~= "string" or Sec(link) then link = nil end
  local A = rawget(_G, "Auctionator")
  local api = A and A.API and A.API.v1
  if api then
    local okA, v
    if link and api.GetAuctionPriceByItemLink then okA, v = pcall(api.GetAuctionPriceByItemLink, addonName, link) end
    if (not okA or type(v) ~= "number") and id and api.GetAuctionPriceByItemID then
      okA, v = pcall(api.GetAuctionPriceByItemID, addonName, id)
    end
    if okA and type(v) == "number" and v > 0 then return v end
  end
  local T = rawget(_G, "TSM_API")
  if T and T.GetCustomPriceValue and T.ToItemString and (link or id) then
    local okS, is = pcall(T.ToItemString, link or ("item:" .. id))
    if okS and type(is) == "string" then
      -- valeur du marche, sinon achat immediat min., sinon prix recent (sources absentes selon le client)
      for _, src in ipairs({ "DBMarket", "DBMinBuyout", "DBRecent" }) do
        local okV, v = pcall(T.GetCustomPriceValue, src, is)
        if okV and type(v) == "number" and v > 0 then return v end
      end
    end
  end
  -- Auctioneer (Forever, Classic)
  local AA = rawget(_G, "AucAdvanced")
  local aapi = type(AA) == "table" and AA.API
  if type(aapi) == "table" and aapi.GetMarketValue and link then
    local okM, v = pcall(aapi.GetMarketValue, link)
    if okM and type(v) == "number" and v > 0 then return math.floor(v + 0.5) end
  end
  -- MakeSpace : prix le plus bas de son propre scan (ses prix "live" viennent d'Auctionator / TSM, deja lus).
  -- Pas son "over 5g" (AuctionAboveCap : aucun chiffre), ni les objets a versions (prix par suffixe), ni une
  -- annonce sous la moitie du prix marchand (appat, ecarte par MakeSpace aussi).
  local MS = rawget(_G, "MakeSpace")
  local md = type(MS) == "table" and type(MS.Data) == "table" and MS.Data
  if md and id and not (md.AuctionVariantCeiling and md.AuctionVariantCeiling[id]) then
    local v = (md.AuctionPriceCeiling and md.AuctionPriceCeiling[id]) or (md.AuctionLone and md.AuctionLone[id])
    if type(v) == "number" and v > 0 then
      local okI, _, _, _, _, _, _, _, _, _, _, sell = pcall(GetItemInfo, id)
      if not (okI and type(sell) == "number" and sell > 0 and v < sell * 0.5) then return v end
    end
  end
end

ClassifyItem0 = function(x, st, hasData)
  local S = Sets()
  local pl, r, ty, lc = x.pl, x.r, x.ty, x.lc
  if st.first then
    if S.compare[pl] then return "compare" end
    st.first = false
    st.afterName = true
    -- Recette "Patron : X" : X = nom de l'objet fabrique (repere de debut de ses lignes)
    if st.recipe then st.craftName = Strip(pl:match("^.-:%s*(.+)$") or ""):lower() end
    return "name"
  end
  -- Ligne d'un autre addon posee a droite seule ("Appris." de CanIMogIt...)
  if pl == "" and r then st.afterName = false; return x.src == "_blizz" and "other" or "extras" end
  -- Valeur aux encheres d'Auctionator : champ a part
  if r and not (ty ~= nil and ty ~= true) and TP.AuctionSuffix(pl) then return "auction" end
  -- Recette : apres "Utiliser : vous apprend..." et une ligne vide, l'infobulle de l'objet fabrique, puis (apres
  -- une autre ligne vide) les composants. Prix de vente / "Deja connu" restent a leur champ.
  local typed = ty ~= nil and ty ~= true
  if st.recipe then
    -- Retail : l'objet fabrique commence a la 2e ligne de nom, finit a "Utiliser : vous apprend..." (type Learn)
    if typed and IsLT(ty, "ItemSpellTriggerLearn") then st.recipeIn, st.recipeDone = false, true; return "use" end
    if typed and IsLT(ty, "ItemName") and not st.recipeIn and not st.recipeDone then
      st.recipeIn, st.recipeSeen, st.recipeTyped = true, true, true   -- fin : ligne "vous apprend" seulement
      return "recipeItem"
    end
    if not st.recipeIn and not st.recipeDone and st.craftName and st.craftName ~= "" and Strip(pl):lower() == st.craftName then
      st.recipeIn, st.recipeSeen = true, true
      return "recipeItem"
    end
    -- "Utiliser : vous apprend a fabriquer X" (si le jeu le place apres l'objet fabrique) : fin de l'objet
    if st.recipeIn and StartsG(pl, "ITEM_SPELL_TRIGGER_ONUSE") and pl:lower():find(st.craftName, 1, true) then
      st.recipeIn, st.recipeDone = false, true
      return "use"
    end
    local rp = type(SPELL_REAGENTS) == "string" and Plain(SPELL_REAGENTS):gsub("|n", ""):gsub("[%s:]+$", "") or ""
    if rp ~= "" and pl:sub(1, #rp) == rp then st.recipeIn, st.recipeDone = false, true; return "reagents" end
  end
  if st.recipe and st.recipeIn then
    local isPrice = (ty ~= nil and ty ~= true and IsLT(ty, "SellPrice")) or StartsG(pl, "SELL_PRICE")
    if not isPrice and not S.known[pl] then st.recipeSeen = true; return "recipeItem" end
  end
  if S.known[pl] then return "known" end
  -- Liste a collectionner ("As de Chasse   0/1") : comme les pieces d'un ensemble
  if not typed and r and r:match("^%d+/%d+$") and not pl:find("^%s*$") then
    if st.first == false and not IsLT(ty, "ItemName") then return "setItem" end
  end
  -- Type d'objet : toujours en bleu clair (66bbff), en couleur de ligne ou en code ("Composant d'artisanat",
  -- "Jouet", "Composant d'artisanat optionnel / de finition", "Element de decoration interieure")
  -- Ligne sans type (Forever, autres addons dans le meme bleu) : seulement en haut de l'infobulle, sans chiffre
  if (Near(lc, 0.4, 0.733, 1) or x.l:lower():match("^|cff66bbff"))
     and (typed or S.itemType[pl] or (not st.late and not pl:find("%d"))) then
    st.afterName = false
    return "itemType"
  end
  -- Apparence (transmogrification, illusion) : rose (ff80ff)
  if Near(lc, 1, 0.502, 1) then
    st.afterName = false
    return "transmog"
  end
  -- Ligne de nom repetee (composants de fabrication : "Matrice ... 44/5")
  if typed and IsLT(ty, "ItemName") then return "craftInfo" end
  if PrefixAny(pl, CRAFT_INFO) then st.afterName = false; return "craftInfo" end
  -- Juste sous le nom : difficulte ("Mythique +", "Heroique", "Artisanat des marees", "Saison 2 de Midnight") ;
  -- sans chiffre, ou ligne entierement coloree par le jeu
  if st.afterName then
    st.afterName = false
    local wrapped = x.l:match("^|c.-|r$") ~= nil
    if (ty == nil or ty == true or IsLT(ty, "None")) and (wrapped or not pl:find("%d")) and not S.bind[pl]
       and not S.unique[pl] and not S.itemType[pl] and not S.questStart[pl] and not S.known[pl]
       and not Match(pl, "ITEM_UNIQUE_MULTIPLE") then
      return "difficulty"
    end
  end
  -- Ligne qui suit "Transmogrifie en :" : nom de l'apparence
  if st.transmogNext then
    st.transmogNext = false
    if not pl:find("%d") then return "transmog" end
  end
  -- Effet d'equipement, quelle que soit la forme du mot ("Equipe :" du jeu, "Equiper :" reecrit par un addon)
  if TP.IsEquipLine(pl) and not (typed and IsLT(ty, "ItemSpellTriggerOnUse")) then return "equip" end
  if ty ~= nil and ty ~= true then
    if IsLT(ty, "ItemName") then return "name" end
    if IsLT(ty, "ItemLevel") then return "ilvl" end
    if IsLT(ty, "ItemUpgradeLevel") then return "upgrade" end
    if IsLT(ty, "ItemBinding") then return "binding" end
    if IsLT(ty, "EquipSlot") then return "slot" end
    if IsLT(ty, "GemSocket") or IsLT(ty, "GemSocketEnchantment") then return "socket" end
    if IsLT(ty, "ItemEnchantmentPermanent") then return "enchant" end
    if IsLT(ty, "SellPrice") then return "price" end
    for _, n in ipairs(REQ_TYPES) do if IsLT(ty, n) then return "require" end end
    if IsLT(ty, "ItemSpellTriggerOnEquip") then return "equip" end
    if IsLT(ty, "ItemSpellTriggerOnUse") or IsLT(ty, "ItemSpellTriggerOnProc") or IsLT(ty, "ItemSpellTriggerLearn") then
      return "use"
    end
    if IsLT(ty, "FlavorText") or IsLT(ty, "ToyFlavorText") then return "flavor" end
  end
  if st.delta then return "delta" end
  if Match(pl, "ITEM_DELTA_DESCRIPTION") or Match(pl, "ITEM_DELTA_MULTIPLE_COMPARISON_DESCRIPTION") then
    st.delta = true
    return "delta"
  end
  for _, k in ipairs({ "unique", "known", "questStart", "charges", "itemType", "setBonus" }) do
    if S[k][pl] then return k end
  end
  if S.bind[pl] then return "binding" end
  if S.slot[pl] then return "slot" end
  if S.socket[pl] then return "socket" end
  if S.transmog[pl] then
    if pl:match(":%s*$") then st.transmogNext = true end
    return "transmog"
  end
  if StartsG(pl, "SELL_PRICE") then return "price" end
  local _, _, total = Match(pl, "ITEM_SET_NAME")
  if total and tonumber(total) then
    st.inSet, st.setTotal, st.setItems = true, tonumber(total), 0
    return "setName"
  end
  -- Bonus d'ensemble : reconnus meme apres la ligne vide qui suit la liste des pieces (Retail)
  if Match(pl, "ITEM_SET_BONUS_GRAY") or Match(pl, "ITEM_SET_BONUS") then return "setBonus" end
  if st.inSet then
    if st.setItems < st.setTotal and not r then
      st.setItems = st.setItems + 1
      return "setItem"
    end
  end
  for _, p in ipairs(ITEM_PATS) do
    if Match(pl, p[1]) then return p[2] end
  end
  if StartsG(pl, "ITEM_SPELL_TRIGGER_ONEQUIP") then return "equip" end
  if StartsG(pl, "ITEM_SPELL_TRIGGER_ONUSE") or StartsG(pl, "ITEM_SPELL_TRIGGER_ONPROC") then return "use" end
  if StartsG(pl, "TRANSMOGRIFIED") then
    if Match(pl, "TRANSMOGRIFIED_HEADER") or pl:match(":%s*$") then st.transmogNext = true end
    return "transmog"
  end
  if pl:match('^".+"$') or pl:match("^\226\128\156.+\226\128\157$") or pl:match("^\194\171.+\194\187$") then
    return "flavor"
  end
  if pl:match("^[%+%-]%s?%d") then return "stats" end
  if pl:match("^<.+>$") then return "hint" end
  if IsRed(lc) then return "require" end
  if hasData and ty == nil then return x.src == "_blizz" and "other" or "extras" end
  return "other"
end

local function ItemID(tt, data)
  if data and IsMacroType(data.type) then
    local k, mid = MacroTarget(data)
    if k == "item" then return mid end
    local ok, _, link = pcall(tt.GetItem, tt)
    if ok and type(link) == "string" and not Sec(link) then return tonumber(link:match("item:(%d+)")) end
    return nil
  end
  local id = data and data.id
  if id ~= nil and not Sec(id) and type(id) == "number" then return id end
  local ok, _, link = pcall(tt.GetItem, tt)
  if ok and type(link) == "string" and not Sec(link) then return tonumber(link:match("item:(%d+)")) end
end

local function ItemIcon(id)
  if not id then return end
  if C_Item and C_Item.GetItemIconByID then return C_Item.GetItemIconByID(id) end
  return GetItemIcon and GetItemIcon(id)
end

-- Objet cree et composants d'une recette (IDs, pour leurs icones) : Data/RecipeReagents.lua. Retail : sort de la
-- recette -> C_TradeSkillUI.GetRecipeSchematic ; Forever : donnees completes. -> { made = id, reag = { { id, n } } }
local RecipeData
do
local recipeCache = {}
function RecipeData(id)
  local D = ns.RecipeReagents
  if not (D and id) then return nil end
  if recipeCache[id] ~= nil then return recipeCache[id] or nil end
  local out
  if ns.IsForever then
    local f = D.F and D.F[id]
    if f then
      out = { made = (f[1] or 0) > 0 and f[1] or nil, reag = {} }
      for i = 2, #f - 1, 2 do out.reag[#out.reag + 1] = { id = f[i], n = f[i + 1], basic = true } end
    end
  else
    local sp = D.R and D.R[id]
    local T = C_TradeSkillUI
    if sp and T and T.GetRecipeSchematic then
      local ok, sch = pcall(T.GetRecipeSchematic, sp, false)
      if ok and type(sch) == "table" then
        local BASIC = Enum and Enum.CraftingReagentType and Enum.CraftingReagentType.Basic or 1
        out = { made = sch.outputItemID, reag = {} }
        for _, rs in ipairs(sch.reagentSlotSchematics or {}) do
          local r1 = rs.reagents and rs.reagents[1]
          if r1 and r1.itemID and (rs.quantityRequired or 0) > 0 then
            out.reag[#out.reag + 1] = { id = r1.itemID, n = rs.quantityRequired, basic = rs.reagentType == BASIC }
          end
        end
      end
    end
  end
  recipeCache[id] = out or false
  return out
end
end

local function QualityRGB(q)
  if q and q >= 2 and ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q] then
    local qc = ITEM_QUALITY_COLORS[q]
    return { qc.r, qc.g, qc.b }
  end
end

-- Enchantement : juste l'effet. "Enchante : Enchantement de bottes - dexterite du lynx" -> "Dexterite du lynx",
-- "Enchantement d'arme : Croise" -> "Croise" ; "+7 Agilite" reste tel quel. La couleur verte dit deja que c'est un
-- enchantement, l'emplacement que c'est sur les bottes. Icone de qualite et codes couleur conserves.
local UPPER_ACC = { ["\195\169"] = "\195\137", ["\195\168"] = "\195\136", ["\195\170"] = "\195\138",
  ["\195\160"] = "\195\128", ["\195\162"] = "\195\130", ["\195\174"] = "\195\142", ["\195\180"] = "\195\148",
  ["\195\187"] = "\195\155", ["\195\167"] = "\195\135" }
local function CompactEnchant(s)
  if type(s) ~= "string" or s == "" then return s end
  local lead = s:match("^|c%x%x%x%x%x%x%x%x") or s:match("^|cn[^:]*:") or ""
  local body = s:sub(#lead + 1)
  local fmt = ENCHANTED_TOOLTIP_LINE
  local pre = type(fmt) == "string" and Plain(fmt):match("^(.-)%%") or nil
  if pre and pre ~= "" and body:sub(1, #pre) == pre then body = body:sub(#pre + 1) end
  body = body:gsub("^%s+", "")
  if not body:match("^[%+%-]?%d") then
    local rest = body:match("^.-%s\226\128\147%s(.+)$") or body:match("^.-%s%-%s(.+)$")
      or body:match("^[^|:%d]-:%s*(.+)$")
    if rest and rest:find("[%a\128-\255]") then body = rest end
    local c2 = body:sub(1, 2)
    if UPPER_ACC[c2] then body = UPPER_ACC[c2] .. body:sub(3)
    else body = body:gsub("^%l", string.upper) end
  end
  return lead .. body
end
TP.CompactEnchant = CompactEnchant

-- Piece transformee par le catalyseur (Retail) : objet d'origine, dans le lien. Apres l'ID (champ 1) : champ 13 =
-- nombre n de bonus IDs, puis les n bonus, puis le nombre de modificateurs et leurs paires (type, valeur). Type 64
-- (non documente) = ID de l'objet d'origine. Piece non catalysee : pas de type 64.
local function CatalystBase(tt)
  local ok, _, link = pcall(tt.GetItem, tt)
  if not ok or type(link) ~= "string" or Sec(link) then return nil end
  local body = link:match("item:([%-%d:]+)")
  if not body then return nil end
  local f = {}
  for v in (body .. ":"):gmatch("([^:]*):") do f[#f + 1] = tonumber(v) or 0 end
  local n = f[13] or 0
  local k = 14 + n
  local nm = f[k] or 0
  for i = 1, nm do
    local ty, val = f[k + 2 * i - 1], f[k + 2 * i]
    if ty == 64 and val and val > 0 then return val end
  end
  return nil
end

-- Nom pas encore connu du jeu : demande, puis infobulles redessinees a son arrivee
local catWait, catFrame = {}, nil
local function CatalystWait(id)
  if catWait[id] then return end
  catWait[id] = true
  if C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, id) end
  if not catFrame then
    catFrame = CreateFrame("Frame")
    catFrame:SetScript("OnEvent", function(_, _, got)
      if got and catWait[got] then
        catWait[got] = nil
        if not next(catWait) then catFrame:UnregisterEvent("GET_ITEM_INFO_RECEIVED") end
        if TP.Refresh then TP.Refresh() end
      end
    end)
  end
  catFrame:RegisterEvent("GET_ITEM_INFO_RECEIVED")
end

local function ReadItem(tt, data)
  local lines, price, hasData = NativeLines(tt, data)
  if not lines then return end
  local id = ItemID(tt, data)
  local model = { kind = "item", lines = {}, id = id, icon = ItemIcon(id) }
  local st = { first = true, inSet = false, setTotal = 0, setItems = 0 }
  local gii = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  if id and gii then
    local okI, _, _, _, _, _, classID = pcall(gii, id)
    st.recipe = okI and classID == 9   -- Enum.ItemClass.Recipe
  end
  model.recipe = st.recipe or nil
  local rd = st.recipe and RecipeData(id) or nil
  local hadPrice, hadAuction = false, false
  for _, x in ipairs(lines) do
    if x.blank then
      st.inSet = false
      if st.recipe then
        if st.recipeUse and not st.recipeIn and not st.recipeDone then st.recipeIn = true
        elseif st.recipeIn and st.recipeSeen and not st.recipeTyped then st.recipeIn, st.recipeDone = false, true end
      end
    else
      local el = ClassifyItem(x, st, hasData)
      if el == "use" and st.recipe then st.recipeUse = true end
      if TP.debugMacro then
        local tn = tostring(x.ty)
        for k, v in pairs(LT) do if v == x.ty then tn = k end end
        print("|cffffcc00[AishTip]|r " .. el .. " <- type=" .. tn .. " | " .. tostring(x.pl):gsub("|", "||")
          .. (x.r and (" || R=" .. tostring(x.r):gsub("|", "||")) or "") .. (x.src and (" [" .. x.src .. "]") or ""))
      end
      local line = { el = el, l = x.l, r = x.r, lc = x.lc, rc = x.rc, src = x.src }
      -- Nom de l'objet fabrique : le jeu le precede d'un retour a la ligne
      if el == "recipeItem" and type(x.l) == "string" and not Sec(x.l) then line.l = x.l:gsub("^[\r\n]+", "") end
      -- Objet fabrique : chaque ligne classee comme dans une infobulle d'objet (nom, liaison, armure, stats...) pour
      -- reprendre le style de ces champs (en plus petit, cf. Compose)
      if el == "recipeItem" then
        st.sub = st.sub or { first = true, inSet = false, setTotal = 0, setItems = 0 }
        local xs = x
        if type(x.pl) == "string" then
          xs = {}
          for k, v in pairs(x) do xs[k] = v end
          xs.pl = x.pl:gsub("^[\r\n]+", "")
        end
        local okS, sub = pcall(ClassifyItem0, xs, st.sub, hasData)
        if okS and sub and sub ~= "other" and sub ~= "extras" and sub ~= "recipeItem" then line.sub = sub end
        -- Nom : petite icone de l'objet devant (objet connu du jeu)
        if line.sub == "name" and type(xs.pl) == "string" then
          local ico = rd and rd.made and ItemIcon(rd.made)
          if not ico and gii then
            local okN, cid = pcall(gii, Strip(xs.pl))
            ico = okN and cid and ItemIcon(cid)
          end
          if ico and type(line.l) == "string" then line.l = "|T" .. ico .. ":0:0:0:0:64:64:5:59:5:59|t " .. line.l end
        end
      end
      if el == "enchant" and type(x.l) == "string" and not Sec(x.l) then line.l = CompactEnchant(x.l) end
      if el == "reagents" and rd then line.reag = rd.reag end
      if el == "auction" then
        -- Libelle d'AishCore (meme champ quel que soit l'addon), nombre de la pile garde
        hadAuction = true
        local T = TTm()
        local lbl = T and T.LBL or { 0.62, 0.62, 0.62 }
        line.l = L["TOOLTIP_AUCTION"] .. (TP.AuctionSuffix(x.pl) or "")
        -- Meme mise en forme que le prix de vente (espacement, pieces a zero omises)
        line.r = Money(TP.ParseMoney(x.r)) or TP.TrimMoney(x.r)
        line.lc = { lbl[1], lbl[2], lbl[3] }
      elseif el == "price" then
        hadPrice = true
        local m = Money(price)
        -- Somme deja ecrite dans le texte de gauche (icone de piece, chiffres) : libelle seul, somme a droite
        if m and type(x.l) == "string" and (x.l:find("|T", 1, true) or x.l:find("%d")) then
          line.l = (SELL_PRICE or "Sell Price") .. ":"
        end
        line.r = m or x.r
      elseif el == "socket" and x.kl then
        local icon = x.kl.gemIcon
        if Sec(icon) then icon = nil end
        if not icon then
          local sty = x.kl.socketType
          if type(sty) == "string" and not Sec(sty) then icon = "Interface\\ItemSocketingFrame\\UI-EmptySocket-" .. sty end
        end
        if icon then line.l = "|T" .. icon .. ":0|t " .. x.l end
      end
      model.lines[#model.lines + 1] = line
      -- Vitesse de l'arme (texte de droite de la ligne des degats) : champ a part
      if el == "damage" and x.r and not Sec(x.r) and type(x.r) == "string" and x.r ~= "" then
        line.r, line.rc = nil, nil
        model.lines[#model.lines + 1] = { el = "speed", l = x.r, lc = x.rc or x.lc }
      end
    end
  end
  if not hadPrice and price then
    model.lines[#model.lines + 1] = { el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(price), lc = { 1, 1, 1 } }
  end
  if not hadAuction and (id or price) then
    local v = Money(TP.AuctionPrice(tt, id))
    if v then AddOurs(model, "auction", L["TOOLTIP_AUCTION"], v) end
  end
  if id then
    local q = C_Item and C_Item.GetItemQualityByID and C_Item.GetItemQualityByID(id)
    if q == nil and GetItemInfo then q = select(3, GetItemInfo(id)) end
    if q and not Sec(q) then model.quality = q; model.accent = QualityRGB(q) end
  end
  local T = TTm()
  local c = Cfg()
  if id and c.itemCount ~= false and T and T.ItemCountText then
    local v = T.ItemCountText(id)
    if v then AddOurs(model, "count", L["TOOLTIP_ITEM_COUNT"], v) end
  end
  local base = CatalystBase(tt)
  if base then
    local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local name, _, q = gi(base)
    if name and not Sec(name) then
      AddOurs(model, "catalyst", L["TOOLTIP_CATALYST"], name)
      local qc = QualityRGB(q)
      if qc then model.lines[#model.lines].rc = qc end
    else
      CatalystWait(base)
    end
  end
  if id and T and T.ShowIDs and T.ShowIDs() then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], tostring(id)) end
  -- Comparaison (Retail) : "Actuellement equipe" n'est pas une ligne de l'infobulle mais un en-tete a part
  -- (CompareHeader) -> ajoute en tete comme champ "compare". Forever : ligne de texte, deja lue.
  if tt == ShoppingTooltip1 or tt == ShoppingTooltip2 then
    local has = false
    for _, ln in ipairs(model.lines) do if ln.el == "compare" then has = true; break end end
    local h = tt.CompareHeader
    if not has and not (h and h.IsShown and not h:IsShown()) then
      local txt
      local lbl = h and (h.Label or h.Text)
      if lbl and lbl.GetText then
        local okT, t = pcall(lbl.GetText, lbl)
        if okT and type(t) == "string" and not Sec(t) and t ~= "" then txt = t end
      end
      txt = txt or CURRENTLY_EQUIPPED
      if txt then table.insert(model.lines, 1, { el = "compare", l = txt, lc = { 0.5, 0.5, 0.5 } }) end
    end
  end
  return model
end

-------------------------------------------------------------------------------------------------------------------
-- Sorts et auras
-------------------------------------------------------------------------------------------------------------------
local SPELL_VALUE_PATS = { "SPELL_RANGE", "SPELL_RANGE_AREA", "SPELL_RANGE_DUAL", "SPELL_CAST_TIME_SEC",
  "SPELL_CAST_TIME_MIN", "SPELL_RECAST_TIME_SEC", "SPELL_RECAST_TIME_MIN", "SPELL_RECAST_TIME_HOURS",
  "SPELL_RECAST_TIME_CHARGES_SEC", "SPELL_RECAST_TIME_CHARGES_MIN", "SPELL_RECHARGE_TIME_SEC", "SPELL_RECHARGE_TIME_MIN" }
local SPELL_VALUE_EXACT = { "SPELL_CAST_TIME_INSTANT", "SPELL_CAST_TIME_INSTANT_NO_MANA", "SPELL_CAST_CHANNELED",
  "SPELL_ON_NEXT_SWING", "SPELL_ON_NEXT_RANGED", "SPELL_PASSIVE", "MELEE_RANGE", "SPELL_RANGE_UNLIMITED" }
local SPELL_TIME_PATS = { "SPELL_TIME_REMAINING_SEC", "SPELL_TIME_REMAINING_MIN", "SPELL_TIME_REMAINING_HOURS",
  "SPELL_TIME_REMAINING_DAYS" }

local ValuePart
-- Mots : RANK, debut de TOOLTIP_TALENT_RANK ("Rang %d/%d"), formes fixes ; espaces insecables acceptes
function TP.IsRankHeader(pl)
  if type(pl) ~= "string" or Sec(pl) or #pl > 40 then return false end
  if not TP.rankWords then
    local ws, seen = {}, {}
    local function Add(w)
      if type(w) ~= "string" then return end
      w = Plain(w):gsub("%%.*$", ""):gsub("[%s\194\160:]+$", ""):gsub("^%s+", "")
      if w ~= "" and not seen[w:lower()] then seen[w:lower()] = true; ws[#ws + 1] = w:lower() end
    end
    Add(RANK); Add(TOOLTIP_TALENT_RANK); Add(TRADESKILL_RECIPE_LEVEL_TOOLTIP_RANK)
    for _, w in ipairs({ "Rank", "Rang", "Rango", "Stufe" }) do Add(w) end
    TP.rankWords = ws
  end
  local t = pl:gsub("\194\160", " "):gsub("\226\128\175", " "):lower()
  for _, w in ipairs(TP.rankWords) do
    if t:find("^%s*" .. w:gsub("%p", "%%%0") .. "%s*%d+%s*:?%s*$") then return true end
  end
  return false
end

local function ClassifySpell(x, st, hasData)
  local pl, r, ty, lc = x.pl, x.r, x.ty, x.lc
  st.i = (st.i or 0) + 1
  if st.first then st.first = false; return "name" end
  -- Seule ligne ajoutee par le module aux sorts : l'ID ("Monture de bataillon" passait pour la ligne "Monture"
  -- des unites)
  local ours = OurLabel(pl)
  if ours == "id" then return ours end
  if ty ~= nil and ty ~= true and IsLT(ty, "SpellName") then return "name" end
  if MatchAny(pl, SPELL_TIME_PATS) then return "time" end
  if IsRed(lc) then return "require" end
  -- Talent a plusieurs rangs (arbre de talents) : "Rang 1", "Rang 2"... avant chaque description -> dans la
  -- description, a sa place
  if not r and TP.IsRankHeader(pl) then st.desc = true; return "desc" end
  if not st.desc then
    local exact = false
    for _, n in ipairs(SPELL_VALUE_EXACT) do
      local g = _G[n]
      if type(g) == "string" and Plain(g) == pl then exact = true; break end
    end
    if r or exact or MatchAny(pl, SPELL_VALUE_PATS) or (st.i <= 4 and #pl <= 30 and not IsYellow(lc)) then
      return "values"
    end
    st.desc = true
    return "desc"
  end
  if IsYellow(lc) or #pl > 60 then return "desc" end
  if hasData and ty == nil then return x.src == "_blizz" and "other" or "extras" end
  return "other"
end

-- Valeur d'un sort reconnue a son texte (chaines du jeu), sinon a sa place : 1re ligne gauche = cout, droite =
-- portee ; 2e ligne gauche = incantation, droite = recharge (disposition du jeu)
local RANGE_PATS = { "SPELL_RANGE", "SPELL_RANGE_AREA", "SPELL_RANGE_DUAL" }
local RANGE_EXACT = { "MELEE_RANGE", "SPELL_RANGE_UNLIMITED" }
local CD_PATS = { "SPELL_RECAST_TIME_SEC", "SPELL_RECAST_TIME_MIN", "SPELL_RECAST_TIME_HOURS", "SPELL_RECAST_TIME_DAYS",
  "SPELL_RECAST_TIME_CHARGES_SEC", "SPELL_RECAST_TIME_CHARGES_MIN", "SPELL_RECHARGE_TIME_SEC", "SPELL_RECHARGE_TIME_MIN" }
local CAST_PATS = { "SPELL_CAST_TIME_SEC", "SPELL_CAST_TIME_MIN" }
local CAST_EXACT = { "SPELL_CAST_TIME_INSTANT", "SPELL_CAST_TIME_INSTANT_NO_MANA", "SPELL_CAST_CHANNELED",
  "SPELL_ON_NEXT_SWING", "SPELL_ON_NEXT_RANGED", "SPELL_PASSIVE" }
local function IsExact(pl, names)
  for _, n in ipairs(names) do
    local g = _G[n]
    if type(g) == "string" and Plain(g) == pl then return true end
  end
  return false
end
ValuePart = function(pl, line, side)
  if MatchAny(pl, RANGE_PATS) or IsExact(pl, RANGE_EXACT) then return "range" end
  if MatchAny(pl, CD_PATS) then return "cooldown" end
  if MatchAny(pl, CAST_PATS) or IsExact(pl, CAST_EXACT) then return "cast" end
  if line <= 1 then return side == "l" and "cost" or "range" end
  return side == "l" and "cast" or "cooldown"
end

local function SpellIcon(id)
  if C_Spell and C_Spell.GetSpellTexture then return C_Spell.GetSpellTexture(id) end
  return GetSpellTexture and GetSpellTexture(id)
end

-- Infobulle d'une macro : nom de la macro ("" si inconnu), nil sinon. Type de donnees Macro, ou bouton d'action
-- proprietaire dont l'action est une macro.
local function MacroOf(tt, data)
  local E = Enum and Enum.TooltipDataType
  local isMacro = E and E.Macro ~= nil and data and not Sec(data.type) and data.type == E.Macro
  local ok, owner = pcall(tt.GetOwner, tt)
  local slot
  if ok and owner and not Sec(owner) and type(owner) == "table" then
    local okA, a = pcall(function()
      local v = owner.action
      if type(v) ~= "number" and owner._state_type == "action" then v = owner._state_action end   -- LibActionButton
      if type(v) ~= "number" and owner.GetAttribute then v = tonumber(owner:GetAttribute("action")) end
      if type(v) ~= "number" and owner.CalculateAction then v = owner:CalculateAction() end
      return v
    end)
    if okA and type(a) == "number" and not Sec(a) then slot = a end
  end
  local AB = C_ActionBar
  local Info = GetActionInfo or (AB and AB.GetActionInfo)
  if slot and Info then
    local okI, kind = pcall(Info, slot)
    if okI and not Sec(kind) and kind == "macro" then isMacro = true end
  end
  if not isMacro and slot and AB and AB.IsMacro then   -- repli d'API
    local okM, m = pcall(AB.IsMacro, slot)
    if okM and not Sec(m) and m == true then isMacro = true end
  end
  if TP.debugMacro then
    print("|cffffcc00[AishTip]|r macro : type=" .. tostring(data and data.type) .. " slot=" .. tostring(slot)
      .. " -> " .. tostring(isMacro))
  end
  if not isMacro then return nil end
  local name = ""
  local Txt = GetActionText or (AB and AB.GetActionText)
  if slot and Txt then
    local okT, t = pcall(Txt, slot)
    if okT and type(t) == "string" and not Sec(t) then name = t end
  end
  -- Infobulle de type Macro : son numero est data.id
  if name == "" and data and IsMacroType(data.type) and GetMacroInfo then
    local idx = data.id
    if not Sec(idx) and type(idx) == "number" then
      local okM, mn = pcall(GetMacroInfo, idx)
      if okM and type(mn) == "string" and not Sec(mn) then name = mn end
    end
  end
  return name
end

-- Valeurs d'un sort devenues secretes dans l'infobulle (combat, Midnight) : reprises de l'API du sort quand elle
-- reste lisible (cout, incantation, portee, recharge de base, description) ; sinon la valeur du jeu est affichee
-- telle quelle (description : place de quelques lignes reservee)
function TP.SpellFallback(model, id)
  local function N(v) if type(v) == "number" and not Sec(v) then return v end end
  local function S(v) if type(v) == "string" and not Sec(v) and v ~= "" then return v end end
  local function Fmt(fmt, ...)
    if type(fmt) ~= "string" then return nil end
    local ok, r = pcall(string.format, fmt, ...)
    return ok and r or nil
  end
  local info
  if C_Spell and C_Spell.GetSpellInfo then
    local ok, i = pcall(C_Spell.GetSpellInfo, id)
    if ok and type(i) == "table" and not Sec(i) then info = i end
  end
  local get = {
    cost = function()
      if not (C_Spell and C_Spell.GetSpellPowerCost) then return end
      local ok, costs = pcall(C_Spell.GetSpellPowerCost, id)
      if not ok or type(costs) ~= "table" or Sec(costs) then return end
      local parts = {}
      for _, c in ipairs(costs) do
        local amt, nm = N(c.cost), S(c.name)
        if amt and amt > 0 then
          local lbl = nm and (S(_G[nm]) or nm) or ""
          parts[#parts + 1] = (BreakUpLargeNumbers and BreakUpLargeNumbers(amt) or tostring(amt)) .. " " .. lbl
        end
      end
      return parts[1] and table.concat(parts, ", ") or nil
    end,
    cast = function()
      local ct = info and N(info.castTime)
      if ct and ct > 0 then return Fmt(SPELL_CAST_TIME_SEC, ct / 1000) end
    end,
    range = function()
      local mx = info and N(info.maxRange)
      if mx and mx > 0 then return Fmt(SPELL_RANGE, tostring(math.floor(mx + 0.5))) end
    end,
    cooldown = function()
      if not GetSpellBaseCooldown then return end
      local ok, ms = pcall(GetSpellBaseCooldown, id)
      ms = ok and N(ms)
      if not ms or ms <= 0 then return end
      local sec = ms / 1000
      if sec >= 60 then return Fmt(SPELL_RECAST_TIME_MIN, sec / 60) end
      return Fmt(SPELL_RECAST_TIME_SEC, sec)
    end,
    desc = function()
      if not (C_Spell and C_Spell.GetSpellDescription) then return end
      local ok, d = pcall(C_Spell.GetSpellDescription, id)
      return ok and S(d) or nil
    end,
  }
  for _, ln in ipairs(model.lines) do
    local v = ln.l and TP.SECRET[ln.l]
    if v ~= nil and get[ln.el] then
      local ok, txt = pcall(get[ln.el])
      if ok and txt then ln.l = txt
      elseif ln.el == "desc" then ln.l = TP.SecretHolder(v, 10, 6) end
    end
  end
end

local function ReadSpell(tt, data)
  local id = data and data.id
  if Sec(id) or type(id) ~= "number" then id = nil end
  if data and IsMacroType(data.type) then
    local k, sid = MacroTarget(data)
    id = (k == "spell") and sid or nil
  end
  local nm1
  if id and C_Spell and C_Spell.GetSpellName then
    local okN, nm = pcall(C_Spell.GetSpellName, id)
    if okN and type(nm) == "string" and not Sec(nm) then nm1 = nm end
  end
  local lines, _, hasData = NativeLines(tt, data, nm1)
  if not lines then return end
  local icon
  -- Monture : id = monture (journal) ou sort d'invocation ; icone et sort retrouves par le journal des montures
  local E = Enum and Enum.TooltipDataType
  if id and E and E.Mount ~= nil and data.type == E.Mount and C_MountJournal and C_MountJournal.GetMountInfoByID then
    local name, sid, mIcon = C_MountJournal.GetMountInfoByID(id)
    if (name == nil or Sec(name)) and C_MountJournal.GetMountFromSpell then
      local mid = C_MountJournal.GetMountFromSpell(id)
      if mid and not Sec(mid) then name, sid, mIcon = C_MountJournal.GetMountInfoByID(mid) end
    end
    if mIcon and not Sec(mIcon) then icon = mIcon end
    if sid and not Sec(sid) then id = sid end
  end
  local model = { kind = "spell", lines = {}, id = id, icon = icon or (id and SpellIcon(id)) }
  local st = { first = true }
  local vi = 0
  for _, x in ipairs(lines) do
    if not x.blank then
      local el = ClassifySpell(x, st, hasData)
      if el == "name" and x.r and x.r ~= "" and #model.lines == 0 then
        -- Rang / "Talent" : element a part (a droite du nom par defaut)
        model.lines[#model.lines + 1] = { el = "name", l = x.l, lc = x.lc }
        model.lines[#model.lines + 1] = { el = "rank", l = x.r, lc = x.rc or x.lc }
      elseif el == "values" then
        -- Cout / portee / incantation / recharge : un element par valeur (gauche et droite de chaque ligne)
        vi = vi + 1
        if x.l and Plain(x.l) ~= "" then
          model.lines[#model.lines + 1] = { el = ValuePart(Plain(x.l), vi, "l"), l = x.l, lc = x.lc }
        end
        if x.r and Plain(x.r) ~= "" then
          model.lines[#model.lines + 1] = { el = ValuePart(Plain(x.r), vi, "r"), l = x.r, lc = x.rc or x.lc }
        end
      else
        model.lines[#model.lines + 1] = { el = el, l = x.l, r = x.r, lc = x.lc, rc = x.rc, src = x.src }
      end
    end
  end
  -- Macro : ligne "Macro" (nom de la macro) sous le nom, sinon rien ne la distingue du sort nu
  local mName = MacroOf(tt, data)
  if mName then
    table.insert(model.lines, math.min(2, #model.lines + 1),
      { el = "macro", l = (MACRO or "Macro") .. (mName ~= "" and (" : " .. mName) or ""), lc = { 0.62, 0.62, 0.62 } })
    -- Macro dont le jeu ne donne pas le sort (macros generees par Clicked, /click...) : sort retrouve par son nom
    -- (1re ligne), icone du bouton d'action en dernier recours
    if not id then
      local nm = model.lines[1] and model.lines[1].l
      if type(nm) == "string" and not Sec(nm) and nm ~= "" then
        nm = Plain(nm)
        local sid
        if C_Spell and C_Spell.GetSpellInfo then
          local okI, info = pcall(C_Spell.GetSpellInfo, nm)
          if okI and type(info) == "table" and not Sec(info.spellID) then sid = info.spellID end
        elseif GetSpellInfo then
          local okI, _, _, _, _, _, _, s2 = pcall(GetSpellInfo, nm)
          if okI and not Sec(s2) then sid = s2 end
        end
        if type(sid) == "number" then id = sid; model.id = sid; model.icon = SpellIcon(sid) end
      end
    end
    if not model.icon then
      local okO, owner = pcall(tt.GetOwner, tt)
      if okO and type(owner) == "table" and not Sec(owner) then
        local okT, tex = pcall(function()
          local ic = owner.icon or owner.Icon
          if ic and ic.GetTexture then return ic:GetTexture() end
        end)
        if okT and tex ~= nil and not Sec(tex) then model.icon = tex end
      end
    end
  end
  if TP.secretSeen and id then TP.SpellFallback(model, id) end
  local T = TTm()
  if id and T and T.SchoolRGB then
    local r, g, b = T.SchoolRGB(id)
    if r then model.accent = { r, g, b } end
  end
  -- Ecole de magie (Libs/SpellSchools : masque du sort), dans sa couleur
  local sch = id and TP.SchoolName(id)
  if sch then
    local acc = model.accent
    model.lines[#model.lines + 1] = { el = "school", l = sch, lc = acc and { acc[1], acc[2], acc[3] } or { 1, 1, 1 } }
  end
  return model
end

-- Nom de l'ecole d'un sort d'apres son masque (1 physique, 2 sacre, 4 feu, 8 nature, 16 givre, 32 ombre,
-- 64 arcanes) : nom du jeu pour les combinaisons connues (Givrefeu...), sinon ecoles jointes par " / "
do
  local BASE = { [1] = "PHYSICAL", [2] = "HOLY", [4] = "FIRE", [8] = "NATURE", [16] = "FROST", [32] = "SHADOW", [64] = "ARCANE" }
  local COMBO = { [3] = "HOLYSTRIKE", [5] = "FLAMESTRIKE", [6] = "HOLYFIRE", [9] = "STORMSTRIKE", [10] = "HOLYSTORM",
    [12] = "FIRESTORM", [17] = "FROSTSTRIKE", [18] = "HOLYFROST", [20] = "FROSTFIRE", [24] = "FROSTSTORM",
    [28] = "ELEMENTAL", [33] = "SHADOWSTRIKE", [34] = "SHADOWLIGHT", [36] = "SHADOWFLAME", [40] = "SHADOWSTORM",
    [48] = "SHADOWFROST", [65] = "SPELLSTRIKE", [66] = "DIVINE", [68] = "SPELLFIRE", [72] = "SPELLSTORM",
    [80] = "SPELLFROST", [96] = "SPELLSHADOW", [124] = "CHROMATIC", [126] = "MAGIC", [127] = "CHAOS" }
  local Raw
  -- Nom du jeu sans ses parentheses ("(Feu)" -> "Feu")
  function TP.SchoolName(id)
    local s = Raw(id)
    if s then s = s:gsub("^%s*%((.-)%)%s*$", "%1") end
    return s
  end
  function Raw(id)
    local m = ns.SpellSchools and ns.SpellSchools[id]
    if type(m) ~= "number" or m <= 0 then return nil end
    if GetSchoolString then
      local ok, s = pcall(GetSchoolString, m)
      if ok and type(s) == "string" and s ~= "" and not Sec(s) then return s end
    end
    local k = BASE[m] or COMBO[m]
    local g = k and _G["STRING_SCHOOL_" .. k]
    if type(g) == "string" and g ~= "" then return g end
    local parts = {}
    for bit_ = 1, 64 do
      if BASE[bit_] and bit.band(m, bit_) ~= 0 then
        local n = _G["STRING_SCHOOL_" .. BASE[bit_]]
        if n then parts[#parts + 1] = n end
      end
    end
    return parts[1] and table.concat(parts, " / ") or nil
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Unites
-------------------------------------------------------------------------------------------------------------------
-- "Familier de X", "Gardien de X"... (proprietaire d'un familier / serviteur)
local OWNER_PATS = { "UNITNAME_TITLE_PET", "UNITNAME_TITLE_MINION", "UNITNAME_TITLE_GUARDIAN", "UNITNAME_TITLE_CHARM",
  "UNITNAME_TITLE_COMPANION", "UNITNAME_TITLE_CREATION", "UNITNAME_TITLE_SQUIRE" }
-- Joueur ou non : un membre du groupe eloigne peut ne plus etre reconnu par UnitIsPlayer, son GUID oui. nil = inconnu
function TP.IsPlayerUnit(unit)
  local ip = UnitIsPlayer(unit)
  if not Sec(ip) and ip then return true end
  local g = UnitGUID(unit)
  if type(g) == "string" and not Sec(g) then return g:find("^Player%-") ~= nil end
  if Sec(ip) then return nil end
  return false
end

-- Localisation d'un membre du groupe : liste du groupe (nom de zone), sinon carte de l'unite.
-- Renvoie membre du groupe (oui / non), zone, nom de carte
function TP.GroupLocation(unit)
  local function In(fn)
    local ok, v = pcall(fn, unit)
    return ok and not Sec(v) and v and true or false
  end
  if not (In(UnitInParty) or In(UnitInRaid)) then return false end
  local function Text(v) if type(v) == "string" and not Sec(v) and v ~= "" and v ~= PLAYER_OFFLINE then return v end end
  local zone, map
  local full = Text(GetUnitName and GetUnitName(unit, true))
  if full and GetRaidRosterInfo then
    for i = 1, GetNumGroupMembers() do
      local ok, name, _, _, _, _, _, z = pcall(GetRaidRosterInfo, i)
      if ok and Text(name) == full then zone = Text(z); break end
    end
  end
  if C_Map and C_Map.GetBestMapForUnit then
    local ok, id = pcall(C_Map.GetBestMapForUnit, unit)
    if ok and type(id) == "number" and not Sec(id) then
      local okI, info = pcall(C_Map.GetMapInfo, id)
      if okI and type(info) == "table" then map = Text(info.name) end
    end
  end
  return true, zone, map
end

local function ClassifyUnit(x, st, hasData)
  local pl, ty = x.pl, x.ty
  if st.first then st.first = false; return "name" end
  local ours = OurLabel(pl)
  if ours then return ours end
  if ty ~= nil and ty ~= true then
    if IsLT(ty, "QuestTitle") or IsLT(ty, "QuestObjective") or IsLT(ty, "QuestPlayer") then st.quest = true; return "quest" end
    if IsLT(ty, "UnitOwner") then return "owner" end
    -- PNJ : type de creature sur sa propre ligne (Retail) ; joueur : ligne "Specialisation Classe" (decoupee plus loin)
    if IsLT(ty, "UnitType") and not st.isPlayer then return "ctype" end
  end
  if MatchAny(pl, OWNER_PATS) then return "owner" end
  -- PNJ : titre sous le nom ("Maitre de guerre itinerant"), sans chevrons en Retail. Seulement si l'unite n'est
  -- surement pas un joueur (sinon la ligne "Specialisation Classe" pouvait passer pour la guilde)
  if (st.isPlayer == false or st.noUnit) and st.i == 2 and not st.level and not (type(LEVEL) == "string"
     and pl:lower():find(LEVEL:lower(), 1, true)) then
    return "guild"
  end
  -- Guilde d'un joueur : la ligne entiere (hors "<>", "[rang]", "-Royaume"), pas un bout de ligne
  if st.gName then
    local g = pl:gsub("%s*%[.-%]$", ""):gsub("^<(.*)>$", "%1")
    if g == st.gName or g:sub(1, #st.gName + 1) == st.gName .. "-" then st.gName = nil; return "guild" end
  end
  if st.grouped and (pl == st.zone or pl == st.map) then return "location" end
  if not st.level and type(LEVEL) == "string" and pl:lower():find(LEVEL:lower(), 1, true) then
    st.level = true
    return "level"
  end
  if not st.level and pl:match("^<.+>$") then return "guild" end
  if Sets().faction[pl] then return "faction" end
  -- Membre du groupe eloigne : sans guilde connue, le jeu ecrit sa zone a la place de la guilde (2e ligne, sans type)
  if st.grouped and not st.hasGuild and st.i == 2 and not st.level and pl ~= PLAYER_OFFLINE and TP.SECRET[x.l] == nil
     and (ty == nil or ty == true or IsLT(ty, "None")) then
    return "location"
  end
  -- Classic / Forever (lignes sans type) : titre de quete jaune apres la ligne de niveau, objectifs dessous
  -- ("Geoseigneur du crepuscule : 5/10", "- ...")
  if (ty == nil or ty == true or IsLT(ty, "None")) and st.i > 2 and not x.r then
    if IsYellow(x.lc) and (st.level or st.quest) then st.quest = true; return "quest" end
    if st.quest and (pl:find("%d+%s*/%s*%d+") or pl:find("^%s*%-") or x.l:find("^%s")) then return "quest" end
  end
  if hasData and ty == nil then return x.src == "_blizz" and "other" or "extras" end
  return "other"
end

local function TipUnit(tt)
  local ok, _, u = pcall(tt.GetUnit, tt)
  if ok and u and not Sec(u) and type(u) == "string" then
    -- Existence secrete (ennemis en instance) : l'unite est la, seule l'info est cachee
    local e = UnitExists(u)
    if Sec(e) or e then return u end
  end
end

local function IdentitySecret(unit)
  if C_Secrets and C_Secrets.ShouldUnitIdentityBeSecret then
    local s = C_Secrets.ShouldUnitIdentityBeSecret(unit)
    if Sec(s) or s == true then return true end
  end
  return false
end

local function UnitAccent(unit)
  local isPlayer = UnitIsPlayer(unit)
  if not Sec(isPlayer) and isPlayer then
    local _, cf = UnitClass(unit)
    local cc = cf and not Sec(cf) and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cf]
    if cc then return { cc.r, cc.g, cc.b } end
  else
    local tap = UnitIsTapDenied(unit)
    if not Sec(tap) and tap then return { 0.6, 0.6, 0.6 } end
    local react = UnitReaction(unit, "player")
    local fc = react and not Sec(react) and FACTION_BAR_COLORS and FACTION_BAR_COLORS[react]
    if fc then return { fc.r, fc.g, fc.b } end
  end
end

-- Decoupage des unites. Joueurs : "Humaine niveau 90 (Joueur)" -> level ("Niveau 90 (Joueur)") / race ; ligne
-- "Demonologie Demoniste" -> spec / class (Forever : la classe est sur la ligne de niveau). PNJ : "Demon niveau 90
-- (Elite)" -> level / ctype. Niveau commun aux joueurs et PNJ ; race (joueur) et type de creature (PNJ) separes.
local WORDC = "[%a\128-\255]"
local function Str(v) if type(v) == "string" and not Sec(v) and v ~= "" then return v end end
local function Trim(x) return (x:gsub("%s%s+", " "):gsub("^[%s,]+", ""):gsub("[%s,]+$", "")) end
-- Retire `word` de `txt` (mot entier, prolonge jusqu'a la fin du mot : "Humain" -> "Humaine") ; renvoie txt, mot
local function CutWord(txt, word)
  if not word then return txt end
  local a, b = txt:find(word, 1, true)
  if not a then return txt end
  while b < #txt and txt:sub(b + 1, b + 1):match(WORDC) do b = b + 1 end
  return txt:sub(1, a - 1) .. txt:sub(b + 1), txt:sub(a, b)
end

local function SplitLevel(unit, ln)
  local s = ln.l
  if not unit or type(s) ~= "string" or Sec(s) then return { ln } end
  local plain = Plain(s)
  local isPlayer = TP.IsPlayerUnit(unit)
  -- "Niveau 90" / "niveau ??" (insensible a la casse)
  local lv = type(LEVEL) == "string" and LEVEL:lower() or "level"
  local a = plain:lower():find(lv, 1, true)
  local levelStr = ""
  if a then
    local b = a + #lv - 1
    local num = plain:sub(b + 1):match("^[%s\194\160]*[%d%?]+")
    if num then b = b + #num end
    levelStr = plain:sub(a, b)
    plain = plain:sub(1, a - 1) .. plain:sub(b + 1)
    levelStr = levelStr:gsub("^%l", string.upper)
    if num and num:find("?", 1, true) then levelStr = num:match("[%d%?]+") end   -- "Niveau ??" -> "??"
  end
  local tags = {}
  -- Etiquettes entre parentheses ("(Elite)"...) gardees avec le niveau, sauf "(Boss)" (redondant avec "??")
  local boss = "(" .. (type(BOSS) == "string" and BOSS or "Boss"):lower() .. ")"
  plain = plain:gsub("%b()", function(t)
    if t:lower() ~= boss then tags[#tags + 1] = t end
    return ""
  end)
  local class
  if isPlayer then plain, class = CutWord(plain, Str((UnitClass(unit)))) end
  local rest = Trim(plain)
  local lvl = Trim(levelStr .. " " .. table.concat(tags, " "))
  local out = { { el = "level", l = lvl, r = ln.r, lc = ln.lc, rc = ln.rc } }
  if rest ~= "" then out[#out + 1] = { el = isPlayer and "race" or "ctype", l = rest, lc = ln.lc } end
  if class then out[#out + 1] = { el = "class", l = class, lc = ln.lc } end
  return out
end

-- Ligne de specialisation d'un joueur ("Demonologie Demoniste") -> spec / class
local function SplitSpec(unit, ln)
  local cn = Str((UnitClass(unit)))
  if not cn or type(ln.l) ~= "string" or Sec(ln.l) then return nil end
  local plain = Plain(ln.l)
  local rest, class = CutWord(plain, cn)
  if not class then return nil end
  local out = {}
  rest = Trim(rest)
  if rest ~= "" then out[#out + 1] = { el = "spec", l = rest, lc = ln.lc } end
  out[#out + 1] = { el = "class", l = class, lc = ln.lc }
  return out
end

-- Nom "Nepttune <Absent>" -> name / status
local function SplitStatus(ln)
  local s = ln.l
  if type(s) ~= "string" or Sec(s) then return nil end
  for _, g in ipairs({ "CHAT_FLAG_AFK", "CHAT_FLAG_DND" }) do
    local f = Str(_G[g])
    local a, b
    if f then a, b = s:find(f, 1, true) end
    if a then
      local name = (s:sub(1, a - 1) .. s:sub(b + 1)):gsub("|c%x%x%x%x%x%x%x%x|r", ""):gsub("%s+|r", "|r")
        :gsub("%s+$", "")
      return { { el = "name", l = name, r = ln.r, lc = ln.lc, rc = ln.rc }, { el = "status", l = f, lc = ln.lc } }
    end
  end
end

-- Joueur : nom, royaume, titre (UnitPVPName sans le nom), guilde et rang, lus par l'API (valeurs secretes ignorees)
local function EscP(x) return (x:gsub("[%^%$%(%)%%%.%[%]%*%+%-%?]", "%%%0")) end
local function PlayerIdentity(unit)
  local id = {}
  local name, realm = UnitName(unit)
  id.name, id.realm = Str(name), Str(realm)
  local p = UnitPVPName and Str(UnitPVPName(unit))
  if p and id.name and p ~= id.name then
    local t = Trim((p:gsub(EscP(id.name), "", 1)))
    if t ~= "" then id.title, id.pvp = t, p end
  end
  if GetGuildInfo then
    local g, rk = GetGuildInfo(unit)
    id.guild, id.rank = Str(g), Str(rk)
  end
  return id
end

-- Ligne du nom d'un joueur -> name (seul) / title / realm (reglages "Masquer les titres" et "Royaume" respectes)
local function SplitName(nl, id)
  local s = nl.l
  if type(s) ~= "string" or Sec(s) or not id.name then return { nl } end
  local c = Cfg()
  if id.pvp then s = s:gsub(EscP(id.pvp), (id.name:gsub("%%", "%%%%")), 1) end
  s = s:gsub("%s*%(%*%)", "")
  if id.realm then s = s:gsub("%-" .. EscP(id.realm), "", 1) end
  local out = { { el = "name", l = s, r = nl.r, lc = nl.lc, rc = nl.rc } }
  if id.realm and c.realm ~= "hide" then
    out[#out + 1] = { el = "realm", l = c.realm == "show" and id.realm or "(*)", lc = { 0.62, 0.62, 0.62 } }
  end
  if id.title and c.hideTitles == false then out[#out + 1] = { el = "title", l = id.title, lc = { 1, 1, 1 } } end
  return out
end

-- Ligne de guilde d'un joueur -> guild / guildRank
local function SplitGuild(gl, id)
  local s = gl.l
  if type(s) ~= "string" or Sec(s) then return { gl } end
  if id.rank then
    local a, b = s:find(" [" .. id.rank .. "]", 1, true)
    if a then s = s:sub(1, a - 1) .. s:sub(b + 1) end
  end
  -- "In Extremis-Ysondre" : royaume de la guilde ajoute par le jeu (autre royaume que le sien) -> nom seul
  if id.guild then
    local a, b = s:find(id.guild, 1, true)
    if a and s:sub(b + 1, b + 1) == "-" then
      local e = s:find("[|>]", b + 2) or (#s + 1)
      s = s:sub(1, b) .. s:sub(e)
    end
  end
  local out = { { el = "guild", l = s, r = gl.r, lc = gl.lc, rc = gl.rc } }
  if id.rank and Cfg().guildRank ~= false then out[2] = { el = "guildRank", l = id.rank, lc = { 0.62, 0.62, 0.62 } } end
  return out
end

-- Unite de l'infobulle : GetUnit ; sinon jeton du cadre proprietaire (groupe / raid d'un autre addon : "party1") ;
-- sinon mouseover (ennemis en instance : jeton secret), seulement s'il designe le meme GUID que les donnees (survol
-- rapide : mouseover encore sur l'unite precedente -> portrait et couleur d'une autre). GUID illisible : mouseover
-- accepte (portrait et barre de vie affiches sans rien lire).
function TP.FindUnit(tt, data)
  local unit = TipUnit(tt)
  if unit then return unit end
  local guid = type(data) == "table" and data.guid
  if Sec(guid) or type(guid) ~= "string" then guid = nil end
  local okO, owner = pcall(tt.GetOwner, tt)
  if okO and owner and not Sec(owner) and type(owner) == "table" then
    local okU, u = pcall(function()
      local v = rawget(owner, "unit")
      if (v == nil or Sec(v)) and owner.GetAttribute then v = owner:GetAttribute("unit") end
      return v
    end)
    if okU and type(u) == "string" and not Sec(u) and u ~= "" then
      local e = UnitExists(u)
      if Sec(e) or e then
        local g = UnitGUID(u)
        if not guid or Sec(g) or g == guid then return u end
      end
    end
  end
  if tt == GameTooltip then
    local okE, e = pcall(UnitExists, "mouseover")
    if okE and (Sec(e) or e) then
      local g = UnitGUID("mouseover")
      if not guid or Sec(g) or g == guid then return "mouseover" end
    end
  end
  -- Cadre de groupe sans jeton lisible : unite retrouvee par le GUID des donnees
  if guid and UnitTokenFromGUID then
    local okT, u = pcall(UnitTokenFromGUID, guid)
    if okT and type(u) == "string" and not Sec(u) and u ~= "" then return u end
  end
end

local function ReadUnit(tt, data)
  local unit = TP.FindUnit(tt, data)
  local lines, _, hasData = NativeLines(tt, data)
  if not lines then return end
  local model = { kind = "unit", lines = {}, unit = unit, portrait = unit }
  local st = { first = true, noUnit = not unit }
  local id
  if unit then
    st.isPlayer = TP.IsPlayerUnit(unit)
    if st.isPlayer then
      id = PlayerIdentity(unit)
      st.grouped, st.zone, st.map = TP.GroupLocation(unit)
    end
  end
  if unit and GetGuildInfo then
    local g = GetGuildInfo(unit)
    if not Sec(g) and type(g) == "string" and g ~= "" then st.gName, st.hasGuild = g, true end
  end
  local i = 0
  for _, x in ipairs(lines) do
    if not x.blank then
      i = i + 1
      st.i = i
      local line = { el = ClassifyUnit(x, st, hasData), l = x.l, r = x.r, lc = x.lc, rc = x.rc, src = x.src }
      -- Quetes : objectif ("- ...", "x/y") -> puce du gabarit a la place du tiret ; titre : sans puce
      if line.el == "quest" and type(line.l) == "string" and not Sec(line.l) then
        local pq = Plain(line.l)
        if pq:find("^%s*%-") or pq:find("%d+%s*/%s*%d+") then line.qObj = true else line.noBullet = true end
      end
      local parts
      if line.el == "name" then
        parts = SplitStatus(line)
        if id then
          local np = {}
          for _, l2 in ipairs(parts or { line }) do
            for _, l3 in ipairs(l2.el == "name" and SplitName(l2, id) or { l2 }) do np[#np + 1] = l3 end
          end
          parts = np
        end
      elseif line.el == "guild" and id then parts = SplitGuild(line, id)
      elseif line.el == "level" then parts = SplitLevel(unit, line)
      elseif unit and not st.spec and (line.el == "other" or line.el == "extras") then
        if st.isPlayer then parts = SplitSpec(unit, line); if parts then st.spec = true end end
      end
      for _, l2 in ipairs(parts or { line }) do model.lines[#model.lines + 1] = l2 end
    end
  end
  -- Localisation : le jeu ne l'ecrit que si la guilde est inconnue, ajoutee ici dans les autres cas
  if st.grouped and (st.zone or st.map) then
    local has
    for _, ln in ipairs(model.lines) do if ln.el == "location" then has = true; break end end
    if not has then model.lines[#model.lines + 1] = { el = "location", l = st.zone or st.map, lc = { 1, 1, 1 } } end
  end
  -- Ligne de niveau secrete (ennemis en instance) : niveau repris de l'unite s'il est lisible, la ligne redevient
  -- un vrai champ "Niveau" (encart sous l'icone...)
  if unit then
    local has
    for _, ln in ipairs(model.lines) do if ln.el == "level" then has = true; break end end
    if not has then
      local f = UnitEffectiveLevel or UnitLevel
      local okL, lv = pcall(f, unit)
      if okL and type(lv) == "number" and not Sec(lv) then
        local txt = (LEVEL or "Level") .. " " .. (lv > 0 and tostring(lv) or "??")
        -- Ligne secrete en 2e a 4e position (une 2e ligne secrete passe pour le titre du PNJ) : celle coloree
        -- (couleur de difficulte), sinon la 1re ; le titre et le type de creature sont blancs
        local pick
        for i, ln in ipairs(model.lines) do
          if i > 1 and i <= 4 and (ln.el == "other" or ln.el == "guild") and ln.l and TP.SECRET[ln.l] ~= nil then
            local c = ln.lc or { 1, 1, 1 }
            local white = (c[1] or 1) > 0.9 and (c[2] or 1) > 0.9 and (c[3] or 1) > 0.9
            if not white then pick = ln; break end
            pick = pick or ln
          end
        end
        if pick then
          pick.el, pick.l, pick.r = "level", txt, nil
        end
        -- PNJ : la ligne secrete suivante (blanche) = type de creature (place du champ, comme les PNJ allies)
        local hasType
        for _, ln in ipairs(model.lines) do if ln.el == "ctype" then hasType = true; break end end
        if pick and not hasType and st.isPlayer ~= true then
          local after
          for i, ln in ipairs(model.lines) do
            if ln == pick then after = true
            elseif after and i <= 5 and ln.el == "other" and ln.l and TP.SECRET[ln.l] ~= nil then
              ln.el = "ctype"
              break
            end
          end
        end
      end
    end
  end
  if unit then
    model.accent = UnitAccent(unit)
    -- Reaction secrete (ennemis en instance) : couleur de selection, sinon rouge si attaquable
    if not model.accent then
      local okC, r, g, b = pcall(UnitSelectionColor, unit)
      if okC and type(r) == "number" and not Sec(r) and not Sec(g) and not Sec(b) then model.accent = { r, g, b }
      else
        local okA, atk = pcall(UnitCanAttack, "player", unit)
        if okA and not Sec(atk) and atk then
          local fc = FACTION_BAR_COLORS and FACTION_BAR_COLORS[2]
          model.accent = fc and { fc.r, fc.g, fc.b } or { 1, 0.25, 0.25 }
        end
      end
    end
    -- Nom secret : couleur du jeu illisible (blanc) -> celle de la reaction, comme pour les PNJ lisibles
    local n1 = model.lines[1]
    if n1 and n1.el == "name" and n1.l and TP.SECRET[n1.l] ~= nil and model.accent then
      n1.lc = { model.accent[1], model.accent[2], model.accent[3] }
    end
    model.lines[#model.lines + 1] = { el = "health", bar = true }
  end
  -- ID du PNJ : la ligne du module n'est ajoutee qu'a l'ouverture de l'infobulle ; touche d'affichage enfoncee
  -- ensuite (nouveau rendu, MODIFIER_STATE_CHANGED) -> ajoutee ici, comme pour les objets
  local T = TTm()
  local mode = Cfg().showIDs
  if T and T.ShowIDs and not T.ShowIDs() and (mode == "shift" or mode == "ctrl" or mode == "alt") then
    -- Touche relachee : ligne ajoutee a l'ouverture (touche enfoncee) retiree
    local keep = {}
    for _, ln in ipairs(model.lines) do if ln.el ~= "id" then keep[#keep + 1] = ln end end
    model.lines = keep
  elseif unit and st.isPlayer == false and T and T.ShowIDs and T.ShowIDs() then
    local has = false
    for _, ln in ipairs(model.lines) do if ln.el == "id" then has = true; break end end
    local g = not has and UnitGUID(unit)
    if type(g) == "string" and not Sec(g) then
      local k, _, _, _, _, npcID = strsplit("-", g)
      if (k == "Creature" or k == "Vehicle") and npcID then AddOurs(model, "id", L["TOOLTIP_NPC_ID"], npcID) end
    end
  end
  return model
end

local READERS = { item = ReadItem, spell = ReadSpell, unit = ReadUnit,
  toy = function(tt, data)
    local m = ReadItem(tt, data)
    if not m then return end
    m.kind = "toy"
    -- "Jouet de bataillon" : ligne bleue (hors liaison, reconnue a part) -> son propre champ
    for _, ln in ipairs(m.lines) do
      local c = ln.lc
      if (ln.el == "other" or ln.el == "extras" or ln.el == "itemType") and not ln.r and c
         and (c[1] or 1) < 0.3 and (c[3] or 0) > 0.8 then
        ln.el = "toyWarband"
      end
    end
    return m
  end,
  -- Monture : sans ecole de magie (sort d'invocation physique, champ absent du gabarit)
  mount = function(tt, data)
    local m = ReadSpell(tt, data)
    if not m then return end
    m.kind = "mount"
    -- Ligne "Monture de bataillon" (gauche) / "Volante" (droite) : deux champs ; seule, bleue = bataillon
    local out = {}
    for _, ln in ipairs(m.lines) do
      if ln.el == "school" then
        -- retiree
      elseif (ln.el == "cost" or ln.el == "range" or ln.el == "cast" or ln.el == "cooldown")
         and not (ln.el == "cast" and type(ln.l) == "string"
           and (MatchAny(Plain(ln.l), CAST_PATS) or IsExact(Plain(ln.l), CAST_EXACT))) then
        -- Ligne double avant la description, lue comme valeurs d'un sort selon sa place (cout / portee, ou
        -- incantation / recharge) : gauche = bataillon, droite = type ; une vraie incantation reste "cast"
        local left = ln.el == "cost" or ln.el == "cast"
        out[#out + 1] = { el = left and "warband" or "mountType", l = ln.l, lc = ln.lc }
      elseif (ln.el == "other" or ln.el == "extras" or ln.el == "mount") and ln.r then
        out[#out + 1] = { el = "warband", l = ln.l, lc = ln.lc }
        out[#out + 1] = { el = "mountType", l = ln.r, lc = ln.rc or ln.lc }
      elseif ln.el == "other" and ln.lc and (ln.lc[3] or 0) > 0.8 and (ln.lc[1] or 1) < 0.3 then
        out[#out + 1] = { el = "warband", l = ln.l, lc = ln.lc }
      else
        out[#out + 1] = ln
      end
    end
    m.lines = out
    return m
  end }
-- Mascotte du codex : petID (GUID de la donnee, bouton survole ou fiche), sinon espece seule (pas encore collectee)
function READERS.pet(tt, data)
  local PJ = C_PetJournal
  if not PJ then return end
  local function Str(v) return type(v) == "string" and not Sec(v) and v ~= "" and v or nil end
  local function Num(v) return type(v) == "number" and not Sec(v) and v or nil end
  local okO, owner = pcall(tt.GetOwner, tt)
  if not okO or Sec(owner) or type(owner) ~= "table" then owner = nil end
  local par = owner and owner.GetParent and owner:GetParent()
  if Sec(par) or type(par) ~= "table" then par = nil end
  local card = _G.PetJournalPetCard
  local petID = Str(data.guid) or (owner and Str(owner.petID)) or (par and Str(par.petID)) or (card and Str(card.petID))
  if petID and PJ.GetPetInfoByPetID then
    local ok, sp, custom, lv, _, _, _, _, _, _, _, _, _, _, _, canBattle = pcall(PJ.GetPetInfoByPetID, petID)
    if ok and Num(sp) then
      local hp, power, speed, rarity
      if canBattle and PJ.GetPetStats then
        local okS, _, mh, pw, spd, rar = pcall(PJ.GetPetStats, petID)
        if okS then hp, power, speed, rarity = Num(mh), Num(pw), Num(spd), Num(rar) end
      end
      return TP.PetModel(sp, canBattle and Num(lv) or nil, rarity and rarity - 1 or nil, hp, power, speed, Str(custom))
    end
  end
  local sp = (owner and Num(owner.speciesID)) or (par and Num(par.speciesID)) or (card and Num(card.speciesID))
  if sp then return TP.PetModel(sp) end
end
TP.READERS = READERS   -- tests hors jeu (rejeu des infobulles enregistrees)

-------------------------------------------------------------------------------------------------------------------
-- Elements de chaque type (ordre du concepteur ; libelles TTD_EL_<CLE>)
-------------------------------------------------------------------------------------------------------------------
TP.ELEMENTS = {
  item = { "compare", "name", "difficulty", "ilvl", "upgrade", "quality", "slot", "binding", "unique", "itemType", "questStart",
    "damage", "speed", "dps", "armor", "stats", "socket", "enchant", "equip", "use", "itemCd", "charges", "duration", "recipeItem", "reagents", "craftInfo", "setName",
    "setItem", "setBonus", "crafter", "hint", "flavor", "other", "require", "known", "transmog", "eqSets", "delta", "extras",
    "durability", "price", "auction", "count", "catalyst", "id" },
  spell = { "name", "rank", "school", "macro", "cost", "range", "cast", "cooldown", "desc", "time", "require", "other", "extras", "id" },
  unit = { "name", "realm", "status", "title", "guild", "guildRank", "location", "owner", "level", "race", "spec", "class", "ctype", "faction", "health",
    "target", "role", "specInfo", "hero", "ilvlInfo", "mplus", "mount", "quest", "other", "extras", "id" },
  -- Collection : jouets (champs d'objet), montures (champs de sort), mascottes (cage : BattlePetTooltip, TP.PetModel)
  toy = { "name", "quality", "binding", "unique", "itemType", "use", "itemCd", "duration", "hint", "flavor", "require",
    "known", "toyWarband", "other", "extras", "price", "auction", "count", "id" },
  mount = { "name", "cast", "desc", "require", "warband", "mountType", "other", "extras", "id" },
  pet = { "name", "level", "petType", "petHealth", "petPower", "petSpeed", "owned", "id" },
  -- Capacite de mascotte (codex, combat) : cadre propre du jeu, TP.PetAbilityModel
  petAbility = { "name", "petType", "duration", "cooldown", "cdLeft", "other", "hitChance", "desc", "strong", "weak", "id" },
}
function TP.ElementLabel(el)
  local k = "TTD_EL_" .. el:upper()
  local s = L[k]
  if s == nil or s == k then return el end
  return s
end

-------------------------------------------------------------------------------------------------------------------
-- Composition : lignes du modele rangees selon le gabarit (zones en-tete / corps / pied)
-------------------------------------------------------------------------------------------------------------------
local ZONES = { "header", "body", "footer" }

-- Elements ajoutes apres coup, absents d'un gabarit deja personnalise : places apres la 1re ancre presente
-- (insertion en chaine : un element insere sert d'ancre au suivant), sinon en fin
local DEFAULTS = {
  { k = "spell", el = "rank",     after = { "name" }, size = 11, color = { 0.62, 0.62, 0.62 }, sameLine = true },
  { k = "spell", el = "macro",    after = { "rank", "name" }, size = 11, color = { 0.62, 0.62, 0.62 } },
  { k = "spell", el = "school",   after = { "macro", "rank", "name" }, size = 11 },
  { k = "spell", el = "cost",     after = { "values", "macro", "rank", "name" }, size = 11, color = { 0.86, 0.86, 0.86 } },
  { k = "spell", el = "range",    after = { "cost" }, size = 11, color = { 0.86, 0.86, 0.86 }, sameLine = true },
  { k = "spell", el = "cast",     after = { "range", "cost" }, size = 11, color = { 0.86, 0.86, 0.86 } },
  { k = "spell", el = "cooldown", after = { "cast" }, size = 11, color = { 0.86, 0.86, 0.86 }, sameLine = true },
  -- Objets : lignes autrefois rangees dans "Autres lignes du jeu" / "Liaison" / "Indications"
  { k = "item", el = "quality",    after = { "upgrade", "ilvl" } },
  { k = "item", el = "speed",      after = { "damage" }, copy = "damage", right = true, sameLine = true },
  { k = "item", el = "difficulty", after = { "name" } },
  { k = "item", el = "unique",     after = { "binding" } },
  { k = "item", el = "itemType",   after = { "unique", "binding" } },
  { k = "item", el = "questStart", after = { "itemType", "binding" } },
  { k = "item", el = "itemCd",     after = { "use", "equip" } },
  { k = "item", el = "charges",    after = { "itemCd", "use" } },
  { k = "item", el = "duration",   after = { "charges", "use" } },
  { k = "item", el = "crafter",    after = { "setBonus", "hint", "flavor" } },
  { k = "item", el = "known",      after = { "require" } },
  { k = "item", el = "eqSets",     after = { "transmog", "known", "require" } },
  { k = "item", el = "auction",    after = { "price" }, copy = "count" },
  { k = "item", el = "catalyst",   after = { "count", "price" }, copy = "count", clear = { "rightColor" } },
  -- Recettes : objet cree (lignes de l'objet fabrique) puis composants
  { k = "item", el = "recipeItem", after = { "duration", "charges", "use" } },
  { k = "item", el = "reagents",   after = { "recipeItem" } },
  { k = "item", el = "craftInfo",  after = { "itemType", "use" } },
  -- Unites : la ligne de niveau decoupee
  -- Montures : bataillon (gauche) et type (volante, terrestre...) a droite
  { k = "mount", el = "warband",   after = { "desc", "require" }, size = 11 },
  { k = "toy",   el = "toyWarband", after = { "known", "require", "flavor", "use" }, size = 11 },
  { k = "toy",   el = "auction",   after = { "price" }, copy = "count" },
  { k = "mount", el = "mountType", after = { "warband" }, size = 11, sameLine = true },
  { k = "unit", el = "status",   after = { "name" }, sameLine = true },
  { k = "unit", el = "owner",    after = { "guild", "name" }, copy = "guild" },
  -- Joueurs : royaume (a cote du nom), titre, rang de guilde (a cote de la guilde)
  { k = "unit", el = "realm",    after = { "name" }, size = 10, color = { 0.62, 0.62, 0.62 }, sameLine = true },
  { k = "unit", el = "title",    after = { "faction", "status", "realm", "name" } },
  { k = "unit", el = "guildRank", after = { "guild" }, copy = "guild", sameLine = true },
  -- Membres du groupe : localisation, sur sa propre ligne (style de la guilde, visible meme si la guilde est masquee)
  { k = "unit", el = "location", after = { "guildRank", "guild", "name" }, copy = "guild",
    clear = { "hidden", "color", "inCols", "badge", "badgeRight" } },
  { k = "unit", el = "race",     after = { "level" }, sameLine = true },
  { k = "unit", el = "spec",     after = { "race", "level" } },
  { k = "unit", el = "class",    after = { "spec" }, sameLine = true },
  -- PNJ : type de creature, reglages de la race repris
  { k = "unit", el = "ctype",    after = { "class", "race", "level" }, sameLine = true, copy = "race" },
  -- Ancien "Infos" eclate : chaque ligne ajoutee a son champ (style de l'ancien bloc repris)
  { k = "unit", el = "role",     after = { "info", "target" } },
  { k = "unit", el = "specInfo", after = { "role" } },
  { k = "unit", el = "ilvlInfo", after = { "specInfo" } },
  { k = "unit", el = "hero",     after = { "specInfo" }, copy = "specInfo" },
  { k = "unit", el = "mplus",    after = { "ilvlInfo" } },
  { k = "unit", el = "mount",    after = { "mplus" } },
}
TP.DEFAULTS = DEFAULTS
-- Elements remplaces (lignes plus produites) ; npcLevel : fusionne dans "level"
local RETIRED = { values = true, info = true, npcLevel = true }

-- Blocs du gabarit + elements manquants inseres a leur place (nouvelle liste ; le gabarit n'est pas modifie)
-- kind : seulement les elements de ce type (et retire ceux d'un autre type inseres par erreur avant)
function TP.WithDefaults(blocks, kind)
  local mine = {}
  for _, e in ipairs(kind and TP.ELEMENTS[kind] or {}) do mine[e] = true end
  local foreign = {}
  if kind then for _, d in ipairs(DEFAULTS) do if d.k ~= kind and not mine[d.el] then foreign[d.el] = true end end end
  local have = {}
  for _, b in ipairs(blocks) do if b.el then have[b.el] = true end end
  local isDef = {}
  for _, d in ipairs(DEFAULTS) do
    if not have[d.el] and (not kind or d.k == kind) then isDef[d.el] = true end
  end
  local anchorOf = {}
  for _, d in ipairs(DEFAULTS) do
    if isDef[d.el] and (not kind or d.k == kind) then
      for _, a in ipairs(d.after) do
        if have[a] or isDef[a] then anchorOf[d.el] = a; break end
      end
    end
  end
  local byEl = {}
  for _, b in ipairs(blocks) do if b.el and not byEl[b.el] then byEl[b.el] = b end end
  local out, done = {}, {}
  local function Ins(anchor, zone, src)
    for _, d in ipairs(DEFAULTS) do
      if isDef[d.el] and not done[d.el] and anchorOf[d.el] == anchor and (not kind or d.k == kind) then
        done[d.el] = true
        local nb
        local cp = d.copy and byEl[d.copy]
        if cp then
          nb = {}
          for k, v in pairs(cp) do nb[k] = type(v) == "table" and { v[1], v[2], v[3], v[4] } or v end
          nb.el, nb.sameLine, nb.label = d.el, d.sameLine, nil
          for _, key in ipairs(d.clear or {}) do nb[key] = nil end   -- ex. couleur de droite : celle de la qualite
          -- Ancien texte de droite devenu champ (vitesse de l'arme) : il garde la couleur de droite
          if d.right then
            local rc = cp.rightColor
            nb.color = type(rc) == "table" and { rc[1], rc[2], rc[3], rc[4] } or rc
            nb.rightColor, nb.pair, nb.rightOnly, nb.spaceBefore, nb.spaceAfter = nil, nil, nil, nil, nil
          end
        elseif src then
          -- Remplace un element retire : ses reglages sont repris (meme apparence qu'avant le decoupage)
          nb = {}
          for k, v in pairs(src) do
            if k ~= "badge" and k ~= "badgeRight" and k ~= "label" then
              nb[k] = type(v) == "table" and { v[1], v[2], v[3], v[4] } or v
            end
          end
          nb.el = d.el
        else
          nb = { el = d.el, zone = zone, size = d.size, sameLine = d.sameLine,
            color = d.color and { d.color[1], d.color[2], d.color[3] } }
        end
        out[#out + 1] = nb
        Ins(d.el, zone, src)
      end
    end
  end
  for _, b in ipairs(blocks) do
    local retired = b.el and RETIRED[b.el]
    if not (b.el and (retired or foreign[b.el])) then out[#out + 1] = b end
    if b.el then Ins(b.el, b.zone, retired and b or nil) end
  end
  return out
end

-- Encart sous l'icone : bloc { badge = true } (badgeRight : seulement son texte de droite, la ligne garde la gauche)
-- sorti du flux. Renvoie le bloc et sa 1re ligne.
local function BadgeOf(tpl, byEl)
  for _, b in ipairs(tpl.blocks or {}) do
    if b.badge and not b.hidden and b.el and byEl[b.el] then
      local ln = byEl[b.el][1]
      if not b.badgeRight or (ln.r and ln.r ~= "") then return b, ln end
    end
  end
end

-- Composants d'une recette en liste, style des messages epures du tchat : "[icone] Etoffe de tisse-mage x6".
-- Texte du jeu "Composants : A (6), B (2)" (Classic : sans le prefixe) decoupe aux virgules / retours a la ligne.
-- Icone : objet connu du jeu (par son nom), sinon ln.icons[i] (apercu), sinon point d'interrogation.
-- Nom : couleur de qualite (couleur "du jeu" du champ) ; composant en rouge (manquant) garde son rouge.
local function ReagentItems(list)
  local REAG_CROP = ":0:0:0:0:64:64:5:59:5:59|t "
  local gii = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
  local rp = type(SPELL_REAGENTS) == "string" and Plain(SPELL_REAGENTS:gsub("|n", "")):gsub("[%s:]+$", "") or ""
  -- 1. Decoupage du texte
  local ents, cands = {}, nil
  for _, ln in ipairs(list) do
    if type(ln.l) ~= "string" or Sec(ln.l) then return nil end
    if ln.reag then cands = ln.reag end
    local raw = ln.l:gsub("|n", "\n")
    for piece in (raw .. "\n"):gmatch("([^\n]*)\n") do
      for part in (piece .. ","):gmatch("([^,]*),") do
        local pl = Plain(part)
        if rp ~= "" and pl:sub(1, #rp) == rp then pl = pl:sub(#rp + 1):gsub("^[%s:]+", "") end
        if pl ~= "" then
          local name, n = pl:match("^(.-)%s*%((%d+)%)$")
          if not name then
            local have, need
            name, have, need = pl:match("^(.-)%s*%((%d+)%s*/%s*(%d+)%)$")
            n = need
          end
          local lc = ln.lc
          local hex = part:match("|c%x%x(%x%x%x%x%x%x)")
          if hex then
            lc = { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
          end
          ents[#ents + 1] = { name = name or pl, n = tonumber(n), lc = lc, el = ln.el,
            icon = ln.icons and ln.icons[#ents + 1] }
        end
      end
    end
  end
  -- 2. IDs connus (Data/RecipeReagents.lua) : par nom (objet deja charge) sur toute la liste, puis par quantite
  --    (composants de base d'abord), puis dans l'ordre
  if cands then
    local used = {}
    local gn = (C_Item and C_Item.GetItemNameByID) or GetItemInfo
    local function Assign(test)
      for _, e in ipairs(ents) do
        if not e.id then
          for k, r in ipairs(cands) do
            if not used[k] and test(e, r) then used[k] = true; e.id = r.id; break end
          end
        end
      end
    end
    Assign(function(e, r)
      local ok, nm = pcall(gn, r.id)
      return ok and type(nm) == "string" and not Sec(nm) and nm == e.name
    end)
    Assign(function(e, r) return r.n == (e.n or 1) and r.basic end)
    Assign(function(e, r) return r.n == (e.n or 1) end)
    Assign(function(e, r) return r.basic end)
  end
  -- 3. Lignes "[icone] Nom x6" ; sans ID : objet retrouve par son nom (s'il est charge), sinon "?"
  local out = {}
  for _, e in ipairs(ents) do
    local id, icon = e.id, e.icon
    if id then icon = ItemIcon(id) or icon
    elseif gii then
      local ok, iid, _, _, _, ico = pcall(gii, e.name)
      if ok and iid then id = iid; icon = icon or ico end
    end
    local lc = e.lc
    if id and not (lc and IsRed(lc)) and C_Item and C_Item.GetItemQualityByID then
      local q = C_Item.GetItemQualityByID(id)
      local qc = q and not Sec(q) and QualityRGB(q)
      if qc then lc = qc end
    end
    out[#out + 1] = { el = e.el, fixed = true, lc = lc, l = "|T" .. tostring(icon or 134400) .. REAG_CROP .. e.name
      .. ((e.n and e.n > 1) and (" |cff9d9d9dx" .. e.n .. "|r") or "") }
  end
  return out
end

local MergeLines
local function Compose(model, tpl, withBadge)
  local byEl = {}
  for _, ln in ipairs(model.lines) do
    local t = byEl[ln.el]
    if not t then t = {}; byEl[ln.el] = t end
    t[#t + 1] = ln
  end
  local badgeB, badgeLn
  if withBadge then badgeB, badgeLn = BadgeOf(tpl, byEl) end
  local seq, used = {}, {}
  for _, b in ipairs(TP.WithDefaults(tpl.blocks or {}, model.kind)) do
    seq[#seq + 1] = b
    if b.el then used[b.el] = true end
  end
  for _, ln in ipairs(model.lines) do
    if not used[ln.el] then used[ln.el] = true; seq[#seq + 1] = { el = ln.el } end
  end
  -- Comparatif : en-tete ("Si vous remplacez cet objet...") / gains / pertes affichables separement
  if byEl.delta then
    for _, b in ipairs(seq) do
      if b.el == "delta" and (b.deltaHead == false or b.deltaGain == false or b.deltaLoss == false) then
        local keep = {}
        for _, ln in ipairs(byEl.delta) do
          local t = type(ln.l) == "string" and ln.l:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "") or ""
          local head = Match(t, "ITEM_DELTA_DESCRIPTION") or Match(t, "ITEM_DELTA_MULTIPLE_COMPARISON_DESCRIPTION")
          local sign = t:match("^%s*([%+%-])")
          local ok
          if head then ok = b.deltaHead ~= false
          elseif sign == "+" then ok = b.deltaGain ~= false
          elseif sign == "-" then ok = b.deltaLoss ~= false
          else ok = true end
          if ok then keep[#keep + 1] = ln end
        end
        byEl.delta = keep[1] and keep or nil
        break
      end
    end
  end
  -- Objet fabrique d'une recette : ses lignes prennent le style du champ correspondant (nom, armure, stats...),
  -- en plus petit (subScale du champ "Objet cree", 85 % par defaut) ; clic = champ "Objet cree"
  local blockOf, subCache = {}, {}
  for _, b in ipairs(seq) do
    if b.el and not b.divider and not b.inCols and not blockOf[b.el] then blockOf[b.el] = b end
  end
  local function SubBlock(b, ln)
    -- Champ masque dans l'objet cree (liste en retrait sous "Objet cree")
    if type(b.subHide) == "table" and b.subHide[ln.sub or "other"] then return nil end
    local sb = ln.sub and blockOf[ln.sub]
    if not sb or sb == b then return b end
    local key = ln.sub
    if subCache[key] then return subCache[key] end
    local sc = b.subScale or 0.85
    local c = Cfg()
    local v = setmetatable({}, { __index = sb })
    v.size = math.max(6, math.floor((sb.size or c.textSize or 12) * sc + 0.5))
    if sb.bulletSize then v.bulletSize = math.max(2, math.floor(sb.bulletSize * sc + 0.5)) end
    v.indent = (b.indent or 0) + (sb.indent or 0)
    v.spaceBefore = math.floor((sb.spaceBefore or 0) * sc + 0.5)
    v.spaceAfter = math.floor((sb.spaceAfter or 0) * sc + 0.5)
    v.zone, v.sameLine, v.badge, v.badgeRight, v.durBar, v.vbar = nil, false, false, false, false, false
    v._hit = b
    subCache[key] = v
    return v
  end
  -- Colonnes : bloc "columns" suivi de ses champs (inCols), consecutifs dans le gabarit ; une cellule par champ
  local members, isMember, curCols = {}, {}, nil
  for _, b in ipairs(seq) do
    if b.divider == "columns" then curCols = b; members[b] = {}
    elseif b.inCols and curCols then table.insert(members[curCols], b); isMember[b] = true
    else curCols = nil end
  end
  -- Separateur garde jusqu'au prochain contenu, meme dans la zone suivante (trait en fin de corps = entre corps et
  -- pied) ; jamais en tete ni en fin d'infobulle
  local rows, has = {}, false
  local pending, pendingZone
  for _, zone in ipairs(ZONES) do
    for _, b in ipairs(seq) do
      if (b.zone or "body") == zone and not b.hidden and b.divider == "columns" then
        local cells = {}
        for _, m in ipairs(members[b] or {}) do
          local list = not m.hidden and byEl[m.el]
          if list and list[1] and not list[1].bar then
            -- stackPrev : meme cellule que le champ precedent, en dessous
            local prev = cells[#cells]
            if m.stackPrev and prev then
              prev.more = prev.more or {}
              prev.more[#prev.more + 1] = { b = m, ln = list[1] }
            else
              cells[#cells + 1] = { b = m, ln = list[1] }
            end
          end
        end
        if #cells > 0 then
          if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
          rows[#rows + 1] = { cols = b, cells = cells, zone = zone }
          has = true
        end
      elseif isMember[b] or b.divider == "columns" then
        -- champ d'une colonne : dessine avec elle (bloc colonnes masque ou d'une autre zone : rien ici)
      elseif (b.zone or "body") == zone and not b.hidden then
        if b.divider then
          if has then pending, pendingZone = b, zone end
        else
          local list = byEl[b.el]
          -- Bloc envoye dans l'encart : retire du flux (badgeRight : sa 1re ligne reste, sans le texte de droite)
          if list and b == badgeB then
            if b.badgeRight then
              local copy = {}
              for i, ln in ipairs(list) do
                if i == 1 then
                  local l2 = {}
                  for k, v in pairs(ln) do l2[k] = v end
                  l2.r = nil
                  copy[i] = l2
                else
                  copy[i] = ln
                end
              end
              list = copy
            else
              -- seule la 1re ligne part dans l'encart : les suivantes restent (patron : "Travail du cuir (245)"
              -- dans l'encart, "Requiert Travail du cuir elementaire" disparaissait avec)
              -- (sans le double de l'encart : ligne "Requires Leatherworking 245" du module Recettes, Forever)
              local rest = {}
              local first = type(list[1].l) == "string" and not Sec(list[1].l) and Plain(list[1].l) or ""
              local num = first:match("%d+")
              for i = 2, #list do
                local t = type(list[i].l) == "string" and not Sec(list[i].l) and Plain(list[i].l) or ""
                local dup = TP.Loose(t) == TP.Loose(first) or (num and t:find("%f[%d]" .. num .. "%f[%D]"))
                if not dup then rest[#rest + 1] = list[i] end
              end
              list = rest[1] and rest or nil
            end
          end
          if list then list = MergeLines(b, list) end
          -- Composants en liste (1 par ligne) ou en grille (2 / 3 colonnes)
          if list and b.el == "reagents" and b.reagList then
            local items = ReagentItems(list)
            if items and #items > 0 then
              local nc = math.floor(b.reagCols or 1)
              if nc > 1 then
                if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
                rows[#rows + 1] = { grid = nc, b = b, items = items, zone = zone }
                has = true
                list = nil
              else
                list = items
              end
            end
          end
          -- Objet fabrique : lignes au style de leur champ (bloc virtuel par champ ; premier / dernier par groupe)
          if list and b.el == "recipeItem" then
            local prevB
            local mapped = {}
            for _, ln in ipairs(list) do
              local vb = SubBlock(b, ln)
              if vb then mapped[#mapped + 1] = { b = vb, ln = ln } end
            end
            for k, it in ipairs(mapped) do
              if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
              rows[#rows + 1] = { b = it.b, ln = it.ln, zone = zone, first = it.b ~= prevB,
                last = not mapped[k + 1] or mapped[k + 1].b ~= it.b }
              prevB = it.b
            end
            if #mapped > 0 then has = true end
            list = nil
          end
          -- Lignes d'autres addons : regroupees par addon (ordre d'arrivee), titre centre entre deux traits par groupe
          if list and b.el == "extras" and b.addonHdr ~= false then
            local order, groups, any = {}, {}, false
            for _, ln in ipairs(list) do
              local k = (ln.src ~= "_blizz" and ln.src) or ""
              if k ~= "" then any = true end
              if not groups[k] then groups[k] = {}; order[#order + 1] = k end
              table.insert(groups[k], ln)
            end
            if any then
              for _, k in ipairs(order) do
                local g = groups[k]
                if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
                if k ~= "" then
                  rows[#rows + 1] = { zone = zone, div = {
                    divider = b.addonHdrStyle or "fade", divText = TP.SourceTitle(k), divCaps = b.addonHdrCaps == true,
                    divTextSize = b.addonHdrSize or 10, divTextColor = b.addonHdrColor, font = b.addonHdrFont or b.font,
                    outline = b.addonHdrOutline or b.outline, color = b.addonHdrLine, height = 1, divGap = 6,
                    spaceBefore = b.addonHdrBefore or 6, spaceAfter = b.addonHdrAfter or 3, _hit = b } }
                end
                for i, ln in ipairs(g) do
                  rows[#rows + 1] = { b = b, ln = ln, zone = zone, first = i == 1, last = i == #g }
                end
              end
              has = true
              list = nil
            end
          end
          if list then
            for i, ln in ipairs(list) do
              local last = rows[#rows]
              if b.el == "desc" and b.rankDiv ~= false and type(ln.l) == "string" and not Sec(ln.l)
                 and TP.IsRankHeader(Plain(ln.l)) then
                -- Talent a plusieurs rangs : "Rang 2" en titre de section (texte, puis trait en fondu)
                if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
                rows[#rows + 1] = { zone = zone, div = {
                  divider = b.rankStyle or "fade", divAlign = "LEFT", divText = Plain(ln.l), divCaps = b.rankCaps == true,
                  divTextSize = b.rankSize or b.size or 11, divTextColor = b.rankColor or ln.lc,
                  font = b.rankFont or b.font, outline = b.rankOutline or b.outline, color = b.rankLine, height = 1,
                  divGap = 6, spaceBefore = b.rankBefore or 6, spaceAfter = b.rankAfter or 2, _hit = b } }
              elseif i == 1 and b.sameLine and not ln.bar and last and not last.div and not last.cols and not last.grid and last.inline
                 and last.zone == zone then
                -- Plusieurs elements sur la meme ligne (niveau + race + classe) : a la suite du premier
                last.inline.more = last.inline.more or {}
                table.insert(last.inline.more, { b = b, ln = ln })
              elseif i == 1 and b.sameLine and not ln.bar and last and not last.div and not last.cols and not last.grid and not last.inline
                 and not last.ln.r and not last.ln.bar and last.zone == zone then
                last.inline = { b = b, ln = ln }
              else
                if pending then rows[#rows + 1] = { div = pending, zone = pendingZone }; pending = nil end
                rows[#rows + 1] = { b = b, ln = ln, zone = zone, first = i == 1, last = i == #list }
              end
            end
            has = true
          end
        end
      end
    end
  end
  return rows, badgeB, badgeLn
end

-------------------------------------------------------------------------------------------------------------------
-- Rendu
-------------------------------------------------------------------------------------------------------------------
local function Themed()
  local C = ns.Modules and ns.Modules.Colors
  local t = C and C.Get and C.Get("powercircle")
  if t and t[1] then return { t[1], t[2], t[3] } end
  return { 1, 0.76, 0.25 }
end

-- Gris "desactive" du jeu (808080 / 7f7f7f) : bonus d'ensemble non debloque, piece manquante, stat d'une autre spe
local function IsGrey(c)
  return c and math.abs(c[1] - c[2]) < 0.02 and math.abs(c[2] - c[3]) < 0.02 and c[1] > 0.45 and c[1] < 0.56
end
local function LineColor(spec, gc, keepRed, q)
  gc = gc or { 1, 1, 1 }
  -- Rouge (impossible) et gris (inactif) du jeu gardes malgre une couleur personnalisee : ils portent un etat
  if keepRed ~= false and (IsRed(gc) or IsGrey(gc)) then return gc end
  if spec == "quality" or spec == "accent" then return q or gc end
  if spec == "themed" then return Themed() end
  if type(spec) == "table" then return spec end
  return gc
end
TP.LineColor = LineColor

-- Valeurs chiffrees mises en couleur ("inflige 39 a 59 points", "3 fois", "15 %") : texte brut seulement, codes
-- d'echappement (couleurs, icones, liens, atlas) recopies tels quels. Apres le nombre, la couleur en cours est
-- rouverte (|r ne s'empile pas sur tous les clients).
local SEP_AFTER = { [","] = true, ["."] = true, [" "] = true }
local NBSP, NNBSP = "\194\160", "\226\128\175"
local function IsDigit(ch) return ch and ch:match("^%d$") ~= nil end
local function Accentuate(s, hex)
  if type(s) ~= "string" or s == "" or not s:find("%d") then return s end
  local out, i, n, cur = {}, 1, #s, nil
  while i <= n do
    local ch = s:sub(i, i)
    if ch == "|" then
      local c2 = s:sub(i + 1, i + 1)
      local j
      if c2 == "c" then
        if s:sub(i + 2, i + 2) == "n" then j = (s:find(":", i + 3, true) or n) + 1 else j = i + 10 end
        cur = s:sub(i, j - 1)
      elseif c2 == "r" then
        j = i + 2; cur = nil
      elseif c2 == "T" then j = (select(2, s:find("|t", i + 2, true)) or n) + 1
      elseif c2 == "A" then j = (select(2, s:find("|a", i + 2, true)) or n) + 1
      elseif c2 == "K" then j = (select(2, s:find("|k", i + 2, true)) or n) + 1
      elseif c2 == "H" then   -- lien : donnees puis texte affiche, recopies en entier
        local e1 = select(2, s:find("|h", i + 2, true)) or n
        j = (select(2, s:find("|h", e1 + 1, true)) or n) + 1
      else j = i + 2 end
      out[#out + 1] = s:sub(i, j - 1)
      i = j
    elseif IsDigit(ch) and not (i > 1 and s:sub(i - 1, i - 1):match("[%a_]")) then
      local j = i
      while true do
        while j + 1 <= n and IsDigit(s:sub(j + 1, j + 1)) do j = j + 1 end
        local nx = s:sub(j + 1, j + 1)
        if SEP_AFTER[nx] and IsDigit(s:sub(j + 2, j + 2)) then j = j + 2
        elseif s:sub(j + 1, j + 2) == NBSP and IsDigit(s:sub(j + 3, j + 3)) then j = j + 3
        elseif s:sub(j + 1, j + 3) == NNBSP and IsDigit(s:sub(j + 4, j + 4)) then j = j + 4
        else break end
      end
      if s:sub(j + 1, j + 1) == "%" then j = j + 1
      elseif s:sub(j + 1, j + 2) == " %" then j = j + 2
      elseif s:sub(j + 1, j + 3) == NBSP .. "%" then j = j + 3
      elseif s:sub(j + 1, j + 4) == NNBSP .. "%" then j = j + 4 end
      -- Signe colle devant la valeur ("+15 Endurance") : colore avec elle
      local sign = ""
      local pv = out[#out]
      if (pv == "+" or pv == "-") and (#out == 1 or (out[#out - 1] or ""):match("[%s%(%[]$")
          or (out[#out - 1] or ""):match("^|c%x%x%x%x%x%x%x%x$") or (out[#out - 1] or ""):match("^|cn[^:]*:$")) then
        sign = pv
        out[#out] = nil
      end
      out[#out + 1] = hex .. sign .. s:sub(i, j) .. (cur or "|r")
      i = j + 1
    else
      out[#out + 1] = ch
      i = i + 1
    end
  end
  return table.concat(out)
end
TP.Accentuate = Accentuate

local function Lighter(c)
  c = c or { 1, 1, 1 }
  local r, g, b = c[1] or 1, c[2] or 1, c[3] or 1
  return { r + (1 - r) * 0.62, g + (1 - g) * 0.62, b + (1 - b) * 0.62 }
end

-- Libelle personnalise : remplace le libelle du jeu, la valeur reste.
--   "Niveau d'objet 639" -> "iLvl 639" ; "Durabilite : 87 / 100" -> "Usure : 87 / 100" ; "812 - 1 356 Damage" ->
--   "812 - 1 356 Degats" ; ligne sans chiffre ("Lie quand ramasse") -> le libelle seul. Couleur d'ouverture /
--   fermeture de la ligne conservee ; ligne avec d'autres codes (liens, icones) : inchangee.
local function EscEnd(s, i)
  -- Fin (exclue) du code d'echappement commencant en i ("|c", "|r", "|T..|t", "|A..|a", "|K..|k", lien entier)
  local n = #s
  local c2 = s:sub(i + 1, i + 1)
  if c2 == "c" then
    if s:sub(i + 2, i + 2) == "n" then return (s:find(":", i + 3, true) or n) + 1 end
    return i + 10
  elseif c2 == "r" then return i + 2
  elseif c2 == "T" then return (select(2, s:find("|t", i + 2, true)) or n) + 1
  elseif c2 == "A" then return (select(2, s:find("|a", i + 2, true)) or n) + 1
  elseif c2 == "K" then return (select(2, s:find("|k", i + 2, true)) or n) + 1
  elseif c2 == "H" then
    local e1 = select(2, s:find("|h", i + 2, true)) or n
    return (select(2, s:find("|h", e1 + 1, true)) or n) + 1
  end
  return i + 2
end

local function Relabel(s, label)
  if type(s) ~= "string" or s == "" then return s end
  -- Texte visible decoupe en caracteres (octets) hors codes d'echappement, codes conserves a leur place
  local parts, i, n = {}, 1, #s
  while i <= n do
    if s:sub(i, i) == "|" then
      local j = EscEnd(s, i)
      parts[#parts + 1] = { esc = s:sub(i, j - 1) }
      i = j
    else
      parts[#parts + 1] = { ch = s:sub(i, i) }
      i = i + 1
    end
  end
  local vis = {}
  for k, p in ipairs(parts) do if p.ch then vis[#vis + 1] = k end end
  local plain = {}
  for _, k in ipairs(vis) do plain[#plain + 1] = parts[k].ch end
  plain = table.concat(plain)
  if plain == "" then return s end
  local d = plain:find("[%+%-]?%d")
  local cutFrom, cutTo, insertAt, text   -- plage de texte visible remplacee (indices dans plain)
  if not d then
    cutFrom, cutTo, text = 1, #plain, label
  else
    local pre = plain:sub(1, d - 1)
    if pre:find("[%a\128-\255]") then
      local sep = pre:match("([%s:%.]*)$") or ""
      if sep == "" then sep = " " end
      cutFrom, cutTo, text = 1, d - 1, label .. sep
    else
      local a = plain:find("%s+[%a\128-\255][^%d]*$")
      if not a then return s end
      -- Ponctuation de fin conservee : "(42,3 degats par seconde)" garde sa parenthese
      local tail = #(plain:match("[%)%]%.]*$") or "")
      cutFrom, cutTo, text = a, #plain - tail, " " .. label
    end
  end
  local out, put = {}, false
  local idx = 0
  for _, p in ipairs(parts) do
    if p.esc then
      out[#out + 1] = p.esc
    else
      idx = idx + 1
      if idx >= cutFrom and idx <= cutTo then
        if not put then out[#out + 1] = text; put = true end
      else
        out[#out + 1] = p.ch
      end
    end
  end
  return table.concat(out)
end
TP.Relabel = Relabel

-- Formule : "%v" = la valeur du jeu (du 1er au dernier chiffre, sans signe : "417", "812 - 1 356", "5%") ;
-- "%l" = le libelle du jeu (mots de la ligne : "Force", "degats par seconde"), different d'une ligne a l'autre ;
-- un "+" / "-" colle a "%v" = le signe du jeu ("+%v %l" -> "+15 Force", "-5 Vitesse"), retire = pas de signe.
-- La formule remplace toute la ligne. Sans "%v" ni "%l" : Relabel (ancien mode, le mot seul remplace).
local LETTER = "[%a\128-\255]"
local function SplitValue(plain)
  -- "Libelle : valeur" (deux-points avant tout chiffre) : %l = libelle, %v = tout le reste. Retail nomme les
  -- enchantements ("Enchante : Enchantement de bottes - dexterite du lynx") : pas de chiffre a prendre.
  local lab, sep, rest = plain:match("^([^:%d%(%)]-)(%s*:%s*)(.+)$")
  if lab and lab:find(LETTER) then
    local sign = rest:match("^([%+%-])%d") or ""
    return { colon = true, label = lab, sep = sep, sign = sign, val = rest:sub(#sign + 1) }
  end
  local d = plain:find("[%+%-]?%d")
  if not d then return nil end
  local e
  for p in plain:gmatch("()%d") do e = p end
  if plain:sub(e + 1, e + 1) == "%" then e = e + 1 end
  local sign = ""
  if plain:sub(d, d):match("[%+%-]") then sign = plain:sub(d, d) end
  local v = { pre = plain:sub(1, d - 1), sign = sign, val = plain:sub(d + #sign, e), post = plain:sub(e + 1) }
  -- Libelle : mots apres la valeur, sinon avant ("Armure : 120")
  local function Run(s)
    local a = s:find(LETTER)
    if not a then return nil end
    local b
    for p in s:gmatch("()" .. LETTER) do b = p end
    return a, b
  end
  local a, b = Run(v.post)
  if a then v.where, v.a, v.b = "post", a, b
  else
    a, b = Run(v.pre)
    if a then v.where, v.a, v.b = "pre", a, b end
  end
  v.label = v.where and v[v.where]:sub(v.a, v.b) or ""
  return v
end

local function ApplyFormula(s, label)
  local lead = s:match("^|c%x%x%x%x%x%x%x%x") or s:match("^|cn[^:]*:")
  local plain = Plain(s)
  local v = SplitValue(plain)
  local val, sign, lab = "", "", plain
  if v then val, sign, lab = v.val, v.sign, v.label end
  -- Icones de la ligne (qualite d'un enchantement...) : suivent la valeur
  local tex = {}
  for t in s:gmatch("|A.-|a") do tex[#tex + 1] = t end
  for t in s:gmatch("|T.-|t") do tex[#tex + 1] = t end
  if #tex > 0 then
    if val ~= "" then val = val .. " " .. table.concat(tex, " ") else lab = lab .. " " .. table.concat(tex, " ") end
  end
  local out = label:gsub("([%+%-]?)%%v", function(sg)
    if sg == "" then return val end
    if sign ~= "" then return sign .. val end
    -- Signe ecrit dans la formule : garde seulement devant un nombre ("+Enchantement de..." n'a pas de sens)
    return (val:match("^%d") and sg or "") .. val
  end)
  out = out:gsub("%%l", function() return lab end):gsub("^%s+", ""):gsub("%s+$", "")
  if lead then out = lead .. out .. "|r" end
  return out
end

-- Lignes d'un champ reunies en une seule : option "Fusionner les lignes", ou codes %1, %2... du libelle
-- personnalise (texte de la 1re, 2e... ligne du champ ; ex. transmogrification "Transmogrifie en :" + apparence)
local function NoColor(t)
  return (type(t) == "string" and t or ""):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|cn[^:]*:", ""):gsub("|r", "")
end
MergeLines = function(b, list)
  if not list[1] or list[1].bar then return list end
  local lab = type(b.label) == "string" and TP.LocText(b.label) or ""
  local refs = lab:find("%%[1-9]")
  -- Ligne visee absente (libelle "%2" sur "Vous n'avez pas recupere cette apparence", ligne seule) : texte du jeu
  if refs then
    for d in lab:gmatch("%%([1-9])") do
      if not list[tonumber(d)] then refs = nil; break end
    end
    if not refs and not (b.merge and #list > 1) then return list end   -- Texts garde aussi le texte du jeu
  end
  if not refs and not (b.merge and #list > 1) then return list end
  local m = {}
  for k, v in pairs(list[1]) do m[k] = v end
  if refs then
    local out = lab
    if lab:find("%v", 1, true) or lab:find("%l", 1, true) then out = ApplyFormula(list[1].l or "", lab) end
    out = out:gsub("%%([1-9])", function(d)
      local x = list[tonumber(d)]
      return x and NoColor(x.l):gsub("^[\r\n]+", "") or ""
    end)
    m.l = out:gsub("^%s+", ""):gsub("%s+$", "")
    m.fixed = true   -- libelle deja applique
  else
    local parts = {}
    for _, x in ipairs(list) do
      local t = NoColor(x.l):gsub("^%s+", ""):gsub("%s+$", "")
      if t ~= "" then parts[#parts + 1] = t end
    end
    m.l = table.concat(parts, " ")
  end
  return { m }
end

-- Formule par defaut d'une ligne ("+%v %l", "%l : %v", "(%v %l)") : exemple grise du champ de l'editeur
function TP.Formula(ln)
  if not ln then return nil end
  local lt = Plain(ln.l or "") or ""
  if lt == "" then return nil end
  -- Paire libelle / valeur (objet d'origine, ID...) : %v = texte de droite
  if type(ln.r) == "string" and ln.r ~= "" and not lt:find("%d") then return "%l : %v" end
  local v = SplitValue(lt)
  if not v then return "%l" end
  if v.colon then return "%l" .. v.sep .. (v.sign ~= "" and "+" or "") .. "%v" end
  local pre, post = v.pre, v.post
  if v.where == "post" then post = post:sub(1, v.a - 1) .. "%l" .. post:sub(v.b + 1)
  elseif v.where == "pre" then pre = pre:sub(1, v.a - 1) .. "%l" .. pre:sub(v.b + 1) end
  return pre .. (v.sign ~= "" and "+" or "") .. "%v" .. post   -- "+" : le signe du jeu, "-" compris
end

-- Puce "+" : le signe de la valeur ("+15 Force") passe dans la puce ; une valeur negative la change en "-"
local NEG_EL = { stats = true, delta = true, enchant = true, recipeItem = true, craftInfo = true }
local NEG_RED = { 1, 0.13, 0.13 }
TP.NEG_RED = NEG_RED
local function SignOf(s)
  local pl = Plain(s or "")
  return pl:match("^([%+%-])%d") or pl:match("[%s%(:]([%+%-])%d")
end
TP.SignOf = SignOf
local function StripSign(s)
  local o, n = s:gsub("^(|c%x%x%x%x%x%x%x%x)[%+%-](%d)", "%1%2", 1)
  if n > 0 then return o end
  o, n = s:gsub("^[%+%-](%d)", "%1", 1)
  if n > 0 then return o end
  return (s:gsub("([%s%(:])[%+%-](%d)", "%1%2", 1))
end

local function Texts(b, ln, q)
  local lt, rt = ln.l or "", ln.r
  if b.el == "mount" and rt then rt = TP.MountText(b, ln, rt) end
  local blabel = TP.LocText(b.label)
  local label0 = blabel
  if type(label0) == "string" and label0:find("%%[1-9]") and not ln.fixed then
    -- Codes %1, %2... sur une ligne seule (objet cree d'une recette...) : %1 = cette ligne, les autres vides
    local r = Strip((label0:gsub("%%([1-9])", function(d) return d == "1" and NoColor(lt) or "" end)))
    if r:find("%S") and label0:find("%%1") then lt = r end   -- ligne visee absente : texte du jeu
  elseif type(blabel) == "string" and blabel ~= "" and not ln.fixed then
    local formula = blabel:find("%v", 1, true) or blabel:find("%l", 1, true)
    -- Paire libelle / valeur (lignes ajoutees : "Cible", "ID du PNJ"...) : le texte de gauche est le libelle
    -- Paire libelle / valeur sans nombre a gauche (objet d'origine, ID, prix...) : %v = texte de droite (dans sa
    -- couleur), %l = libelle de gauche ; la valeur passe dans le libelle
    if formula and rt and rt ~= "" and not Plain(lt):find("%d") and blabel:find("%v", 1, true) then
      local rc0 = LineColor(b.rightColor or b.color, ln.rc or ln.lc, b.keepRed, q)
      local val = Hex(rc0) .. rt .. "|r"
      local lab = Plain(lt):gsub("%s*:%s*$", "")
      local lc0 = Hex(LineColor(b.color, ln.lc, b.keepRed, q))
      lt = lc0 .. blabel:gsub("%%([vl])", function(k) return k == "v" and (val .. lc0) or lab end) .. "|r"
      rt = nil
    elseif formula then lt = ApplyFormula(lt, blabel)
    elseif rt and rt ~= "" and not lt:find("%d") then lt = blabel
    else lt = Relabel(lt, blabel) end
  end
  if b.bullet == "plus" and SignOf(lt) then lt = StripSign(lt) end
  -- Objectif de quete : tiret du jeu remplace par la puce choisie (codes de couleur en tete gardes)
  if b.bullet and ln.qObj then
    local pre, rest = lt:match("^(|c%x%x%x%x%x%x%x%x)(.*)$")
    if not pre then pre, rest = "", lt end
    lt = pre .. (rest:gsub("^%s*%-%s*", ""))
  end
  if b.el == "durability" then lt = lt:gsub("(%d)%s*/%s*(%d)", "%1/%2") end   -- "84 / 100" -> "84/100"
  -- "Actuellement equipe" est gris dans le jeu : ce gris n'est pas un etat a garder, la couleur choisie s'applique
  local keep = b.keepRed
  if b.el == "compare" then keep = false end
  local lc = LineColor(b.color, ln.lc, keep, q)
  local rc = rt and LineColor(b.rightColor or b.color, ln.rc or ln.lc, keep, q)
  if b.rightOnly and rt then lt, lc, rt, rc = rt, rc, nil, nil end
  -- Valeurs chiffrees (jamais sur une ligne rouge gardee : prerequis non rempli)
  -- "lighter" : couleur de la ligne eclaircie (bleu fonce -> bleu clair)
  local gl = ln.lc or { 1, 1, 1 }
  -- Valeur negative ("-128 Hate") : ligne en rouge, quelle que soit la couleur choisie (sauf ligne grisee)
  local neg = NEG_EL[b.el] and SignOf(ln.l) == "-" and not IsGrey(gl)
  if neg then
    lc = NEG_RED
    if rt then rc = NEG_RED end
  end
  if b.numColor and not neg and not (b.keepRed ~= false and (IsRed(gl) or IsGrey(gl))) then
    if b.numColor == "lighter" then
      lt = Accentuate(lt, Hex(Lighter(lc)))
      if rt then rt = Accentuate(rt, Hex(Lighter(rc or lc))) end
    else
      local hx = Hex(LineColor(b.numColor, { 1, 0.75, 0.3 }, false, q))
      lt = Accentuate(lt, hx)
      if rt then rt = Accentuate(rt, hx) end
    end
  end
  if rt and b.pair == "join" then
    lt, rt = lt .. DOT .. Hex(rc) .. rt .. "|r", nil
  end
  if b.caps then
    lt = Caps(lt)
    if rt then rt = Caps(rt) end
  end
  -- "\n" ecrit dans le libelle personnalise : saut de ligne
  if type(b.label) == "string" and b.label:find("\\n") then lt = lt:gsub("\\n", "\n") end
  return lt, lc, rt, rc
end

local function FS(p)
  p.nfs = p.nfs + 1
  local f = p.fs[p.nfs]
  if not f then
    f = p:CreateFontString(nil, "ARTWORK")
    f:SetMaxLines(0)
    p.fs[p.nfs] = f
  end
  f:ClearAllPoints()
  f:Show()
  return f
end

local function TX(p)
  p.ntx = p.ntx + 1
  local t = p.tx[p.ntx]
  if not t then
    t = p:CreateTexture(nil, "BORDER")
    p.tx[p.ntx] = t
  end
  t:ClearAllPoints()
  t:SetDrawLayer("BORDER")
  pcall(t.SetRotation, t, 0)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
  t:SetTexCoord(0, 1, 0, 1)
  t:SetVertexColor(1, 1, 1, 1)
  t:Show()
  return t
end

-- Teinte en degrade (a1 a gauche / en bas, a2 a droite / en haut)
local function Grad(t, dir, c, a1, a2)
  local r, g, b = c[1] or 1, c[2] or 1, c[3] or 1
  t:SetVertexColor(1, 1, 1, 1)
  if CreateColor and pcall(t.SetGradient, t, dir, CreateColor(r, g, b, a1), CreateColor(r, g, b, a2)) then return end
  if not pcall(t.SetGradientAlpha, t, dir, r, g, b, a1, r, g, b, a2) then t:SetVertexColor(r, g, b, math.max(a1, a2)) end
end

local function SetFontFor(fs, b, c, p)
  -- Pas de ns.SafeFontPath : une police pas encore chargee par le jeu est refusee au 1er essai (SetFont = false)
  -- puis chargee ; on reessaie au rendu suivant (p.fontPending) au lieu de la remplacer par 2002
  local face = b.font or c.font or ns.FONT_FALLBACK
  local size = b.size or c.textSize or 12
  local ol = b.outline or c.outline or "NONE"
  local flags = (ol ~= "NONE") and ol or ""
  if fs._f ~= face or fs._s ~= size or fs._o ~= flags then
    local ok, res = pcall(fs.SetFont, fs, face, size, flags)
    if not ok or res == false then
      fs:SetFont(ns.FONT_FALLBACK, size, flags)
      fs._f = nil   -- police refusee (pas encore chargee) : nouvel essai au prochain rendu
      if p then p.fontPending = true end
    else
      fs._f = face
    end
    fs._s, fs._o = size, flags
  end
  if c.shadow ~= false then
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.9)
  else
    fs:SetShadowOffset(0, 0)
  end
end

-- Monture de la cible : icone, nom, possedee (coche) et rarete (% des joueurs, couleur de qualite comme
-- MountsJournal : > 50 commune ... <= 1 epique) selon les options du champ
function TP.MountText(b, ln, rt)
  local m = ln.mount
  local name = Plain(rt):gsub("^%s+", ""):gsub("%s+$", "")
  if not m then
    local T = TTm()
    local lm = T and T.lastMount
    if lm and lm.name == name then m = lm end
  end
  if not m then return rt end
  local s = ""
  if b.mountIcon ~= false and m.icon then s = "|T" .. m.icon .. ":0:0:0:0:64:64:5:59:5:59|t " end
  s = s .. (m.name or name)
  if b.mountOwned ~= false and m.collected ~= nil then
    s = s .. (m.collected and " |TInterface\\RaidFrame\\ReadyCheck-Ready:0|t" or " |TInterface\\RaidFrame\\ReadyCheck-NotReady:0|t")
  end
  local r = m.rarity
  if b.mountRarity ~= false and r and r > 0 then
    local qi = (r > 50 and 1) or (r > 20 and 2) or (r > 10 and 3) or (r > 1 and 4) or 5
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[qi]
    local txt = (("%.2f"):format(r):gsub("0+$", ""):gsub("%.$", "")) .. "%"
    s = s .. "  " .. (qc and qc.hex or "|cffa335ee") .. txt .. "|r"
  end
  return s
end

-- Icones d'atlas dans le texte (qualite d'artisanat...) : le jeu les pose avec sa taille et un decalage prevus pour
-- sa police. Ramenees a la hauteur reelle de la police (x iconScale du champ) et centrees verticalement sur le
-- texte : une icone plus haute que le texte deborde autant au-dessus qu'en dessous (sinon elle descend).
function TP.FitAtlas(text, h, scale)
  if type(text) ~= "string" or not text:find("|A:", 1, true) then return text end
  h = math.max(6, h)
  local H = math.max(6, math.floor(h * (scale or 1) + 0.5))
  local oy = math.floor((H - h) / 2 + 0.5)
  return (text:gsub("|A:([^:|]+)[^|]*|a", function(name)
    local w = H
    local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(name)
    if info and info.width and info.height and info.height > 0 then w = math.floor(H * info.width / info.height + 0.5) end
    return "|A:" .. name .. ":" .. H .. ":" .. w .. ":0:" .. oy .. "|a"
  end))
end

local function Prep(p, b, text, color, c)
  local fs = FS(p)
  SetFontFor(fs, b, c, p)
  text = TP.FitAtlas(text, select(2, fs:GetFont()) or b.size or c.textSize or 12, b.iconScale)
  -- Texte vide d'abord (apres la police : SetText sans police plante) : un texte remis a l'identique n'est pas
  -- recalcule (police / alignement changes sans effet)
  fs:SetText("")
  fs:SetWidth(0)
  fs:SetWordWrap(true)
  fs:SetJustifyH("LEFT")
  fs:SetJustifyV("TOP")
  fs:SetText(text)
  fs:SetTextColor(color[1] or 1, color[2] or 1, color[3] or 1)
  return fs
end

local function Unb1(fs)
  if fs.GetUnboundedStringWidth then return fs:GetUnboundedStringWidth() end
  return fs:GetStringWidth()
end
-- Texte sur plusieurs lignes (saut "\n" du libelle personnalise) : largeur de la plus longue
local function Unb(fs)
  local t = fs:GetText()
  if type(t) ~= "string" or not t:find("\n", 1, true) then return Unb1(fs) end
  local w = 0
  for part in (t .. "\n"):gmatch("(.-)\n") do
    fs:SetText(part)
    w = math.max(w, Unb1(fs))
  end
  fs:SetText(t)
  return w
end

TP.BULLETS = { "none", "circle", "diamond", "square", "plus", "dash", "nodes", "eye", "shield", "sparkle" }
-- Puces atlas du jeu (icone en couleurs, non teintee) : proposees seulement si l'atlas existe dans ce client
TP.ATLAS_BULLETS = { mechagon = "mechagon-projects" }
for _, k in ipairs({ "mechagon" }) do
  local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(TP.ATLAS_BULLETS[k])
  if info then TP.BULLETS[#TP.BULLETS + 1] = k end
end
-- Atlas : hauteur (pixels d'ecran) = 2 x la taille de puce, largeur selon ses proportions
function TP.AtlasSize(kind, b, u)
  local atl = TP.ATLAS_BULLETS[kind]
  local hgt = math.max(2, math.floor((b.bulletSize or 5) * 2 / u + 0.5))
  local info = C_Texture and C_Texture.GetAtlasInfo and C_Texture.GetAtlasInfo(atl)
  local ar = (info and info.width and info.height and info.height > 0) and (info.width / info.height) or 1
  return math.max(1, math.floor(hgt * ar + 0.5)), hgt
end

-- Puces en pixels d'ecran (pixel perfect) : tailles entieres en pixels, meme parite pour les deux traits du "+"
-- (centres alignes), coin calé sur la grille des pixels
local function PixelUnit(p)
  local f = (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()) or 1
  local es = p:GetEffectiveScale()
  if not es or es <= 0 then es = 1 end
  return f / es
end

-- Puces pictogrammes : dessins en pixels pleins ("#"), teintes par la couleur de puce, agrandis par multiple
-- entier (nets a toute taille)
local ICON_BULLETS = {
  eye = {
    "....###....",
    "..##...##..",
    ".#..###..#.",
    "#..#####..#",
    ".#..###..#.",
    "..##...##..",
    "....###....",
  },
  shield = {
    "#########",
    "##.....##",
    "#########",
    "#########",
    ".#######.",
    ".#######.",
    "..#####..",
    "...###...",
    "....#....",
  },
  sparkle = {
    ".#.........",
    "###........",
    ".#.........",
    ".......#...",
    ".......#...",
    "......###..",
    "....#######",
    "......###..",
    ".......#...",
    ".......#...",
  },
}
-- Facteur d'agrandissement (pixels d'ecran par pixel du dessin) : hauteur 2 x la taille de puce, jamais sous la
-- taille d'origine. Non entier : chaque pixel du dessin couvre 1 ou 2 pixels d'ecran (bords arrondis sur la
-- grille), net, et chaque cran de taille agrandit l'icone
local function IconScale(icon, b, u)
  local s = (b.bulletSize or 5) / u
  return math.max(1, math.floor(s * 2 + 0.5) / #icon)
end
local function IconEdge(i, f) return math.floor(i * f + 0.5) end
-- Largeur reservee a la puce (unites)
function TP.BulletWidth(p, b)
  local kind = b.bullet
  if not kind or kind == "none" then return 0 end
  if TP.ATLAS_BULLETS[kind] then
    local u = PixelUnit(p)
    return TP.AtlasSize(kind, b, u) * u + 6
  end
  local ic = ICON_BULLETS[kind]
  if ic then
    local u = PixelUnit(p)
    return IconEdge(#ic[1], IconScale(ic, b, u)) * u + 6
  end
  return (b.bulletSize or 5) + 6
end

local function Bullet(p, b, x, y, q, kind, fontH, ln)
  kind = kind or b.bullet
  if not kind or kind == "none" then return end
  x = x + (b.bulletX or 0)   -- decalage horizontal de la puce seule (le texte ne bouge pas)
  local u = PixelUnit(p)
  local function Px(v) return math.max(1, math.floor(v / u + 0.5)) end   -- unites -> pixels entiers
  local s = Px(b.bulletSize or 5)
  local col = LineColor(b.bulletColor or "accent", { 1, 0.82, 0.2 }, false, q)
  -- Ligne grisee par le jeu (stat d'une autre specialisation...) : puce grisee aussi
  if b.keepRed ~= false and ln and ln.lc and IsGrey(ln.lc) and b.bullet ~= "nodes" then col = ln.lc
  elseif kind == "minus" then col = TP.NEG_RED end   -- valeur negative : puce rouge
  local a = (type(b.bulletColor) == "table" and b.bulletColor[4]) or 1
  -- Centre en pixels (arrondi), relatif au coin du panneau
  -- Centre vertical : milieu des chiffres / majuscules (~47 % de la hauteur de la police reellement utilisee)
  local cy = math.floor((y + (fontH or b.size or 12) * 0.47) / u + 0.5)
  local cx = math.floor((x + (b.bulletSize or 5) / 2) / u + 0.5)
  local function Part(tex, w, h, rot)
    local t = TX(p)
    t:SetDrawLayer("ARTWORK")
    t:SetTexture(tex)
    if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(rot == nil) end
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    t:SetSize(w * u, h * u)
    pcall(t.SetRotation, t, rot or 0)
    t:SetVertexColor(col[1] or 1, col[2] or 1, col[3] or 1, a)
    t:SetPoint("TOPLEFT", p, "TOPLEFT", (cx - math.floor(w / 2)) * u, -(cy - math.floor(h / 2)) * u)
  end
  local atl = TP.ATLAS_BULLETS[kind]
  if atl then
    local wd, hgt = TP.AtlasSize(kind, b, u)
    local t = TX(p)
    t:SetDrawLayer("ARTWORK")
    pcall(t.SetRotation, t, 0)
    t:SetAtlas(atl)
    t:SetSize(wd * u, hgt * u)
    t:SetVertexColor(1, 1, 1, a)
    t:SetPoint("TOPLEFT", p, "TOPLEFT", math.floor(x / u + 0.5) * u, -(cy - math.floor(hgt / 2)) * u)
    return
  end
  local icon = ICON_BULLETS[kind]
  if icon then
    local k = IconScale(icon, b, u)
    local x0 = math.floor(x / u + 0.5)
    local y0 = cy - math.floor(IconEdge(#icon, k) / 2)
    for r, row in ipairs(icon) do
      local c0 = 1
      while true do
        local a0, a1 = row:find("#+", c0)
        if not a0 then break end
        local t = TX(p)
        t:SetDrawLayer("ARTWORK")
        t:SetTexture(WHITE)
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
        if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
        pcall(t.SetRotation, t, 0)
        local xa, xb = IconEdge(a0 - 1, k), IconEdge(a1, k)
        local ya, yb = IconEdge(r - 1, k), IconEdge(r, k)
        t:SetSize((xb - xa) * u, (yb - ya) * u)
        t:SetVertexColor(col[1] or 1, col[2] or 1, col[3] or 1, a)
        t:SetPoint("TOPLEFT", p, "TOPLEFT", (x0 + xa) * u, -(y0 + ya) * u)
        c0 = a1 + 1
      end
    end
  elseif kind == "circle" then
    Part(CIRCLE, s, s)
  elseif kind == "dash" then
    Part(WHITE, math.floor(s * 1.6 + 0.5), math.max(1, math.floor(s / 3 + 0.5)))
  elseif kind == "diamond" then
    local d = math.max(2, math.floor(s * 0.8 + 0.5))
    Part(WHITE, d, d, math.pi / 4)
  elseif kind == "plus" or kind == "minus" then
    local th = math.max(1, math.floor(s / 3 + 0.5))
    local len = s + 1
    if (len - th) % 2 == 1 then len = len + 1 end   -- meme parite : le trait vertical tombe au milieu de l'horizontal
    Part(WHITE, len, th)
    -- "minus" : le "+" sans son trait vertical (meme largeur, pas un tiret bas allonge)
    if kind == "plus" then Part(WHITE, th, len) end
  elseif kind == "nodes" then
    -- Noeuds relies (bonus d'ensemble) : losange allume + trait depuis le noeud precedent quand le palier est
    -- atteint ; gris sinon (ligne grise du jeu = palier pas encore atteint). Pixel perfect : losange trace en
    -- rangees d'1 pixel (pas de carre tourne, flou), trait d'une largeur entiere centree sur la colonne du noeud.
    local lc = ln and ln.lc
    local off = lc and math.abs((lc[1] or 0) - (lc[2] or 0)) < 0.06 and math.abs((lc[2] or 0) - (lc[3] or 0)) < 0.06
      and (lc[1] or 0) < 0.7
    local on, dim = col, { 0.45, 0.45, 0.45 }
    local hh = math.max(2, math.floor(s / 2 + 0.5))   -- demi-hauteur en pixels (losange de 2*hh+1)
    local function Rect(x0, y0, w, h, c, al)
      local t = TX(p)
      t:SetDrawLayer("ARTWORK")
      t:SetTexture(WHITE)
      if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
      if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
      t:SetSize(w * u, h * u)
      t:SetVertexColor(c[1] or 1, c[2] or 1, c[3] or 1, al)
      t:SetPoint("TOPLEFT", p, "TOPLEFT", x0 * u, -y0 * u)
    end
    p.nodePrev = p.nodePrev or {}
    local prev = p.nodePrev[b]
    if prev and prev.cx == cx then
      local top, bot = prev.cy + hh + 2, cy - hh - 2
      if bot > top then
        local lw = math.max(1, math.floor(b.nodeLine or 1))
        Rect(cx - math.floor((lw - 1) / 2), top, lw, bot - top, off and dim or on, a)
      end
    end
    p.nodePrev[b] = { cx = cx, cy = cy }
    local c = off and dim or on
    for i = -hh, hh do
      local w = hh - math.abs(i)
      if off and w > 0 and math.abs(i) < hh then
        Rect(cx - w, cy + i, 1, 1, c, a)       -- contour seul : un pixel de chaque cote
        Rect(cx + w, cy + i, 1, 1, c, a)
      else
        Rect(cx - w, cy + i, 2 * w + 1, 1, c, a)
      end
    end
  else
    Part(WHITE, s, s)
  end
end

local function Divider(p, d, x0, avail, y, q)
  -- Espace avant / apres (ancien reglage "marge" commun aux deux en repli)
  local m = d.spaceBefore or d.margin or 6
  local m2 = d.spaceAfter or d.margin or 6
  -- Pixel perfect : epaisseur en pixels d'ecran entiers, position et largeur calees sur la grille
  local u = PixelUnit(p)
  local function Px(v) return math.floor(v / u + 0.5) end
  local hPx = math.max(1, math.floor((d.height or 1) + 0.5))
  local h = hPx * u
  y = y + m
  local drawn = d.divider == "line" or d.divider == "fade"
  -- Centre du trait : texte ("CREATES") et / ou puce (losange...), le trait s'interrompt autour
  local cfs, cw, ch, iw, ib = nil, 0, 0, 0, nil
  if drawn then
    local txt = type(d.divText) == "string" and d.divText ~= "" and TP.LocText(d.divText) or nil
    if txt then
      if d.divCaps ~= false then txt = Caps(txt) end
      local st = { size = d.divTextSize or 10, font = d.font, outline = d.outline }
      cfs = Prep(p, st, txt, LineColor(d.divTextColor, { 0.75, 0.75, 0.75 }, false, q), Cfg())
      cfs:SetWordWrap(false)
      cw = math.ceil(Unb(cfs)) + 2
      ch = cfs:GetStringHeight()
    end
    if d.divIcon and d.divIcon ~= "none" then
      ib = { bullet = d.divIcon, bulletSize = d.divIconSize or 5, bulletColor = d.divIconColor or "accent" }
      iw = TP.BulletWidth(p, ib) - 6
      ch = math.max(ch, iw)
    end
  end
  local midW = cw + iw + ((cw > 0 and iw > 0) and 5 or 0)
  local full = math.max(h, ch)
  local lineY = y + math.floor((full - h) / 2 + 0.5)
  if drawn then
    local col = LineColor(d.color or { 1, 1, 1, 0.15 }, { 1, 1, 1 }, false, q)
    local a = (type(d.color) == "table" and d.color[4]) or (d.divider == "fade" and 0.35 or 0.15)
    local inset = d.inset or 0
    local xPx, yPx = Px(x0 + inset), Px(lineY)
    local wPx = math.max(1, Px(x0 + avail - inset) - xPx)
    local function Seg(xp, wp, a1, a2)
      local t = TX(p)
      t:SetTexture(WHITE)
      if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
      t:SetSize(wp * u, h)
      t:SetPoint("TOPLEFT", p, "TOPLEFT", xp * u, -yPx * u)
      Grad(t, "HORIZONTAL", col, a1, a2)
    end
    if midW > 0 and d.divAlign == "LEFT" then
      -- Texte a gauche, trait apres lui jusqu'au bord (fondu vers la droite)
      local gap = Px(d.divGap or 6)
      local left = xPx * u
      local midY = y + full / 2
      if ib then
        Bullet(p, ib, left, midY, q, nil, 0)
        left = left + iw + 5
      end
      if cfs then
        cfs:SetWidth(cw)
        cfs:SetJustifyH("LEFT")
        cfs:SetPoint("TOPLEFT", p, "TOPLEFT", left, -(y + math.floor((full - ch) / 2 + 0.5)))
      end
      local r0 = xPx + Px(midW) + gap
      local r1 = math.max(0, xPx + wPx - r0)
      if r1 > 0 then Seg(r0, r1, a, d.divider == "fade" and 0 or a) end
    elseif midW > 0 then
      -- Trait coupe au centre : un trou de la largeur du contenu + marge (d.divGap) de chaque cote
      local gap = Px(d.divGap or 6)
      local cx = xPx + math.floor(wPx / 2)
      local hole = Px(midW)
      local l1 = math.max(0, cx - math.floor(hole / 2) - gap - xPx)
      local r0 = cx + (hole - math.floor(hole / 2)) + gap
      local r1 = math.max(0, xPx + wPx - r0)
      if l1 > 0 then Seg(xPx, l1, d.divider == "fade" and 0 or a, a) end
      if r1 > 0 then Seg(r0, r1, a, d.divider == "fade" and 0 or a) end
      local left = (cx - math.floor(hole / 2)) * u
      local midY = y + full / 2
      if ib then
        Bullet(p, ib, left, midY, q, nil, 0)
        left = left + iw + 5
      end
      if cfs then
        cfs:SetWidth(cw)
        cfs:SetJustifyH("LEFT")
        cfs:SetPoint("TOPLEFT", p, "TOPLEFT", left, -(y + math.floor((full - ch) / 2 + 0.5)))
      end
    elseif d.divider == "line" then
      Seg(xPx, wPx, a, a)
    else
      local half = math.floor(wPx / 2)
      Seg(xPx, half, 0, a)
      Seg(xPx + half, wPx - half, a, 0)
    end
  end
  p.hits[#p.hits + 1] = { b = d, x = x0, y = y - m, w = avail, h = full + m + m2 }
  return y + full + m2
end

-- Barre de vie (unites) : StatusBar du panneau, valeurs secretes acceptees par SetValue
local function HealthBar(p, b, x0, avail, y, q, model)
  local bar = p.hp
  local h = b.height or 5
  bar:ClearAllPoints()
  bar:SetPoint("TOPLEFT", p, "TOPLEFT", x0, -y)
  bar:SetSize(avail, h)
  local c = Cfg()
  local tex = ns.ResolveBarTexFromKey and ns.ResolveBarTexFromKey(b.texture or c.healthTexture) or WHITE
  bar:SetStatusBarTexture(tex)
  local col = LineColor(b.color or "accent", { 0.1, 0.8, 0.1 }, false, q)
  bar:SetStatusBarColor(col[1] or 0.1, col[2] or 0.8, col[3] or 0.1, 1)
  p.hpUnit = model.unit
  if model.healthPct then
    bar:SetMinMaxValues(0, 1)
    bar:SetValue(model.healthPct)
  else
    TP.UpdateHealth(p)
  end
  bar:Show()
  return h
end

function TP.UpdateHealth(p)
  local u = p.hpUnit
  if not u or not p.hp:IsShown() and p.hp._init then return end
  -- Unite perdue (mouseover quitte, fondu en cours) : derniere valeur gardee, sinon barre videe d'un coup
  local okE, e = pcall(UnitExists, u)
  if okE and not Sec(e) and not e then return end
  p.hp._init = true
  pcall(function()
    p.hp:SetMinMaxValues(0, UnitHealthMax(u))
    p.hp:SetValue(UnitHealth(u))
  end)
end

-- Etiquette "Actuellement equipe" (cmpTag) : cadre propre (fond, contour, marge), dans le flux de l'infobulle ou
-- hors du cadre, au-dessus (cmpOut). Renvoie le cadre, sa largeur et sa hauteur (unites du panneau).
function TP.CmpTag(p, b, ln, q, c)
  local f = p.cmpTag
  if not f then
    f = CreateFrame("Frame", nil, p, "BackdropTemplate")
    f.t = f:CreateFontString(nil, "OVERLAY")
    p.cmpTag = f
  end
  f:Show()
  local lt, lc = Texts(b, ln, q)
  SetFontFor(f.t, b, c, p)
  f.t:SetText(""); f.t:SetWordWrap(false); f.t:SetText(lt)
  f.t:SetTextColor(lc[1] or 1, lc[2] or 1, lc[3] or 1)
  -- Ombre du texte : celle des infobulles (absent), aucune, ou couleur + decalage propres
  local sh = b.cmpShadow
  if sh == "none" then
    f.t:SetShadowOffset(0, 0)
  elseif sh ~= nil then
    local sc = LineColor(sh, { 0, 0, 0 }, false, q)
    f.t:SetShadowColor(sc[1] or 0, sc[2] or 0, sc[3] or 0, (type(sh) == "table" and sh[4]) or 0.9)
    f.t:SetShadowOffset(b.cmpShadowX or 1, b.cmpShadowY or -1)
  end
  local noEdge = b.cmpBorder == "none"
  local bs = noEdge and 0 or (b.cmpBs or 1)
  local padY, padX = b.cmpPad or 3, b.cmpPadX or b.cmpPad or 3
  local w = math.ceil(Unb1(f.t)) + 2 * (padX + bs) + 1
  local h = math.ceil(f.t:GetStringHeight()) + 2 * (padY + bs)
  f:SetSize(w, h)
  f.t:ClearAllPoints()
  f.t:SetPoint("CENTER", f, "CENTER", 0, 0)
  local TT = TTm()
  if not f.bgL and TT and TT.NewBg then
    -- Fond : memes textures que les infobulles (uni, flou, grunge...) ; contour par-dessus dans un cadre enfant ;
    -- lueur : couche floue du panneau (sous ses textes, au-dessus de son fond), posee autour de l'etiquette
    f.bgL = TT.NewBg(f)
    f.edge = CreateFrame("Frame", nil, f, "BackdropTemplate")
    f.edge:EnableMouse(false)
    f.glowL = TT.NewBg(p)
    f.glowL.core:SetDrawLayer("BORDER", -2)
    for k = 1, 9 do f.glowL.bg[k]:SetDrawLayer("BORDER", -1); f.glowL.bg2[k]:SetDrawLayer("BORDER", -1) end
  end
  local bgc = LineColor(b.cmpBg, { 0, 0, 0 }, false, q)
  local col = { bgc[1] or 0, bgc[2] or 0, bgc[3] or 0, (type(b.cmpBg) == "table" and b.cmpBg[4]) or (b.cmpBg and 1) or 0.75 }
  local out = 0
  if f.bgL then out = TT.PaintBg(f.bgL, f, b.cmpTex or "solid", col, b.cmpEdge or 4, 0) or 0 end
  TP.CmpGlow(f, b, q)
  local e = f.edge
  if e then
    if bs <= 0 then
      e:Hide()
    else
      e:ClearAllPoints()
      e:SetPoint("TOPLEFT", f, "TOPLEFT", -out, out)
      e:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", out, -out)
      e:SetFrameLevel(f:GetFrameLevel() + 2)
      e:Show()
      if e.bs ~= bs then
        if ns.SetPixelBackdrop then ns.SetPixelBackdrop(e, bs)
        else e:SetBackdrop({ edgeFile = WHITE, edgeSize = bs }) end
        e.bs = bs
      end
      local bc = LineColor(b.cmpBorder or "accent", { 1, 1, 1 }, false, q)
      e:SetBackdropBorderColor(bc[1] or 1, bc[2] or 1, bc[3] or 1, (type(b.cmpBorder) == "table" and b.cmpBorder[4]) or 1)
    end
  end
  f:ClearAllPoints()
  return f, w, h
end
-- Lueur derriere l'etiquette (fond flou du jeu de textures des infobulles, couleur cmpGlowColor, accent par defaut)
function TP.CmpGlow(f, b, q)
  local G = f.glowL
  if not G then return end
  if not (b and b.cmpGlow) then TP.CmpGlowHide(f); return end
  local gc = LineColor(b.cmpGlowColor or "accent", { 1, 1, 1 }, false, q)
  local a = (type(b.cmpGlowColor) == "table" and b.cmpGlowColor[4]) or 0.6
  TTm().PaintBg(G, f, "soft", { gc[1] or 1, gc[2] or 1, gc[3] or 1, a }, b.cmpGlowSize or 12, 0)
end
function TP.CmpGlowHide(f)
  local G = f and f.glowL
  if not G then return end
  for k = 1, 9 do G.bg[k]:Hide(); G.bg2[k]:Hide() end
  G.core:Hide()
end
-- Ajout a la largeur naturelle d'une ligne en etiquette (cadre autour du texte)
function TP.CmpExtra(b)
  local bs = b.cmpBorder == "none" and 0 or (b.cmpBs or 1)
  return 2 * ((b.cmpPadX or b.cmpPad or 3) + bs) + 1
end

-- 3 champs ou plus sur une ligne : chacun a sa largeur ; ligne trop longue -> les plus larges tronques a une meme
-- largeur max. Champs alignes a droite en fin de ligne : cales contre le bord droit ; les autres a la suite, a gauche.
-- Renvoie la hauteur de la ligne.
local function PlaceMulti(p, row, x0, avail, y, q, ind)
  local b = row.b
  local bw = row.bw or 0
  local base, room = x0 + ind + bw, avail - ind - bw
  local items = { { b = b, fs = row.fsL, w = math.ceil(Unb(row.fsL)) } }
  for _, m in ipairs(row.multi) do items[#items + 1] = m end
  local n = #items
  local sp = math.max(6, math.floor((select(2, row.fsL:GetFont()) or 12) * 0.5 + 0.5))
  local free = room - sp * (n - 1)
  local tot = 0
  for _, it in ipairs(items) do it.a = (it.w or 0) + 3; tot = tot + it.a end
  if tot > free then
    local sorted = {}
    for _, it in ipairs(items) do sorted[#sorted + 1] = it.a end
    table.sort(sorted)
    local rest, cap = free, nil
    for i, v in ipairs(sorted) do
      local share = rest / (n - i + 1)
      if v > share then cap = share; break end
      rest = rest - v
    end
    cap = math.max(10, math.floor(cap or free / n))
    for _, it in ipairs(items) do it.a = math.min(it.a, cap) end
  end
  local firstR = n + 1
  for i = n, 1, -1 do
    if (items[i].b.align or (i == 1 and "LEFT" or "RIGHT")) == "RIGHT" then firstR = i else break end
  end
  local x = base
  for i = 1, firstR - 1 do items[i].x = x; x = x + items[i].a + sp end
  x = x0 + avail
  for i = n, firstR, -1 do x = x - items[i].a; items[i].x = x; x = x - sp end
  local h = 0
  for i, it in ipairs(items) do
    local fs = it.fs
    fs:SetWordWrap(false)
    fs:SetWidth(math.max(10, it.a))
    fs:SetJustifyH("LEFT")
    fs:SetPoint("TOPLEFT", p, "TOPLEFT", it.x, -y)
    local t = fs:GetText(); fs:SetText(""); fs:SetText(t)
    if t and t:find("%S") and fs:GetStringWidth() <= 0 then p.fontPending = true end
    h = math.max(h, fs:GetStringHeight())
  end
  if b.bullet and not (row.ln and row.ln.noBullet) then Bullet(p, b, items[1].x - bw, y, q, nil, select(2, row.fsL:GetFont()), row.ln) end
  for i, it in ipairs(items) do
    local hx = (i == 1) and x0 or it.x
    p.hits[#p.hits + 1] = { b = it.b, x = hx, y = y, w = it.x + it.a - hx, h = h }
  end
  return h
end

local function PlaceRow(p, row, x0, avail, y, gap, q, model)
  local b = row.b
  if row.first then y = y + (b.spaceBefore or 0) else y = y + (b.lineGap or 0) end
  local ind = (b.indent or 0) + (b.vbar and 8 or 0)
  if row.first then p._blockTop = y end
  local h
  if row.ln.bar then
    h = HealthBar(p, b, x0 + ind, avail - ind, y, q, model)
    p.hits[#p.hits + 1] = { b = b, x = x0, y = y, w = avail, h = h }
  elseif row.multi then
    h = PlaceMulti(p, row, x0, avail, y, q, ind)
  elseif b.el == "compare" and b.cmpTag and not row.fsR then
    -- Etiquette dans le cadre : a la place du texte, alignee comme le champ, decalee de cmpX / cmpY
    row.fsL:SetText("")
    local f, w, th = TP.CmpTag(p, b, row.ln, q, Cfg())
    local al = b.align or "LEFT"
    local x = (al == "CENTER" and (x0 + math.floor((avail - w) / 2))) or (al == "RIGHT" and (x0 + avail - w)) or (x0 + ind)
    x = x + (b.cmpX or 0)
    f:SetPoint("TOPLEFT", p, "TOPLEFT", x, -(y + (b.cmpY or 0)))
    h = th
    p.hits[#p.hits + 1] = { b = b, x = x, y = y + (b.cmpY or 0), w = w, h = th }
  else
    local bw = row.bw
    local fsL, fsR = row.fsL, row.fsR
    local wR = fsR and math.ceil(Unb(fsR)) or 0
    local base, room = x0 + ind + bw, avail - ind - bw
    -- 2 champs sur une ligne, selon leurs alignements (1er : gauche par defaut, 2e : droite par defaut) :
    --   gauche + gauche = le 2e a la suite du 1er ; droite + droite = le 1er cale contre le 2e ;
    --   gauche + droite = colonnes ; sinon (centre, droite + gauche) = ligne partagee au prorata des libelles,
    --   chaque champ aligne dans sa part. Une boite = la largeur de son texte (selection au clic).
    local mode = fsR and row.inline and row.mode or nil
    local wL = math.ceil(Unb(fsL))
    local sp = math.floor((select(2, fsL:GetFont()) or 12) * 0.3 + 0.5)
    local lx, lw, lj = base, room - (fsR and (wR + 12) or 0), fsR and "LEFT" or (b.align or "LEFT")
    local rx, rw, rj                      -- 2e champ : x, largeur, justification (nil = colonne de droite)
    local tx = base                       -- debut du texte du 1er champ (puce juste avant)
    local hL, hR                          -- zones de clic { x, w }
    if mode == "packL" then
      lw = math.min(wL, room - wR - sp)
      rx = base + math.max(10, lw) + sp; rw = math.max(10, x0 + avail - rx); rj = "LEFT"
      lw = math.max(10, lw) + 3
      hL = { x0, rx - x0 }; hR = { rx, math.min(rw, wR + 3) }
    elseif mode == "packR" then
      lw = math.min(wL, room - wR - sp)
      lx = math.max(base, x0 + avail - wR - sp - lw)
      lw = math.max(10, lw) + 3
      tx = lx
      hL = { x0, x0 + avail - wR - x0 }; hR = { x0 + avail - wR, wR }
    elseif mode == "split" then
      local tot = math.max(1, wL + wR)
      local p1 = math.floor((room - sp) * wL / tot + 0.5)
      local p2 = room - sp - p1
      lw = math.max(10, p1); lj = b.align or "LEFT"
      rx = base + lw + sp; rw = math.max(10, p2); rj = row.inline.b.align or "RIGHT"
      if lj == "CENTER" then tx = base + math.max(0, math.floor((lw - wL) / 2))
      elseif lj == "RIGHT" then tx = base + math.max(0, lw - wL) end
      hL = { x0, rx - x0 }; hR = { rx, x0 + avail - rx }
    end
    -- Champ seul centre / a droite : la puce suit le debut du texte (elle restait au bord gauche)
    if not fsR and (lj == "CENTER" or lj == "RIGHT") then
      local cw = math.min(wL, lw)
      if lj == "CENTER" then tx = base + math.max(0, math.floor((lw - cw) / 2)) else tx = base + math.max(0, lw - cw) end
    end
    fsL:SetWidth(math.max(10, lw))
    fsL:SetJustifyH(lj)
    fsL:SetPoint("TOPLEFT", p, "TOPLEFT", lx, -y)
    -- Valeur secrete d'un seul mot (nom...) : sa place tient sur une ligne (le remplacement est plus large que la
    -- place : il passait a la ligne et laissait un trou) ; description (plusieurs mots) : sur plusieurs lignes
    local kL = row.ln.l
    if kL and TP.SECRET[kL] ~= nil and not kL:find(" ", 1, true) then fsL:SetWordWrap(false) end
    if fsR and row.ln.r and TP.SECRET[row.ln.r] ~= nil then fsR:SetWordWrap(false) end
    h = fsL:GetStringHeight()
    if fsR and rx then
      fsR:SetWidth(rw)
      fsR:SetJustifyH(rj)
      fsR:SetPoint("TOPLEFT", p, "TOPLEFT", rx, -y)
      h = math.max(h, fsR:GetStringHeight())
    elseif fsR then
      fsR:SetWidth(wR + 3)   -- marge : mesure a une echelle, affichage a une autre (arrondis) -> pas de retour a la ligne
      fsR:SetJustifyH("RIGHT")
      fsR:SetPoint("TOPRIGHT", p, "TOPLEFT", x0 + avail, -y)
      h = math.max(h, fsR:GetStringHeight())
    end
    -- Alignement / largeur changes : le jeu ne remet pas en page un texte deja pose, on le repose
    local tL = fsL:GetText()
    fsL:SetText(""); fsL:SetText(tL)
    if fsR then local tR = fsR:GetText(); fsR:SetText(""); fsR:SetText(tR) end
    if TP.SECRET[row.ln.l or ""] ~= nil then TP.SecretOverlay(p, fsL, row.ln.l, b.caps) end
    if fsR and row.ln.r and TP.SECRET[row.ln.r] ~= nil then
      TP.SecretOverlay(p, fsR, row.ln.r, (row.inline and row.inline.b or b).caps)
    end
    -- Police pas encore chargee par le jeu (polices d'autres addons, 1re utilisation) : rien n'est dessine,
    -- largeur nulle -> nouveau rendu demande
    if tL and tL:find("%S") and fsL:GetStringWidth() <= 0 then p.fontPending = true end
    if b.bullet and not row.ln.noBullet then
      local kind
      if b.bullet == "plus" then
        if SignOf(row.ln.l) == "-" then kind = "minus" end   -- signe du jeu (la formule peut l'avoir retire)
      end
      Bullet(p, b, tx - bw, y, q, kind, select(2, fsL:GetFont()), row.ln)
    end
    if hL then
      p.hits[#p.hits + 1] = { b = b, x = hL[1], y = y, w = hL[2], h = h }
      p.hits[#p.hits + 1] = { b = row.inline.b, x = hR[1], y = y, w = hR[2], h = h }
    elseif row.inline then
      p.hits[#p.hits + 1] = { b = b, x = x0, y = y, w = avail - wR - 12, h = h }
      p.hits[#p.hits + 1] = { b = row.inline.b, x = x0 + avail - wR, y = y, w = wR, h = h }
    else
      p.hits[#p.hits + 1] = { b = b, x = x0, y = y, w = avail, h = h }
    end
  end
  -- Durabilite : barre sous le texte (ou a sa place : barre seule)
  if b.durBar and b.el == "durability" and not row.ln.bar then
    local cur, max = Plain(row.ln.l or ""):match("(%d+)%s*/%s*(%d+)")
    cur, max = tonumber(cur), tonumber(max)
    if cur and max and max > 0 then
      -- Mode : "below" (texte puis barre dessous), "only" (barre seule), "value" (barre + "84/100" a droite)
      local mode = b.durBarMode or (b.durBarOnly and "only") or "below"
      -- Autre champ sur la meme ligne (prix a droite...) : il garde sa place, la barre prend le reste
      local fsR = row.fsR
      local hR = (fsR and fsR:GetText() and fsR:GetText() ~= "") and fsR:GetStringHeight() or 0
      if mode ~= "below" and row.fsL then row.fsL:SetText(""); h = hR end
      local bx = x0 + (b.indent or 0) + (b.vbar and 8 or 0) + (row.bw or 0)
      local room = x0 + avail - bx - (hR > 0 and (math.ceil(Unb(fsR)) + 12) or 0)
      local bh = b.durBarH or 4
      local vfs, vw, fh = nil, 0, 0
      if mode == "value" then
        local txt = cur .. "/" .. max
        vfs = Prep(p, b, b.caps and Caps(txt) or txt, LineColor(b.color, row.ln.lc, b.keepRed, q), Cfg())
        vfs:SetWordWrap(false)
        vw = math.ceil(Unb(vfs)) + 3
        fh = vfs:GetStringHeight()
        room = room - vw - 6
      end
      local bwid = math.max(10, (b.durBarW and b.durBarW > 0) and math.min(b.durBarW, room) or room)
      local by = y + h + (h > 0 and 2 or 0)
      if mode == "only" and hR > 0 then by = y + math.floor((hR - bh) / 2 + 0.5); h = 0 end   -- centree sur le champ
      if vfs then
        local rh = math.max(bh, fh, hR)
        by = y + math.floor((rh - bh) / 2 + 0.5)
        vfs:SetWidth(vw)
        vfs:SetJustifyH("LEFT")
        vfs:SetPoint("TOPLEFT", p, "TOPLEFT", bx + bwid + 6, -(y + math.floor((rh - fh) / 2 + 0.5)))
        TP.DurabilityBar(p, b, bx, by, bwid, bh, cur / max)
        p.hits[#p.hits + 1] = { b = b, x = x0, y = y, w = bx + bwid + vw + 6 - x0, h = rh }
        h = rh
      else
        TP.DurabilityBar(p, b, bx, by, bwid, bh, cur / max)
        p.hits[#p.hits + 1] = { b = b, x = x0, y = by, w = bx + bwid - x0, h = bh }
        if mode == "only" and hR > 0 then h = math.max(hR, bh)
        else h = h + bh + (h > 0 and 2 or 0) end
      end
    end
  end
  y = y + h
  if row.last and b.vbar then
    local t = TX(p)
    t:SetTexture(WHITE)
    local col = LineColor(b.vbarColor or "accent", { 1, 0.82, 0.2 }, false, q)
    t:SetVertexColor(col[1] or 1, col[2] or 1, col[3] or 1, (type(b.vbarColor) == "table" and b.vbarColor[4]) or 0.9)
    t:SetPoint("TOPLEFT", p, "TOPLEFT", x0 + (b.indent or 0), -(p._blockTop or y))
    t:SetSize(2, math.max(2, y - (p._blockTop or y)))
  end
  y = y + gap
  if row.last then y = y + (b.spaceAfter or 0) end
  return y
end

-- Grille (composants sur 2 / 3 colonnes) : colonnes de meme largeur, texte tronque s'il deborde
TP.GRID_GAP = 12
local function PlaceGrid(p, row, x0, avail, y, gap, q)
  local b, nc = row.b, row.grid
  y = y + (b.spaceBefore or 0)
  local top = y
  local ind = b.indent or 0
  local colW = math.floor((avail - ind - (nc - 1) * TP.GRID_GAP) / nc)
  local n = #row.fss
  for r0 = 0, math.ceil(n / nc) - 1 do
    if r0 > 0 then y = y + gap + (b.lineGap or 0) end
    local rh = 0
    for c0 = 0, nc - 1 do
      local i = r0 * nc + c0 + 1
      local fs = row.fss[i]
      if fs then
        local cx = x0 + ind + c0 * (colW + TP.GRID_GAP)
        fs:SetWordWrap(false)
        fs:SetWidth(math.max(10, colW - row.bw))
        fs:SetJustifyH("LEFT")
        fs:SetPoint("TOPLEFT", p, "TOPLEFT", cx + row.bw, -y)
        local t = fs:GetText(); fs:SetText(""); fs:SetText(t)
        if t and t:find("%S") and fs:GetStringWidth() <= 0 then p.fontPending = true end
        if b.bullet then Bullet(p, b, cx, y, q, nil, select(2, fs:GetFont()), row.items[i]) end
        rh = math.max(rh, fs:GetStringHeight())
      end
    end
    y = y + rh
  end
  p.hits[#p.hits + 1] = { b = b, x = x0, y = top, w = avail, h = y - top }
  return y + gap + (b.spaceAfter or 0)
end

-- Couleur de la barre de durabilite : vert (plein), jaune (50 %), orange (25 %), rouge (vide), en fondu
local DUR_STOPS = { { 0, 0.9, 0.12, 0.12 }, { 0.25, 1, 0.5, 0.1 }, { 0.5, 1, 0.85, 0.1 }, { 1, 0.15, 0.8, 0.15 } }
local function DurColor(pct)
  for i = 2, #DUR_STOPS do
    local a, z = DUR_STOPS[i - 1], DUR_STOPS[i]
    if pct <= z[1] then
      local t = (pct - a[1]) / (z[1] - a[1])
      return a[2] + (z[2] - a[2]) * t, a[3] + (z[3] - a[3]) * t, a[4] + (z[4] - a[4]) * t
    end
  end
  local z = DUR_STOPS[#DUR_STOPS]
  return z[2], z[3], z[4]
end

function TP.DurabilityBar(p, b, x, y, w, h, pct)
  pct = math.max(0, math.min(1, pct))
  local bg = TX(p)
  bg:SetTexture(WHITE)
  bg:SetVertexColor(0, 0, 0, 0.5)
  bg:SetSize(w, h)
  bg:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
  if pct <= 0 then return end
  local c = Cfg()
  local tex = ns.ResolveBarTexFromKey and ns.ResolveBarTexFromKey(b.durBarTex or c.healthTexture) or WHITE
  local fill = TX(p)
  fill:SetDrawLayer("ARTWORK")
  fill:SetTexture(tex)
  fill:SetTexCoord(0, pct, 0, 1)
  fill:SetVertexColor(DurColor(pct))
  fill:SetSize(math.max(1, w * pct), h)
  fill:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
end

-- Panneau dessine avant le chargement d'une police : a redessiner (30 essais max)
function TP.NeedsRetry(p)
  return p.fontPending and (p.fontTries or 0) < 30
end

local function NewPanel(parent, strata)
  local p = CreateFrame("Frame", nil, parent or UIParent)
  p:SetFrameStrata(strata or "TOOLTIP")   -- strate fixee a la creation (cf. concepteur : jamais changee ensuite)
  p._strata = strata or "TOOLTIP"
  p._par = parent or UIParent
  p:SetClampedToScreen(true)
  p:EnableMouse(false)
  p:Hide()
  p.fs, p.tx, p.nfs, p.ntx, p.hits = {}, {}, 0, 0, {}
  -- Lueur au-dessus de la bande sombre du pied (lueur sur toute la hauteur : pas assombrie en bas)
  p.foot = p:CreateTexture(nil, "BACKGROUND", nil, -6)
  p.glow = p:CreateTexture(nil, "BACKGROUND", nil, -5)
  p.foot:SetTexture(WHITE)
  p.icon = CreateFrame("Frame", nil, p, "BackdropTemplate")
  p.icon.tex = p.icon:CreateTexture(nil, "ARTWORK")
  p.hp = CreateFrame("StatusBar", nil, p)
  p.hp.bg = p.hp:CreateTexture(nil, "BACKGROUND")
  p.hp.bg:SetAllPoints()
  p.hp.bg:SetColorTexture(0, 0, 0, 0.5)
  p.hp:Hide()
  return p
end
TP.NewPanel = NewPanel

-- Encart sous l'icone : largeur de l'icone, fond sombre, bordure d'1 pixel (couleur du contenu). Sans libelle
-- personnalise, la valeur seule ("639") ; niveau d'objet : "iLvl 639". Police reduite si le texte deborde.
local function DrawBadge(p, b, ln, q, c, x, y, w, h)
  local text
  if b.badgeRight then
    text = ln.r or ""
  else
    text = (Texts(b, ln, q))
  end
  local _, lc, _, rc = Texts(b, ln, q)
  local col = (b.badgeRight and rc) or lc or { 1, 1, 1 }
  if not (type(b.label) == "string" and b.label ~= "") and not b.badgeRight then
    local plain = text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    local v = plain:match("[%+%-]?%d[%d%.,]*")
    if v then text = (b.el == "ilvl") and ("iLvl " .. v) or v end
  end
  local u = PixelUnit(p)
  local function Sn(v) return math.floor(v / u + 0.5) * u end
  x, y, w, h = Sn(x), Sn(y), Sn(w), Sn(h)
  local bg = TX(p)
  bg:SetTexture(WHITE)
  bg:SetVertexColor(0, 0, 0, 0.75)
  bg:SetPoint("TOPLEFT", p, "TOPLEFT", x, -y)
  bg:SetSize(w, h)
  local bc = (type(b.badgeBorder) == "table" and b.badgeBorder) or q or { 0.5, 0.5, 0.5 }
  local function Edge(ex, ey, ew, eh)
    local t = TX(p)
    t:SetDrawLayer("ARTWORK")
    t:SetTexture(WHITE)
    t:SetVertexColor(bc[1] or 1, bc[2] or 1, bc[3] or 1, 1)
    t:SetPoint("TOPLEFT", p, "TOPLEFT", ex, -ey)
    t:SetSize(ew, eh)
  end
  Edge(x, y, w, u); Edge(x, y + h - u, w, u); Edge(x, y, u, h); Edge(x + w - u, y, u, h)
  local fs = FS(p)
  local bb = setmetatable({ size = b.size or 10 }, { __index = b })
  SetFontFor(fs, bb, c, p)
  fs:SetText("")
  fs:SetWordWrap(false)
  fs:SetWidth(0)
  fs:SetText(text)
  -- Trop large : police reduite jusqu'a 6
  local size = bb.size
  while size > 6 and Unb(fs) > w - 4 do
    size = size - 1
    bb.size = size
    SetFontFor(fs, bb, c, p)
    fs:SetText(""); fs:SetText(text)
  end
  fs:SetJustifyH("CENTER")
  fs:SetJustifyV("MIDDLE")
  fs:SetWidth(w)
  fs:SetPoint("CENTER", p, "TOPLEFT", x + w / 2, -(y + h / 2))
  fs:SetTextColor(col[1] or 1, col[2] or 1, col[3] or 1)
  p.hits[#p.hits + 1] = { b = b, x = x, y = y, w = w, h = h }
end

-- Dessine le modele dans le panneau selon le gabarit
-------------------------------------------------------------------------------------------------------------------
-- Colonnes : une cellule par champ (valeur en grand, legende dessous ou dessus), separateurs verticaux
-------------------------------------------------------------------------------------------------------------------
-- Cellule d'un champ en colonne : 2 lignes au format libre (cl1 / cl2), %v = valeur ("40 m"), %l = libelle du jeu
-- ("portee", sinon le nom du champ). Ligne vide = cellule sur une seule ligne.
-- Ligne 1 : color / size / caps ; ligne 2 : capColor / capSize / capCaps (majuscules par defaut)
local function ColTexts(b, ln, q)
  -- Ligne avec son texte de cellule (forces / faiblesses des capacites de mascotte : icones gardees) ; 2e ligne
  -- seulement si l'utilisateur l'a demandee
  if type(ln.colL) == "string" then
    local t2 = b.cl2 and Strip((TP.LocText(b.cl2):gsub("%%[vl]", function(k) return k == "%v" and "" or TP.ElementLabel(b.el) end)
      :gsub("\\n", "\n"))) or ""
    if b.capCaps ~= false then t2 = Caps(t2) end
    return ln.colL, LineColor(b.color, ln.lc, b.keepRed, q), t2, LineColor(b.capColor, { 0.62, 0.62, 0.62 }, false, q)
  end
  local plain = Plain(type(ln.l) == "string" and ln.l or "")
  if ln.r and type(ln.r) == "string" and Plain(ln.r) ~= "" then plain = plain .. " " .. Plain(ln.r) end
  local v = SplitValue(plain)
  local val, cap
  if v then val, cap = v.sign .. v.val, v.label
  else val, cap = plain, nil end
  if v and not v.colon and v.where == "post" then
    -- unite collee a la valeur ("40 m de portee" -> "40 m" / "de portee" ; "2,5 s" -> "2,5 s")
    local unit = v.post:match("^%s*([^%s%d]+)")
    if unit and #unit <= 3 and not unit:find("[%a\128-\255][%a\128-\255][%a\128-\255][%a\128-\255]") then
      val = val .. unit   -- "40m", "15s" (sans espace : place comptee en colonne)
      cap = Strip(v.post:sub((v.post:find(unit, 1, true) or 0) + #unit))
    end
  end
  -- "de portee", "d'incantation", "of cooldown" -> "portee", "incantation", "cooldown"
  if cap then cap = cap:gsub("^[Dd]e%s+", ""):gsub("^[Dd]\226\128\153", ""):gsub("^[Dd]'", ""):gsub("^of%s+", "") end
  if not cap or cap == "" then cap = TP.ElementLabel(b.el) end
  -- "Instantane" -> "Instant" (tient dans une colonne) ; instantane ou passif : valeur seule, sans legende
  local bare = false
  if not v and (Plain(SPELL_CAST_TIME_INSTANT or "") == val or Plain(SPELL_CAST_TIME_INSTANT_NO_MANA or "") == val) then
    val = L["TTD_INSTANT"]
    bare = true
  elseif not v and Plain(SPELL_PASSIVE or "") == val then
    bare = true
  end
  local function Fmt(f)
    f = f:gsub("%%([vl])", function(k) return k == "v" and val or cap end):gsub("\\n", "\n")
    return Strip(f)
  end
  local t1 = Fmt(TP.LocText(b.cl1 or "%v"))
  local t2 = bare and "" or Fmt(TP.LocText(b.cl2 or "%l"))
  if b.caps then t1 = Caps(t1) end
  if b.capCaps ~= false then t2 = Caps(t2) end
  local c1 = LineColor(b.color, ln.lc, b.keepRed, q)
  local c2 = LineColor(b.capColor, { 0.62, 0.62, 0.62 }, false, q)
  return t1, c1, t2, c2
end

local function CapStyle(b)
  return setmetatable({ size = b.capSize or 9, font = b.capFont or b.font }, { __index = b })
end

local function MeasureCols(p, row, q, c)
  local total = 0
  for _, cell in ipairs(row.cells) do
    -- Parties de la cellule : le champ, puis ceux empiles dessous (stackPrev)
    cell.parts = { cell }
    for _, m in ipairs(cell.more or {}) do cell.parts[#cell.parts + 1] = m end
    local w = 0
    for _, part in ipairs(cell.parts) do
      local t1, c1, t2, c2 = ColTexts(part.b, part.ln, q)
      part.fv, part.fc = nil, nil
      if t1 ~= "" then
        part.fv = Prep(p, part.b, t1, c1, c); part.fv:SetWordWrap(false); w = math.max(w, Unb(part.fv))
      end
      if t2 ~= "" then
        part.fc = Prep(p, CapStyle(part.b), t2, c2, c); part.fc:SetWordWrap(false); w = math.max(w, Unb(part.fc))
      end
    end
    cell.w = w
    total = total + w + 16
  end
  return total
end

local function ColDivider(p, d, x, y, h, q)
  local style = d.colDivider or "line"
  if style == "none" then return end
  local u = PixelUnit(p)
  local function Px(v) return math.floor(v / u + 0.5) end
  local col = LineColor(d.colDivColor or { 1, 1, 1, 0.15 }, { 1, 1, 1 }, false, q)
  local a = (type(d.colDivColor) == "table" and d.colDivColor[4]) or (style == "fade" and 0.35 or 0.15)
  local wPx = math.max(1, math.floor((d.height or 1) + 0.5))
  local xPx, yPx, hPx = Px(x) - math.floor(wPx / 2), Px(y), math.max(2, Px(h))
  local function Seg(yp, hp, aBottom, aTop)
    local t = TX(p)
    t:SetTexture(WHITE)
    if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
    t:SetSize(wPx * u, hp * u)
    t:SetPoint("TOPLEFT", p, "TOPLEFT", xPx * u, -yp * u)
    Grad(t, "VERTICAL", col, aBottom, aTop)
  end
  if style == "fade" then
    local half = math.floor(hPx / 2)
    Seg(yPx, half, a, 0)              -- haut : transparent -> plein vers le milieu
    Seg(yPx + half, hPx - half, 0, a) -- bas : plein au milieu -> transparent
  elseif style == "dots" then
    for k = 0, hPx - 1, 3 do Seg(yPx + k, 1, a, a) end
  else
    Seg(yPx, hPx, a, a)
  end
end

local function PlaceCols(p, row, x0, avail, y, gap, q)
  local d = row.cols
  y = y + (d.spaceBefore or 6)
  local pad = d.colPad or 4
  local n = #row.cells
  -- Largeurs selon le contenu (rien de tronque) : place restante partagee a parts egales ; trop etroit -> reduction
  -- proportionnelle
  local need = 0
  for _, cell in ipairs(row.cells) do cell.need = (cell.w or 0) + 8; need = need + cell.need end
  local extra = avail - need
  for _, cell in ipairs(row.cells) do
    cell.cw = extra >= 0 and (cell.need + extra / n) or (avail * cell.need / math.max(1, need))
  end
  local rowH = 0
  for _, cell in ipairs(row.cells) do
    local h = 0
    for j, part in ipairs(cell.parts) do
      part.list = {}
      if part.fv then part.list[#part.list + 1] = part.fv end
      if part.fc then part.list[#part.list + 1] = part.fc end
      part.h = 0
      for k, fs in ipairs(part.list) do part.h = part.h + fs:GetStringHeight() + (k > 1 and 1 or 0) end
      h = h + part.h + (j > 1 and 3 or 0)
    end
    cell.h = h
    if cell.h > rowH then rowH = cell.h end
  end
  local x = x0
  for i, cell in ipairs(row.cells) do
    local cw = cell.cw
    local ty = y + pad + math.floor((rowH - cell.h) / 2 + 0.5)
    for j, part in ipairs(cell.parts) do
      if j > 1 then ty = ty + 2 end
      local top = ty
      for _, fs in ipairs(part.list) do
        fs:SetWidth(math.max(10, cw - 4))
        fs:SetJustifyH("CENTER")
        fs:SetPoint("TOPLEFT", p, "TOPLEFT", x + 2, -ty)
        local t = fs:GetText(); fs:SetText(""); fs:SetText(t)
        ty = ty + fs:GetStringHeight() + 1
      end
      -- Zone cliquable : cellule entiere pour un champ seul, sinon la bande de chaque partie
      if #cell.parts == 1 then
        p.hits[#p.hits + 1] = { b = part.b, x = x, y = y, w = cw, h = rowH + 2 * pad }
      else
        p.hits[#p.hits + 1] = { b = part.b, x = x, y = top - 1, w = cw, h = ty - top + 2 }
      end
    end
    if i > 1 then ColDivider(p, d, x, y, rowH + 2 * pad, q) end
    x = x + cw
  end
  return y + rowH + 2 * pad + (d.spaceAfter or 6) + gap
end

-- Model 3D de l'objet a la place de l'icone, seulement pendant un dialogue DialogueUI (meme rendu que son
-- infobulle : camera d'apparence de la piece -> jambes = bas du personnage, arme seule, monture / mascotte en
-- rotation). Infobulle independante de taille fixe a droite de celle survolee (comptee dans la zone tenue a
-- l'ecran : tout le groupe se decale a gauche au bord ; comparaisons a droite : rangees apres elle), meme habillage que les infobulles ; pas de zoom de camera (il la sortait du cadrage), piece
-- tournee de M3D_YAW, bords du model fondus dans la couleur du fond.
TP.M3D_W, TP.M3D_H, TP.M3D_YAW, TP.M3D_FADE = 165, 220, math.rad(-20), 18   -- yaw < 0 : tourne vers la gauche
function TP.DUIActive()
  local f = _G.DUIQuestFrame
  if not f then return false end
  local ok, v = pcall(f.IsVisible, f)
  return ok and v == true
end
do
  local PI2 = math.floor(1000 * math.pi * 2) / 1000
  local HOLD = { INVTYPE_WEAPON = true, INVTYPE_2HWEAPON = true, INVTYPE_SHIELD = true, INVTYPE_HOLDABLE = true,
    INVTYPE_RANGED = true, INVTYPE_RANGEDRIGHT = true, INVTYPE_WEAPONMAINHAND = true, INVTYPE_WEAPONOFFHAND = true }
  local NOSKIN = { INVTYPE_HEAD = true, INVTYPE_HAND = true }
  local SETUP = { INVTYPE_HEAD = { 78420 }, INVTYPE_HAND = { 78420, 78425 } }
  -- Camera de l'apparence, puis piece tournee de yawOff (pas en rotation continue)
  local function ApplyCam(m)
    if m.cameraID and Model_ApplyUICamera then pcall(Model_ApplyUICamera, m, m.cameraID) end
    if m.yawOff then
      local ok, f = pcall(m.GetFacing, m)
      if ok and type(f) == "number" then pcall(m.SetFacing, m, f + m.yawOff) end
    end
  end
  TP.M3DCam = ApplyCam
  local function OnLoaded(m)
    ApplyCam(m)
    if m.animID then pcall(m.SetAnimation, m, m.animID, 0) end
  end
  local function Turn(m, el)
    m.yaw = (m.yaw or 0) + el * PI2 * 0.1
    if m.yaw > PI2 then m.yaw = m.yaw - PI2 end
    m:SetFacing(m.yaw)
  end
  local function SetUnit(m)
    local _, race = UnitRace("player")
    if (race == "Dracthyr" or race == "Worgen") and C_UnitAuras and C_UnitAuras.WantsAlteredForm then
      m:SetUnit("player", false, C_UnitAuras.WantsAlteredForm("player"))
    else
      m:SetUnit("player", false)
    end
  end
  local function Get(p)
    local m = p.m3d
    if m then return m end
    local box = CreateFrame("Frame", nil, p)
    box:EnableMouse(false)
    box:Hide()
    p.m3box = box
    m = CreateFrame("DressUpModel", nil, box)
    p.m3d = m
    m:SetPoint("TOPLEFT", 3, -3)
    m:SetPoint("BOTTOMRIGHT", -3, 3)
    if m.SetLight and CreateVector3D and CreateColor then
      pcall(m.SetLight, m, true, { omnidirectional = false, point = CreateVector3D(-1, 1, -1),
        ambientIntensity = 0.8, ambientColor = CreateColor(1, 1, 1),
        diffuseIntensity = 0.5, diffuseColor = CreateColor(1, 1, 1) })
    end
    m:SetKeepModelOnHide(true)
    pcall(m.SetModelDrawLayer, m, "ARTWORK")
    pcall(m.SetAutoDress, m, false)
    pcall(m.SetDoBlend, m, false)
    m:SetScript("OnModelLoaded", OnLoaded)
    local f = CreateFrame("Frame", nil, box)
    f:SetAllPoints(m)
    f.e = {}
    for k = 1, 4 do f.e[k] = f:CreateTexture(nil, "ARTWORK"); f.e[k]:SetTexture(WHITE) end
    p.m3fade = f
    return m
  end
  -- Prepare le model de l'objet id ; renvoie true s'il a un rendu 3D (sinon l'icone normale reste).
  local function Fill(m, id)
    local turn
    m.cameraID, m.animID = nil, nil
    if C_Item and C_Item.IsDressableItemByID and C_Item.IsDressableItemByID(id) then
      local loc = select(4, C_Item.GetItemInfoInstant(id))
      local app, src
      if C_TransmogCollection and C_TransmogCollection.GetItemInfo then
        app, src = C_TransmogCollection.GetItemInfo(id)
      end
      if app then
        m.cameraID = C_TransmogCollection.GetAppearanceCameraIDBySource(src)
        if HOLD[loc] then
          m:SetItem(id, src)
        else
          pcall(m.SetUseTransmogChoices, m, not NOSKIN[loc])
          pcall(m.SetUseTransmogSkin, m, not NOSKIN[loc])
          SetUnit(m)
          m:FreezeAnimation(0, 0, 0)
          m:TryOn(src)
          for _, v in ipairs(SETUP[loc] or {}) do m:TryOn(v) end
        end
      else
        turn = true
        if C_TransmogSets and C_TransmogSets.GetCameraIDs then
          m.cameraID = select(2, C_TransmogSets.GetCameraIDs())
        end
        SetUnit(m)
        m:FreezeAnimation(0, 0, 0)
        m:TryOn("item:" .. id)
      end
      return true, turn
    end
    local disp
    local mount = C_MountJournal and C_MountJournal.GetMountFromItem and C_MountJournal.GetMountFromItem(id)
    if mount then
      local d, _, _, isSelf = C_MountJournal.GetMountInfoExtraByID(mount)
      disp, m.animID = d, isSelf and 618 or 0
    elseif C_PetJournal and C_PetJournal.GetPetInfoByItemID then
      disp = select(12, C_PetJournal.GetPetInfoByItemID(id))
      m.animID = 0
    end
    if not disp then return false end
    m:ClearModel()
    pcall(m.UseModelCenterToTransform, m, false)
    m:SetPosition(0, 0, 0)
    m:SetPitch(0)
    m:SetRoll(0)
    m:SetDisplayInfo(disp)
    return true, true
  end
  function TP.M3DHide(p)
    if p.m3box then p.m3box:Hide() end
  end
  -- Infobulle du model (id) a droite du panneau ; q = couleur de qualite (bordure). true si rendu 3D
  function TP.Model3D(p, id, q)
    if not (id and TP.DUIActive()) then TP.M3DHide(p); return false end
    local m = Get(p)
    local ok, has, turn = pcall(Fill, m, id)
    if not (ok and has) then TP.M3DHide(p); return false end
    if turn then
      m.yaw = -0.78
      m:SetScript("OnUpdate", Turn)
    else
      m.yaw = 0
      m:SetScript("OnUpdate", nil)
    end
    m.yawOff = (not turn) and TP.M3D_YAW or nil
    local box = p.m3box
    box:SetSize(TP.M3D_W, TP.M3D_H)
    box:ClearAllPoints()
    box:SetPoint("TOPLEFT", p, "TOPRIGHT", 4, 0)
    local L = p:GetFrameLevel()
    box:SetFrameLevel(L)
    m:SetFrameLevel(L + 1)
    p.m3fade:SetFrameLevel(L + 2)
    -- Fond et bordure : l'habillage des infobulles (bordure a la couleur du contenu, comme le panneau)
    local c = Cfg()
    local bc = c.bgColor or { 0, 0, 0, 0.9 }
    local T = TTm()
    if T and T.SetContentColor then
      if q then T.SetContentColor(box, q[1], q[2], q[3]) else T.SetContentColor(box, nil) end
    end
    if T and T.Skin then T.Skin(box) end
    -- Fondu des 4 bords du model dans la couleur du fond
    local r, g, b, a = bc[1] or 0, bc[2] or 0, bc[3] or 0, bc[4] or 0.9
    local F, E = TP.M3D_FADE, p.m3fade.e
    local full, none = CreateColor(r, g, b, a), CreateColor(r, g, b, 0)
    for k = 1, 4 do E[k]:ClearAllPoints() end
    E[1]:SetPoint("TOPLEFT"); E[1]:SetPoint("BOTTOMLEFT"); E[1]:SetWidth(F)
    E[2]:SetPoint("TOPRIGHT"); E[2]:SetPoint("BOTTOMRIGHT"); E[2]:SetWidth(F)
    E[3]:SetPoint("TOPLEFT"); E[3]:SetPoint("TOPRIGHT"); E[3]:SetHeight(F)
    E[4]:SetPoint("BOTTOMLEFT"); E[4]:SetPoint("BOTTOMRIGHT"); E[4]:SetHeight(F)
    E[1]:SetGradient("HORIZONTAL", full, none)
    E[2]:SetGradient("HORIZONTAL", none, full)
    E[3]:SetGradient("VERTICAL", none, full)
    E[4]:SetGradient("VERTICAL", full, none)
    box:Show()
    ApplyCam(m)
    return true
  end
end

function TP.Render(p, model, tpl)
  local c = Cfg()
  tpl = tpl or {}
  p.fontPending = nil
  p.nfs, p.ntx, p.nsfs = 0, 0, 0
  p.nodePrev = nil
  wipe(p.hits)
  p.hp:Hide()
  p.hpUnit = nil
  local fr, ic = tpl.frame or {}, tpl.icon or {}
  local pad = fr.padding or 12
  local gap = fr.rowGap or 2
  local q = model.accent
  local iconOn = (model.icon or model.portrait) and ic.pos and ic.pos ~= "none"
  local isz, igap = ic.size or 40, ic.gap or 10
  local side = (iconOn and (ic.pos == "left" or ic.pos == "right")) and (isz + igap) or 0
  -- Encart sous l'icone (icone a gauche / a droite seulement)
  local rows, badgeB, badgeLn = Compose(model, tpl, side > 0)
  if p.cmpTag then p.cmpTag:Hide(); TP.CmpGlowHide(p.cmpTag) end
  -- Etiquette "Actuellement equipe" hors du cadre : retiree du flux, posee au-dessus du panneau (plus bas)
  local outTag
  for i = #rows, 1, -1 do
    local r = rows[i]
    if r.b and r.ln and not r.inline and r.b.el == "compare" and r.b.cmpTag and r.b.cmpOut then
      outTag = outTag or r
      table.remove(rows, i)
    end
  end
  -- Encart : espace avant (sous l'icone), marge interieure (haut / bas du texte), espace apres
  local badgeGap, badgeH = 0, 0
  if badgeB then
    local bs = badgeB.size or 10
    badgeGap = badgeB.badgeGap or 3
    badgeH = math.floor(bs + 2 * (badgeB.badgePad or 4) + 0.5)
  end
  local iconTall = isz + (badgeB and (badgeGap + badgeH + (badgeB.badgeAfter or 0)) or 0)
  -- Echelle posee avant toute mesure de texte : mesure faite a une echelle puis affichee a une autre = largeurs
  -- arrondies differemment, retours a la ligne parasites
  p:SetScale(math.max(0.3, ((c.scale or 1) * (fr.scale or 1))))

  local nat, colNat = 0, 0
  for _, row in ipairs(rows) do
    if row.cols then
      local w = MeasureCols(p, row, q, c)
      if row.zone == "header" then w = w + side end
      if w > nat then nat = w end
      if w > colNat then colNat = w end
    elseif row.grid then
      local b = row.b
      row.fss, row.bw = {}, TP.BulletWidth(p, b)
      local cw = 0
      for i, it in ipairs(row.items) do
        local lt, lc = Texts(b, it, q)
        row.fss[i] = Prep(p, b, lt, lc, c)
        cw = math.max(cw, Unb(row.fss[i]))
      end
      local nc = math.min(row.grid, #row.items)
      local w = (b.indent or 0) + nc * (cw + row.bw) + (nc - 1) * TP.GRID_GAP
      if row.zone == "header" then w = w + side end
      if w > nat then nat = w end
    elseif not row.div and not row.ln.bar then
      local b = row.b
      local lt, lc, rt, rc = Texts(b, row.ln, q)
      row.fsL = Prep(p, b, lt, lc, c)
      if rt then
        row.fsR = Prep(p, b, rt, rc, c)
      elseif row.inline and row.inline.more then
        -- 3 champs ou plus sur la ligne : chacun son texte (style, clic), place a sa largeur (cf. PlaceRow)
        row.multi = {}
        for k, m in ipairs({ row.inline, unpack(row.inline.more) }) do
          local mt, mc, mr = Texts(m.b, m.ln, q)
          if mr then mt = mt .. " " .. mr end
          row.multi[k] = { b = m.b, fs = Prep(p, m.b, mt, mc, c) }
        end
      elseif row.inline then
        local ib = row.inline.b
        local it, icc, irt = Texts(ib, row.inline.ln, q)
        if irt then it = it .. " " .. irt end
        for _, m in ipairs(row.inline.more or {}) do
          local mt, mc, mr = Texts(m.b, m.ln, q)
          if mr then mt = mt .. " " .. mr end
          if mt and mt ~= "" then it = it .. " " .. Hex(mc or icc) .. mt .. "|r" end
        end
        row.fsR = Prep(p, ib, it, icc, c)
        local a1, a2 = b.align or "LEFT", ib.align or "RIGHT"
        if a1 == "LEFT" and a2 == "LEFT" then row.mode = "packL"
        elseif a1 == "RIGHT" and a2 == "RIGHT" then row.mode = "packR"
        elseif not (a1 == "LEFT" and a2 == "RIGHT") then row.mode = "split" end
      end
      row.bw = (row.ln and row.ln.noBullet) and 0 or TP.BulletWidth(p, b)
      local w = (b.indent or 0) + (b.vbar and 8 or 0) + row.bw + Unb(row.fsL) + (row.fsR and (12 + Unb(row.fsR)) or 0)
      for _, m in ipairs(row.multi or {}) do
        m.w = math.ceil(Unb(m.fs))
        w = w + 12 + m.w
      end
      if b.el == "compare" and b.cmpTag and not row.fsR then w = w + TP.CmpExtra(b) + math.abs(b.cmpX or 0) end
      if row.zone == "header" then w = w + side end
      if w > nat then nat = w end
    end
  end
  local minI = math.max(40, (fr.minWidth or 250) - 2 * pad)
  local maxI = math.max(minI, (fr.maxWidth or 400) - 2 * pad)
  local W = math.floor(math.min(maxI, math.max(minI, nat)) + 0.5)
  -- Colonnes : jamais tronquees, quitte a depasser la largeur maximale
  if colNat > W then W = math.ceil(colNat) end

  local y = pad
  if iconOn and ic.pos == "top" then y = y + isz + igap end
  local headerTop = y
  local hx = pad + ((iconOn and ic.pos == "left") and side or 0)
  local zone, footTop
  for _, row in ipairs(rows) do
    if row.zone ~= zone then
      if zone == "header" and side > 0 then y = math.max(y, headerTop + iconTall + gap) end
      zone = row.zone
      if zone == "footer" then
        footTop = y
        y = y + math.floor(pad * 0.5 + 0.5)
      end
    end
    local x0, avail = pad, W
    if zone == "header" then x0, avail = hx, W - side end
    if row.div then
      y = Divider(p, row.div, pad, W, y, q)
    elseif row.cols then
      y = PlaceCols(p, row, x0, avail, y, gap, q)
    elseif row.grid then
      y = PlaceGrid(p, row, x0, avail, y, gap, q)
    else
      y = PlaceRow(p, row, x0, avail, y, gap, q, model)
    end
  end
  if zone == "header" and side > 0 then y = math.max(y, headerTop + iconTall + gap) end
  local H = y - gap + (footTop and math.floor(pad * 0.6 + 0.5) or pad)
  if #rows == 0 then H = pad * 2 end
  local PW = W + 2 * pad
  p:SetSize(PW, math.floor(H + 0.5))
  for _, h in ipairs(p.hits) do if h.b and rawget(h.b, "_hit") then h.b = h.b._hit end end
  p.contentW, p.pad = W, pad

  if badgeB then
    DrawBadge(p, badgeB, badgeLn, q, c, (ic.pos == "right") and (pad + W - isz) or pad, headerTop + isz + badgeGap, isz, badgeH)
  end

  -- Icone
  local I = p.icon
  if iconOn then
    local bs = ic.border or 1
    -- Position et taille calees sur la grille des pixels, comme l'encart dessous (bords alignes)
    local u = PixelUnit(p)
    local function Sn(v) return math.floor(v / u + 0.5) * u end
    I:SetSize(Sn(isz), Sn(isz))
    I:ClearAllPoints()
    if ic.pos == "right" then
      I:SetPoint("TOPLEFT", p, "TOPLEFT", Sn(pad + W - isz), -Sn(headerTop))
    elseif ic.pos == "top" then
      I:SetPoint("TOP", p, "TOP", 0, -pad)
    elseif ic.pos == "outside" then
      I:SetPoint("TOPRIGHT", p, "TOPLEFT", -6, 0)
    else
      I:SetPoint("TOPLEFT", p, "TOPLEFT", Sn(pad), -Sn(headerTop))
    end
    I.tex:ClearAllPoints()
    I.tex:SetPoint("TOPLEFT", bs, -bs)
    I.tex:SetPoint("BOTTOMRIGHT", -bs, bs)
    if I.bs ~= bs then
      if ns.SetPixelBackdrop then ns.SetPixelBackdrop(I, math.max(bs, 1), WHITE)
      else I:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = math.max(bs, 1) }) end
      I.bs = bs
    end
    I:SetBackdropColor(0, 0, 0, 0.8)
    local qc = q or { 0, 0, 0 }
    I:SetBackdropBorderColor(qc[1], qc[2], qc[3], bs > 0 and 1 or 0)
    if model.portrait then
      I.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      if not pcall(SetPortraitTexture, I.tex, model.portrait) then I.tex:SetTexture(nil) end
      p._portTex = I.tex
    else
      I.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
      I.tex:SetTexture(model.icon)
    end
    I:Show()
    p.hits[#p.hits + 1] = { icon = true, x = 0, y = 0, w = 0, h = 0 }
  else
    I:Hide()
  end

  -- Lueur en haut (qualite, ecole, classe / reaction)
  local ga = fr.glow or 0
  local glowFull = false
  if q and ga > 0 then
    -- Type du gabarit, sinon celui de la page (lueur des infobulles Blizzard)
    local style = fr.glowStyle
    if not style or style == "auto" then style = c.glowStyle end
    local T0 = TTm()
    local softFile = T0 and T0.GlowFile and T0.GlowFile(style)
    local G = p.glow
    local cap = p.glowCap
    if not cap then
      cap = p:CreateTexture(nil, "BACKGROUND", nil, -5)
      p.glowCap = cap
    end
    G:ClearAllPoints()
    cap:ClearAllPoints()
    local inset = softFile and 2 or 1
    local total = fr.glowFull and (H - 2 * inset) or math.min(fr.glowHeight or 46, H - 2 * inset)
    total = math.max(2, total)
    glowFull = fr.glowFull and true or false
    if softFile then
      -- Textures de barre : leur haut s'estompe sur ~20 %. Ce fondu est pose dans une bande de hauteur fixe
      -- (depart doux au bord, quelle que soit la hauteur de la lueur), le reste de la texture etire dessous.
      local cut = softFile:find("Grunge") and 0.2 or 0.25
      local capH = math.min(14, math.floor(total * 0.3))
      cap:SetTexture(softFile)
      cap:SetTexCoord(0, 1, 0, cut)
      cap:SetPoint("TOPLEFT", p, "TOPLEFT", inset, -inset)
      cap:SetPoint("TOPRIGHT", p, "TOPRIGHT", -inset, -inset)
      cap:SetHeight(math.max(1, capH))
      cap:SetVertexColor(q[1] or 1, q[2] or 1, q[3] or 1, ga)
      cap:Show()
      G:SetTexture(softFile)
      G:SetTexCoord(0, 1, cut, 0.8)
      G:SetPoint("TOPLEFT", cap, "BOTTOMLEFT", 0, 0)
      G:SetPoint("TOPRIGHT", cap, "BOTTOMRIGHT", 0, 0)
      G:SetHeight(math.max(1, total - capH))
    else
      cap:Hide()
      G:SetTexCoord(0, 1, 0, 1)
      G:SetTexture(WHITE)
      G:SetPoint("TOPLEFT", p, "TOPLEFT", inset, -inset)
      G:SetPoint("TOPRIGHT", p, "TOPRIGHT", -inset, -inset)
      G:SetHeight(total)
    end
    Grad(G, "VERTICAL", q, 0, ga)
    G:Show()
  else
    p.glow:Hide()
    if p.glowCap then p.glowCap:Hide() end
  end

  p.foot:Hide()   -- bande du pied retiree (reglage supprime)

  -- Etiquette hors du cadre : au-dessus, alignee comme le champ (gauche / centre / droite), decalee de cmpX / cmpY
  if outTag then
    local b = outTag.b
    local f, w, th = TP.CmpTag(p, b, outTag.ln, q, c)
    local al = b.align or "LEFT"
    local pts = { LEFT = { "BOTTOMLEFT", "TOPLEFT" }, CENTER = { "BOTTOM", "TOP" }, RIGHT = { "BOTTOMRIGHT", "TOPRIGHT" } }
    local pt = pts[al] or pts.LEFT
    local ox, oy = b.cmpX or 0, (b.cmpY or 0) + 2
    f:SetPoint(pt[1], p, pt[2], ox, oy)
    local PWt = p:GetWidth()
    local hx = (al == "CENTER" and ((PWt - w) / 2 + ox)) or (al == "RIGHT" and (PWt - w + ox)) or ox
    p.hits[#p.hits + 1] = { b = b, x = hx, y = -(oy + th), w = w, h = th }
  end
  -- Etiquette au-dessus du cadre : panneau tenu a 50 px du haut de l'ecran au moins (sinon coupee)
  local room = 0
  if outTag and p.cmpTag then room = math.max(50, math.ceil((p.cmpTag:GetHeight() or 0) + (outTag.b.cmpY or 0) + 2)) end
  -- Model 3D (dialogue DialogueUI) : infobulle a droite de celle survolee seulement
  if not (model.kind == "item" and p._m3main and TP.Model3D(p, model.id, q)) then TP.M3DHide(p) end
  p._m3r = (p.m3box and p.m3box:IsShown()) and (TP.M3D_W + 4) or 0   -- tenue a l'ecran avec le panneau
  p.topRoom = room
  p._room = nil
  p:SetClampRectInsets(0, p._m3r, room, 0)

  for i = p.nfs + 1, #p.fs do p.fs[i]:Hide() end
  for i = p.ntx + 1, #p.tx do p.tx[i]:Hide() end
  for i = (p.nsfs or 0) + 1, #(p.sfs or {}) do p.sfs[i]:Hide() end
  -- Filet : texte de remplacement d'une valeur secrete passe par un autre chemin (colonnes, encart...) : efface
  if TP.secretSeen then
    for i = 1, p.nfs do
      local t = p.fs[i]:GetText()
      if type(t) == "string" and not Sec(t) and t:find("MMMMMMMM", 1, true) then p.fs[i]:SetText("") end
    end
  end

  -- Essais limites (texte qui ne se mesure jamais : pas de rendu a chaque image sans fin)
  if p.fontPending then p.fontTries = (p.fontTries or 0) + 1 else p.fontTries = 0 end
  local T = TTm()
  if T then
    if T.SetContentColor then
      if q then T.SetContentColor(p, q[1], q[2], q[3]) else T.SetContentColor(p, nil) end
    end
    if T.Skin then T.Skin(p) end
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Panneaux des vraies infobulles
-------------------------------------------------------------------------------------------------------------------
local panels = setmetatable({}, { __mode = "k" })   -- infobulle de Blizzard -> panneau
local owned = {}                                     -- infobulle -> etat (panneau actif)
local lastData = setmetatable({}, { __mode = "k" })  -- infobulle -> dernieres donnees (touche relachee)
local MANAGED
local function Managed(tt)
  if not MANAGED then
    MANAGED = {}
    for _, n in ipairs({ "GameTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
      local f = _G[n]
      if f then MANAGED[f] = true end
    end
  end
  return MANAGED[tt] == true
end

local function NumLines(tt)
  local n = tt:NumLines()
  if Sec(n) then
    -- Nombre secret (unite d'un cadre de groupe en instance) : lignes affichees comptees, comme NativeLines ; sinon
    -- -1 a chaque image et les lignes arrivees apres le 1er rendu (niveau, guilde...) jamais relues
    local name = tt:GetName()
    if not name then return -1 end
    n = 0
    for i = 1, 60 do
      local f = _G[name .. "TextLeft" .. i]
      if not f then break end
      local okS, sh = pcall(f.IsShown, f)
      if not okS or Sec(sh) or not sh then break end
      n = i
    end
    return n
  end
  return n or 0
end

-- Type pris en charge par le panneau (nil : infobulle laissee a Blizzard)
function TP.Wants(tt, data)
  if not (Managed(tt) and type(data) == "table") then return nil end
  local kind = KindOf(data.type, data)
  if not kind or not TP.Enabled(kind) then return nil end
  if tt ~= GameTooltip and kind ~= "item" then return nil end
  -- Boutons d'aura du moteur (Midnight, ex. barres d'auras d'EllesmereUI) : ils pilotent eux-memes l'infobulle
  -- partagee (ancrage, masquage en combat) ; le panneau ne s'y affiche pas correctement -> infobulle habillee
  if kind == "spell" then
    local ok, owner = pcall(tt.GetOwner, tt)
    if ok and owner and not Sec(owner) and type(owner) == "table"
       and (owner.SetTooltipAnchorPoint or owner.SetHideTooltipInCombat) then
      return nil
    end
  end
  return kind
end

function TP.Owns(tt) return owned[tt] ~= nil end

-- La vraie infobulle reste affichee mais transparente
local faded = setmetatable({}, { __mode = "k" })
local settingAlpha = false
-- Delai de grace (unite du monde quittee) : comme l'infobulle de Blizzard, qui reste presque opaque au debut de son
-- fondu et revient si l'unite est survolee de nouveau. Panneau garde plein ; l'infobulle de Blizzard est garee
-- (son fondu, pose par le moteur a chaque image, se superposait au panneau). Nouveau survol = SetOwner du jeu :
-- delai annule (OnSetOwner de Tooltips.lua), nouveau rendu. Delai ecoule : infobulle fermee.
function TP.GraceDelay()
  local d = Cfg().unitHideDelay
  return type(d) == "number" and d or 1
end
function TP.GraceStart(tt, st)
  if st.lostAt then return end
  st.lostAt = GetTime()
  local T = TTm()
  if T and T.Park then
    T.graceHold = true
    pcall(T.Park, tt)
  end
  if TP.Dbg then TP.Dbg(tt, "survol perdu : delai de grace") end
end
function TP.GraceEnd(tt)
  local T = TTm()
  if T and T.graceHold then
    T.graceHold = nil
    -- garee aussi par une regle de visibilite : laissee garee
    local sup = T.Suppressed and T.Suppressed()
    if not sup and T.Unpark then pcall(T.Unpark, tt) end
  end
end

-- Barre de vie de Blizzard : ancree sous l'infobulle, hors du panneau -> visible a chaque image ou le jeu rend
-- l'opacite a l'infobulle (fondu des unites du monde). Transparente avec elle ; rendue a 1 (ou 0 si l'option
-- "barre de vie" du module est coupee) a la liberation.
function TP.NativeBar(tt, transparent)
  local bar = tt == GameTooltip and GameTooltipStatusBar
  if not bar then return end
  local want = 0
  if not transparent then
    local c = Cfg()
    want = (c.enabled == true and c.showHealthBar == false) and 0 or 1
  end
  local a = bar:GetAlpha()
  if Sec(a) or a ~= want then bar:SetAlpha(want) end
end

local function NativeAlpha(tt, transparent)
  if transparent then
    faded[tt] = true
    local a = tt:GetAlpha()
    if Sec(a) or a ~= 0 then
      settingAlpha = true
      tt:SetAlpha(0)
      settingAlpha = false
    end
    TP.NativeBar(tt, true)
  elseif faded[tt] then
    faded[tt] = nil
    settingAlpha = true
    tt:SetAlpha(1)
    settingAlpha = false
    TP.NativeBar(tt, false)
  end
end

local function OrigHeld()
  local k = Cfg().designOrigKey or "alt"
  if k == "alt" then return IsAltKeyDown() end
  if k == "ctrl" then return IsControlKeyDown() end
  if k == "shift" then return IsShiftKeyDown() end
  return false
end

local MainFirst
local driver = CreateFrame("Frame")   -- pilote par image (plus bas)
driver:Hide()
local pending = setmetatable({}, { __mode = "k" })   -- infobulle -> donnees a dessiner a la prochaine image
local resetting = setmetatable({}, { __mode = "k" }) -- SetOwner recu : rendue a Blizzard si rien ne suit d'ici la prochaine image

local function Release(tt)
  if tt == GameTooltip and TP.GraceEnd then TP.GraceEnd(tt) end
  pending[tt] = nil
  resetting[tt] = nil
  local was = owned[tt]
  owned[tt] = nil
  if was and panels[tt] then TP.HidePanel(panels[tt]) end
  if was and tt ~= GameTooltip and TP.MainRoom then TP.MainRoom() end
  if was and TP.Dbg then TP.Dbg(tt, "rendue a Blizzard") end
  NativeAlpha(tt, false)
  if was and tt == GameTooltip then
    for s in pairs(owned) do Release(s) end
    for s in pairs(pending) do Release(s) end
  end
end
TP.Release = Release

-- Nouvelle infobulle (SetOwner) : on oublie aussi ses dernieres donnees
-- Les sacs (et d'autres addons) refont SetOwner + SetBagItem plusieurs fois par seconde sur la meme infobulle :
-- la rendre a Blizzard tout de suite la faisait alterner avec le panneau. Liberation reportee a la prochaine
-- image, annulee si l'infobulle est remplie entre-temps (TP.Queue).
function TP.Reset(tt)
  lastData[tt] = nil
  if owned[tt] then owned[tt].lostAt = nil end   -- unite survolee de nouveau : fin du delai de grace
  if owned[tt] or pending[tt] then
    resetting[tt] = true
    -- SetOwner (moteur) peut remettre l'opacite : l'infobulle Blizzard apparaissait une image
    NativeAlpha(tt, true)
    driver:Show()
  else
    Release(tt)
  end
end

function TP.ReleaseAll()
  for tt in pairs(owned) do Release(tt) end
end

-- Visibilite : panneau montre si l'infobulle est affichee pour le jeu et non masquee par la regle de visibilite
function TP.Sync()
  local T = TTm()
  local sup = (T and T.Suppressed and T.Suppressed()) and true or false
  for tt, st in pairs(owned) do
    if tt ~= GameTooltip and not owned[GameTooltip] and not pending[GameTooltip] then
      Release(tt)
    else
      local p = panels[tt]
      if TP.dbgPos then
        local okA, a = pcall(tt.GetAlpha, tt)
        if okA and not Sec(a) and a ~= 0 then TP.Dbg(tt, string.format("opacite Blizzard remise a %.2f", a)) end
      end
      NativeAlpha(tt, true)
      local show = not sup and not st.gone and tt:IsShown() and true or false
      -- Infobulle cachee un instant (le jeu la cache puis la remontre en la rafraichissant) : rien ici, le pilote la
      -- rend a Blizzard a l'image suivante si elle reste cachee (sinon : panneau masque / remontre = clignotement)
      if not show and not sup and not st.gone then show = nil end
      if p and show ~= nil and (p:IsShown() and not p._out) ~= show then
        -- Unite du monde deja estompee (survol perdu) : retiree sans nouveau fondu
        if show then TP.ShowPanel(p) elseif st.gone then p:Hide() else TP.HidePanel(p) end
        if TP.Dbg then TP.Dbg(tt, "panneau " .. (show and "affiche" or "masque") .. (sup and " (regle de visibilite)" or "")
          .. (st.gone and " (survol perdu)" or "")) end
      end
    end
  end
end

local CURSOR = { ANCHOR_CURSOR = "BOTTOM", ANCHOR_CURSOR_LEFT = "BOTTOMRIGHT", ANCHOR_CURSOR_RIGHT = "BOTTOMLEFT" }
local OWNER = { ANCHOR_RIGHT = { "BOTTOMLEFT", "TOPRIGHT" }, ANCHOR_LEFT = { "BOTTOMRIGHT", "TOPLEFT" },
  ANCHOR_TOP = { "BOTTOM", "TOP" }, ANCHOR_BOTTOM = { "TOP", "BOTTOM" }, ANCHOR_TOPLEFT = { "BOTTOMLEFT", "TOPLEFT" },
  ANCHOR_TOPRIGHT = { "BOTTOMRIGHT", "TOPRIGHT" }, ANCHOR_BOTTOMLEFT = { "TOPRIGHT", "BOTTOMLEFT" },
  ANCHOR_BOTTOMRIGHT = { "TOPLEFT", "BOTTOMRIGHT" } }

local function Resolved(p)
  local ok, l = pcall(p.GetLeft, p)
  return ok and l ~= nil and not Sec(l)
end

local function FollowCursor(p)
  local x, y = GetCursorPosition()
  local s = p:GetEffectiveScale()
  local c = Cfg()
  local ox, oy = 0, 0
  if c.anchor == "cursor" then ox, oy = c.cursorX or 0, c.cursorY or 0 end
  -- Glissement d'animation en cours (TP.AnimShift) garde : le curseur est suivi a chaque image
  local tx, ty = p._atx or 0, p._aty or 0
  p:ClearAllPoints()
  p:SetPoint(p.follow, UIParent, "BOTTOMLEFT", x / s + ox + tx, y / s + oy + ty)
  p._adx, p._ady = tx, ty
end

-- Position : comme l'infobulle de Blizzard (proprietaire + type d'ancrage, ou ses points), curseur suivi a la main,
-- comparaisons collees au panneau principal du meme cote que celles de Blizzard
-- Marge haute de la principale = la plus grande des panneaux affiches (etiquette "equipe" des comparaisons,
-- accrochees au haut de la principale : c'est elle qui doit descendre)
function TP.MainRoom()
  local main = panels[GameTooltip]
  if not main then return end
  local room = main.topRoom or 0
  for _, s in ipairs({ ShoppingTooltip1, ShoppingTooltip2 }) do
    local sp = s and owned[s] and panels[s]
    if sp and (sp.topRoom or 0) > room then room = sp.topRoom end
  end
  if main._room ~= room then main._room = room; main:SetClampRectInsets(0, main._m3r or 0, room, 0) end
end

-- Animations d'apparition / disparition des panneaux (nos cadres seulement : aucune valeur du jeu lue, rien de
-- protege ; les infobulles de Blizzard ne sont jamais animees). Animation a la main (opacite par SetAlpha, glissement
-- par decalage des points d'ancrage) : un AnimationGroup laissait les icones du texte (|T / |A : qualite
-- d'artisanat, pieces) fixes et opaques pendant le fondu. Reglages : page Infobulles (animIn / animInTime /
-- animOffset / animDir / animOut / animOutTime).
do
local ANIM_DIR = { up = { 0, -1 }, down = { 0, 1 }, left = { 1, 0 }, right = { -1, 0 } }
local animating = {}
local animFrame = CreateFrame("Frame")
animFrame:Hide()
-- Decalage (dx, dy) applique aux points du panneau ; Place / FollowCursor reposent des points neufs (p._adx = 0)
local function AnimShift(p, dx, dy)
  p._atx, p._aty = dx, dy
  local ox, oy = p._adx or 0, p._ady or 0
  if ox == dx and oy == dy then return end
  local n = p:GetNumPoints()
  local pts = {}
  for i = 1, n do pts[i] = { p:GetPoint(i) } end
  p:ClearAllPoints()
  for _, q in ipairs(pts) do p:SetPoint(q[1], q[2], q[3], (q[4] or 0) - ox + dx, (q[5] or 0) - oy + dy) end
  p._adx, p._ady = dx, dy
end
TP.AnimShift = AnimShift
local function AnimStop(p, hide)
  animating[p] = nil
  pcall(AnimShift, p, 0, 0)
  p._out = nil
  p:SetAlpha(1)
  if hide then p:Hide(); p._hiddenAt = GetTime() end
end
animFrame:SetScript("OnUpdate", function(self)
  local now = GetTime()
  for p, a in pairs(animating) do
    local t = math.min(1, (now - a.t0) / a.dur)
    local e
    if a.out then
      e = t * t                          -- sortie : accelere
      p:SetAlpha(1 - e)
      pcall(AnimShift, p, a.dx * e, a.dy * e)
      -- Panneau rendu (infobulle liberee) mais qui suivait le curseur : il le suit jusqu'a la fin de sa sortie
      if p.follow then pcall(FollowCursor, p) end
    else
      e = 1 - (1 - t) ^ 3                -- entree : ralentit en arrivant
      p:SetAlpha(e)
      pcall(AnimShift, p, a.dx * (1 - e), a.dy * (1 - e))
    end
    if t >= 1 then AnimStop(p, a.out) end
  end
  if not next(animating) then self:Hide() end
end)
local function AnimStart(p, out, dur)
  local c = Cfg()
  local d = ANIM_DIR[c.animDir or "up"] or ANIM_DIR.up
  local off = c.animOffset or 8
  animating[p] = { t0 = GetTime(), dur = dur, out = out, dx = d[1] * off, dy = d[2] * off }
  p._out = out or nil
  if not out then
    p:SetAlpha(0)
    pcall(AnimShift, p, d[1] * off, d[2] * off)
  end
  animFrame:Show()
end
function TP.SetupAnim(p)
  p.anim = true
  p:HookScript("OnShow", function(self) TP.AnimIn(self) end)
end
function TP.AnimIn(p)
  if not p.anim or p._out then return end
  -- Reaffiche juste apres sa disparition (survol rapide d'une unite a l'autre, aller-retour) : sans fondu d'entree,
  -- sinon il clignote a chaque passage
  if p._hiddenAt and GetTime() - p._hiddenAt < 0.5 then return end
  local c = Cfg()
  local dur = c.animInTime or 0.2
  if c.animIn == false or dur <= 0 then return end
  AnimStart(p, false, dur)
end
function TP.ShowPanel(p)
  if p._out then
    -- Sortie interrompue (unite survolee de nouveau) : reprise a pleine opacite, pas de nouveau fondu d'entree
    AnimStop(p)
    return
  end
  p:Show()
end
function TP.HidePanel(p)
  if not p:IsShown() or p._out then return end
  local c = Cfg()
  local dur = c.animOutTime or 0.1
  if not p.anim or c.animOut == false or dur <= 0 then
    if animating[p] then AnimStop(p) end
    p:Hide()
    p._hiddenAt = GetTime()
    return
  end
  AnimStart(p, true, dur)
end
end

-- Infobulle sortie de UIParent (DialogueUI la place dans un cadre a lui pendant ses dialogues, UIParent etant alors
-- transparent) : le panneau la suit, sinon il disparait avec UIParent. Rendu a UIParent ensuite.
function TP.FollowParent(p, tt)
  local okP, par = pcall(tt.GetParent, tt)
  if not okP or Sec(par) then return end
  local want = UIParent
  if par and par ~= UIParent then
    local f, under = par, false
    for _ = 1, 12 do
      if not f then break end
      if f == UIParent then under = true; break end
      local okF, nxt = pcall(f.GetParent, f)
      f = okF and not Sec(nxt) and nxt or nil
    end
    if not under then want = par end
  end
  if p._par ~= want then
    p._par = want
    p:SetParent(want)
    p:SetFrameStrata(p._strata or "TOOLTIP")
  end
end

local Place
function Place(p, tt)
  pcall(TP.FollowParent, p, tt)
  p.follow = nil
  p:ClearAllPoints()
  p._adx, p._ady = 0, 0
  if tt ~= GameTooltip and owned[GameTooltip] and panels[GameTooltip] then
    local main = panels[GameTooltip]
    local mst = owned[GameTooltip]
    -- Cote et ordre repris de l'ancrage que Blizzard donne a ses comparaisons (GetPoint : connu des le
    -- remplissage) : "TOPRIGHT" sur le "TOPLEFT" du voisin = a gauche. 3 objets (anneaux, bijoux) : la comparaison
    -- accrochee a GameTooltip est contre la principale, l'autre est accrochee a elle (Blizzard : la 2e contre la
    -- principale, la 1re au-dela). Les deux sont figes tant que la principale n'est pas redessinee : Blizzard les
    -- recalcule a chaque rafraichissement (~5 fois/s) et decale sa principale quand la place manque -> alternance.
    local other = (tt == ShoppingTooltip1) and ShoppingTooltip2 or ShoppingTooltip1
    local okP, pt, rel, rp = pcall(tt.GetPoint, tt, 1)
    local readable = okP and type(pt) == "string" and type(rp) == "string" and not Sec(pt) and not Sec(rel) and not Sec(rp)
    if mst.cmpLeft == nil then
      local left
      if readable then
        if pt:find("RIGHT") and rp:find("LEFT") then left = true
        elseif pt:find("LEFT") and rp:find("RIGHT") then left = false end
      end
      if left == nil then
        local okA, sl = pcall(tt.GetLeft, tt)
        local okB, ml = pcall(GameTooltip.GetLeft, GameTooltip)
        left = okA and okB and type(sl) == "number" and type(ml) == "number" and not Sec(sl) and not Sec(ml) and sl < ml
      end
      mst.cmpLeft = left and true or false
      if TP.Dbg then TP.Dbg(tt, "comparaisons : " .. (left and "a gauche" or "a droite")) end
    end
    if not mst.cmpInner then
      if readable and rel == GameTooltip then mst.cmpInner = tt
      elseif readable and rel == other then mst.cmpInner = other
      elseif not readable then mst.cmpInner = tt end
      if mst.cmpInner and TP.Dbg then TP.Dbg(mst.cmpInner, "comparaison contre la principale") end
    end
    local prev = main
    if mst.cmpInner == other and owned[other] and panels[other] then prev = panels[other]
    elseif not mst.cmpLeft and main.m3box and main.m3box:IsShown() then prev = main.m3box end   -- apres le model 3D
    if mst.cmpLeft then p:SetPoint("TOPRIGHT", prev, "TOPLEFT", -4, 0) else p:SetPoint("TOPLEFT", prev, "TOPRIGHT", 4, 0) end
    TP.MainRoom()
    -- L'autre comparaison suit (accrochee a celle-ci, ou ordre connu seulement maintenant)
    if owned[other] and panels[other] and not TP._placingCmp then
      TP._placingCmp = true
      Place(panels[other], other)
      TP._placingCmp = nil
    end
    return
  end
  local okT, at = pcall(tt.GetAnchorType, tt)
  if not okT or Sec(at) then at = nil end
  if at and CURSOR[at] then
    p.follow = CURSOR[at]
    FollowCursor(p)
    return
  end
  local okO, owner = pcall(tt.GetOwner, tt)
  if not okO or Sec(owner) then owner = nil end
  local o = at and OWNER[at]
  if o and owner and pcall(p.SetPoint, p, o[1], owner, o[2], 0, 0) then return end
  p:ClearAllPoints()
  local okN, np = pcall(tt.GetNumPoints, tt)
  local done = false
  if okN and type(np) == "number" and not Sec(np) and np > 0 then
    local ok, pt, rel, rp, x, y = pcall(tt.GetPoint, tt, 1)
    if ok and type(pt) == "string" and rel ~= tt and not Sec(pt) and not Sec(rel) and not Sec(x) and not Sec(y) then
      done = pcall(p.SetPoint, p, pt, rel or UIParent, rp or pt, x or 0, y or 0)
    end
  end
  if not done then
    p:ClearAllPoints()
    p.follow = "BOTTOMLEFT"
    FollowCursor(p)
  end
end

-- Infobulle replacee sans SetPoint (SetOwner au curseur apres l'ancrage par defaut, Modules/Tooltips.lua) : le
-- hook de SetPoint ne le voit pas, le panneau restait une image a la place de Blizzard (bas droite, clignotement)
function TP.Replace(tt)
  local p = panels[tt]
  if owned[tt] and p then Place(p, tt) end
end


local hooked = setmetatable({}, { __mode = "k" })
local function HookNative(tt)
  if hooked[tt] then return end
  hooked[tt] = true
  -- Infobulle replacee apres coup (SetPoint apres le remplissage) : le panneau suit
  hooksecurefunc(tt, "SetPoint", function(self)
    local p = panels[self]
    if owned[self] and p then Place(p, self) end
  end)
  hooksecurefunc(tt, "Show", function(self)
    if owned[self] then TP.Sync() end
  end)
  -- Opacite remise a 1 par le moteur (SetOwner, affichage sans :Show() en Lua : aucun hook de SetAlpha ne le voit),
  -- notamment sur les comparaisons a chaque rafraichissement -> infobulles Blizzard visibles une image
  local function Refade(self)
    if owned[self] or pending[self] then NativeAlpha(self, true) end
  end
  tt:HookScript("OnShow", Refade)
  hooksecurefunc(tt, "SetOwner", Refade)
  -- Le gestionnaire de comparaisons affiche par SetShown (pas Show)
  hooksecurefunc(tt, "SetShown", Refade)
  -- Comparaisons : opacite et position reprises une fois que Blizzard a fini les siennes (contenu pose, ancrage fait)
  local M = _G.TooltipComparisonManager
  if M and not TP._cmpHooked then
    TP._cmpHooked = true
    local function After()
      for _, s in ipairs({ GameTooltip, ShoppingTooltip1, ShoppingTooltip2 }) do
        if s and (owned[s] or pending[s]) then NativeAlpha(s, true) end
      end
      local s1 = ShoppingTooltip1
      if s1 and owned[s1] and panels[s1] then Place(panels[s1], s1) end
    end
    if M.SetItemTooltip then hooksecurefunc(M, "SetItemTooltip", After) end
    if M.AnchorShoppingTooltips then hooksecurefunc(M, "AnchorShoppingTooltips", After) end
  end
  -- Filet : verifie a chaque image, avant le dessin, par l'infobulle elle-meme
  tt:HookScript("OnUpdate", function(self)
    if faded[self] and (owned[self] or pending[self]) then
      TP.NativeBar(self, true)
      local a = self:GetAlpha()
      -- Fondu du moteur (unite du monde quittee, ancrage fixe) : opacite entre 0 et 1 reposee a chaque image, plus
      -- forte que la notre -> superposition. Survol perdu (meme quand UnitExists("mouseover") est secret) :
      -- infobulle fermee, le panneau part avec son animation de sortie
      local st = owned[self]
      if st and st.kind == "unit" and self == GameTooltip and not Sec(a) and a > 0 and a < 0.995 then
        TP.GraceStart(self, st)
        return
      end
      if Sec(a) or a ~= 0 then
        if TP.dbgPos and TP.Dbg then TP.Dbg(self, "opacite remise par le jeu (rattrapee)") end
        NativeAlpha(self, true)
      end
    end
  end)
  -- Alpha remis par le jeu : de nouveau transparente
  hooksecurefunc(tt, "SetAlpha", function(self)
    if not settingAlpha and faded[self] and (owned[self] or pending[self]) then NativeAlpha(self, true) end
  end)
end

-- Debug (/aishtip)
local debugOn = false
local function Dbg(tt, msg)
  if not debugOn then return end
  local n = tt and tt.GetName and tt:GetName() or "?"
  print("|cffffcc00[AishTip]|r " .. tostring(n) .. " : " .. msg)
end
TP.Dbg = Dbg

-- Appele par le post-traitement des donnees (Modules/Tooltips.lua). Vrai si le panneau remplace l'infobulle.
-- Empreinte du contenu : rien de change -> pas de nouveau rendu (pas de clignotement, moins de travail)
local function Signature(model, kind)
  local t = { kind, model.icon or model.portrait or "" }
  local q = model.accent
  if q then t[#t + 1] = string.format("%.2f%.2f%.2f", q[1] or 0, q[2] or 0, q[3] or 0) end
  for _, ln in ipairs(model.lines) do
    t[#t + 1] = (ln.el or "") .. "" .. (ln.l or "") .. "" .. (ln.r or "") .. (ln.bar and "" or "")
  end
  return table.concat(t, "")
end

-- Enregistreur (/attdump) : lignes brutes du jeu (type, couleur, texte) et classement, dans AishaddonDB._tipDump,
-- pour verifier la reconnaissance de chaque champ hors du jeu. Une entree par infobulle distincte, 600 au plus.
local function DumpTip(kind, tt, data, model)
  local db = AishaddonDB
  if type(db) ~= "table" then return end
  local lines = NativeLines(tt, data)
  if not lines then return end
  local raw = {}
  for _, x in ipairs(lines) do
    if x.blank then raw[#raw + 1] = "" else
      local tn = x.ty == true and "data" or tostring(x.ty)
      for k, v in pairs(LT) do if v == x.ty then tn = k end end
      local c = x.lc and string.format("%02x%02x%02x", math.floor((x.lc[1] or 0) * 255 + 0.5),
        math.floor((x.lc[2] or 0) * 255 + 0.5), math.floor((x.lc[3] or 0) * 255 + 0.5)) or "------"
      raw[#raw + 1] = tn .. " | " .. c .. " | " .. tostring(x.l) .. (x.r and (" || " .. tostring(x.r)) or "")
    end
  end
  local els = {}
  for _, ln in ipairs(model.lines) do
    els[#els + 1] = tostring(ln.el) .. " = " .. (ln.bar and "<barre>" or tostring(ln.l or "")) .. (ln.r and (" || " .. tostring(ln.r)) or "")
  end
  db._tipDump = db._tipDump or {}
  local D = db._tipDump
  local key = kind .. ":" .. tostring(model.id or (lines[1] and lines[1].pl) or "?")
  if not D[key] then
    local n = 0
    for _ in pairs(D) do n = n + 1 end
    if n >= 600 then return end
  end
  local e = { kind = kind, id = model.id, client = ns.IsForever and "forever" or "retail", raw = raw, els = els }
  if type(data) == "table" and not Sec(data.type) then e.dataType = data.type end
  if kind == "item" and model.id then
    local gii = (C_Item and C_Item.GetItemInfoInstant) or GetItemInfoInstant
    if gii then
      local okI, _, _, _, _, _, cl, sc = pcall(gii, model.id)
      if okI then e.class, e.subclass = cl, sc end
    end
  end
  if not D[key] then print("|cffffcc00[AishTip]|r enregistre : " .. key) end
  D[key] = e
end

SLASH_AISHTIPDUMP1 = "/attdump"
SlashCmdList.AISHTIPDUMP = function(msg)
  msg = (msg or ""):lower()
  if msg == "clear" then
    if AishaddonDB then AishaddonDB._tipDump = nil end
    print("|cffffcc00[AishTip]|r enregistrements effaces")
    return
  end
  TP.dumpOn = not TP.dumpOn
  local n = 0
  for _ in pairs(AishaddonDB and AishaddonDB._tipDump or {}) do n = n + 1 end
  print("|cffffcc00[AishTip]|r enregistreur " .. (TP.dumpOn and "ON" or "OFF") .. " (" .. n .. " infobulles)")
end

function TP.Handle(tt, data, force)
  pending[tt] = nil
  resetting[tt] = nil
  local kind = TP.Wants(tt, data)
  if not kind then
    if debugOn and type(data) == "table" then
      -- Raison en clair : type de donnees (nom de Enum.TooltipDataType), type desactive, autre infobulle, aura du moteur
      local t = data.type
      local tn = Sec(t) and "secret" or tostring(t)
      for k, v in pairs(Enum and Enum.TooltipDataType or {}) do if not Sec(t) and v == t then tn = k end end
      local k2 = KindOf(t, data)
      local why
      if not Managed(tt) then why = "infobulle non geree"
      elseif not k2 then why = "type non pris en charge"
      elseif not TP.Enabled(k2) then why = "type desactive dans les options"
      elseif tt ~= GameTooltip then why = "seuls les objets sont geres hors de GameTooltip"
      else why = "bouton d'aura du moteur (il pilote l'infobulle lui-meme)" end
      local okO, owner = pcall(tt.GetOwner, tt)
      local on = "?"
      if okO and owner and not Sec(owner) and type(owner) == "table" and owner.GetName then
        local okN, nm = pcall(owner.GetName, owner)
        if okN and nm and not Sec(nm) then on = nm end
      end
      Dbg(tt, "-> Blizzard : " .. why .. " (type=" .. tn .. ", id=" .. (Sec(data.id) and "secret" or tostring(data.id))
        .. ", proprietaire=" .. tostring(on) .. ")")
    end
    lastData[tt] = nil
    Release(tt)
    return false
  end
  lastData[tt] = data
  if OrigHeld() then
    Dbg(tt, "touche infobulle Blizzard enfoncee -> Blizzard")
    Release(tt)
    return false
  end
  local ok, model = pcall(READERS[kind], tt, data)
  if not ok then geterrorhandler()(model) end
  -- "Afficher les infos des addons" : champ "Lignes d'autres addons" retire hors de la touche choisie
  -- (relachee / enfoncee : nouveau rendu par MODIFIER_STATE_CHANGED)
  if ok and model and model.lines and not TP.ShowExtrasNow() then
    local keep = {}
    for _, ln in ipairs(model.lines) do if ln.el ~= "extras" then keep[#keep + 1] = ln end end
    model.lines = keep
  end
  -- Infobulle vide un instant (le jeu la vide puis la remplit en la rafraichissant : unites en instance) : panneau
  -- garde, nouvel essai a l'image suivante (10 au plus), au lieu de la rendre a Blizzard (clignotement)
  if ok and not model and tt:IsShown() then
    TP.retry = TP.retry or setmetatable({}, { __mode = "k" })
    local n = (TP.retry[tt] or 0) + 1
    if n <= 10 then
      TP.retry[tt] = n
      Dbg(tt, "infobulle vide, nouvel essai (" .. n .. ")")
      pending[tt] = data
      NativeAlpha(tt, true)
      driver:Show()
      return true
    end
  end
  if TP.retry then TP.retry[tt] = nil end
  if not ok or not model then
    Dbg(tt, ok and "lecture impossible (infobulle vide) -> Blizzard" or ("erreur de lecture : " .. tostring(model)))
    Release(tt)
    return false
  end
  if TP.dumpOn then pcall(DumpTip, kind, tt, data, model) end
  local p = panels[tt]
  if not p then p = NewPanel(); panels[tt] = p; TP.SetupAnim(p) end
  p._m3main = tt == GameTooltip
  local prev = owned[tt]
  local sig = Signature(model, kind)
  if not force and prev and prev.sig == sig and prev.kind == kind then
    prev.data, prev.n = data, NumLines(tt)
    -- Valeurs secretes (nom d'un autre ennemi, recharge) : posees a nouveau, sans nouveau rendu
    if TP.secretSeen then TP.SecretRefresh(p, model) end
    -- Rafraichissement (boutons d'action : ancre par defaut puis curseur) : la position peut avoir change
    Place(p, tt)
    TP.Sync()
    return true
  end
  local tplR = TP.Template(kind)
  -- Recette dont la disposition a ete personnalisee : la sienne
  if model.recipe and type(tplR.recipeBlocks) == "table" then tplR = TP.RecipeView(tplR) end
  local okR, err = pcall(TP.Render, p, model, tplR)
  if not okR then
    geterrorhandler()(err)
    Dbg(tt, "erreur de rendu : " .. tostring(err))
    Release(tt)
    return false
  end
  owned[tt] = { data = data, kind = kind, n = NumLines(tt), seen = prev and prev.seen, age = prev and prev.age or 0,
    world = kind == "unit" and model.unit == "mouseover", noUnit = kind == "unit" and not model.unit, sig = sig, fade = prev and prev.fade, gone = prev and prev.gone, id = model.id }
  -- Meme objet redessine (lignes d'addons ajoutees) : disposition des comparaisons conservee
  local same = prev and model.id ~= nil and prev.id == model.id
  owned[tt].cmpLeft, owned[tt].cmpInner = same and prev.cmpLeft or nil, same and prev.cmpInner or nil
  p:SetAlpha(1)
  HookNative(tt)
  Place(p, tt)
  driver:Show()
  TP.Sync()
  if debugOn then
    local okT, at = pcall(tt.GetAnchorType, tt)
    Dbg(tt, string.format("%s : %d lignes, %dx%d, ancre=%s", kind, #model.lines, p:GetWidth(), p:GetHeight(),
      okT and tostring(at) or "?"))
    local els = {}
    for _, ln in ipairs(model.lines) do els[#els + 1] = tostring(ln.el) end
    Dbg(tt, "champs : " .. table.concat(els, ", "))
    -- Detail : champ, couleur, texte (lignes non secretes)
    for i, ln in ipairs(model.lines) do
      local c = ln.lc
      local col = type(c) == "table" and string.format("%.2f/%.2f/%.2f", c[1] or 0, c[2] or 0, c[3] or 0) or "-"
      local t = (type(ln.l) == "string" and not Sec(ln.l)) and Plain(ln.l):sub(1, 60) or "?"
      local r = (type(ln.r) == "string" and not Sec(ln.r)) and (" | " .. Plain(ln.r):sub(1, 30)) or ""
      Dbg(tt, string.format("  %d %s [%s] %s%s", i, tostring(ln.el), col, t, r))
    end
  end
  return true
end

-- Post-traitement du jeu : dessin reporte a la prochaine image, quand les autres addons ont ajoute leurs lignes
-- (un rendu immediat, puis un second avec leurs lignes, faisait clignoter le pied a chaque rafraichissement)
function TP.Queue(tt, data)
  local kind = TP.Wants(tt, data)
  if not kind or OrigHeld() then return TP.Handle(tt, data) end
  lastData[tt] = data
  pending[tt] = data
  resetting[tt] = nil
  -- Transparente des maintenant, deja prise en charge ou non (rafraichissement : opacite remise par le moteur ->
  -- eclair de l'infobulle Blizzard jusqu'a la prochaine image)
  NativeAlpha(tt, true)
  HookNative(tt)
  driver:Show()
  return true
end

-- Reglage modifie : panneaux redessines (ou rendus a Blizzard si la fonction est coupee)
function TP.Refresh()
  for tt, st in pairs(owned) do TP.Handle(tt, st.data, true) end
end

-- Mascottes de combat (cage dans les sacs, hotel des ventes...) : BattlePetTooltip n'est pas une infobulle a lignes ;
-- ses donnees arrivent en arguments de BattlePetToolTip_Show. Panneau pose a sa place, la vraie transparente.
do
  local pp
  local function Restore(tip)
    if pp then TP.HidePanel(pp) end
    if tip and tip._aishFaded then tip._aishFaded = nil; tip:SetAlpha(1) end
  end
  local function Show(tip, ...)
    if not tip or not TP.Enabled("pet") or OrigHeld() then return Restore(tip) end
    local ok, model = pcall(TP.PetModel, ...)
    if not ok or not model then return Restore(tip) end
    if not pp then pp = NewPanel(); TP.SetupAnim(pp) end
    local okR, err = pcall(TP.Render, pp, model, TP.Template("pet"))
    if not okR then geterrorhandler()(err); return Restore(tip) end
    tip._aishFaded = true
    tip:SetAlpha(0)
    pp:ClearAllPoints()
    local okP, pt, rel, rp, x, y = pcall(tip.GetPoint, tip, 1)
    if not (okP and type(pt) == "string" and rel ~= tip and pcall(pp.SetPoint, pp, pt, rel or UIParent, rp or pt, x or 0, y or 0)) then
      pp:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
    end
    TP.ShowPanel(pp)
  end
  local function Hook()
    local tip = _G.BattlePetTooltip
    if TP._petHooked or not tip or type(_G.BattlePetToolTip_Show) ~= "function" then return end
    TP._petHooked = true
    hooksecurefunc("BattlePetToolTip_Show", function(...) Show(tip, ...) end)
    tip:HookScript("OnHide", function(self) Restore(self) end)
  end
  Hook()
  local ev = CreateFrame("Frame")
  ev:RegisterEvent("PLAYER_LOGIN")
  ev:SetScript("OnEvent", function(self) self:UnregisterAllEvents(); Hook() end)
end

-- Capacites de mascotte (codex, combat de mascottes) : cadres SharedPetBattleAbilityTooltipTemplate remplis par
-- SharedPetBattleAbilityTooltip_SetAbility (textes deja analyses lus sur le cadre). Panneau par cadre, pose sur
-- lui ; le cadre reste transparent (son OnUpdate de taille le rend opaque : remis a 0 apres coup).
do
  local panelsPA = {}
  local function Restore(tip)
    if panelsPA[tip] then TP.HidePanel(panelsPA[tip]) end
    if tip._aishFaded then tip._aishFaded = nil; tip:SetAlpha(1) end
  end
  local function Txt(fs)
    if not fs or not fs:IsShown() then return nil end
    local t = fs:GetText()
    if Sec(t) or type(t) ~= "string" or t == "" then return nil end
    return t
  end
  local function Show(tip, info, additional)
    if not tip or Sec(tip) then return end
    local okN, nm = pcall(tip.GetName, tip)
    if okN and nm == "FloatingPetBattleAbilityTooltip" then return end   -- lien de chat (bouton fermer)
    if not TP.Enabled("petAbility") or OrigHeld() then return Restore(tip) end
    local okI, id = pcall(info.GetAbilityID, info)
    if not okI or Sec(id) or type(id) ~= "number" then return Restore(tip) end
    local ok, model = pcall(TP.PetAbilityModel, id, {
      name = Txt(tip.Name), duration = Txt(tip.Duration), cooldown = Txt(tip.MaxCooldown),
      cdLeft = Txt(tip.CurrentCooldown), other = Txt(tip.AdditionalText), desc = Txt(tip.Description) })
    if not ok or not model then return Restore(tip) end
    local pp = panelsPA[tip]
    if not pp then pp = NewPanel(); TP.SetupAnim(pp); panelsPA[tip] = pp end
    local okR, err = pcall(TP.Render, pp, model, TP.Template("petAbility"))
    if not okR then geterrorhandler()(err); return Restore(tip) end
    tip._aishFaded = true
    tip:SetAlpha(0)
    pp:ClearAllPoints()
    pp:SetPoint("TOPLEFT", tip, "TOPLEFT", 0, 0)
    TP.ShowPanel(pp)
    if not tip._aishPAHooked then
      tip._aishPAHooked = true
      tip:HookScript("OnHide", Restore)
    end
  end
  if type(_G.SharedPetBattleAbilityTooltip_SetAbility) == "function" then
    hooksecurefunc("SharedPetBattleAbilityTooltip_SetAbility", Show)
  end
  if type(_G.SharedPetBattleAbilityTooltip_UpdateSize) == "function" then
    hooksecurefunc("SharedPetBattleAbilityTooltip_UpdateSize", function(tip)
      if tip._aishFaded then tip:SetAlpha(0) end
    end)
  end
end

-- Chaque image : visibilite, infobulle cachee par le jeu -> panneau retire (pas avant son premier Show : le
-- panneau est construit juste avant), lignes ajoutees apres coup -> redessine, curseur, vie, fondu des unites
-- du monde quand le survol est perdu
local hpNext = 0
-- Cles d'une table d'infobulles, GameTooltip en tete
function MainFirst(t)
  local out = {}
  local first = { GameTooltip, ShoppingTooltip1, ShoppingTooltip2 }
  local seen = {}
  for _, tt in ipairs(first) do
    if tt and t[tt] ~= nil then out[#out + 1] = tt; seen[tt] = true end
  end
  for tt in pairs(t) do if not seen[tt] then out[#out + 1] = tt end end
  return out
end

-- Copie des cles : Release / Handle peuvent ajouter des entrees (OnHide -> TP.Reset) pendant le parcours,
-- un pairs() direct leverait "invalid key to 'next'"
function TP.Keys(t)
  local out = {}
  for k in pairs(t) do out[#out + 1] = k end
  return out
end

driver:SetScript("OnUpdate", function(self, elapsed)
  local now = GetTime()
  local doHp = now >= hpNext
  if doHp then hpNext = now + 0.1 end
  for _, tt in ipairs(TP.Keys(resetting)) do if resetting[tt] then Release(tt) end end
  -- Infobulle principale d'abord : une comparaison dessinee avant elle etait rendue a Blizzard (principale pas
  -- encore prise en charge) -> clignotement en mode Blizzard pendant la comparaison (Maj)
  for _, tt in ipairs(MainFirst(pending)) do
    local data = pending[tt]
    if data ~= nil then
      if tt:IsShown() then TP.Handle(tt, data) else Release(tt) end
    end
  end
  for _, tt in ipairs(MainFirst(owned)) do
    local st = owned[tt]
    local p = panels[tt]
    if not st then
      -- retiree entre-temps par un Release / Handle precedent
    elseif tt ~= GameTooltip and not owned[GameTooltip] then
      Release(tt)
    elseif tt:IsShown() then
      st.seen = true
      if NumLines(tt) ~= st.n then TP.Handle(tt, st.data)
      elseif st.noUnit and (st.unitTry or 0) < 60 then
        -- Unite pas encore connue au 1er rendu (portrait, barre de vie absents) : nouveau rendu des qu'elle l'est
        local n = (st.unitTry or 0) + 1
        st.unitTry = n
        if TP.FindUnit(tt, st.data) then
          TP.Handle(tt, st.data, true)
          if owned[tt] then owned[tt].unitTry = 60 end   -- une fois : unite toujours introuvable = pas d'unite
        end
      end
      if p and owned[tt] then
        if st.world then
          local e = UnitExists("mouseover")
          if not Sec(e) and not e and tt == GameTooltip then TP.GraceStart(tt, st) end
        end
        if st.lostAt and GetTime() - st.lostAt >= TP.GraceDelay() then
          -- Delai ecoule sans nouveau survol : infobulle fermee (comme un OnLeave), le panneau part avec son
          -- animation de sortie (liberation a l'image suivante)
          TP.GraceEnd(tt)
          pcall(tt.Hide, tt)
        end
        TP.Sync()
        if p.follow then
          FollowCursor(p)
        elseif tt == GameTooltip and p:IsShown() and not Resolved(p) then
          p.follow = "BOTTOMLEFT"
          FollowCursor(p)
        end
        if TP.dbgPos and p:IsShown() and not p.follow then
          local okL, l, tp = pcall(function() return p:GetLeft(), p:GetTop() end)
          if okL and l and not Sec(l) and tp then
            local k = math.floor(l + 0.5) .. "," .. math.floor(tp + 0.5)
            if p._dbgPos ~= k then
              if p._dbgPos then TP.Dbg(tt, "deplace : " .. p._dbgPos .. " -> " .. k) end
              p._dbgPos = k
            end
          end
        end
        if doHp and p.hpUnit then TP.UpdateHealth(p) end
        if doHp and TP.NeedsRetry(p) then TP.Handle(tt, st.data, true) end
      end
    else
      st.age = (st.age or 0) + 1
      if st.seen or st.age > 5 then Release(tt) elseif p then p:Hide(); p._hiddenAt = GetTime() end
    end
  end
  if not next(owned) and not next(pending) and not next(resetting) then self:Hide() end
end)

-- Touche "infobulle Blizzard" : enfoncee -> panneau retire ; relachee -> redessine
local modEv = CreateFrame("Frame")
modEv:RegisterEvent("MODIFIER_STATE_CHANGED")
modEv:SetScript("OnEvent", function()
  if not TP.Enabled() then return end
  if TP.Dbg then
    local d = lastData[GameTooltip]
    TP.Dbg(GameTooltip, "touche modificatrice : donnees=" .. tostring(d ~= nil) .. " affichee=" .. tostring(GameTooltip:IsShown())
      .. " geree=" .. tostring(owned[GameTooltip] ~= nil) .. " blizzard=" .. tostring(OrigHeld()))
  end
  for _, tt in ipairs(MainFirst(lastData)) do
    local data = lastData[tt]
    if data and tt:IsShown() then TP.Handle(tt, data) end
  end
end)

-- Debug : element survole et infobulles affichees (noms), a chaque changement de survol
local dbgFrame, dbgFocus, dbgNext = nil, nil, 0
local function DbgName(f)
  if not f then return "nil" end
  local ok, n = pcall(f.GetName, f)
  if ok and n and not Sec(n) then return n end
  local okP, par = pcall(f.GetParent, f)
  return "(sans nom, parent " .. ((okP and par) and DbgName(par) or "nil") .. ")"
end
local dbgTipState, dbgScanAt, dbgScanned
-- Toutes les infobulles (type GameTooltip) affichees, nommees ou non
local function DbgScan()
  local out = {}
  local f = EnumerateFrames()
  while f do
    local okT, ty = pcall(f.GetObjectType, f)
    if okT and ty == "GameTooltip" then
      local okS, sh = pcall(f.IsShown, f)
      if okS and sh == true then
        local okF, fb = pcall(f.IsForbidden, f)
        local s = DbgName(f) .. ((okF and fb) and " PROTEGEE" or "")
        local okW, w = pcall(f.GetWidth, f)
        if okW and w and not Sec(w) then s = s .. " " .. math.floor(w) .. "px" end
        local okO, o = pcall(f.GetOwner, f)
        if okO and o and not Sec(o) then s = s .. " (proprietaire " .. DbgName(o) .. ")" end
        out[#out + 1] = s
      end
    end
    f = EnumerateFrames(f)
  end
  print("|cffffcc00[AishTip]|r infobulles affichees (tous types) : " .. (#out > 0 and table.concat(out, " ; ") or "aucune"))
end

local function DbgTick()
  if dbgScanAt and not dbgScanned and GetTime() >= dbgScanAt then dbgScanned = true; DbgScan() end
  if GetTime() < dbgNext then return end
  dbgNext = GetTime() + 0.25
  -- Etat de GameTooltip (habillage, panneau, proprietaire) a chaque changement
  if GameTooltip:IsShown() then
    local T = TTm()
    local okO, owner = pcall(GameTooltip.GetOwner, GameTooltip)
    local st = "proprietaire=" .. ((okO and owner and not Sec(owner)) and DbgName(owner) or "?")
      .. " | panneau=" .. tostring(owned[GameTooltip] ~= nil) .. " alpha=" .. tostring(GameTooltip:GetAlpha())
      .. " | " .. ((T and T.SkinState) and T.SkinState(GameTooltip) or "")
    if st ~= dbgTipState then
      dbgTipState = st
      print("|cffffcc00[AishTip]|r GameTooltip : " .. st)
    end
  else
    dbgTipState = nil
  end
  local foci = GetMouseFoci and GetMouseFoci()
  local f = foci and foci[1] or (GetMouseFocus and GetMouseFocus())
  if f == dbgFocus then return end
  dbgFocus = f
  dbgScanAt, dbgScanned = GetTime() + 0.4, false
  if not f or f == WorldFrame then return end
  local tips = {}
  for name, t in pairs(_G) do
    if type(name) == "string" and name:find("Tooltip$") and type(t) == "table" and type(t.IsShown) == "function" then
      local ok, sh = pcall(t.IsShown, t)
      if ok and sh == true then
        local okF, fb = pcall(t.IsForbidden, t)
        tips[#tips + 1] = name .. ((okF and fb) and " (protegee)" or "")
      end
    end
  end
  print("|cffffcc00[AishTip]|r survol : " .. DbgName(f) .. " | infobulles : " .. (#tips > 0 and table.concat(tips, ", ") or "aucune"))
end

SLASH_AISHTIP1 = "/aishtip"
SlashCmdList.AISHTIP = function()
  debugOn = not debugOn
  TP.dbgPos = debugOn
  TP.debugMacro = debugOn
  dbgFrame = dbgFrame or CreateFrame("Frame")
  dbgFocus = nil
  dbgFrame:SetScript("OnUpdate", debugOn and DbgTick or nil)
  local c = Cfg()
  print("|cffffcc00[AishTip]|r debug " .. (debugOn and "ON" or "OFF") .. " | module=" .. tostring(c.enabled)
    .. " | objets=" .. tostring(c.designItems) .. " sorts=" .. tostring(c.designSpells) .. " unites="
    .. tostring(c.designUnits) .. " | touche=" .. tostring(c.designOrigKey or "alt"))
end

-------------------------------------------------------------------------------------------------------------------
-- Modeles d'apercu (GUI, concepteur)
-------------------------------------------------------------------------------------------------------------------
-- Format d'une chaine du jeu (nil si absente ou incompatible)
local function F(fmt, ...)
  if type(fmt) ~= "string" then return nil end
  local ok, s = pcall(string.format, fmt, ...)
  return ok and s or nil
end
local GREEN_PV, GREY_PV, GOLD_PV = { 0, 1, 0 }, { 0.5, 0.5, 0.5 }, { 1, 0.82, 0 }

-- Concepteur : un exemple pour chaque element (texte et couleur du jeu), pour voir a quoi correspond chaque ligne
local function FullItem(lines)
  local W = { 1, 1, 1 }
  local add = {
    { el = "compare", l = CURRENTLY_EQUIPPED or "Currently Equipped", lc = GREY_PV },
    { el = "unique", l = ITEM_UNIQUE_EQUIPPABLE or "Unique-Equipped", lc = W },
    { el = "quality", l = F(PROFESSIONS_CRAFTING_QUALITY, "|A:Professions-ChatIcon-Quality-Tier3:16:16|a")
      or "Quality: |A:Professions-ChatIcon-Quality-Tier3:16:16|a", lc = W },
    { el = "itemType", l = PROFESSIONS_USED_IN_COOKING or "Crafting Reagent", lc = { 0.4, 0.73, 1 } },
    { el = "questStart", l = ITEM_STARTS_QUEST or "This Item Begins a Quest", lc = W },
    { el = "itemCd", l = F(ITEM_COOLDOWN_TOTAL, "2 min") or "(2 Min Cooldown)", lc = W },
    { el = "charges", l = F(ITEM_SPELL_CHARGES, 3) and F(ITEM_SPELL_CHARGES, 3):gsub("|4([^:]*):([^;]*);", "%2") or "3 Charges", lc = W },
    { el = "duration", l = F(ITEM_DURATION_MIN, 30) or "Duration: 30 min", lc = W },
    { el = "crafter", l = F(ITEM_CREATED_BY, UnitName("player") or "Aishuu") or "<Made by Aishuu>", lc = GREEN_PV },
    { el = "known", l = ITEM_SPELL_KNOWN or "Already known", lc = { 1, 0.13, 0.13 } },
    { el = "eqSets", l = F(EQUIPMENT_SETS, "Raid, M+") or "Equipment Sets: |cFFFFFFFFRaid, M+|r", lc = { 1, 0.82, 0 } },
    { el = "other", l = L["TTD_PV_OTHER_ITEM"], lc = W },
    { el = "armor", l = F(ARMOR_TEMPLATE, "1 245") or "1 245 Armor", lc = W },
    { el = "difficulty", l = PLAYER_DIFFICULTY6 or "Mythic", lc = GREEN_PV },
    { el = "enchant", l = CompactEnchant(F(ENCHANTED_TOOLTIP_LINE, "+40 " .. (SPELL_STAT2_NAME or "Agility")) or "Enchanted: +40 Agility"), lc = GREEN_PV },
    { el = "use", l = (ITEM_SPELL_TRIGGER_ONUSE or "Use:") .. " " .. L["TTD_PV_USE"], lc = GREEN_PV },
    { el = "setName", l = F(ITEM_SET_NAME, L["TTD_PV_SET"], 2, 5) or (L["TTD_PV_SET"] .. " (2/5)"), lc = GOLD_PV },
    { el = "setItem", l = "  " .. L["TTD_PV_SETPIECE1"], lc = { 1, 1, 0.6 } },
    { el = "setItem", l = "  " .. L["TTD_PV_SETPIECE2"], lc = GREY_PV },
    -- Bonus atteints (vert) puis a venir (gris) : la puce "noeuds" allume les premiers, grise les suivants
    { el = "setBonus", l = F(ITEM_SET_BONUS, L["TTD_PV_SETBONUS"]) or L["TTD_PV_SETBONUS"], lc = GREEN_PV },
    { el = "setBonus", l = F(ITEM_SET_BONUS, L["TTD_PV_SETBONUS2"]) or L["TTD_PV_SETBONUS2"], lc = GREEN_PV },
    { el = "setBonus", l = F(ITEM_SET_BONUS_GRAY, 4, L["TTD_PV_SETBONUS3"]) or ("(4) " .. L["TTD_PV_SETBONUS3"]), lc = GREY_PV },
    { el = "hint", l = "<" .. L["TTD_PV_HINT"] .. ">", lc = GREEN_PV },
    { el = "transmog", l = TRANSMOGRIFIED_HEADER or "Transmogrified to:", lc = { 1, 0.5, 1 } },
    { el = "transmog", l = L["TTD_PV_TRANSMOG_NAME"], lc = { 1, 0.5, 1 } },
    { el = "delta", l = ITEM_DELTA_DESCRIPTION or L["TTD_PV_DELTA"], lc = W },
    { el = "delta", l = "+120 " .. (SPELL_STAT1_NAME or "Strength"), lc = GREEN_PV },
    { el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" },
  }
  for _, x in ipairs(add) do lines[#lines + 1] = x end
end

local function PreviewItem(full)
  local G = { 1, 0.82, 0 }
  local W = { 1, 1, 1 }
  local GREEN = { 0, 1, 0 }
  local lines = {
    { el = "name", l = L["TOOLTIP_PREVIEW_ITEM"] },
    { el = "ilvl", l = ITEM_LEVEL and string.format(ITEM_LEVEL, 639) or "Item Level 639", lc = G },
    { el = "upgrade", l = ITEM_UPGRADE_TOOLTIP_FORMAT_STRING and string.format(ITEM_UPGRADE_TOOLTIP_FORMAT_STRING,
      L["TTD_PV_TRACK"], 4, 6) or "Upgrade Level: Hero 4/6", lc = W },
    { el = "binding", l = ITEM_BIND_ON_PICKUP or "Binds when picked up", lc = W },
    { el = "slot", l = INVTYPE_WEAPONMAINHAND or "Main Hand", r = (C_Item and C_Item.GetItemSubClassInfo
      and C_Item.GetItemSubClassInfo(2, 7)) or "Sword", lc = W, rc = W },
    { el = "damage", l = DAMAGE_TEMPLATE and string.format(DAMAGE_TEMPLATE, "812", "1 356") or "812 - 1 356 Damage", lc = W },
    { el = "speed", l = (SPEED or "Speed") .. " 2,60", lc = W },
    { el = "dps", l = DPS_TEMPLATE and string.format(DPS_TEMPLATE, "417,0") or "(417.0 damage per second)", lc = W },
    { el = "stats", l = "+1 024 " .. (SPELL_STAT1_NAME or "Strength"), lc = W },
    { el = "stats", l = "+2 048 " .. (SPELL_STAT3_NAME or "Stamina"), lc = W },
    { el = "stats", l = "+512 " .. (STAT_CRITICAL_STRIKE or "Critical Strike"), lc = GREEN },
    { el = "stats", l = "-128 " .. (STAT_HASTE or "Haste"), lc = GREEN },   -- stat negative (puce "+" -> "-")
    { el = "socket", l = "|TInterface\\ItemSocketingFrame\\UI-EmptySocket-Prismatic:0|t " .. (EMPTY_SOCKET_PRISMATIC or "Prismatic Socket"), lc = W },
    { el = "equip", l = (ITEM_SPELL_TRIGGER_ONEQUIP or "Equip:") .. " " .. L["TOOLTIP_PREVIEW_SPELL_DESC"], lc = GREEN },
    { el = "flavor", l = "\"" .. L["TTD_PV_FLAVOR"] .. "\"", lc = G },
    { el = "require", l = ITEM_MIN_LEVEL and string.format(ITEM_MIN_LEVEL, 80) or "Requires Level 80", lc = W },
    { el = "durability", l = DURABILITY_TEMPLATE and string.format(DURABILITY_TEMPLATE, 87, 100) or "Durability 87 / 100", lc = W },
    { el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(1234567) or "123g", lc = W, rc = W },
  }
  if full then FullItem(lines) end
  local c = Cfg()
  local model = { kind = "item", lines = lines, icon = "Interface\\Icons\\INV_Sword_39", quality = 4 }
  if full then AddOurs(model, "auction", L["TOOLTIP_AUCTION"], Money(4567800) or "456g") end
  if c.itemCount ~= false then AddOurs(model, "count", L["TOOLTIP_ITEM_COUNT"], string.format("2 (%s 1)", L["TOOLTIP_BAGS"])) end
  if full then
    AddOurs(model, "catalyst", L["TOOLTIP_CATALYST"], L["TTD_PV_CATALYST"])
    model.lines[#model.lines].rc = QualityRGB(4) or { 0.64, 0.21, 0.93 }
  end
  if c.showIDs ~= "never" then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], "212395") end
  model.accent = QualityRGB(4) or { 0.64, 0.21, 0.93 }
  lines[1].lc = model.accent
  return model
end

local PV_SPELL = 133
local function PreviewSpell(full)
  local W, G = { 1, 1, 1 }, { 1, 0.82, 0 }
  local name
  if C_Spell and C_Spell.GetSpellInfo then
    local info = C_Spell.GetSpellInfo(PV_SPELL)
    name = info and info.name
  elseif GetSpellInfo then
    name = GetSpellInfo(PV_SPELL)
  end
  local desc = (C_Spell and C_Spell.GetSpellDescription and C_Spell.GetSpellDescription(PV_SPELL))
    or (GetSpellDescription and GetSpellDescription(PV_SPELL))
  if not desc or desc == "" or Sec(desc) then desc = L["TOOLTIP_PREVIEW_SPELL_DESC"] end
  local model = { kind = "spell", lines = {
    { el = "name", l = name or L["TOOLTIP_PREVIEW_SPELL"], lc = W },
    { el = "rank", l = L["TTD_PV_RANK"], lc = { 0.6, 0.6, 0.6 } },
    { el = "school", l = TP.SchoolName(PV_SPELL) or STRING_SCHOOL_FIRE or "Fire", lc = { 1, 0.5, 0 } },
    { el = "cost", l = "2 % " .. (MANA or "Mana"), lc = W },
    { el = "range", l = SPELL_RANGE and string.format(SPELL_RANGE, 40) or "40 yd range", lc = W },
    { el = "cast", l = SPELL_CAST_TIME_SEC and string.format(SPELL_CAST_TIME_SEC, 2.5) or "2.5 sec cast", lc = W },
    { el = "cooldown", l = SPELL_RECAST_TIME_SEC and string.format(SPELL_RECAST_TIME_SEC, 12) or "12 sec cooldown", lc = W },
    { el = "desc", l = desc, lc = G },
  }, icon = SpellIcon(PV_SPELL) or "Interface\\Icons\\Spell_Fire_FlameBolt" }
  if full then
    local ls = model.lines
    table.insert(ls, 3, { el = "macro", l = (MACRO or "Macro") .. " : " .. L["TTD_PV_MACRO"], lc = { 0.62, 0.62, 0.62 } })
    ls[#ls + 1] = { el = "time", l = F(SPELL_TIME_REMAINING_MIN, 17) or "17 min remaining", lc = GOLD_PV }
    ls[#ls + 1] = { el = "require", l = L["TTD_PV_REQ_SPELL"], lc = { 1, 0.13, 0.13 } }
    ls[#ls + 1] = { el = "other", l = L["TTD_PV_OTHER_SPELL"], lc = { 1, 1, 1 } }
    ls[#ls + 1] = { el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" }
  end
  if Cfg().showIDs ~= "never" then AddOurs(model, "id", L["TOOLTIP_SPELL_ID"], tostring(PV_SPELL)) end
  local T = TTm()
  if T and T.SchoolRGB then
    local r, g, b = T.SchoolRGB(PV_SPELL)
    if r then model.accent = { r, g, b } end
  end
  model.accent = model.accent or { 1, 0.45, 0.1 }
  return model
end

local function PreviewUnit(full)
  local name = UnitName("player") or "Aishuu"
  local cn, cf = UnitClass("player")
  local cc = cf and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cf]
  local acc = cc and { cc.r, cc.g, cc.b } or { 1, 1, 1 }
  local gName, gRank = GetGuildInfo("player")
  if not gName or Sec(gName) then gName, gRank = L["TOOLTIP_PREVIEW_GUILD"], L["TOOLTIP_PREVIEW_RANK"] end
  if Sec(gRank) then gRank = nil end
  local lvl = UnitLevel("player") or 80
  local c = Cfg()
  local GREY = { 0.62, 0.62, 0.62 }
  local model = { kind = "unit", unit = nil, portrait = "player", accent = acc, healthPct = 0.72, lines = {
    { el = "name", l = name, lc = acc },
    { el = "guild", l = "<" .. gName .. ">", lc = { 0.25, 1, 0.25 } },
    { el = "level", l = (LEVEL or "Level") .. " " .. lvl, lc = { 1, 1, 1 } },
    { el = "race", l = UnitRace("player") or "Human", lc = { 1, 1, 1 } },
    { el = "class", l = cn or "Warrior", lc = { 1, 1, 1 } },
    { el = "health", bar = true },
  } }
  -- Royaume (joueur d'un autre royaume), titre, rang de guilde : selon les reglages, comme en jeu
  local ls0 = model.lines
  if c.realm ~= "hide" then
    table.insert(ls0, 2, { el = "realm", l = c.realm == "show" and (GetRealmName and GetRealmName() or "Hyjal") or "(*)", lc = GREY })
  end
  if c.hideTitles == false then
    local p = UnitPVPName and UnitPVPName("player")
    local t = p and not Sec(p) and Trim((p:gsub(EscP(name), "", 1))) or ""
    if t == "" then t = L["TTD_PV_TITLE"] end
    table.insert(ls0, 3, { el = "title", l = t, lc = { 1, 1, 1 } })
  end
  if gRank and c.guildRank ~= false then
    for k, ln in ipairs(ls0) do
      if ln.el == "guild" then table.insert(ls0, k + 1, { el = "guildRank", l = gRank, lc = GREY }); break end
    end
  end
  local zone = GetRealZoneText and GetRealZoneText()
  if type(zone) ~= "string" or Sec(zone) or zone == "" then zone = L["TTD_EL_LOCATION"] end
  ls0[#ls0 + 1] = { el = "location", l = zone, lc = { 1, 1, 1 } }
  AddOurs(model, "target", L["TOOLTIP_TARGET"], L["TOOLTIP_TARGET_YOU"])
  model.lines[#model.lines].rc = { 1, 0.25, 0.25 }
  local spec = ns.GetSpecialization and ns.GetSpecialization()
  local sName = spec and ns.GetSpecializationInfo and select(2, ns.GetSpecializationInfo(spec))
  if sName then
    AddOurs(model, "specInfo", L["TOOLTIP_SPEC"], sName)
    model.lines[#model.lines].rc = acc
  end
  -- Talent heroique : celui du personnage, sinon un exemple (Forever : aucun)
  local T = TTm()
  local hero = T and T.PlayerHero and T.PlayerHero()
  if hero or (C_ClassTalents and C_ClassTalents.GetActiveHeroTalentSpec) then
    AddOurs(model, "hero", L["TOOLTIP_HERO"], hero or L["TTD_PV_HERO"])
    model.lines[#model.lines].rc = acc
  end
  AddOurs(model, "ilvlInfo", L["TOOLTIP_ILVL"], "639")
  if full then
    AddOurs(model, "role", L["TOOLTIP_ROLE"], DAMAGER or "Damage")
    AddOurs(model, "mplus", L["TOOLTIP_MPLUS"], "2 850")
    AddOurs(model, "mount", L["TOOLTIP_MOUNT"], L["TTD_PV_MOUNT"])
    model.lines[#model.lines].mount = { icon = 132246, collected = true, rarity = 9.22 }
  end
  if full then
    local ls = model.lines
    ls[#ls + 1] = { el = "status", l = CHAT_FLAG_AFK or "<AFK>", lc = { 1, 1, 1 } }
    local sName2 = sName or "Fury"
    ls[#ls + 1] = { el = "spec", l = sName2, lc = { 1, 1, 1 } }
    ls[#ls + 1] = { el = "ctype", l = L["TTD_PV_CTYPE"], lc = { 1, 1, 1 } }
    ls[#ls + 1] = { el = "faction", l = (FACTION_ALLIANCE or "Alliance") .. " · " .. (PVP or "PvP"), lc = { 1, 1, 1 } }
    ls[#ls + 1] = { el = "quest", l = L["TTD_PV_QUEST_TITLE"], lc = GOLD_PV, noBullet = true }
    ls[#ls + 1] = { el = "quest", l = " - " .. L["TTD_PV_QUEST_OBJ"], lc = { 1, 1, 1 }, qObj = true }
    ls[#ls + 1] = { el = "other", l = L["TTD_PV_OTHER_UNIT"], lc = { 1, 1, 1 } }
    ls[#ls + 1] = { el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" }
    AddOurs(model, "id", L["TOOLTIP_NPC_ID"], "219356")
  end
  return model
end

local PREVIEWS = { item = PreviewItem, spell = PreviewSpell, unit = PreviewUnit }

-- Sous-types du concepteur : un seul gabarit par type (un champ commun se regle une fois pour tous) ; le sous-type
-- choisit l'exemple affiche et les champs listes. Champs communs a tous : nom, autres lignes, addons, ID.
local function Set(t) local r = {} for _, e in ipairs(t) do r[e] = true end return r end
local COMMON = { "name", "other", "extras", "id" }
local function With(t) for _, e in ipairs(COMMON) do t[#t + 1] = e end return Set(t) end
TP.SUBTYPES = {
  item = {
    { key = "gear", label = "TTD_SUB_GEAR", els = With({ "compare", "difficulty", "ilvl", "upgrade", "quality", "slot",
      "binding", "unique", "damage", "speed", "dps", "armor", "stats", "socket", "enchant", "equip", "use", "setName", "setItem",
      "setBonus", "crafter", "hint", "flavor", "require", "transmog", "eqSets", "delta", "durability", "price", "auction", "count", "catalyst" }) },
    { key = "recipe", label = "TTD_SUB_RECIPE", els = With({ "quality", "binding", "unique", "itemType", "require",
      "use", "recipeItem", "reagents", "craftInfo", "known", "hint", "flavor", "price", "auction", "count" }) },
    { key = "misc", label = "TTD_SUB_MISC", els = With({ "quality", "binding", "unique", "itemType", "questStart", "use",
      "itemCd", "charges", "duration", "craftInfo", "crafter", "hint", "flavor", "require", "known", "transmog", "price",
      "auction", "count" }) },
  },
  -- Auras : infobulle Blizzard (non geree), pas de sous-type
  spell = {
    { key = "spell", label = "TTD_SUB_SPELL", els = With({ "rank", "school", "macro", "cost", "range", "cast", "cooldown",
      "desc", "time", "require" }) },
    { key = "talent", label = "TTD_SUB_TALENT", els = With({ "rank", "school", "cost", "range", "cast", "cooldown", "desc",
      "require" }) },
  },
  unit = {
    { key = "pvp", label = "TTD_SUB_PVP", els = With({ "realm", "status", "title", "guild", "guildRank", "location", "level", "race", "spec", "class", "faction",
      "health", "target", "role", "specInfo", "hero", "ilvlInfo", "mount" }) },
    { key = "pve", label = "TTD_SUB_PVE", els = With({ "realm", "status", "title", "guild", "guildRank", "location", "level", "race", "spec", "class", "health",
      "target", "role", "specInfo", "hero", "ilvlInfo", "mplus", "mount" }) },
    { key = "npc", label = "TTD_SUB_NPC", els = With({ "guild", "owner", "level", "ctype", "health", "target", "quest" }) },
  },
}
-- Joueurs : pas d'ID (celui de l'apercu complet est un ID de PNJ)
TP.SUBTYPES.unit[1].els.id, TP.SUBTYPES.unit[2].els.id = nil, nil
function TP.SubElements(kind, sub)
  for _, t in ipairs(TP.SUBTYPES[kind or "item"] or {}) do
    if t.key == sub then return t.els end
  end
end

local function Keep(model, els)
  local out = {}
  for _, ln in ipairs(model.lines) do if els[ln.el] then out[#out + 1] = ln end end
  model.lines = out
  return model
end

-- Recette : la recette, puis l'objet fabrique (ses lignes) et les composants
local function PreviewRecipe()
  local W, BLUE = { 1, 1, 1 }, QualityRGB(3) or { 0, 0.44, 0.87 }
  local GREEN = QualityRGB(2) or { 0.12, 1, 0 }
  local lines = {
    { el = "name", l = L["TTD_PV_RECIPE"], lc = GREEN },
    { el = "binding", l = ITEM_BIND_ON_PICKUP or "Binds when picked up", lc = W },
    { el = "require", l = F(ITEM_MIN_SKILL, PROFESSIONS_TAILORING or "Tailoring", 190) or "Requires Tailoring (190)", lc = W },
    { el = "use", l = (ITEM_SPELL_TRIGGER_ONUSE or "Use:") .. " " .. L["TTD_PV_RECIPE_USE"], lc = GREEN_PV },
    { el = "recipeItem", sub = "name", l = "|TInterface\\Icons\\INV_Boots_Cloth_01:0:0:0:0:64:64:5:59:5:59|t " .. L["TTD_PV_CRAFTED"], lc = BLUE },
    { el = "recipeItem", sub = "binding", l = ITEM_BIND_ON_EQUIP or "Binds when equipped", lc = W },
    { el = "recipeItem", sub = "slot", l = INVTYPE_FEET or "Feet", r = (C_Item and C_Item.GetItemSubClassInfo
      and C_Item.GetItemSubClassInfo(4, 1)) or "Cloth", lc = W, rc = W },
    { el = "recipeItem", sub = "armor", l = F(ARMOR_TEMPLATE, 62) or "62 Armor", lc = W },
    { el = "recipeItem", sub = "stats", l = "+12 " .. (SPELL_STAT4_NAME or "Intellect"), lc = W },
    { el = "reagents", l = L["TTD_PV_REAGENTS"], lc = W,
      icons = { "Interface\\Icons\\INV_Fabric_Mageweave_01", "Interface\\Icons\\INV_Fabric_Silk_02" } },
    { el = "known", l = ITEM_SPELL_KNOWN or "Already known", lc = { 1, 0.13, 0.13 } },
    { el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(12500) or "1g 25s", lc = W, rc = W },
  }
  local model = { kind = "item", lines = lines, icon = "Interface\\Icons\\INV_Scroll_06", quality = 2, accent = GREEN,
    recipe = true }
  AddOurs(model, "auction", L["TOOLTIP_AUCTION"], Money(1890000) or "189g")
  if Cfg().showIDs ~= "never" then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], "10311") end
  return model
end

-- Autres objets : un consommable
local function PreviewMisc()
  local W = { 1, 1, 1 }
  local lines = {
    { el = "name", l = L["TTD_PV_POTION"], lc = W },
    { el = "itemType", l = PROFESSIONS_USED_IN_COOKING or "Crafting Reagent", lc = { 0.4, 0.73, 1 } },
    { el = "questStart", l = ITEM_STARTS_QUEST or "This Item Begins a Quest", lc = W },
    { el = "use", l = (ITEM_SPELL_TRIGGER_ONUSE or "Use:") .. " " .. L["TTD_PV_POTION_USE"], lc = GREEN_PV },
    { el = "itemCd", l = F(ITEM_COOLDOWN_TOTAL, "5 min") or "(5 Min Cooldown)", lc = W },
    { el = "charges", l = F(ITEM_SPELL_CHARGES, 3) and F(ITEM_SPELL_CHARGES, 3):gsub("|4([^:]*):([^;]*);", "%2") or "3 Charges", lc = W },
    { el = "duration", l = F(ITEM_DURATION_MIN, 30) or "Duration: 30 min", lc = W },
    { el = "craftInfo", l = F(PROFESSIONS_MODIFIED_CRAFTING_REAGENT_USABLE_WITH, L["TTD_PV_CRAFTINFO"])
      or ("Usable with " .. L["TTD_PV_CRAFTINFO"]), lc = GOLD_PV },
    { el = "crafter", l = F(ITEM_CREATED_BY, UnitName("player") or "Aishuu") or "<Made by Aishuu>", lc = GREEN_PV },
    { el = "hint", l = "<" .. L["TTD_PV_HINT"] .. ">", lc = GREEN_PV },
    { el = "flavor", l = "\"" .. L["TTD_PV_FLAVOR"] .. "\"", lc = GOLD_PV },
    { el = "require", l = F(ITEM_MIN_LEVEL, 70) or "Requires Level 70", lc = W },
    { el = "known", l = ITEM_SPELL_KNOWN or "Already known", lc = { 1, 0.13, 0.13 } },
    { el = "other", l = L["TTD_PV_OTHER_ITEM"], lc = W },
    { el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" },
    { el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(2500) or "25s", lc = W, rc = W },
  }
  local model = { kind = "item", lines = lines, icon = "Interface\\Icons\\INV_Potion_54", quality = 1, accent = { 1, 1, 1 } }
  AddOurs(model, "auction", L["TOOLTIP_AUCTION"], Money(42500) or "4g 25s")
  local c = Cfg()
  if c.itemCount ~= false then AddOurs(model, "count", L["TOOLTIP_ITEM_COUNT"], string.format("12 (%s 12)", L["TOOLTIP_BAGS"])) end
  if c.showIDs ~= "never" then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], "929") end
  return model
end

-- PNJ : nom, titre, niveau, type de creature, vie, quete
local function PreviewNPC()
  local acc = { 1, 0.82, 0 }
  -- Portrait : tete d'humain (icone presente dans tous les clients ; pas de PNJ cible a photographier)
  local model = { kind = "unit", accent = acc, healthPct = 1, icon = "Interface\\Icons\\INV_Misc_Head_Human_01", lines = {
    { el = "name", l = L["TTD_PV_NPC"], lc = { 0.25, 1, 0.25 } },
    { el = "guild", l = L["TTD_PV_NPC_TITLE"], lc = { 1, 1, 1 } },
    { el = "owner", l = F(UNITNAME_TITLE_PET, UnitName("player") or "Aishuu") or "Aishuu's Pet", lc = { 1, 1, 1 } },
    { el = "level", l = "??", lc = { 1, 0.1, 0.1 } },
    { el = "ctype", l = L["TTD_PV_CTYPE"], lc = { 1, 1, 1 } },
    { el = "health", bar = true },
    { el = "quest", l = L["TTD_PV_QUEST_TITLE"], lc = GOLD_PV, noBullet = true },
    { el = "quest", l = " - " .. L["TTD_PV_QUEST_OBJ"], lc = { 1, 1, 1 }, qObj = true },
    { el = "other", l = L["TTD_PV_OTHER_UNIT"], lc = { 1, 1, 1 } },
    { el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" },
  } }
  AddOurs(model, "target", L["TOOLTIP_TARGET"], L["TOOLTIP_TARGET_YOU"])
  model.lines[#model.lines].rc = { 1, 0.25, 0.25 }
  if Cfg().showIDs ~= "never" then AddOurs(model, "id", L["TOOLTIP_NPC_ID"], "219356") end
  return model
end

-- Apercus ajoutes (armure d'ensemble, jouet, monture, mascotte) : table TP.PV (fichier a la limite des locales)
TP.PV = {}
-- Couleur de chaque famille de mascotte (C_PetJournal : 1 Humanoide ... 10 Machine) : couleur d'accent des mascottes
-- et de leurs capacites, comme l'ecole de magie pour les sorts
TP.PET_TYPE_RGB = {
  [1]  = { 1.00, 0.79, 0.96 },  -- Humanoide   FFCAF6
  [2]  = { 0.00, 0.58, 0.52 },  -- Draconien   009584
  [3]  = { 0.85, 0.93, 0.93 },  -- Volant      D8ECEE
  [4]  = { 0.66, 0.75, 0.33 },  -- Mort-vivant A9BF55
  [5]  = { 0.84, 0.75, 0.65 },  -- Bestiole    D5C0A6
  [6]  = { 0.57, 0.17, 1.00 },  -- Magique     912BFF
  [7]  = { 1.00, 0.35, 0.00 },  -- Elementaire FF5900
  [8]  = { 0.65, 0.33, 0.18 },  -- Bete        A5552D
  [9]  = { 0.00, 0.86, 0.84 },  -- Aquatique   00DBD7
  [10] = { 0.56, 0.62, 0.85 },  -- Machine     909DD8
}
function TP.PetTypeRGB(t)
  local c = type(t) == "number" and not Sec(t) and TP.PET_TYPE_RGB[t]
  return c and { c[1], c[2], c[3] } or nil
end
do
  local W = { 1, 1, 1 }
  function TP.ShowExtrasNow()
    local m = Cfg().showExtras or "always"
    return m == "always" or (m == "shift" and IsShiftKeyDown()) or (m == "ctrl" and IsControlKeyDown())
      or (m == "alt" and IsAltKeyDown())
  end
  function TP.ShowIDsNow()
    local m = Cfg().showIDs
    return m == "always" or (m == "shift" and IsShiftKeyDown()) or (m == "ctrl" and IsControlKeyDown())
      or (m == "alt" and IsAltKeyDown())
  end
  -- Armure d'ensemble : 4 pieces sur 6, bonus (2) et (4) actifs, (6) pas encore
  function TP.PV.armor()
    local G = { 1, 0.82, 0 }
    local SETY, SETG = { 1, 1, 0.6 }, GREY_PV
    local q4 = QualityRGB(4) or { 0.64, 0.21, 0.93 }
    local lines = {
      { el = "name", l = L["TTD_PV_ARMOR"], lc = q4 },
      { el = "ilvl", l = F(ITEM_LEVEL, 639) or "Item Level 639", lc = G },
      { el = "upgrade", l = F(ITEM_UPGRADE_TOOLTIP_FORMAT_STRING, L["TTD_PV_TRACK"], 4, 6) or "Upgrade Level: Hero 4/6", lc = W },
      { el = "binding", l = ITEM_BIND_ON_PICKUP or "Binds when picked up", lc = W },
      { el = "slot", l = INVTYPE_CHEST or "Chest", r = (C_Item and C_Item.GetItemSubClassInfo
        and C_Item.GetItemSubClassInfo(4, 4)) or "Plate", lc = W, rc = W },
      { el = "armor", l = F(ARMOR_TEMPLATE, "1 234") or "1 234 Armor", lc = W },
      { el = "stats", l = "+1 024 " .. (SPELL_STAT1_NAME or "Strength"), lc = W },
      { el = "stats", l = "+2 048 " .. (SPELL_STAT3_NAME or "Stamina"), lc = W },
      { el = "stats", l = "+412 " .. (STAT_MASTERY or "Mastery"), lc = GREEN_PV },
      { el = "stats", l = "+298 " .. (STAT_VERSATILITY or "Versatility"), lc = GREEN_PV },
      { el = "setName", l = F(ITEM_SET_NAME, L["TTD_PV_SET"], 4, 6) or (L["TTD_PV_SET"] .. " (4/6)"), lc = G },
    }
    local i = 0
    for piece in (L["TTD_PV_SET_ITEMS"] .. ";"):gmatch("([^;]+);") do
      i = i + 1
      lines[#lines + 1] = { el = "setItem", l = "  " .. piece, lc = i <= 4 and SETY or SETG }
    end
    lines[#lines + 1] = { el = "setBonus", l = F(ITEM_SET_BONUS, L["TTD_PV_SET_B2"]) or ("Set: " .. L["TTD_PV_SET_B2"]), lc = GREEN_PV }
    lines[#lines + 1] = { el = "setBonus", l = F(ITEM_SET_BONUS, L["TTD_PV_SET_B4"]) or ("Set: " .. L["TTD_PV_SET_B4"]), lc = GREEN_PV }
    lines[#lines + 1] = { el = "setBonus", l = F(ITEM_SET_BONUS_GRAY, 6, L["TTD_PV_SET_B6"]) or ("(6) Set: " .. L["TTD_PV_SET_B6"]), lc = SETG }
    lines[#lines + 1] = { el = "require", l = F(ITEM_MIN_LEVEL, 80) or "Requires Level 80", lc = W }
    lines[#lines + 1] = { el = "durability", l = F(DURABILITY_TEMPLATE, 100, 100) or "Durability 100 / 100", lc = W }
    lines[#lines + 1] = { el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(987654) or "98g", lc = W, rc = W }
    local model = { kind = "item", lines = lines, icon = "Interface\\Icons\\INV_Chest_Plate16", quality = 4, accent = q4 }
    if TP.ShowIDsNow() then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], "212011") end
    return model
  end
  -- Jouet : objet du coffre a jouets
  function TP.PV.toy()
    local q3 = QualityRGB(3) or { 0, 0.44, 0.87 }
    local lines = {
      { el = "name", l = L["TTD_PV_TOY"], lc = q3 },
      { el = "binding", l = ITEM_BIND_TO_BNETACCOUNT or ITEM_ACCOUNTBOUND or "Warbound", lc = { 0, 0.8, 1 } },
      { el = "itemType", l = TOY or "Toy", lc = W },
      { el = "use", l = (ITEM_SPELL_TRIGGER_ONUSE or "Use:") .. " " .. L["TTD_PV_TOY_USE"], lc = GREEN_PV },
      { el = "itemCd", l = F(ITEM_COOLDOWN_TOTAL, "1 h") or "(1 Hour Cooldown)", lc = W },
      { el = "flavor", l = "\"" .. L["TTD_PV_TOY_FLAVOR"] .. "\"", lc = GOLD_PV },
      { el = "require", l = F(ITEM_MIN_LEVEL, 10) or "Requires Level 10", lc = W },
      { el = "known", l = ITEM_SPELL_KNOWN or "Already known", lc = { 1, 0.13, 0.13 } },
      { el = "toyWarband", l = L["TTD_PV_TOY_WARBAND"], lc = { 0, 0.8, 1 } },
    }
    local model = { kind = "toy", lines = lines, icon = "Interface\\Icons\\INV_Misc_Toy_10", quality = 3, accent = q3 }
    if TP.ShowIDsNow() then AddOurs(model, "id", L["TOOLTIP_ITEM_ID"], "54452") end
    return model
  end
  -- Monture (journal des montures) : le sort d'invocation
  function TP.PV.mount()
    local model = { kind = "mount", lines = {
      { el = "name", l = L["TTD_PV_MOUNT"], lc = W },
      { el = "cast", l = F(SPELL_CAST_TIME_SEC, 1.5) or "1.5 sec cast", lc = W },
      { el = "desc", l = L["TTD_PV_MOUNT_DESC"], lc = GOLD_PV },
      { el = "require", l = L["TTD_PV_MOUNT_REQ"], lc = W },
      { el = "warband", l = L["TTD_PV_MOUNT_WARBAND"], lc = { 0, 0.8, 1 } },
      { el = "mountType", l = L["TTD_PV_MOUNT_TYPE"], lc = { 0, 0.8, 1 } },
    }, icon = 132246, accent = { 1, 0.82, 0 } }
    if TP.ShowIDsNow() then AddOurs(model, "id", L["TOOLTIP_SPELL_ID"], "59570") end
    return model
  end
  -- Mascotte de combat (cage) : espece, niveau, qualite, vie / puissance / vitesse
  function TP.PetStat(coords) return "|TInterface\\PetBattles\\PetBattle-StatIcons:0:0:0:0:32:32:" .. coords .. "|t " end
  function TP.PetNum(v)
    if type(v) ~= "number" or Sec(v) then return "?" end
    return BreakUpLargeNumbers and BreakUpLargeNumbers(v) or tostring(v)
  end
  function TP.PetModel(speciesID, level, quality, hp, power, speed, customName)
    if Sec(speciesID) or type(speciesID) ~= "number" then return nil end
    local name, icon, petType
    if C_PetJournal and C_PetJournal.GetPetInfoBySpeciesID then
      local ok, n, ic, pt = pcall(C_PetJournal.GetPetInfoBySpeciesID, speciesID)
      if ok then name, icon, petType = n, ic, pt end
    end
    if Sec(name) or Sec(icon) or Sec(petType) then return nil end
    if type(customName) == "string" and not Sec(customName) and customName ~= "" then name = customName end
    local q = (type(quality) == "number" and not Sec(quality)) and quality or 1
    local qc = ITEM_QUALITY_COLORS and ITEM_QUALITY_COLORS[q]
    local acc = qc and { qc.r, qc.g, qc.b } or { 1, 1, 1 }
    local lv = (type(level) == "number" and not Sec(level)) and level or nil
    local lines = { { el = "name", l = name or "?", lc = acc } }
    if lv then lines[2] = { el = "level", l = F(BATTLE_PET_CAGE_TOOLTIP_LEVEL, lv) or ((LEVEL or "Level") .. " " .. lv), lc = W } end
    local tn = petType and _G["BATTLE_PET_NAME_" .. petType]
    if type(tn) == "string" then lines[#lines + 1] = { el = "petType", l = tn, lc = W } end
    -- Stats absentes (espece pas collectee, mascotte de compagnie) : lignes omises
    if hp or power or speed then
      lines[#lines + 1] = { el = "petHealth", l = TP.PetStat("16:32:16:32") .. (PET_BATTLE_STAT_HEALTH or "Health"), r = TP.PetNum(hp), lc = W, rc = W }
      lines[#lines + 1] = { el = "petPower", l = TP.PetStat("0:16:0:16") .. (PET_BATTLE_STAT_POWER or "Power"), r = TP.PetNum(power), lc = W, rc = W }
      lines[#lines + 1] = { el = "petSpeed", l = TP.PetStat("0:16:16:32") .. (PET_BATTLE_STAT_SPEED or "Speed"), r = TP.PetNum(speed), lc = W, rc = W }
    end
    if C_PetJournal and C_PetJournal.GetOwnedBattlePetString then
      local ok, o = pcall(C_PetJournal.GetOwnedBattlePetString, speciesID)
      if ok and type(o) == "string" and not Sec(o) and o ~= "" then lines[#lines + 1] = { el = "owned", l = o, lc = GOLD_PV } end
    end
    -- Accent : couleur de la famille (le nom garde la couleur de qualite)
    local model = { kind = "pet", lines = lines, icon = icon, quality = q, accent = TP.PetTypeRGB(petType) or acc, id = speciesID }
    if TP.ShowIDsNow() then AddOurs(model, "id", L["TOOLTIP_PET_ID"], tostring(speciesID)) end
    return model
  end
  -- Exemple de "Collecte (1/3)" (le jeu n'en donne pas pour une espece pas encore collectee)
  local function OwnedPV() return F(ITEM_PET_KNOWN, 1, 3) or L["TTD_PV_PET_OWNED"] end
  function TP.PV.pet()
    local m = TP.PetModel(39, 25, 3, 1546, 289, 289)
    if m then
      local has
      for _, ln in ipairs(m.lines) do if ln.el == "owned" then has = true end end
      if not has then
        local pos = #m.lines + 1
        for i, ln in ipairs(m.lines) do if ln.el == "id" then pos = i; break end end
        table.insert(m.lines, pos, { el = "owned", l = OwnedPV(), lc = GOLD_PV })
      end
      return m
    end
    local q3 = QualityRGB(3) or { 0, 0.44, 0.87 }
    return { kind = "pet", icon = 132189, quality = 3, accent = TP.PetTypeRGB(10) or q3, lines = {
      { el = "name", l = L["TTD_PV_PET"], lc = q3 },
      { el = "level", l = (LEVEL or "Level") .. " 25", lc = W },
      { el = "petType", l = BATTLE_PET_NAME_10 or "Mechanical", lc = W },
      { el = "petHealth", l = TP.PetStat("16:32:16:32") .. (PET_BATTLE_STAT_HEALTH or "Health"), r = "1 546", lc = W, rc = W },
      { el = "petPower", l = TP.PetStat("0:16:0:16") .. (PET_BATTLE_STAT_POWER or "Power"), r = "289", lc = W, rc = W },
      { el = "petSpeed", l = TP.PetStat("0:16:16:32") .. (PET_BATTLE_STAT_SPEED or "Speed"), r = "289", lc = W, rc = W },
      { el = "owned", l = OwnedPV(), lc = GOLD_PV },
    } }
  end
end

-- Capacite de mascotte : t = textes du cadre du jeu (nom, duree, recharge(s), texte additionnel, description) ;
-- sans t (apercu), description analysee comme dans le codex. Famille, forces / faiblesses via C_PetBattles.
do
  local W = { 1, 1, 1 }
  local function TypeIcon(i)
    local suf = PET_TYPE_SUFFIX and PET_TYPE_SUFFIX[i]
    return suf and ("|TInterface\\PetBattles\\PetIcon-" .. suf .. ":16:16:0:0:128:256:63:102:129:168|t") or ""
  end
  local function Versus(petType, strong)
    local GM = C_PetBattles.GetAttackModifier
    local N = C_PetJournal and C_PetJournal.GetNumPetTypes and C_PetJournal.GetNumPetTypes() or 10
    local icons, names = {}, {}
    for i = 1, N do
      local ok, mod = pcall(GM, petType, i)
      if ok and type(mod) == "number" and not Sec(mod) and ((strong and mod > 1) or (not strong and mod < 1)) then
        icons[#icons + 1] = TypeIcon(i)
        names[#names + 1] = _G["BATTLE_PET_NAME_" .. i]
      end
    end
    if #icons == 0 then return nil end
    local badge = "|TInterface\\PetBattles\\BattleBar-AbilityBadge-" .. (strong and "Strong" or "Weak") .. ":16:16|t "
    local tail = " " .. table.concat(icons, " ") .. (#names == 1 and type(names[1]) == "string" and (" " .. names[1]) or "")
    -- 2e valeur : texte de la cellule en colonnes ("contre" -> "VS", icones gardees)
    return badge .. (PET_BATTLE_EFFECTIVENESS_VS or "vs") .. tail, badge .. "VS" .. tail
  end
  function TP.PetAbilityModel(abilityID, t)
    if not (C_PetBattles and C_PetBattles.GetAbilityInfoByID) then return nil end
    local ok, id, name, icon, maxCd, unparsed, numTurns, petType, noHints = pcall(C_PetBattles.GetAbilityInfoByID, abilityID)
    if not ok or not id or Sec(name) or Sec(icon) then return nil end
    if not t then
      t = {}
      if type(numTurns) == "number" and numTurns > 1 then t.duration = F(BATTLE_PET_ABILITY_MULTIROUND, numTurns) end
      if type(maxCd) == "number" and maxCd > 0 then t.cooldown = F(PET_BATTLE_TURN_COOLDOWN, maxCd) end
      if type(unparsed) == "string" and SharedPetAbilityTooltip_ParseText and SharedPetBattleAbilityTooltip_GetInfoTable then
        local info = SharedPetBattleAbilityTooltip_GetInfoTable()
        function info:GetAbilityID() return abilityID end
        function info:IsInBattle() return false end
        local okP, d = pcall(SharedPetAbilityTooltip_ParseText, info, unparsed)
        if okP and type(d) == "string" then t.desc = d end
      end
    end
    local lines = { { el = "name", l = t.name or name or "?", lc = W } }
    local tn = type(petType) == "number" and _G["BATTLE_PET_NAME_" .. petType]
    if type(tn) == "string" then lines[#lines + 1] = { el = "petType", l = TypeIcon(petType) .. " " .. tn, lc = W } end
    if t.duration then lines[#lines + 1] = { el = "duration", l = t.duration, lc = W } end
    if t.cooldown then lines[#lines + 1] = { el = "cooldown", l = t.cooldown, lc = W } end
    if t.cdLeft then lines[#lines + 1] = { el = "cdLeft", l = t.cdLeft, lc = { 1, 0.13, 0.13 } } end
    if t.other then lines[#lines + 1] = { el = "other", l = t.other, lc = W } end
    local desc = t.desc
    if desc then
      -- "Chances de toucher : 100%" : 1er paragraphe court avec un pourcentage -> son propre champ
      local first, rest = desc:match("^%s*(.-)\r?\n%s*\r?\n(.+)$")
      if first and #first < 60 and not first:find("\n") and first:find("%d+%s*%%") then
        lines[#lines + 1] = { el = "hitChance", l = first, lc = W }
        desc = rest
      end
      lines[#lines + 1] = { el = "desc", l = desc, lc = GOLD_PV }
    end
    if type(petType) == "number" and not noHints then
      local s, sc = Versus(petType, true)
      local w, wc = Versus(petType, false)
      if s then lines[#lines + 1] = { el = "strong", l = s, lc = W, colL = sc } end
      if w then lines[#lines + 1] = { el = "weak", l = w, lc = W, colL = wc } end
    end
    local model = { kind = "petAbility", lines = lines, icon = icon, accent = TP.PetTypeRGB(petType) or { 1, 0.82, 0 }, id = abilityID }
    if TP.ShowIDsNow() then AddOurs(model, "id", L["TOOLTIP_PETABILITY_ID"], tostring(abilityID)) end
    return model
  end
  -- Apercu : une capacite du jeu, sinon exemple fixe
  function TP.PV.petAbility()
    local m = TP.PetAbilityModel(501)
    if m then
      -- Exemples de duree / recharge si la capacite n'en a pas (apres nom / famille)
      local pos, has = 2, {}
      for i, ln in ipairs(m.lines) do
        has[ln.el] = true
        if ln.el == "name" or ln.el == "petType" then pos = i + 1 end
      end
      if not has.duration then
        table.insert(m.lines, pos, { el = "duration", l = F(BATTLE_PET_ABILITY_MULTIROUND, 2) or "2 Round Ability", lc = W })
        pos = pos + 1
      end
      if not has.cooldown then
        table.insert(m.lines, pos, { el = "cooldown", l = F(PET_BATTLE_TURN_COOLDOWN, 3) or "Cooldown: 3 Rounds", lc = W })
      end
      return m
    end
    return { kind = "petAbility", icon = "Interface\\Icons\\INV_Misc_QuestionMark", accent = TP.PetTypeRGB(2) or { 1, 0.82, 0 }, id = 501, lines = {
      { el = "name", l = L["TTD_PV_PETABILITY"], lc = W },
      { el = "petType", l = BATTLE_PET_NAME_2 or "Dragonkin", lc = W },
      { el = "duration", l = F(BATTLE_PET_ABILITY_MULTIROUND, 2) or "2 Round Ability", lc = W },
      { el = "cooldown", l = F(PET_BATTLE_TURN_COOLDOWN, 3) or "Cooldown: 3 Rounds", lc = W },
      { el = "hitChance", l = L["TTD_PV_PETABILITY_HIT"], lc = W },
      { el = "desc", l = L["TTD_PV_PETABILITY_DESC"], lc = GOLD_PV },
    } }
  end
end

-- Concepteur : exemples des champs de pied (lignes du jeu / d'addons, prix, nombre, ID) des types Collection
function TP.PV.Footer(m)
  local has, pos = {}, #m.lines + 1
  for i, ln in ipairs(m.lines) do
    has[ln.el] = true
    if ln.el == "id" and pos > i then pos = i end
  end
  local function Add(ln) table.insert(m.lines, pos, ln); pos = pos + 1; has[ln.el] = true end
  local E = {}
  for _, el in ipairs(TP.ELEMENTS[m.kind] or {}) do E[el] = true end
  if E.other and not has.other then Add({ el = "other", l = L[m.kind == "toy" and "TTD_PV_OTHER_ITEM" or "TTD_PV_OTHER_SPELL"], lc = { 1, 1, 1 } }) end
  if E.extras and not has.extras then Add({ el = "extras", l = L["TTD_PV_EXTRAS"], lc = { 0.6, 0.8, 1 }, src = "_pv" }) end
  if E.cdLeft and not has.cdLeft then
    local at = 2
    for i, ln in ipairs(m.lines) do if ln.el == "cooldown" or ln.el == "duration" or ln.el == "petType" then at = i + 1 end end
    table.insert(m.lines, math.min(at, #m.lines + 1), { el = "cdLeft", l = F(PET_BATTLE_TURN_CURRENT_COOLDOWN, 1) or "Cooldown remaining: 1 Round", lc = { 1, 0.13, 0.13 } })
    if pos >= at then pos = pos + 1 end
  end
  local T = TTm()
  local lbl = T and T.LBL or { 0.62, 0.62, 0.62 }
  if m.kind == "toy" then
    if not has.price then Add({ el = "price", l = (SELL_PRICE or "Sell Price") .. ":", r = Money(12500) or "1g 25s", lc = { 1, 1, 1 }, rc = { 1, 1, 1 } }) end
    if not has.auction then Add({ el = "auction", l = L["TOOLTIP_AUCTION"], r = Money(3450000) or "345g", lc = { lbl[1], lbl[2], lbl[3] }, rc = { 1, 1, 1 } }) end
    if not has.count then Add({ el = "count", l = L["TOOLTIP_ITEM_COUNT"], r = string.format("1 (%s 1)", L["TOOLTIP_BAGS"]), lc = { lbl[1], lbl[2], lbl[3] }, rc = { 1, 1, 1 } }) end
  end
  if not has.id then
    local key = m.kind == "toy" and "TOOLTIP_ITEM_ID" or m.kind == "pet" and "TOOLTIP_PET_ID"
      or m.kind == "petAbility" and "TOOLTIP_PETABILITY_ID" or "TOOLTIP_SPELL_ID"
    local v = m.kind == "toy" and "54452" or (m.kind == "pet" or m.kind == "petAbility") and tostring(m.id or 39) or "59570"
    AddOurs(m, "id", L[key], v)
  end
  return m
end

-- full : un exemple pour chaque element (concepteur) ; sub : sous-type (exemple propre + champs filtres)
function TP.PreviewModel(kind, full, sub)
  kind = kind or "item"
  if sub == "recipe" then return PreviewRecipe() end
  if sub == "misc" then return PreviewMisc() end
  if sub == "npc" then return PreviewNPC() end
  if TP.IsCollection(sub or kind) and TP.PV[sub or kind] then
    local m = TP.PV[sub or kind]()
    return full and TP.PV.Footer(m) or m
  end
  if sub and TP.PV[sub] then return TP.PV[sub]() end
  local model = PREVIEWS[kind](full)
  local els = sub and TP.SubElements(kind, sub)
  if not els then return model end
  if sub == "talent" then
    local out = {}
    for _, ln in ipairs(model.lines) do
      if ln.el == "rank" then ln.l = F(TOOLTIP_TALENT_RANK, 1, 2) or "Rank 1/2" end
      if ln.el == "desc" then
        -- Talent a plusieurs rangs : en-tetes "Rang 1" / "Rang 2" (section du champ Description)
        local w = (type(RANK) == "string" and Plain(RANK) ~= "") and Plain(RANK) or "Rank"
        local wc = { 1, 1, 1 }
        out[#out + 1] = { el = "desc", l = w .. " 1", lc = wc }
        ln.l = L["TTD_PV_TALENT_DESC"]
        out[#out + 1] = ln
        out[#out + 1] = { el = "desc", l = w .. " 2", lc = wc }
        out[#out + 1] = { el = "desc", l = L["TTD_PV_TALENT_DESC"], lc = ln.lc }
      else
        out[#out + 1] = ln
      end
    end
    model.lines = out
  end
  return Keep(model, els)
end
