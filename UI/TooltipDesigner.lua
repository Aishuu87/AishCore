-- UI/TooltipDesigner.lua : concepteur d'infobulles (fenetre). Gauche : blocs du gabarit (glisser = reordonner, oeil =
-- masquer, puce de zone = en-tete / corps / pied). Centre : apercu rendu par Modules/TooltipPanel.lua (clic =
-- selection, clic droit = options rapides). Droite : reglages du bloc selectionne, ou du cadre et de l'icone.
-- Le gabarit du preset est copie dans le profil (tooltips.designTemplates.<type>) a la premiere modification.
-- Notes : docs/TOOLTIP_DESIGNER.md.
local addonName, ns = ...
local L     = ns.L
local SW    = ns.SharedWidgets
local Theme = ns.Theme

local TD = {}
ns.TooltipDesigner = TD

local WHITE = "Interface\\Buttons\\WHITE8x8"

-- Pixel perfect : n pixels de l'ecran dans les unites de la region (echelle effective comprise), texture calee
-- sur la grille des pixels (traits fins nets, meme epaisseur partout)
local function PX(region, n)
  local f = (PixelUtil and PixelUtil.GetPixelToUIUnitFactor and PixelUtil.GetPixelToUIUnitFactor()) or 1
  local es = region and region.GetEffectiveScale and region:GetEffectiveScale() or 1
  if not es or es <= 0 then es = 1 end
  return (n or 1) * f / es
end
-- Pastille ON/OFF aux couleurs des interrupteurs de modules (Decorations A + Lueur des Couleurs Thematiques)
local function ThemeColor(key)
  local CLR = ns.Modules and ns.Modules.Colors
  return CLR and CLR.Get and CLR.Get(key) or nil
end
local function DotToggle(parent, size)
  return SW.CreateDotToggle(parent, size, function() return ThemeColor("powerdotsa") end,
    function() return ThemeColor("glow") end)
end
local function Crisp(t)
  if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(true) end
  if t.SetTexelSnappingBias then t:SetTexelSnappingBias(0) end
  return t
end
local WIN_W, WIN_H = 1340, 700
local LIST_W, INSP_W = 250, 520
local ROW_H, ROW_STEP = 24, 26
local ZOOM = 1.25
local PV_MARGIN = 70   -- marge autour de l'apercu dans la scene (bord + fond qui deborde du cadre)

local function TPm() return ns.TooltipPanel end
local function DB()
  ns.DB = ns.DB or {}
  ns.DB.tooltips = ns.DB.tooltips or {}
  return ns.DB.tooltips
end
local function Accent()
  local a = Theme and Theme.accent or { 1, 0.82, 0.2 }
  return a[1], a[2], a[3]
end

-------------------------------------------------------------------------------------------------------------------
-- Animations : proprietes qui tendent vers leur cible (ease-out exponentiel), obj:_Apply() a chaque image
-------------------------------------------------------------------------------------------------------------------
local active = {}
local tw = CreateFrame("Frame")
tw:Hide()
tw:SetScript("OnUpdate", function(self, dt)
  local k = 1 - math.exp(-dt * 16)
  for obj in pairs(active) do
    local busy = false
    for _, t in pairs(obj._tw) do
      if t.v ~= t.to then
        local d = t.to - t.v
        if math.abs(d) < 0.003 then t.v = t.to else t.v = t.v + d * k; busy = true end
      end
    end
    obj:_Apply()
    if not busy then active[obj] = nil end
  end
  if not next(active) then self:Hide() end
end)
local function Go(obj, prop, to)
  obj._tw = obj._tw or {}
  local t = obj._tw[prop]
  if not t then t = { v = to }; obj._tw[prop] = t end
  t.to = to
  active[obj] = true
  tw:Show()
end
local function Snap(obj, prop, v)
  obj._tw = obj._tw or {}
  obj._tw[prop] = { v = v, to = v }
end
local function V(obj, prop, def)
  local t = obj._tw and obj._tw[prop]
  if t then return t.v end
  return def
end

-------------------------------------------------------------------------------------------------------------------
-- Gabarit en cours
-------------------------------------------------------------------------------------------------------------------
local S = { kind = "item", sel = nil, cache = {}, sub = {} }
local win

-- Tous les elements du type presents dans la liste (ceux absents du gabarit ajoutes a la fin du corps)
local function Augment(tpl, kind)
  tpl.blocks = tpl.blocks or {}
  tpl.frame = tpl.frame or {}
  tpl.icon = tpl.icon or {}
  -- Elements ajoutes dans une version recente (rang, macro, cout / portee / incantation / recharge) : inseres sous
  -- leur voisin naturel ; elements remplaces (ancien "values") retires
  local P = TPm()
  if P.WithDefaults then
    local nb = P.WithDefaults(tpl.blocks, kind)
    wipe(tpl.blocks)
    for i, b in ipairs(nb) do tpl.blocks[i] = b end
  end
  -- Separateurs : ancienne "marge" -> espace avant / apres
  for _, b in ipairs(tpl.blocks) do
    if b.divider and b.margin then
      b.spaceBefore = b.spaceBefore or b.margin
      b.spaceAfter = b.spaceAfter or b.margin
      b.margin = nil
    end
  end
  local have = {}
  for _, b in ipairs(tpl.blocks) do if b.el then have[b.el] = true end end
  for _, el in ipairs(P.ELEMENTS[kind] or {}) do
    if not have[el] then tpl.blocks[#tpl.blocks + 1] = { el = el } end
  end
  return tpl
end

local CurSub
-- Sous-type Recettes : vue sur sa propre disposition (reglages des champs partages, cf. TP.RecipeView)
local function View(tpl, kind)
  if kind == "item" and CurSub and CurSub() == "recipe" and TPm().RecipeView then return TPm().RecipeView(tpl) end
  return tpl
end

local function Working0(kind)
  local db = DB()
  local own = db.designTemplates and db.designTemplates[kind]
  if type(own) == "table" and type(own.blocks) == "table" then return Augment(own, kind), true end
  local key = (db.designPreset or "aish") .. ":" .. kind
  if not S.cache[key] then S.cache[key] = Augment(TPm().Copy(TPm().Preset(kind) or { blocks = {} }), kind) end
  return S.cache[key], false
end

local function Working(kind)
  local tpl, own = Working0(kind)
  return View(tpl, kind), own
end

local function Editable0(kind)
  local db = DB()
  db.designTemplates = db.designTemplates or {}
  local own = db.designTemplates[kind]
  if not (type(own) == "table" and type(own.blocks) == "table") then
    own = Augment(TPm().Copy(TPm().Preset(kind) or { blocks = {} }), kind)
    db.designTemplates[kind] = own
  end
  return own
end

local function Editable(kind) return View(Editable0(kind), kind) end

local function Sel()
  if not S.sel then return nil end
  local tpl = Working(S.kind)
  if S.sel == 0 then return nil, tpl end
  return tpl.blocks[S.sel], tpl
end

local function BlockLabel(b)
  if not b then return L["TTD_FRAME"] end
  if b.divider == "columns" then return "|| " .. L["TTD_DIV_COLS"] .. " ||" end
  if b.divider then
    return "-- " .. (b.divider == "line" and L["TTD_DIV_LINE"] or b.divider == "fade" and L["TTD_DIV_FADE"] or L["TTD_DIV_SPACE"]) .. " --"
  end
  return TPm().ElementLabel(b.el)
end

local ZONE_LABEL = { header = "TTD_ZONE_HEADER", body = "TTD_ZONE_BODY", footer = "TTD_ZONE_FOOTER" }
local ZONE_COLOR = { header = { 1, 0.82, 0.2 }, body = { 0.6, 0.75, 1 }, footer = { 0.65, 0.65, 0.65 } }
local NEXT_ZONE = { header = "body", body = "footer", footer = "header" }

-------------------------------------------------------------------------------------------------------------------
-- Modification
-------------------------------------------------------------------------------------------------------------------
local Changed, NewRowLater
local list, rows, stage, holder, panel, overlays, insp, tabs, cbKind = nil, {}, nil, nil, nil, {}, nil, {}, nil
local RenderPreview, RebuildList, RefreshInspector

-- Modifie le bloc selectionne (ou le cadre : field = "frame" / "icon")
local function SetProp(key, v, field)
  local tpl = Editable(S.kind)
  if S.sel == 0 or field then
    local t = tpl[field or "frame"]
    t[key] = v
  else
    local b = tpl.blocks[S.sel]
    if not b then return end
    b[key] = v
    if key == "zone" or key == "divider" then
      -- Colonnes changees de zone : leurs champs suivent
      if b.divider == "columns" and key == "zone" then
        for _, k in ipairs(TD.ColMembers and TD.ColMembers(tpl, S.sel) or {}) do tpl.blocks[k].zone = v end
      end
      if TD.NormalizeCols then TD.NormalizeCols(tpl) end
      Changed(true)
      return
    end
  end
  Changed()
end

local ZONES = { "header", "body", "footer" }

-- Sous-type affiche (Equipement / Recettes...) : filtre l'apercu et la liste, le gabarit reste commun
CurSub = function()
  local subs = TPm().SUBTYPES and TPm().SUBTYPES[S.kind]
  if not subs or not subs[1] then return nil end
  local cur = S.sub[S.kind]
  for _, t in ipairs(subs) do if t.key == cur then return cur end end
  return subs[1].key
end
local function InSub(b)
  if not b or not b.el then return true end   -- separateurs : toujours listes
  local els = TPm().SubElements and TPm().SubElements(S.kind, CurSub())
  return not els or els[b.el] == true
end

-- Liste affichee : en-tete de zone puis ses blocs (ordre du gabarit), pour les 3 zones. skip = bloc exclu (glisse)
local function DisplayList(tpl, skip)
  local out = {}
  for _, z in ipairs(ZONES) do
    out[#out + 1] = { z = z }
    for i, b in ipairs(tpl.blocks) do
      if i ~= skip and (b.zone or "body") == z and InSub(b) then
        out[#out + 1] = { i = i }
        -- Recettes : champs de l'objet cree, en retrait sous "Objet cree" (afficher / masquer chacun)
        if tpl._recipe and b.el == "recipeItem" then
          for _, c in ipairs(TPm().RECIPE_SUBS or {}) do out[#out + 1] = { c = c, p = i } end
        end
      end
    end
  end
  return out
end

-- Deplace le bloc "from" dans la zone "zone", a la position "pos" parmi les blocs de cette zone (sans lui).
-- Le gabarit est range par zone ; les lignes de la liste suivent leur bloc (elles glissent a leur nouvelle place).
-- Colonnes : un champ en fait partie s'il suit le bloc colonnes ou un autre de ses champs, dans la meme zone
local function NormalizeCols(tpl)
  local inGroup, gz = false, nil
  for _, x in ipairs(tpl.blocks) do
    local z = x.zone or "body"
    if x.divider == "columns" then inGroup, gz = true, z
    elseif x.inCols and not x.divider and inGroup and z == gz then -- reste dans le groupe
    else
      if x.inCols then x.inCols = nil end
      inGroup = false
    end
  end
end
TD.NormalizeCols = NormalizeCols

-- Champs d'un bloc colonnes (indices qui le suivent)
local function ColMembers(tpl, i)
  local out = {}
  if not (tpl.blocks[i] and tpl.blocks[i].divider == "columns") then return out end
  local k = i + 1
  while tpl.blocks[k] and tpl.blocks[k].inCols do out[#out + 1] = k; k = k + 1 end
  return out
end
TD.ColMembers = ColMembers

local function MoveToZone(from, zone, pos)
  local tpl = Editable(S.kind)
  local n = #tpl.blocks
  if not tpl.blocks[from] then return end
  local nCarry = #ColMembers(tpl, from)   -- un bloc colonnes emporte ses champs
  local b = table.remove(tpl.blocks, from)
  local r = rows[from + 1]
  table.remove(rows, from + 1)
  local carry, carryRows = {}, {}
  for k = 1, nCarry do
    carry[k] = table.remove(tpl.blocks, from)
    carryRows[k] = rows[from + 1]
    table.remove(rows, from + 1)
  end
  local groups, grows = { header = {}, body = {}, footer = {} }, { header = {}, body = {}, footer = {} }
  for i, x in ipairs(tpl.blocks) do
    local z = x.zone or "body"
    groups[z][#groups[z] + 1] = x
    grows[z][#grows[z] + 1] = rows[i + 1] or false
  end
  local extra = {}
  for i = n + 1 - nCarry, #rows do extra[#extra + 1] = rows[i] end
  pos = math.max(1, math.min(#groups[zone] + 1, pos or (#groups[zone] + 1)))
  table.insert(groups[zone], pos, b)
  table.insert(grows[zone], pos, r or false)
  b.zone = (zone ~= "body") and zone or nil
  for k, cb in ipairs(carry) do
    cb.zone = b.zone
    table.insert(groups[zone], pos + k, cb)
    table.insert(grows[zone], pos + k, carryRows[k] or false)
  end
  local frameRow = rows[1]
  wipe(tpl.blocks)
  wipe(rows)
  rows[1] = frameRow
  for _, z in ipairs(ZONES) do
    for k, x in ipairs(groups[z]) do
      tpl.blocks[#tpl.blocks + 1] = x
      if x == b then S.sel = #tpl.blocks end
      rows[#rows + 1] = grows[z][k] or NewRowLater()
    end
  end
  for _, x in ipairs(extra) do rows[#rows + 1] = x end
  -- Depose juste apres un bloc colonnes ou l'un de ses champs : entre dans les colonnes ; ailleurs : en sort
  if not b.divider then
    local prev = tpl.blocks[S.sel - 1]
    b.inCols = (prev and (prev.zone or "body") == zone and (prev.divider == "columns" or prev.inCols)) and true or nil
  end
  NormalizeCols(tpl)
  Changed(true)
end

-- Monter / descendre d'un cran dans la liste affichee (passe a la zone voisine aux extremites)
local function Step(dir)
  if not (S.sel and S.sel > 0) then return end
  local tpl = Working(S.kind)
  local b = tpl.blocks[S.sel]
  if not b then return end
  local z = b.zone or "body"
  local inZone, p = {}, 1
  for i, x in ipairs(tpl.blocks) do
    if (x.zone or "body") == z then
      inZone[#inZone + 1] = i
      if i == S.sel then p = #inZone end
    end
  end
  local zi = (z == "header" and 1) or (z == "footer" and 3) or 2
  if dir < 0 then
    if p > 1 then return MoveToZone(S.sel, z, p - 1) end
    if zi > 1 then return MoveToZone(S.sel, ZONES[zi - 1], 999) end
  else
    if p < #inZone then return MoveToZone(S.sel, z, p + 1) end
    if zi < 3 then return MoveToZone(S.sel, ZONES[zi + 1], 1) end
  end
end

local function AddDivider(kind)
  local tpl = Editable(S.kind)
  local at = (S.sel and S.sel > 0) and (S.sel + 1) or (#tpl.blocks + 1)
  local ref = tpl.blocks[at - 1]
  local d = { divider = kind, zone = ref and ref.zone or nil, spaceBefore = kind == "space" and 4 or 6,
    spaceAfter = kind == "space" and 4 or 6 }
  if kind == "line" then d.color = { 1, 1, 1, 0.15 } end
  if kind == "columns" then d.colDivider, d.colPad = "line", 4 end
  table.insert(tpl.blocks, at, d)
  S.sel = at
  NormalizeCols(tpl)
  Changed(true)
end

-- Copie du trait selectionne (meme style), placee juste en dessous ; pas les colonnes (prendraient leurs champs)
local function DeepCopy(v)
  if type(v) ~= "table" then return v end
  local t = {}
  for k, x in pairs(v) do t[k] = DeepCopy(x) end
  return t
end
local function DuplicateSel()
  local b = Sel()
  if not (b and b.divider and b.divider ~= "columns") then return end
  local tpl = Editable(S.kind)
  table.insert(tpl.blocks, S.sel + 1, DeepCopy(b))
  S.sel = S.sel + 1
  NormalizeCols(tpl)
  Changed(true)
end

local function DeleteSel()
  local b = Sel()
  if not (b and b.divider) then return end
  local tpl = Editable(S.kind)
  table.remove(tpl.blocks, S.sel)
  S.sel = nil
  NormalizeCols(tpl)   -- colonnes supprimees : leurs champs redeviennent des lignes
  Changed(true)
end

-------------------------------------------------------------------------------------------------------------------
-- Fenetre
-------------------------------------------------------------------------------------------------------------------

local function MakeBtn(parent, text, w, onClick)
  local b = SW.CreateActionBtn(parent, text, w)
  b:SetScript("OnClick", onClick)
  return b
end

-- Onglets de type
local KIND_TABS = { { "item", "TTD_TAB_ITEM" }, { "spell", "TTD_TAB_SPELL" }, { "unit", "TTD_TAB_UNIT" }, { "collection", "TTD_TAB_COLLECTION" } }
local function RefreshTabs()
  local r, g, b = Accent()
  for kind, t in pairs(tabs) do
    local on = kind == S.kind or (kind == "collection" and TPm().IsCollection(S.kind))
    t:SetBackdropBorderColor(on and r or 0.3, on and g or 0.3, on and b or 0.35, on and 1 or 0.8)
    t._lbl:SetTextColor(on and r or 0.85, on and g or 0.85, on and b or 0.85)
  end
  if cbKind then cbKind:SetChecked(DB()[TPm().ENABLE_KEY[S.kind]] == true) end
end

-------------------------------------------------------------------------------------------------------------------
-- Liste des blocs
-------------------------------------------------------------------------------------------------------------------
local drag

local function RowY(i) return -(i * ROW_STEP) end   -- ligne 0 = cadre et icone

local function ApplyRow(self)
  self:ClearAllPoints()
  self:SetPoint("TOPLEFT", list, "TOPLEFT", self._ind or 0, V(self, "y", 0))
  self:SetAlpha(V(self, "a", 1))
  self.hl:SetAlpha(V(self, "h", 0))
end

local function StyleRow(row)
  local tpl = Working(S.kind)
  local b = row.idx > 0 and tpl.blocks[row.idx] or nil
  row.lbl:SetText(BlockLabel(b))
  local hidden = b and b.hidden
  row.lbl:SetTextColor(hidden and 0.45 or (b and b.divider and 0.7 or 0.92), hidden and 0.45 or (b and b.divider and 0.7 or 0.92),
    hidden and 0.45 or (b and b.divider and 0.7 or 0.92))
  -- Champ dans des colonnes : decale vers la droite (sous-partie du bloc colonnes)
  local ind = (b and b.inCols) and 14 or 0
  if row._ind ~= ind then
    row._ind = ind
    row:SetWidth(LIST_W - 14 - ind)
    row:_Apply()
  end
  if b then
    -- Zone : couleur de la pastille (en-tete or, corps bleu, pied gris), plus de libelle
    local z = b.zone or "body"
    row.zone:SetText("")
    row.zoneBtn:Hide()
    row.eye:Show()
    if row.eye:GetValue() ~= (not hidden) or row._zc ~= z then row._zc = z; row.eye:SetValue(not hidden) end
    row.grip:Show()
  else
    row.zoneBtn:Hide()
    row.eye:Hide()
    row.grip:Hide()
  end
  local selected = S.sel == row.idx
  local r, g, bb = Accent()
  row.sel:SetVertexColor(r, g, bb, 1)
  row.sel:SetShown(selected)
  row.bg:SetColorTexture(selected and 0.16 or 0.08, selected and 0.15 or 0.08, selected and 0.12 or 0.1, 0.9)
end

local function Select(idx)
  S.sel = idx
  for _, row in ipairs(rows) do if row:IsShown() then StyleRow(row) end end
  RefreshInspector(true)
  RenderPreview()
end

local function NewRow()
  local row = CreateFrame("Button", nil, list)
  row:SetSize(LIST_W - 14, ROW_H)
  row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  row.bg = row:CreateTexture(nil, "BACKGROUND")
  row.bg:SetAllPoints()
  row.hl = row:CreateTexture(nil, "BORDER")
  row.hl:SetAllPoints()
  row.hl:SetColorTexture(1, 1, 1, 0.08)
  row.hl:SetAlpha(0)
  row.sel = row:CreateTexture(nil, "ARTWORK")
  row.sel:SetTexture(WHITE)
  row.sel:SetPoint("TOPLEFT")
  row.sel:SetPoint("BOTTOMLEFT")
  Crisp(row.sel):SetWidth(PX(row, 2))
  -- Poignee (6 points)
  row.grip = CreateFrame("Frame", nil, row)
  -- Points de 2 x 2 pixels d'ecran, espaces de 3 pixels (nets a toute echelle d'interface)
  local u = PX(row, 1)
  row.grip:SetSize(7 * u, 12 * u)
  row.grip:SetPoint("LEFT", row, "LEFT", 6, 0)
  for i = 0, 5 do
    local d = Crisp(row.grip:CreateTexture(nil, "ARTWORK"))
    d:SetColorTexture(0.6, 0.6, 0.6, 0.85)
    d:SetSize(2 * u, 2 * u)
    d:SetPoint("TOPLEFT", row.grip, "TOPLEFT", (i % 2) * 5 * u, -math.floor(i / 2) * 5 * u)
  end
  -- Pastille ON/OFF (meme interrupteur que les modules du GUI) : afficher / masquer l'element
  row.eye = SW.CreateDotToggle(row, 11, function()
    local bb = Working(S.kind).blocks[row.idx]
    return ZONE_COLOR[(bb and bb.zone) or "body"]
  end, function()
    local bb = Working(S.kind).blocks[row.idx]
    return ZONE_COLOR[(bb and bb.zone) or "body"]
  end)
  row.eye:SetPoint("LEFT", row, "LEFT", 16, 0)
  row.eye.onChanged = function(on)
    local tpl = Editable(S.kind)
    local b = tpl.blocks[row.idx]
    if b then b.hidden = (not on) or nil; Changed() end
  end
  row.lbl = row:CreateFontString(nil, "OVERLAY")
  row.lbl:SetFont(ns.Media.fontGui, 11)
  row.lbl:SetPoint("LEFT", row, "LEFT", 42, 0)
  row.lbl:SetPoint("RIGHT", row, "RIGHT", -62, 0)
  row.lbl:SetJustifyH("LEFT")
  row.lbl:SetWordWrap(false)
  -- Zone : clic = suivante
  row.zoneBtn = CreateFrame("Button", nil, row)
  row.zoneBtn:SetSize(56, ROW_H)
  row.zoneBtn:SetPoint("RIGHT", row, "RIGHT", -4, 0)
  row.zone = row.zoneBtn:CreateFontString(nil, "OVERLAY")
  row.zone:SetFont(ns.Media.fontGui, 9)
  row.zone:SetPoint("RIGHT")
  row.zoneBtn:SetScript("OnClick", function()
    local tpl = Editable(S.kind)
    local b = tpl.blocks[row.idx]
    if b then b.zone = NEXT_ZONE[b.zone or "body"]; if b.zone == "body" then b.zone = nil end; Changed() end
  end)
  row._Apply = ApplyRow
  row:SetScript("OnEnter", function(self) Go(self, "h", 1) end)
  row:SetScript("OnLeave", function(self) Go(self, "h", 0) end)
  row:SetScript("OnMouseDown", function(self, btn)
    if btn ~= "LeftButton" or self.idx == 0 then return end
    local _, cy = GetCursorPosition()
    drag = { row = self, from = self.idx, y0 = cy / list:GetEffectiveScale(), moved = false }
  end)
  row:SetScript("OnClick", function(self, btn)
    if drag and drag.moved then return end
    drag = nil
    Select(self.idx)
    if btn == "RightButton" and self.idx > 0 then TD.QuickMenu() end
  end)
  return row
end
NewRowLater = function() local r = NewRow(); r:Hide(); return r end

-- Titres de zone de la liste (En-tete / Corps / Pied) : deposer un bloc sous un titre le range dans cette zone
local zoneRows = {}
local function ApplyZoneRow(self)
  self:ClearAllPoints()
  self:SetPoint("TOPLEFT", list, "TOPLEFT", 0, V(self, "y", 0))
  self:SetAlpha(V(self, "a", 1))
end
local function ZoneRow(z)
  local f = zoneRows[z]
  if f then return f end
  f = CreateFrame("Frame", nil, list)
  f:SetSize(LIST_W - 14, ROW_H)
  local zc = ZONE_COLOR[z]
  f.lbl = f:CreateFontString(nil, "OVERLAY")
  f.lbl:SetFont(ns.Media.fontGui, 10)
  f.lbl:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 6, 5)
  f.lbl:SetTextColor(zc[1], zc[2], zc[3])
  f.lbl:SetText(L[ZONE_LABEL[z]]:upper())
  f.line = f:CreateTexture(nil, "ARTWORK")
  f.line:SetTexture(WHITE)
  f.line:SetPoint("LEFT", f.lbl, "RIGHT", 8, 0)
  f.line:SetPoint("RIGHT", f, "RIGHT", -4, 0)
  Crisp(f.line):SetHeight(PX(f, 1))
  f.line:SetVertexColor(zc[1], zc[2], zc[3], 0.35)
  f._Apply = ApplyZoneRow
  zoneRows[z] = f
  return f
end

-- Place les entrees de la liste affichee ; gapAt = position laissee libre (glisser), skipRow = ligne glissee
-- Champ de l'objet cree (recettes) : ligne en retrait, pastille = afficher / masquer ce champ dans l'objet cree
local childRows = {}
local function RecipeItemBlock()
  for _, b in ipairs(Working(S.kind).blocks) do if b.el == "recipeItem" then return b end end
end
local function ChildRow(c)
  local f = childRows[c]
  if not f then
    f = CreateFrame("Frame", nil, list)
    f._ind = 18
    f:SetSize(LIST_W - 14 - 18, ROW_H)
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.06, 0.06, 0.08, 0.9)
    f.hl = f:CreateTexture(nil, "BORDER")
    f.hl:SetAllPoints()
    f.hl:SetColorTexture(1, 1, 1, 0.08)
    f.hl:SetAlpha(0)
    f.eye = SW.CreateDotToggle(f, 11, function() return ZONE_COLOR.body end, function() return ZONE_COLOR.body end)
    f.eye:SetPoint("LEFT", f, "LEFT", 6, 0)
    f.eye.onChanged = function(on)
      local tpl = Editable(S.kind)
      for _, b in ipairs(tpl.blocks) do
        if b.el == "recipeItem" then
          local h = type(b.subHide) == "table" and b.subHide or {}
          h[c] = (not on) or nil
          b.subHide = next(h) and h or nil
          Changed()
          break
        end
      end
    end
    f.lbl = f:CreateFontString(nil, "OVERLAY")
    f.lbl:SetFont(ns.Media.fontGui, 10)
    f.lbl:SetPoint("LEFT", f, "LEFT", 30, 0)
    f.lbl:SetPoint("RIGHT", f, "RIGHT", -6, 0)
    f.lbl:SetJustifyH("LEFT")
    f.lbl:SetWordWrap(false)
    f.lbl:SetText(TPm().ElementLabel(c))
    f._Apply = ApplyRow
    childRows[c] = f
  end
  local rb = RecipeItemBlock()
  local off = rb and type(rb.subHide) == "table" and rb.subHide[c]
  if f.eye:GetValue() ~= (not off) then f.eye:SetValue(not off) end
  local v = off and 0.45 or 0.8
  f.lbl:SetTextColor(v, v, v)
  return f
end

local function LayoutList(disp, gapAt, skipRow, snapNew)
  for k, e in ipairs(disp) do
    local slot = k + ((gapAt and k >= gapAt) and 1 or 0)
    local f = e.z and ZoneRow(e.z) or (e.c and ChildRow(e.c)) or rows[e.i + 1]
    if f and f ~= skipRow then
      if snapNew and not f:IsShown() then
        Snap(f, "y", RowY(slot)); Snap(f, "a", 0); Snap(f, "h", 0)
        f:Show()
        f:_Apply()
        Go(f, "a", 1)
      else
        Go(f, "y", RowY(slot))
      end
    end
  end
end

-- Glisser : la ligne suit le curseur, les autres s'ecartent ; relache = deplacement (zone comprise)
local function DragTick()
  if not drag then return end
  if not IsMouseButtonDown("LeftButton") then
    local d = drag
    drag = nil
    if d.moved then
      Snap(d.row, "a", 1)
      d.row:SetFrameLevel(list:GetFrameLevel() + 1)
      if d.zone then MoveToZone(d.from, d.zone, d.pos) else RebuildList() end
    end
    return
  end
  local _, cy = GetCursorPosition()
  local y = cy / list:GetEffectiveScale()
  if not drag.moved and math.abs(y - drag.y0) > 4 then
    drag.moved = true
    drag.row:SetFrameLevel(list:GetFrameLevel() + 20)
    Go(drag.row, "a", 0.85)
  end
  if not drag.moved then return end
  local rel = list:GetTop() - y   -- distance depuis le haut de la liste
  local disp = DisplayList(Working(S.kind), drag.from)
  -- Insertion avant l'entree t (jamais au-dessus du premier titre de zone)
  local t = math.max(2, math.min(#disp + 1, math.floor(rel / ROW_STEP + 0.5)))
  -- Rang dans la zone parmi tous ses blocs (ceux masques par le sous-type compris)
  local zp, cnt = {}, {}
  local carried = {}
  for _, k in ipairs(ColMembers(Working(S.kind), drag.from)) do carried[k] = true end
  for i, b in ipairs(Working(S.kind).blocks) do
    if i ~= drag.from and not carried[i] then
      local z = b.zone or "body"
      cnt[z] = (cnt[z] or 0) + 1
      zp[i] = cnt[z]
    end
  end
  local zone, pos = "header", 1
  for k = 1, t - 1 do
    local e = disp[k]
    if e.z then zone, pos = e.z, 1 elseif e.i then pos = (zp[e.i] or pos) + 1 end
  end
  drag.zone, drag.pos = zone, pos
  Snap(drag.row, "y", -(rel - ROW_H / 2))
  drag.row:_Apply()
  LayoutList(disp, t, drag.row, false)
end

RebuildList = function()
  if not list then return end
  local tpl = Working(S.kind)
  local n = #tpl.blocks
  -- Ligne 0 : cadre et icone
  local fr = rows[1]
  if not fr then fr = NewRow(); fr:Hide(); rows[1] = fr end
  for i = 0, n do
    local row = rows[i + 1]
    if not row then row = NewRowLater(); rows[i + 1] = row end
    row.idx = i
    StyleRow(row)
  end
  if not fr:IsShown() then
    Snap(fr, "y", RowY(0)); Snap(fr, "a", 0); Snap(fr, "h", 0)
    fr:Show(); fr:_Apply(); Go(fr, "a", 1)
  end
  local disp = DisplayList(tpl)
  local usedC = {}
  for _, e in ipairs(disp) do if e.c then usedC[e.c] = true end end
  for c, f in pairs(childRows) do if not usedC[c] then f:Hide() end end
  LayoutList(disp, nil, nil, true)
  for i = n + 2, #rows do rows[i]:Hide() end
  for i = 1, n do
    if rows[i + 1] and not InSub(tpl.blocks[i]) then rows[i + 1]:Hide() end
  end
  list:SetHeight((#disp + 1) * ROW_STEP + 4)
end

-------------------------------------------------------------------------------------------------------------------
-- Apercu : rendu du gabarit + zones cliquables
-------------------------------------------------------------------------------------------------------------------
local function OverlayApply(self)
  self.hl:SetAlpha(V(self, "h", 0) * 0.16)
  local s = V(self, "s", 0)
  for _, e in ipairs(self.edges) do e:SetAlpha(s) end
end


-------------------------------------------------------------------------------------------------------------------
-- Glisser un element directement dans l'apercu : aimante avant / apres une ligne, ou a sa droite (meme ligne) ;
-- la zone suit la cible (un element du pied remonte dans l'en-tete y passe)
-------------------------------------------------------------------------------------------------------------------
local pvDrag
local pvMark, pvGhost

local function PvCursor()
  local x, y = GetCursorPosition()
  local s = panel:GetEffectiveScale()
  local l, t = panel:GetLeft(), panel:GetTop()
  if not (l and t) then return end
  return x / s - l, t - y / s
end

-- Cible sous le curseur : zone cliquable la plus proche (hors element deplace) -> { o, mode = before|after|inline }
local function PvTarget(cx, cy)
  local best, bestD
  for _, o in ipairs(overlays) do
    if o:IsShown() and o.idx and o.idx > 0 and o.idx ~= pvDrag.idx and o.bx then
      local bx = o.bx
      local d = 0
      if cy < bx.y1 then d = bx.y1 - cy elseif cy > bx.y2 then d = cy - bx.y2 end
      if cx < bx.x1 then d = d + (bx.x1 - cx) * 0.25 elseif cx > bx.x2 then d = d + (cx - bx.x2) * 0.25 end
      if not bestD or d < bestD then best, bestD = o, d end
    end
  end
  if not best then return end
  local bx = best.bx
  local mode
  -- Moitie droite d'une ligne seule (hauteur d'une ligne) : a droite, sur la meme ligne
  if cy >= bx.y1 and cy <= bx.y2 and (bx.y2 - bx.y1) < 22 and cx > bx.x1 + (bx.x2 - bx.x1) * 0.6 then
    mode = "inline"
  elseif cy < (bx.y1 + bx.y2) / 2 then
    mode = "before"
  else
    mode = "after"
  end
  return { o = best, mode = mode }
end

local function PvShowMark(tg)
  if not pvMark then
    pvMark = Crisp(panel:CreateTexture(nil, "OVERLAY", nil, 7))
    pvMark:SetTexture(WHITE)
  end
  if not tg then pvMark:Hide(); return end
  local r, g, b = Accent()
  pvMark:SetVertexColor(r, g, b, 1)
  pvMark:ClearAllPoints()
  local bx = tg.o.bx
  local u = PX(panel, 2)
  if tg.mode == "inline" then
    pvMark:SetSize(u, math.max(8, bx.y2 - bx.y1))
    pvMark:SetPoint("TOPLEFT", panel, "TOPLEFT", bx.x2 + 2, -bx.y1)
  else
    local yy = (tg.mode == "before") and (bx.y1 - 1) or (bx.y2 + 1)
    pvMark:SetSize(math.max(20, (panel.contentW or 200)), u)
    pvMark:SetPoint("TOPLEFT", panel, "TOPLEFT", panel.pad or 12, -yy)
  end
  pvMark:Show()
end

local function PvGhost(text)
  if not pvGhost then
    pvGhost = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    pvGhost:SetFrameStrata("TOOLTIP")
    if ns.SetPixelBackdrop then ns.SetPixelBackdrop(pvGhost, 1, WHITE) end
    pvGhost:SetBackdropColor(0.05, 0.05, 0.07, 0.92)
    pvGhost.t = pvGhost:CreateFontString(nil, "OVERLAY")
    pvGhost.t:SetFont(ns.Media.fontGui, 11, "")
    pvGhost.t:SetPoint("CENTER")
  end
  local r, g, b = Accent()
  pvGhost:SetBackdropBorderColor(r, g, b, 1)
  pvGhost.t:SetText(text or "")
  pvGhost:SetSize(pvGhost.t:GetStringWidth() + 16, 20)
  pvGhost:Show()
end

local function PvTick()
  if not pvDrag then return end
  if not IsMouseButtonDown("LeftButton") then return end
  local cx, cy = PvCursor()
  if not cx then return end
  if not pvDrag.moved then
    if math.abs(cx - pvDrag.x0) + math.abs(cy - pvDrag.y0) < 5 then return end
    pvDrag.moved = true
    PvGhost(pvDrag.label)
  end
  local x, y = GetCursorPosition()
  local us = UIParent:GetEffectiveScale()
  pvGhost:ClearAllPoints()
  pvGhost:SetPoint("BOTTOMLEFT", UIParent, "BOTTOMLEFT", x / us + 14, y / us - 10)
  pvDrag.target = PvTarget(cx, cy)
  PvShowMark(pvDrag.target)
end

local function PvDrop()
  local d = pvDrag
  pvDrag = nil
  if pvGhost then pvGhost:Hide() end
  if pvMark then pvMark:Hide() end
  if not (d and d.moved and d.target) then return false end
  local tpl = Editable(S.kind)
  local b = tpl.blocks[d.idx]
  local tb = tpl.blocks[d.target.o.idx]
  if not (b and tb) or b == tb then return true end
  local zone = tb.zone or "body"
  -- Position dans la zone cible, l'element deplace mis de cote
  local pos = 0
  for _, x in ipairs(tpl.blocks) do
    if x ~= b and (x.zone or "body") == zone then
      pos = pos + 1
      if x == tb then break end
    end
  end
  if d.target.mode == "before" then pos = pos else pos = pos + 1 end
  b.sameLine = (d.target.mode == "inline") or nil
  -- L'element qui suivait sur la meme ligne la cible reste colle a elle (on s'intercale avant lui, sur sa ligne)
  MoveToZone(d.idx, zone, pos)
  return true
end

local function NewOverlay()
  local o = CreateFrame("Button", nil, panel)
  o:RegisterForClicks("LeftButtonUp", "RightButtonUp")
  o.hl = o:CreateTexture(nil, "OVERLAY")
  o.hl:SetAllPoints()
  o.hl:SetColorTexture(1, 1, 1, 1)
  o.edges = {}
  for i = 1, 4 do
    local e = Crisp(o:CreateTexture(nil, "OVERLAY"))
    e:SetTexture(WHITE)
    o.edges[i] = e
  end
  o.edges[1]:SetPoint("TOPLEFT"); o.edges[1]:SetPoint("TOPRIGHT")
  o.edges[2]:SetPoint("BOTTOMLEFT"); o.edges[2]:SetPoint("BOTTOMRIGHT")
  o.edges[3]:SetPoint("TOPLEFT"); o.edges[3]:SetPoint("BOTTOMLEFT")
  o.edges[4]:SetPoint("TOPRIGHT"); o.edges[4]:SetPoint("BOTTOMRIGHT")
  o._Apply = OverlayApply
  o:SetScript("OnEnter", function(self)
    Go(self, "h", 1)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 8, 0)
    GameTooltip:SetText(self.label or "", 1, 1, 1)
    GameTooltip:AddLine(L["TTD_HINT_SHORT"], 0.7, 0.7, 0.7, true)
    GameTooltip:Show()
  end)
  o:SetScript("OnLeave", function(self) Go(self, "h", 0); GameTooltip:Hide() end)
  o:SetScript("OnMouseDown", function(self, btn)
    if btn ~= "LeftButton" or not self.idx or self.idx <= 0 then return end
    local cx, cy = PvCursor()
    if not cx then return end
    pvDrag = { idx = self.idx, x0 = cx, y0 = cy, label = self.label }
  end)
  o:SetScript("OnMouseUp", function(self, btn)
    if btn == "LeftButton" and pvDrag then
      if PvDrop() then self._dropped = true end
    end
  end)
  o:SetScript("OnClick", function(self, btn)
    if self._dropped then self._dropped = nil; return end
    Select(self.idx)
    if btn == "RightButton" and self.idx > 0 then TD.QuickMenu() end
  end)
  return o
end

-- Capture d'ecran du fond (ApplyPreviewScreen) : niveau fixe pose a la construction, elle restait au-dessus du
-- panneau quand la fenetre changeait de niveau (premier plan au clic). Recalee sous le support.
local lastBase
function TD.Relevel(force)
  if not (stage and holder and panel) then return end
  local base = stage:GetFrameLevel()
  if not force and base == lastBase then return end
  lastBase = base
  -- Niveau change seulement s'il differe (le reposer a chaque rendu n'apporte rien)
  local function Lvl(f, l) if f:GetFrameLevel() ~= l then f:SetFrameLevel(l) end end
  for _, ch in ipairs({ stage:GetChildren() }) do
    if ch ~= holder then
      Lvl(ch, base)
      for _, g in ipairs({ ch:GetChildren() }) do Lvl(g, base) end
    end
  end
  Lvl(holder, base + 5)
  Lvl(panel, base + 10)
  for _, o in ipairs(overlays) do Lvl(o, base + 30) end
end

RenderPreview = function()
  if not panel then return end
  local tpl = Working(S.kind)
  local model = TPm().PreviewModel(S.kind, true, CurSub())
  -- Strate fixee a la creation : la changer a chaque rendu laissait parfois le panneau non dessine (aucune
  -- erreur, IsVisible vrai) jusqu'a ce qu'un autre cadre s'affiche plus haut (infobulle, menu, fenetre de copie)
  if panel:GetFrameStrata() ~= win:GetFrameStrata() then panel:SetFrameStrata(win:GetFrameStrata()) end
  TD.Relevel(true)
  local ok, err = pcall(TPm().Render, panel, model, tpl)
  if not ok then
    print("|cffff5555[AishCore]|r " .. L["TTD_TITLE"] .. " : " .. tostring(err))
    geterrorhandler()(err)
  end
  -- Police pas encore chargee par le jeu : texte vide pour l'instant, nouveau rendu un peu plus tard
  if ok and TPm().NeedsRetry and TPm().NeedsRetry(panel) and not S.retry then
    S.retry = true
    C_Timer.After(0.15, function()
      S.retry = nil
      if win and win:IsShown() then RenderPreview() end
    end)
  end
  panel:ClearAllPoints()
  panel:SetPoint("CENTER", holder, "CENTER", 0, 0)
  panel:Show()
  -- Apercu plus grand que la scene (exemples complets) : zoom reduit pour qu'il tienne, marge autour
  local sw, sh = stage:GetWidth(), stage:GetHeight()
  local ps = panel:GetScale() or 1
  local pw, ph = (panel:GetWidth() or 0) * ps, (panel:GetHeight() or 0) * ps
  if sw and sh and sw > 0 and sh > 0 and pw > 0 and ph > 0 then
    local raw = math.min(ZOOM, (sw - PV_MARGIN) / pw, (sh - PV_MARGIN) / ph)
    -- Zoom par paliers de 0,05 et hysteresis large : la largeur mesuree varie d'un rendu a l'autre (arrondis
    -- de police selon l'echelle), un seuil fin faisait osciller le zoom (apercu qui "danse" / vibre)
    local cur = holder:GetScale() or 1
    local k
    if raw < cur - 0.005 then
      k = math.floor(raw * 20) / 20          -- ne tient plus : palier inferieur
    elseif raw >= cur + 0.08 then
      k = math.floor((raw - 0.03) * 20) / 20 -- nettement plus de place : palier superieur, avec marge
    end
    if k then
      k = math.max(0.35, math.min(ZOOM, k))
      if math.abs(k - cur) > 0.001 then
        holder:SetScale(k)
        if not S.refit then
          S.refit = true
          RenderPreview()
          S.refit = nil
          return
        end
      end
    end
  end
  -- Zones cliquables : une par bloc (union de ses lignes), l'icone = cadre
  local idxOf = {}
  for i, b in ipairs(tpl.blocks) do idxOf[b] = i end
  local boxes, order = {}, {}
  for _, h in ipairs(panel.hits) do
    local idx = h.icon and 0 or idxOf[h.b]
    if idx then
      local bx = boxes[idx]
      if h.icon then
        bx = { icon = true }
        boxes[idx] = bx
        order[#order + 1] = idx
      elseif not bx then
        bx = { x1 = h.x, y1 = h.y, x2 = h.x + h.w, y2 = h.y + h.h }
        boxes[idx] = bx
        order[#order + 1] = idx
      else
        bx.x1 = math.min(bx.x1, h.x); bx.y1 = math.min(bx.y1, h.y)
        bx.x2 = math.max(bx.x2, h.x + h.w); bx.y2 = math.max(bx.y2, h.y + h.h)
      end
    end
  end
  local r, g, b = Accent()
  for i, idx in ipairs(order) do
    local o = overlays[i]
    if not o then o = NewOverlay(); overlays[i] = o end
    local bx = boxes[idx]
    o.idx = idx
    o.bx = bx
    o.label = BlockLabel(idx > 0 and tpl.blocks[idx] or nil)
    o:ClearAllPoints()
    -- Contour d'1 pixel d'ecran ; position et taille arrondies au pixel (bords de meme epaisseur)
    local u = PX(panel, 1)
    local function PSnap(v) return math.floor(v / u + 0.5) * u end
    if bx.icon then
      o:SetAllPoints(panel.icon)
    else
      o:SetPoint("TOPLEFT", panel, "TOPLEFT", PSnap(bx.x1 - 3), -PSnap(bx.y1 - 2))
      o:SetSize(PSnap(math.max(8, bx.x2 - bx.x1 + 6)), PSnap(math.max(6, bx.y2 - bx.y1 + 4)))
    end
    o.edges[1]:SetHeight(u); o.edges[2]:SetHeight(u); o.edges[3]:SetWidth(u); o.edges[4]:SetWidth(u)
    o:SetFrameLevel(panel:GetFrameLevel() + 20)   -- recale par TD.Relevel ensuite
    for _, e in ipairs(o.edges) do e:SetVertexColor(r, g, b, 1) end
    if not o._tw then Snap(o, "h", 0); Snap(o, "s", 0) end
    Go(o, "s", S.sel == idx and 1 or 0)
    o:Show()
    o:_Apply()
  end
  for i = #order + 1, #overlays do overlays[i]:Hide() end
end

-------------------------------------------------------------------------------------------------------------------
-- Reglages (droite)
-------------------------------------------------------------------------------------------------------------------
local W = INSP_W - 28                 -- pleine largeur
local W2 = math.floor((W - 12) / 2)   -- demi-largeur (2 colonnes)
local groups = {}      -- nom -> { widgets }
local loading = false
local inspTitle
local curHdr           -- titre de section en cours (BuildInspector)

local COLOR_MODES = {
  { value = "game",   text = L["TTD_COL_GAME"] },
  { value = "accent", text = L["TTD_COL_ACCENT"] },
  { value = "themed", text = L["TTD_COL_THEMED"] },
  { value = "custom", text = L["TTD_COL_CUSTOM"] },
}
local function ModeOf(v)
  if v == nil then return "game" end
  if v == "accent" or v == "quality" then return "accent" end
  if v == "themed" then return "themed" end
  if v == "lighter" then return "lighter" end
  if v == "none" then return "none" end
  return "custom"
end

local function Add(group, w, key, read, write, field)
  groups[group] = groups[group] or {}
  w._key, w._read, w._field = key, read, field
  w._hdr = curHdr
  local list_ = groups[group]
  list_[#list_ + 1] = w
  if write then
    w.onChanged = function(v)
      if loading then return end
      write(v)
    end
  end
  return w
end

local function Holder()
  local b, tpl = Sel()
  if S.sel == 0 then return nil, tpl end
  return b, tpl
end

local function Val(key, field, def)
  local b, tpl = Holder()
  local t = field and tpl[field] or b
  local v = t and t[key]
  if v == nil then return def end
  return v
end

-- Titre de section : libelle + trait d'1 pixel (separateur entre les types de reglages)
-- `toggle` : pastille ON/OFF apres le titre (comme les modules du GUI) qui active toute la section
local function SectionHeader(parent, text, toggle)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(W, 20)
  f.lbl = f:CreateFontString(nil, "OVERLAY")
  f.lbl:SetFont(ns.Media.fontGui, 10)
  f.lbl:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", 0, 4)
  local r, g, b = Accent()
  f.lbl:SetTextColor(r, g, b)
  f.lbl:SetText(text:upper())
  f.line = Crisp(f:CreateTexture(nil, "ARTWORK"))
  f.line:SetTexture(WHITE)
  if toggle then
    local t = DotToggle(f, 11)
    t:SetPoint("LEFT", f.lbl, "RIGHT", 4, 0)
    t.onChanged = function(v) f._on = v; if f.onChanged then f.onChanged(v) end end
    function f:SetChecked(v)
      v = v and true or false
      f._on = v
      if t:GetValue() ~= v then t:SetValue(v) end
    end
    function f:GetChecked() return t:GetValue() end
    f.toggle = t
    f.line:SetPoint("LEFT", t, "RIGHT", 4, 0)
  else
    f.line:SetPoint("LEFT", f.lbl, "RIGHT", 8, 0)
  end
  f.line:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  f.line:SetHeight(PX(f, 1))
  f.line:SetVertexColor(r, g, b, 0.3)
  f._header = true
  return f
end

-- Champ texte (libelle personnalise) : valide a Entree / perte du focus, vide = libelle du jeu
local function TextField(parent, label, width)
  local f = CreateFrame("Frame", nil, parent)
  f:SetSize(width, 42)
  local lbl = f:CreateFontString(nil, "OVERLAY")
  lbl:SetFont(ns.Media.fontGui, 11)
  lbl:SetPoint("TOPLEFT", 0, 0)
  lbl:SetTextColor(0.75, 0.75, 0.75)
  lbl:SetText(label)
  local eb = CreateFrame("EditBox", nil, f, "BackdropTemplate")
  eb:SetSize(width, 22)
  eb:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -16)
  eb:SetAutoFocus(false)
  eb:SetMaxLetters(80)
  if SW.StyleEditBox then SW.StyleEditBox(eb, 11) else eb:SetFont(ns.Media.fontGui, 11, "") end
  eb:SetTextInsets(6, 6, 0, 0)
  local function Commit()
    local s = eb:GetText()
    -- Formule du jeu laissee telle quelle : pas de libelle personnalise
    if f._ph and s == f._ph then s = ""; eb:SetText("") end
    if f.onChanged then f.onChanged(s) end
  end
  -- Champ vide : au clic, la formule du jeu est pre-remplie (et selectionnee) pour etre modifiee
  eb:SetScript("OnEditFocusGained", function(self)
    if self:GetText() == "" and f._ph and f._ph ~= "" then
      self:SetText(f._ph)
      self:HighlightText()
    end
  end)
  eb:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
  eb:SetScript("OnEscapePressed", function(self) self:SetText(f._v or ""); self:ClearFocus() end)
  eb:SetScript("OnEditFocusLost", Commit)
  -- Aide (codes du libelle) au survol
  eb:SetScript("OnEnter", function(self)
    if not f.help then return end
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 8, 0)
    GameTooltip:SetText(label, 1, 1, 1)
    for _, h in ipairs(f.help) do GameTooltip:AddLine(h, 0.8, 0.8, 0.8, true) end
    GameTooltip:Show()
  end)
  eb:SetScript("OnLeave", function() GameTooltip:Hide() end)
  -- Texte d'exemple grise (libelle du jeu) tant que le champ est vide
  local ph = eb:CreateFontString(nil, "OVERLAY")
  ph:SetFont(ns.FONT_FALLBACK or ns.Media.fontGui, 11, "")
  ph:SetPoint("LEFT", eb, "LEFT", 6, 0)
  ph:SetPoint("RIGHT", eb, "RIGHT", -6, 0)
  ph:SetJustifyH("LEFT")
  ph:SetWordWrap(false)
  ph:SetTextColor(0.5, 0.5, 0.5, 0.8)
  local function SyncPh() ph:SetShown(eb:GetText() == "") end
  eb:HookScript("OnTextChanged", SyncPh)
  function f:SetPlaceholder(s) f._ph = s; ph:SetText(s or ""); SyncPh() end
  function f:SetValue(v)
    f._v = v or ""
    eb:SetText(f._v)
    if f.placeholderFn then f:SetPlaceholder(f.placeholderFn()) end
    SyncPh()
  end
  f.eb = eb
  return f
end

-- Interrupteur : pastille ON/OFF des modules + libelle (clic sur le libelle = bascule aussi)
local function ToggleRow(parent, label, width)
  local f = CreateFrame("Button", nil, parent)
  f:SetSize(width, 22)
  local t = DotToggle(f, 11)
  t:SetPoint("LEFT", f, "LEFT", -3, 0)
  local lbl = f:CreateFontString(nil, "OVERLAY")
  lbl:SetFont(ns.Media.fontGui, 12)
  lbl:SetPoint("LEFT", t, "RIGHT", 4, 0)
  lbl:SetPoint("RIGHT", f, "RIGHT", 0, 0)
  lbl:SetJustifyH("LEFT")
  lbl:SetWordWrap(false)
  lbl:SetTextColor(0.9, 0.9, 0.9)
  lbl:SetText(label)
  t.onChanged = function(v) if f.onChanged then f.onChanged(v) end end
  f:SetScript("OnClick", function() t:Click() end)
  f:SetScript("OnEnter", function() lbl:SetTextColor(1, 1, 1) end)
  f:SetScript("OnLeave", function() lbl:SetTextColor(0.9, 0.9, 0.9) end)
  function f:SetChecked(v)
    v = v and true or false
    if t:GetValue() ~= v then t:SetValue(v) end
  end
  function f:GetChecked() return t:GetValue() end
  return f
end

-- L'element choisi a-t-il un texte a droite (rang, portee, prix...) ? Sinon les reglages du texte de droite
-- ne servent a rien : masques. D'apres l'exemple complet du type.
local function HasRight()
  local b = Holder()
  if not (b and b.el) then return false end
  local ok, m = pcall(TPm().PreviewModel, S.kind, true, CurSub())
  if not ok or not m then return true end
  for _, ln in ipairs(m.lines or {}) do
    if ln.el == b.el and ln.r and ln.r ~= "" then return true end
  end
  return false
end

-- Le champ choisi s'ecrit-il sur plusieurs lignes du jeu (transmogrification...) ? D'apres l'exemple complet.
local function MultiLine()
  local b = Holder()
  if not (b and b.el) then return false end
  local ok, m = pcall(TPm().PreviewModel, S.kind, true, CurSub())
  if not ok or not m then return true end
  local n = 0
  for _, ln in ipairs(m.lines or {}) do
    if ln.el == b.el then n = n + 1 end
  end
  return n > 1
end

-- Encart sous l'icone : un seul element a la fois (l'ancien est retire, pour basculer vite de l'un a l'autre)
local function SetBadge(on)
  if on then
    local tpl = Editable(S.kind)
    for _, x in ipairs(tpl.blocks) do x.badge = nil; x.badgeRight = nil end
  end
  SetProp("badge", on and true or nil)
end
TD.SetBadge = SetBadge

local function BuildInspector(parent)
  -- read / write : section activable (pastille dans le titre) ; ses reglages sont masques quand elle est coupee
  local function Sec(group, text, read, write)
    local h = SectionHeader(parent, text, read ~= nil)
    curHdr = nil
    if read then
      Add(group, h, nil, read, write)
    else
      groups[group] = groups[group] or {}
      table.insert(groups[group], h)
    end
    curHdr = h
    return h
  end
  local function Slider(group, label, key, mn, mx, step, def, field, span)
    local w = SW.CreateSlider(parent, label, mn, mx, step, span == 2 and W or W2)
    w._span = span
    return Add(group, w, key, function() return Val(key, field, def) end, function(v) SetProp(key, tonumber(v), field) end, field)
  end
  local function Drop(group, label, key, opts, def, field, conv, span)
    local w = SW.CreateDropdown(parent, label, opts, span == 2 and W or W2)
    w._span = span
    return Add(group, w, key, function() return Val(key, field, def) end,
      function(v) if conv then v = conv(v) end SetProp(key, v, field) end, field)
  end
  local function Check(group, label, key, def, field, span)
    local w = ToggleRow(parent, label, span == 2 and W or W2)
    w._span = span
    return Add(group, w, key, function() return Val(key, field, def) == true end,
      function(v) SetProp(key, v and true or nil, field) end, field)
  end
  -- Couleur : mode (jeu / accent / thematique / perso) + nuancier (perso, case suivante)
  local function ColorPair(group, label, key, defMode, modes)
    local dd = SW.CreateDropdown(parent, label, modes or COLOR_MODES, W2)
    local cb = SW.CreateColorButton(parent, L["TTD_CUSTOM_COLOR"], W2)
    Add(group, dd, key, function()
      local v = Val(key)
      if v == nil and defMode then return defMode end
      return ModeOf(v)
    end, function(m)
      if m == "game" then SetProp(key, nil)
      elseif m == "accent" then SetProp(key, "accent")
      elseif m == "themed" then SetProp(key, "themed")
      elseif m == "lighter" then SetProp(key, "lighter")
      elseif m == "none" then SetProp(key, "none")
      else
        local v = Val(key)
        SetProp(key, type(v) == "table" and v or { 1, 1, 1, 1 })
      end
    end)
    Add(group, cb, key, function()
      local v = Val(key)
      return type(v) == "table" and v or nil
    end, function(c) SetProp(key, { c[1], c[2], c[3], c[4] or 1 }) end)
    cb._color = true
    cb._dependsMode = dd
    dd._colorMode = true   -- menu de couleur : son mode commande l'affichage du nuancier (cf. RefreshInspector)
    return dd, cb
  end
  local function When(w, fn) w._when = fn; return w end
  local function WhenBoth(fn, dd, cb) dd._when = fn; cb._when = fn end

  local fonts = { { value = "", text = L["TTD_DEFAULT"] } }
  for _, f in ipairs(ns.GetFontList and ns.GetFontList() or {}) do fonts[#fonts + 1] = f end
  TD.FONTS = fonts
  local OUTLINES = {
    { value = "", text = L["TTD_DEFAULT"] },
    { value = "NONE", text = L["CHAT_OUTLINE_NONE"] },
    { value = "OUTLINE", text = L["TEXT_OUTLINE_THIN"] },
    { value = "THICKOUTLINE", text = L["TEXT_OUTLINE_THICK"] },
  }
  local function Empty(v) if v == "" then return nil end return v end
  local c = ns.GetCfg("tooltips") or {}

  -- Element ------------------------------------------------------------------------------------------------------
  -- Pastille du titre = texte affiche (remplace l'ancien reglage "Masque")
  local function ShownRead() return not Val("hidden") end
  local function ShownWrite(v) SetProp("hidden", (not v) or nil) end
  Sec("el", L["TTD_SEC_TEXT"], ShownRead, ShownWrite)
  Check("el", L["TTD_CAPS"], "caps")
  Drop("el", L["SETTINGS_FONT"], "font", fonts, "", nil, Empty)
  Slider("el", L["TTD_SIZE"], "size", 7, 30, 1, c.textSize or 12)
  Drop("el", L["SETTINGS_TEXT_OUTLINE"], "outline", OUTLINES, "", nil, Empty)
  Slider("el", L["TTD_ICON_SCALE"], "iconScale", 0.5, 2, 0.05, 1)
  local lf = TextField(parent, L["TTD_LABEL"], W)
  lf._span = 2
  Add("el", lf, "label", function() return Val("label", nil, "") end, function(v)
    v = v and v:gsub("^%s+", ""):gsub("%s+$", "") or ""
    if v == (Val("label", nil, "") or "") then return end
    SetProp("label", v ~= "" and v or nil)
  end)
  lf._text = true
  lf.help = { L["TTD_HELP_V"], L["TTD_HELP_L"], L["TTD_HELP_N"], L["TTD_HELP_BR"] }
  -- Exemple grise : le libelle du jeu que le libelle personnalise remplace (ex. "dégâts par seconde")
  lf.placeholderFn = function()
    local b = Holder()
    if not (b and b.el) then return "" end
    local ok, m = pcall(TPm().PreviewModel, S.kind, true, CurSub())
    if not ok or not m then return "" end
    for _, ln in ipairs(m.lines or {}) do
      if ln.el == b.el then
        local s = TPm().Formula(ln)
        if s and s ~= "" then return s end
      end
    end
    return ""
  end

  -- Etiquette "equipe" : sections sans objet pour elle masquees (puce, barre, disposition, couleurs des valeurs)
  local function IsCmp() local b = Holder(); return b and b.el == "compare" end
  local function NotCmp() return not IsCmp() end

  Sec("el", L["TTD_SEC_BADGE"], function() return Val("badge") == true end, SetBadge)
  When(Check("el", L["TTD_BADGE_RIGHT"], "badgeRight", nil, nil, 2), HasRight)
  Slider("el", L["TTD_BADGE_GAP"], "badgeGap", 0, 20, 1, 3)
  Slider("el", L["TTD_BADGE_PAD"], "badgePad", 0, 12, 1, 4)
  Slider("el", L["TTD_BADGE_AFTER"], "badgeAfter", 0, 30, 1, 0)

  Sec("el", L["TTD_SEC_COLORS"])
  ColorPair("el", L["TTD_COLOR"], "color")
  WhenBoth(HasRight, ColorPair("el", L["TTD_RCOLOR"], "rightColor"))
  -- Valeurs chiffrees : en plus, la couleur du texte eclaircie
  local NUM_MODES = {}
  for i, m in ipairs(COLOR_MODES) do NUM_MODES[i] = m end
  table.insert(NUM_MODES, 4, { value = "lighter", text = L["TTD_COL_LIGHTER"] })
  WhenBoth(NotCmp, ColorPair("el", L["TTD_NUMCOLOR"], "numColor", nil, NUM_MODES))
  local kr = Add("el", ToggleRow(parent, L["TTD_KEEPRED"], W), "keepRed",
    function() return Val("keepRed") ~= false end, function(v) if v then SetProp("keepRed", nil) else SetProp("keepRed", false) end end)
  kr._span = 2
  kr._when = NotCmp

  Sec("el", L["TTD_SEC_LAYOUT"])._when = NotCmp
  -- Champ sur la meme ligne qu'un autre : Droite par defaut (combinaisons : cf. PlaceRow de TooltipPanel)
  do
    local w = SW.CreateDropdown(parent, L["TTD_ALIGN"], {
      { value = "LEFT", text = L["SETTINGS_ALIGN_LEFT"] }, { value = "CENTER", text = L["SETTINGS_ALIGN_CENTER"] },
      { value = "RIGHT", text = L["SETTINGS_ALIGN_RIGHT"] } }, W2)
    Add("el", w, "align", function()
      local inl = Val("sameLine")
      local v = Val("align")
      if inl then return v or "RIGHT" end
      return v or "LEFT"
    end, function(v)
      if Val("sameLine") then SetProp("align", v ~= "RIGHT" and v or nil)
      else SetProp("align", v ~= "LEFT" and v or nil) end
    end)
  end
  When(Drop("el", L["TTD_PAIR"], "pairMode", {
    { value = "split", text = L["TTD_PAIR_SPLIT"] }, { value = "join", text = L["TTD_PAIR_JOIN"] },
    { value = "right", text = L["TTD_PAIR_RIGHT"] } }, "split"), HasRight)
  When(Check("el", L["TTD_MERGE"], "merge", nil, nil, 2), MultiLine)
  -- Objet cree d'une recette : ses lignes reprennent le style des champs d'objet, a cette echelle
  When(Slider("el", L["TTD_SUBSCALE"], "subScale", 0.5, 1, 0.05, 0.85, nil, 2),
    function() local b = Holder(); return b and b.el == "recipeItem" end)
  Slider("el", L["TTD_INDENT"], "indent", 0, 40, 1, 0)
  Slider("el", L["TTD_LINEGAP"], "lineGap", 0, 16, 1, 0)
  Slider("el", L["TTD_SPACE_BEFORE"], "spaceBefore", 0, 30, 1, 0)
  Slider("el", L["TTD_SPACE_AFTER"], "spaceAfter", 0, 30, 1, 0)

  -- Puce : la pastille du titre remplace le type "aucune" (reactivee = derniere forme choisie)
  local lastBullet = "circle"
  Sec("el", L["TTD_SEC_BULLET"], function()
    local v = Val("bullet")
    if v ~= nil and v ~= "none" then lastBullet = v; return true end
    return false
  end, function(v) SetProp("bullet", v and lastBullet or nil) end)._when = NotCmp
  local bullets = {}
  for _, k in ipairs(TPm().BULLETS) do
    if k ~= "none" then bullets[#bullets + 1] = { value = k, text = L["TTD_B_" .. k:upper()] } end
  end
  Drop("el", L["TTD_BULLET"], "bullet", bullets, "circle")
  Slider("el", L["TTD_BULLET_SIZE"], "bulletSize", 2, 14, 1, 5)
  Slider("el", L["TTD_BULLET_X"], "bulletX", -20, 20, 1, 0)
  When(Slider("el", L["TTD_NODE_LINE"], "nodeLine", 1, 6, 1, 1), function() return Val("bullet") == "nodes" end)
  ColorPair("el", L["TTD_BULLET_COLOR"], "bulletColor", "accent")

  Sec("el", L["TTD_SEC_VBAR"], function() return Val("vbar") == true end, function(v) SetProp("vbar", v or nil) end)._when = NotCmp
  ColorPair("el", L["TTD_VBAR_COLOR"], "vbarColor", "accent")

  -- Composants d'une recette : liste "[icone] Nom x6" (style des messages epures du tchat), sur 1 a 3 colonnes
  local function IsReag() local b = Holder(); return b and b.el == "reagents" end
  local reagHdr = Sec("el", L["TTD_SEC_REAGLIST"], function() return Val("reagList") == true end,
    function(v) SetProp("reagList", v or nil) end)
  reagHdr._when = IsReag
  Slider("el", L["TTD_REAG_COLS"], "reagCols", 1, 3, 1, 1, nil, 2)

  -- Description d'un talent a plusieurs rangs : "Rang 2" en titre de section (texte puis trait)
  local function IsDesc() local b = Holder(); return b and b.el == "desc" end
  local rkHdr = Sec("el", L["TTD_SEC_RANKHDR"], function() return Val("rankDiv") ~= false end,
    function(v) SetProp("rankDiv", (not v) and false or nil) end)
  rkHdr._when = IsDesc
  Drop("el", L["TTD_DIV_TYPE"], "rankStyle", {
    { value = "fade", text = L["TTD_DIV_FADE"] }, { value = "line", text = L["TTD_DIV_LINE"] } }, "fade")
  Drop("el", L["SETTINGS_FONT"], "rankFont", fonts, "", nil, Empty)
  Drop("el", L["SETTINGS_TEXT_OUTLINE"], "rankOutline", OUTLINES, "", nil, Empty)
  Slider("el", L["TTD_ADDONHDR_SIZE"], "rankSize", 6, 20, 1, 11)
  Check("el", L["TTD_ADDONHDR_CAPS"], "rankCaps", false)
  ColorPair("el", L["TTD_DIV_TEXT_COLOR"], "rankColor")
  ColorPair("el", L["TTD_ADDONHDR_LINE"], "rankLine")
  Slider("el", L["TTD_SPACE_BEFORE"], "rankBefore", 0, 30, 1, 6)
  Slider("el", L["TTD_SPACE_AFTER"], "rankAfter", 0, 30, 1, 2)

  -- Lignes d'autres addons : regroupees par addon, sous un titre centre entre deux traits (nom de l'addon)
  local function IsExtras() local b = Holder(); return b and b.el == "extras" end
  local exHdr = Sec("el", L["TTD_SEC_ADDONHDR"], function() return Val("addonHdr") ~= false end,
    function(v) SetProp("addonHdr", (not v) and false or nil) end)
  exHdr._when = IsExtras
  Drop("el", L["TTD_DIV_TYPE"], "addonHdrStyle", {
    { value = "fade", text = L["TTD_DIV_FADE"] }, { value = "line", text = L["TTD_DIV_LINE"] } }, "fade")
  Drop("el", L["SETTINGS_FONT"], "addonHdrFont", fonts, "", nil, Empty)
  Drop("el", L["SETTINGS_TEXT_OUTLINE"], "addonHdrOutline", OUTLINES, "", nil, Empty)
  Slider("el", L["TTD_ADDONHDR_SIZE"], "addonHdrSize", 6, 20, 1, 10)
  Check("el", L["TTD_ADDONHDR_CAPS"], "addonHdrCaps", false)
  ColorPair("el", L["TTD_DIV_TEXT_COLOR"], "addonHdrColor")
  ColorPair("el", L["TTD_ADDONHDR_LINE"], "addonHdrLine")
  Slider("el", L["TTD_SPACE_BEFORE"], "addonHdrBefore", 0, 30, 1, 6)
  Slider("el", L["TTD_SPACE_AFTER"], "addonHdrAfter", 0, 30, 1, 3)

  -- Equipement compare : etiquette "Actuellement equipe" (cadre propre), dans le cadre ou au-dessus
  local cmpHdr = Sec("el", L["TTD_SEC_CMPTAG"], function() return Val("cmpTag") == true end,
    function(v) SetProp("cmpTag", v or nil) end)
  cmpHdr._when = IsCmp
  do
    local w = SW.CreateDropdown(parent, L["TTD_CMP_POS"], {
      { value = "in", text = L["TTD_CMP_IN"] }, { value = "out", text = L["TTD_CMP_OUT"] } }, W)
    w._span = 2
    Add("el", w, "cmpOut", function() return Val("cmpOut") and "out" or "in" end,
      function(v) SetProp("cmpOut", v == "out" or nil) end)
  end
  do
    -- Memes fonds que les infobulles (uni, flou, grunge...)
    local texs = {}
    local EBm = ns.Modules and ns.Modules.ExtraBars
    for _, d in ipairs(EBm and EBm.BG_TEXTURES or {}) do
      texs[#texs + 1] = { value = d.value, text = L["EXTRABARS_BG_TEX_" .. d.value:upper()] }
    end
    Drop("el", L["TTD_CMP_TEX"], "cmpTex", texs, "solid", nil, Empty, 2)
  end
  ColorPair("el", L["TTD_CMP_BG"], "cmpBg")
  do
    local modes = {}
    for i, m in ipairs(COLOR_MODES) do modes[i] = m end
    modes[#modes + 1] = { value = "none", text = L["TTD_CMP_NONE"] }
    ColorPair("el", L["TTD_CMP_BORDER"], "cmpBorder", "accent", modes)
  end
  do
    -- Ombre du texte : par defaut celle des infobulles ; aucune ; ou couleur (accent / thematique / perso) + decalage
    local modes = { { value = "game", text = L["TTD_DEFAULT"] } }
    for i = 2, #COLOR_MODES do modes[#modes + 1] = COLOR_MODES[i] end
    modes[#modes + 1] = { value = "none", text = L["TTD_CMP_NONE"] }
    ColorPair("el", L["TTD_CMP_SHADOW"], "cmpShadow", nil, modes)
    local function Sh() local v = Val("cmpShadow"); return v ~= nil and v ~= "none" end
    When(Slider("el", L["TTD_CMP_SHADOW_X"], "cmpShadowX", -4, 4, 1, 1), Sh)
    When(Slider("el", L["TTD_CMP_SHADOW_Y"], "cmpShadowY", -4, 4, 1, -1), Sh)
  end
  Slider("el", L["TTD_CMP_BS"], "cmpBs", 1, 6, 1, 1)
  Slider("el", L["TTD_CMP_W"], "cmpPadX", 0, 40, 1, 3)
  Slider("el", L["TTD_CMP_H"], "cmpPad", 0, 12, 1, 3)
  -- Lueur derriere l'etiquette
  When(Check("el", L["TTD_CMP_GLOW"], "cmpGlow", nil, nil, 2), IsCmp)
  do
    local dd, cb = ColorPair("el", L["TTD_CMP_GLOW_COLOR"], "cmpGlowColor", "accent")
    local function G() return Val("cmpGlow") == true end
    dd._when, cb._when = G, G
    When(Slider("el", L["TTD_CMP_GLOW_SIZE"], "cmpGlowSize", 2, 40, 1, 12), G)
  end
  Slider("el", L["SETTINGS_OFFSET_X"], "cmpX", -60, 60, 1, 0)
  Slider("el", L["SETTINGS_OFFSET_Y"], "cmpY", -60, 60, 1, 0)

  -- Monture de la cible : icone, coche "possedee", rarete
  local function IsMount() local b = Holder(); return b and b.el == "mount" end
  Sec("el", L["TTD_SEC_MOUNT"])._when = IsMount
  for _, k in ipairs({ { "mountIcon", "TTD_MOUNT_ICON" }, { "mountOwned", "TTD_MOUNT_OWNED" }, { "mountRarity", "TTD_MOUNT_RARITY" } }) do
    local key = k[1]
    local w = Add("el", ToggleRow(parent, L[k[2]], W), key,
      function() return Val(key) ~= false end, function(v) if v then SetProp(key, nil) else SetProp(key, false) end end)
    w._span = 2
    w._when = IsMount
  end

  -- Comparatif : en-tete, gains et pertes affichables separement
  local function IsDelta() local b = Holder(); return b and b.el == "delta" end
  Sec("el", L["TTD_SEC_DELTA"])._when = IsDelta
  for _, k in ipairs({ { "deltaHead", "TTD_DELTA_HEAD" }, { "deltaGain", "TTD_DELTA_GAIN" }, { "deltaLoss", "TTD_DELTA_LOSS" } }) do
    local key = k[1]
    local w = Add("el", ToggleRow(parent, L[k[2]], W), key,
      function() return Val(key) ~= false end, function(v) if v then SetProp(key, nil) else SetProp(key, false) end end)
    w._span = 2
    w._when = IsDelta
  end

  -- Durabilite : barre sous le texte (vert, jaune, orange puis rouge en descendant)
  local function IsDur() local b = Holder(); return b and b.el == "durability" end
  local durHdr = Sec("el", L["TTD_SEC_DURBAR"], function() return Val("durBar") == true end,
    function(v) SetProp("durBar", v or nil) end)
  durHdr._when = IsDur
  do
    local w = SW.CreateDropdown(parent, L["TTD_DURBAR_MODE"], {
      { value = "below", text = L["TTD_DURBAR_BELOW"] }, { value = "only", text = L["TTD_DURBAR_ONLY"] },
      { value = "value", text = L["TTD_DURBAR_VALUE"] } }, W)
    w._span = 2
    Add("el", w, "durBarMode", function() return Val("durBarMode") or (Val("durBarOnly") and "only") or "below" end,
      function(v)
        SetProp("durBarOnly", nil)
        SetProp("durBarMode", v ~= "below" and v or nil)
      end)
  end
  Slider("el", L["TTD_BAR_HEIGHT"], "durBarH", 1, 20, 1, 4)
  Slider("el", L["TTD_DURBAR_W"], "durBarW", 0, 400, 5, 0)
  do
    local texs = { { value = "", text = L["TTD_DEFAULT"] } }
    for _, e in ipairs(ns.GetBarTextureList and ns.GetBarTextureList() or {}) do texs[#texs + 1] = e end
    Drop("el", L["SETTINGS_BAR_TEXTURE"], "durBarTex", texs, "", nil, Empty, 2)
  end

  Sec("bar", L["TTD_SEC_HEALTH"])
  Slider("bar", L["TTD_BAR_HEIGHT"], "height", 1, 20, 1, 5)

  -- Separateur ---------------------------------------------------------------------------------------------------
  -- Champ dans des colonnes : reglages propres (2 lignes de texte au format libre) ---------------------------------
  Sec("cell", L["TTD_SEC_TEXT"], ShownRead, ShownWrite)
  Drop("cell", L["SETTINGS_TEXT_OUTLINE"], "outline", OUTLINES, "", nil, Empty)
  -- Format d'une ligne : stocke seulement s'il differe du defaut ; vide = ligne absente
  local function LineField(key, label, def)
    local f = TextField(parent, label, W - 26)   -- place a droite : bouton d'inversion des 2 lignes
    f._span = 2
    Add("cell", f, key, function() return Val(key, nil, def) end, function(v)
      v = v and v:gsub("^%s+", ""):gsub("%s+$", "") or ""
      if v == Val(key, nil, def) then return end
      SetProp(key, v ~= def and v or nil)
    end)
    f._text = true
    f.help = { L["TTD_HELP_V"], L["TTD_HELP_L"], L["TTD_HELP_BR"] }
    return f
  end
  local f1 = LineField("cl1", L["TTD_CELL_L1"], "%v")
  LineField("cl2", L["TTD_CELL_L2"], "%l")
  -- Fleches haut / bas a droite des 2 champs : inverse les lignes 1 et 2 (texte ET style : taille, couleur, majuscules)
  do
    local sw = CreateFrame("Button", nil, f1)
    sw:SetSize(18, 44)
    sw:SetPoint("LEFT", f1.eb, "RIGHT", 6, -26)
    local up = sw:CreateTexture(nil, "ARTWORK")
    up:SetTexture("Interface\\Buttons\\Arrow-Up-Up")
    up:SetSize(16, 16)
    up:SetPoint("TOP", sw, "TOP", 0, 0)
    local dn = sw:CreateTexture(nil, "ARTWORK")
    dn:SetTexture("Interface\\Buttons\\Arrow-Down-Up")
    dn:SetSize(16, 16)
    dn:SetPoint("BOTTOM", sw, "BOTTOM", 0, 0)
    local function Tint(a) up:SetVertexColor(a, a, a); dn:SetVertexColor(a, a, a) end
    Tint(0.75)
    sw:SetScript("OnEnter", function(self)
      Tint(1)
      GameTooltip:SetOwner(self, "ANCHOR_RIGHT", 4, 0)
      GameTooltip:SetText(L["TTD_SWAP_LINES"], 1, 1, 1)
      GameTooltip:Show()
    end)
    sw:SetScript("OnLeave", function() Tint(0.75); GameTooltip:Hide() end)
    sw:SetScript("OnClick", function()
      local b = Holder()
      if not (b and b.el) then return end
      local grey = { 0.62, 0.62, 0.62, 1 }
      local t1, t2 = b.cl1 or "%v", b.cl2 or "%l"
      local s1, s2 = b.size or c.textSize or 12, b.capSize or 9
      local k1, k2 = b.caps == true, b.capCaps ~= false
      local c1, c2 = b.color, b.capColor or grey
      b.cl1 = t2 ~= "%v" and t2 or nil
      b.cl2 = t1 ~= "%l" and t1 or nil
      b.size, b.capSize = s2, s1
      b.caps = k2 or nil
      if k1 then b.capCaps = nil else b.capCaps = false end
      b.color, b.capColor = c2, c1   -- couleur du jeu (nil) en ligne 2 = gris par defaut
      b.font, b.capFont = b.capFont, b.font
      Changed()
      if RefreshInspector then RefreshInspector() end
    end)
  end
  Check("cell", L["TTD_CELL_STACK"], "stackPrev")
  Sec("cell", L["TTD_SEC_LINE1"])
  Drop("cell", L["SETTINGS_FONT"], "font", fonts, "", nil, Empty, 2)
  ColorPair("cell", L["TTD_COLOR"], "color")
  Slider("cell", L["TTD_SIZE"], "size", 7, 30, 1, c.textSize or 12)
  Check("cell", L["TTD_CAPS"], "caps")
  Sec("cell", L["TTD_SEC_LINE2"])
  Drop("cell", L["SETTINGS_FONT"], "capFont", fonts, "", nil, Empty, 2)
  ColorPair("cell", L["TTD_COLOR"], "capColor")
  Slider("cell", L["TTD_SIZE"], "capSize", 6, 30, 1, 9)
  Add("cell", ToggleRow(parent, L["TTD_CAPS"], W2), "capCaps",
    function() return Val("capCaps") ~= false end, function(v) if v then SetProp("capCaps", nil) else SetProp("capCaps", false) end end)

  Sec("div", L["TTD_SEC_DIV"])
  local function IsCols() return Val("divider") == "columns" end
  When(Drop("div", L["TTD_DIV_TYPE"], "divider", {
    { value = "line", text = L["TTD_DIV_LINE"] }, { value = "fade", text = L["TTD_DIV_FADE"] },
    { value = "space", text = L["TTD_DIV_SPACE"] } }, "line"), function() return not IsCols() end)
  local function Drawn() local d = Val("divider", nil, "line") return d ~= "space" and d ~= "columns" end
  WhenBoth(Drawn, ColorPair("div", L["TTD_COLOR"], "color"))
  Slider("div", L["TTD_SPACE_BEFORE"], "spaceBefore", 0, 30, 1, 6)
  Slider("div", L["TTD_SPACE_AFTER"], "spaceAfter", 0, 30, 1, 6)
  When(Slider("div", L["TTD_THICKNESS"], "height", 1, 12, 1, 1), function() return Drawn() or IsCols() end)
  When(Slider("div", L["TTD_INSET"], "inset", 0, 80, 1, 0), Drawn)
  -- Centre du trait : texte et / ou puce
  When(Sec("div", L["TTD_SEC_DIVMID"]), Drawn)
  do
    local tf = TextField(parent, L["TTD_DIV_TEXT"], W)
    tf._span = 2
    Add("div", tf, "divText", function() return Val("divText", nil, "") end, function(v)
      v = v and v:gsub("^%s+", ""):gsub("%s+$", "") or ""
      if v == (Val("divText", nil, "") or "") then return end
      SetProp("divText", v ~= "" and v or nil)
    end)
    tf._text = true
    When(tf, Drawn)
  end
  local function HasText() return Drawn() and (Val("divText") or "") ~= "" end
  When(Drop("div", L["SETTINGS_FONT"], "font", fonts, "", nil, Empty), HasText)
  When(Drop("div", L["SETTINGS_TEXT_OUTLINE"], "outline", OUTLINES, "", nil, Empty), HasText)
  When(Slider("div", L["TTD_SIZE"], "divTextSize", 6, 24, 1, 10), HasText)
  When(Add("div", ToggleRow(parent, L["TTD_CAPS"], W2), "divCaps",
    function() return Val("divCaps") ~= false end, function(v) if v then SetProp("divCaps", nil) else SetProp("divCaps", false) end end), HasText)
  WhenBoth(HasText, ColorPair("div", L["TTD_DIV_TEXT_COLOR"], "divTextColor"))
  do
    local icons = { { value = "none", text = L["TTD_B_NONE"] } }
    for _, k in ipairs(TPm().BULLETS) do
      if k ~= "none" and k ~= "nodes" then icons[#icons + 1] = { value = k, text = L["TTD_B_" .. k:upper()] } end
    end
    When(Drop("div", L["TTD_DIV_ICON"], "divIcon", icons, "none", nil, function(v) if v == "none" then return nil end return v end), Drawn)
  end
  local function HasIcon() return Drawn() and Val("divIcon") ~= nil end
  When(Slider("div", L["TTD_BULLET_SIZE"], "divIconSize", 2, 14, 1, 5), HasIcon)
  WhenBoth(HasIcon, ColorPair("div", L["TTD_BULLET_COLOR"], "divIconColor", "accent"))
  When(Slider("div", L["TTD_DIV_GAP"], "divGap", 0, 30, 1, 6), function() return HasText() or HasIcon() end)
  -- Colonnes : separateur vertical entre les cellules, marge interieure
  When(Drop("div", L["TTD_COL_DIV"], "colDivider", {
    { value = "line", text = L["TTD_COL_DIV_LINE"] }, { value = "fade", text = L["TTD_COL_DIV_FADE"] },
    { value = "dots", text = L["TTD_COL_DIV_DOTS"] }, { value = "none", text = L["TTD_COL_DIV_NONE"] } }, "line"), IsCols)
  local cdd, ccb = ColorPair("div", L["TTD_COL_DIV_COLOR"], "colDivColor")
  WhenBoth(function() return IsCols() and Val("colDivider", nil, "line") ~= "none" end, cdd, ccb)
  When(Slider("div", L["TTD_COL_PAD"], "colPad", 0, 20, 1, 4), IsCols)

  -- Cadre et icone -----------------------------------------------------------------------------------------------
  Sec("frame", L["TTD_SEC_FRAME"])
  Slider("frame", L["TTD_MINW"], "minWidth", 120, 500, 5, 250, "frame")
  Slider("frame", L["TTD_MAXW"], "maxWidth", 160, 700, 5, 400, "frame")
  Slider("frame", L["TTD_PADDING"], "padding", 2, 30, 1, 12, "frame")
  Slider("frame", L["TTD_ROWGAP"], "rowGap", 0, 12, 1, 2, "frame")
  Slider("frame", L["TTD_SCALE"], "scale", 0.5, 2, 0.05, 1, "frame")
  -- Lueur / icone : pastille du titre (intensite 0 / position "aucune" retirees des reglages)
  local lastGlow, lastPos = 0.5, "left"
  Sec("frame", L["TTD_SEC_GLOW"], function()
    local g = Val("glow", "frame", 0) or 0
    if g > 0 then lastGlow = g end
    return g > 0
  end, function(v) SetProp("glow", v and lastGlow or 0, "frame") end)
  Slider("frame", L["TTD_GLOW"], "glow", 0.05, 1, 0.05, 0.5, "frame")
  Check("frame", L["TTD_GLOW_FULL"], "glowFull", nil, "frame", 2)
  When(Slider("frame", L["TTD_GLOW_H"], "glowHeight", 8, 400, 1, 46, "frame"), function() return not Val("glowFull", "frame") end)
  Drop("frame", L["TTD_GLOW_STYLE"], "glowStyle", {
    { value = "auto", text = L["TTD_GLOW_AUTO"] }, { value = "soft", text = L["TTD_GLOW_SOFT"] },
    { value = "grunge", text = L["TTD_GLOW_GRUNGE"] }, { value = "hard", text = L["TTD_GLOW_HARD"] } }, "auto", "frame")
  Sec("frame", L["TTD_SEC_ICON"], function()
    local p = Val("pos", "icon", "none")
    if p ~= "none" then lastPos = p end
    return p ~= "none"
  end, function(v) SetProp("pos", v and lastPos or "none", "icon") end)
  Drop("frame", L["TTD_ICON_POS"], "pos", {
    { value = "left", text = L["TTD_ICON_LEFT"] }, { value = "right", text = L["TTD_ICON_RIGHT"] },
    { value = "top", text = L["TTD_ICON_TOP"] }, { value = "outside", text = L["TTD_ICON_OUTSIDE"] } },
    "left", "icon")
  Slider("frame", L["TTD_ICON_SIZE"], "size", 12, 80, 1, 40, "icon")
  Slider("frame", L["TTD_ICON_GAP"], "gap", 0, 30, 1, 10, "icon")
  Slider("frame", L["TTD_ICON_BORDER"], "border", 0, 4, 1, 1, "icon")
  curHdr = nil
end

-- "pairMode" : vue de pair / rightOnly
local function PairRead()
  if Val("rightOnly") then return "right" end
  if Val("pair") == "join" then return "join" end
  return "split"
end

-- Disposition : sections (titre + trait) puis reglages sur 2 colonnes ; un reglage dont l'option parente est coupee
-- (couleur de puce sans puce...) est masque, une section vide aussi
local function ShowGroup(names)
  local show = {}
  for _, n in ipairs(names) do show[n] = true end
  for name, ws in pairs(groups) do
    if not show[name] then for _, w in ipairs(ws) do w:Hide() end end
  end
  local vis, hdrUsed = {}, {}
  for _, n in ipairs(names) do
    for _, w in ipairs(groups[n] or {}) do
      if not w._header then
        local v = true
        if w._color then v = w._dependsMode._curMode == "custom" and (not w._dependsMode._when or w._dependsMode._when()) end
        if v and w._when and not w._when() then v = false end
        if v and w._hdr and w._hdr.toggle and not w._hdr._on then v = false end
        if v and w._hdr and w._hdr._when and not w._hdr._when() then v = false end   -- section masquee pour ce champ
        vis[w] = v
        if v and w._hdr then hdrUsed[w._hdr] = true end
      end
    end
  end
  local y, col, rowH, first = -4, 0, 0, true
  local function Flush()
    if col == 1 then y = y - rowH - 10; col, rowH = 0, 0 end
  end
  local function At(w, x)
    w:ClearAllPoints()
    w:SetPoint("TOPLEFT", insp.child, "TOPLEFT", x, y)
  end
  for _, n in ipairs(names) do
    for _, w in ipairs(groups[n] or {}) do
      if w._header then
        Flush()
        local on = (hdrUsed[w] or w.toggle) and true or false
        if w._when and not w._when() then on = false end   -- section propre a un champ (barre de durabilite)
        w:SetShown(on)
        if on then
          if not first then y = y - 6 end
          first = false
          At(w, 6)
          y = y - w:GetHeight() - 8
        end
      elseif vis[w] then
        w:Show()
        if w._span == 2 then
          Flush()
          At(w, 6)
          y = y - w:GetHeight() - 10
        else
          At(w, 6 + col * (W2 + 12))
          rowH = math.max(rowH, w:GetHeight())
          if col == 1 then Flush() else col = 1 end
        end
      else
        w:Hide()
      end
    end
  end
  Flush()
  insp.child:SetHeight(-y + 10)
end

RefreshInspector = function(animate)
  if not insp then return end
  local b = Sel()
  loading = true
  local names
  if S.sel == nil then
    inspTitle:SetText(L["TTD_PICK"])
    names = {}
  elseif S.sel == 0 then
    inspTitle:SetText(L["TTD_FRAME"])
    names = { "frame" }
  elseif b and b.divider then
    inspTitle:SetText(BlockLabel(b))
    names = { "div" }
  else
    inspTitle:SetText(BlockLabel(b))
    if b and b.inCols then names = { "cell" }
    else names = (b and b.el == "health") and { "bar", "el" } or { "el" } end
  end
  for _, n in ipairs(names) do
    for _, w in ipairs(groups[n] or {}) do
      local v = w._read and w._read()
      if w._key == "pairMode" then v = PairRead() end
      if w.SetChecked and w._gridKind ~= "dropdown" and type(v) == "boolean" then
        w:SetChecked(v)
      elseif w._color then
        if type(v) == "table" then w:SetColor(v[1] or 1, v[2] or 1, v[3] or 1, v[4] or 1) end
      elseif w.SetValue and v ~= nil then
        w:SetValue(v)
      end
      if w._gridKind == "dropdown" and (w._colorMode or (w._key and (w._key:find("[Cc]olor$") or w._key == "color"))) then
        w._curMode = v
      end
    end
  end
  loading = false
  ShowGroup(names)
  if animate then
    Snap(insp.child, "a", 0)
    insp.child._Apply = function(self) self:SetAlpha(V(self, "a", 1)) end
    Go(insp.child, "a", 1)
  end
end

-------------------------------------------------------------------------------------------------------------------
-- Menu clic droit : options rapides
-------------------------------------------------------------------------------------------------------------------
function TD.QuickMenu()
  local b = Sel()
  if not b then return end
  local items = { { label = BlockLabel(b), disabled = true } }
  local function It(label, fn, col) items[#items + 1] = { label = label, onClick = fn, color = col } end
  local function Sep() items[#items + 1] = { separator = true } end
  Sep()
  It(b.hidden and L["TTD_SHOW"] or L["TTD_HIDE"], function() SetProp("hidden", not b.hidden or nil) end)
  if b.divider then
    if b.divider ~= "columns" then
      It(L["TTD_DIV_LINE"], function() SetProp("divider", "line") end)
      It(L["TTD_DIV_FADE"], function() SetProp("divider", "fade") end)
      It(L["TTD_DIV_SPACE"], function() SetProp("divider", "space") end)
    end
    Sep()
    if b.divider ~= "columns" then It(L["TTD_DUPLICATE"], DuplicateSel) end
    It(L["TTD_DELETE"], DeleteSel, { 1, 0.4, 0.4 })
  else
    local c = ns.GetCfg("tooltips") or {}
    local size = b.size or c.textSize or 12
    -- Police : 2e menu, chaque nom ecrit dans sa police
    It(L["SETTINGS_FONT"] .. " >", function()
      C_Timer.After(0, function()
        local fItems = { { label = L["SETTINGS_FONT"], disabled = true }, { separator = true } }
        for _, f in ipairs(TD.FONTS or {}) do
          local v = f.value
          local cur = (b.font or "") == (v or "")
          fItems[#fItems + 1] = { label = f.text, font = (v ~= "" and v) or nil, color = cur and { 1, 0.82, 0.2 } or nil,
            onClick = function() SetProp("font", (v ~= "" and v) or nil) end }
        end
        SW.ShowContextMenu(fItems)
      end)
    end)
    It(b.badge and L["TTD_BADGE_OFF"] or L["TTD_BADGE"], function() TD.SetBadge(not b.badge) end)
    It(L["TTD_SIZE_UP"], function() SetProp("size", math.min(30, size + 1)) end)
    It(L["TTD_SIZE_DOWN"], function() SetProp("size", math.max(7, size - 1)) end)
    It(b.caps and L["TTD_CAPS_OFF"] or L["TTD_CAPS"], function() SetProp("caps", not b.caps or nil) end)
    Sep()
    It(L["SETTINGS_ALIGN_LEFT"], function() SetProp("align", b.sameLine and "LEFT" or nil) end)
    It(L["SETTINGS_ALIGN_CENTER"], function() SetProp("align", "CENTER") end)
    It(L["SETTINGS_ALIGN_RIGHT"], function() SetProp("align", (not b.sameLine) and "RIGHT" or nil) end)
    Sep()
    for _, k in ipairs(TPm().BULLETS) do
      local cur = (b.bullet or "none") == k
      It(L["TTD_BULLET"] .. " : " .. L["TTD_B_" .. k:upper()], function() SetProp("bullet", k ~= "none" and k or nil) end,
        cur and { 1, 0.82, 0.2 } or nil)
    end
    It(b.vbar and L["TTD_VBAR_OFF"] or L["TTD_VBAR"], function() SetProp("vbar", not b.vbar or nil) end)
    Sep()
    It(L["TTD_COLOR"] .. " : " .. L["TTD_COL_GAME"], function() SetProp("color", nil) end)
    It(L["TTD_COLOR"] .. " : " .. L["TTD_COL_ACCENT"], function() SetProp("color", "accent") end)
    It(L["TTD_COLOR"] .. " : " .. L["TTD_COL_THEMED"], function() SetProp("color", "themed") end)
  end
  Sep()
  It(L["TTD_MOVE_UP"], function() Step(-1) end)
  It(L["TTD_MOVE_DOWN"], function() Step(1) end)
  It(string.format(L["TTD_ADD_BELOW"], L["TTD_DIV_LINE"]), function() AddDivider("line") end)
  It(string.format(L["TTD_ADD_BELOW"], L["TTD_DIV_FADE"]), function() AddDivider("fade") end)
  It(string.format(L["TTD_ADD_BELOW"], L["TTD_DIV_SPACE"]), function() AddDivider("space") end)
  SW.ShowContextMenu(items)
end

-------------------------------------------------------------------------------------------------------------------
-- Rafraichissement global
-------------------------------------------------------------------------------------------------------------------
Changed = function(relist)
  if relist then RebuildList() else
    for _, row in ipairs(rows) do if row:IsShown() then StyleRow(row) end end
  end
  RenderPreview()
  RefreshInspector(false)
  -- Vraies infobulles et page du GUI : regroupes (un curseur qu'on glisse change la valeur a chaque image)
  if not S.pendingExt then
    S.pendingExt = true
    C_Timer.After(0.08, function()
      S.pendingExt = nil
      local P = TPm()
      if P and P.Refresh then P.Refresh() end
      if TD.onChanged then TD.onChanged() end
    end)
  end
end

local subBar, subBtns = nil, {}
local function RefreshSubTabs()
  if not subBar then return end
  for _, b in ipairs(subBtns) do b:Hide() end
  local cur = CurSub()
  local r, g, bb = Accent()
  local prev
  -- Collection : un bouton par type (montures, jouets, mascottes), chacun avec son gabarit
  local coll = TPm().IsCollection(S.kind)
  if coll then cur = S.kind end
  for k, t in ipairs(coll and TPm().CollectionTabs() or (TPm().SUBTYPES and TPm().SUBTYPES[S.kind]) or {}) do
    local b = subBtns[k]
    if not b then
      b = MakeBtn(subBar, "", 110, nil)
      if ns.SetPixelBackdrop then
        ns.SetPixelBackdrop(b, 1, WHITE)
        b:SetBackdropColor(0.08, 0.08, 0.12, 1)
      end
      subBtns[k] = b
    end
    local key = t.key
    b._lbl:SetText(L[t.label])
    b:SetScript("OnClick", function()
      if coll then return TD.SetKind(key) end
      local wasRecipe = CurSub() == "recipe"
      S.sub[S.kind] = key
      -- Recettes : autre liste de blocs (indices differents) ; selection du cadre gardee
      if wasRecipe ~= (CurSub() == "recipe") and S.sel ~= 0 then S.sel = nil end
      local sb = Sel()
      if sb and not InSub(sb) then S.sel = nil end
      RefreshSubTabs()
      RebuildList()
      RenderPreview()
      RefreshInspector(true)
    end)
    local on = key == cur
    b:SetBackdropBorderColor(on and r or 0.3, on and g or 0.3, on and bb or 0.35, on and 1 or 0.8)
    b._lbl:SetTextColor(on and r or 0.85, on and g or 0.85, on and bb or 0.85)
    b:ClearAllPoints()
    if prev then b:SetPoint("LEFT", prev, "RIGHT", 6, 0) else b:SetPoint("LEFT", subBar, "LEFT", 0, 0) end
    b:Show()
    prev = b
  end
end

local function SetKind(kind)
  -- Onglet Collection : dernier type de collection ouvert, sinon le premier disponible
  if kind == "collection" then
    local tabsC = TPm().CollectionTabs()
    kind = S.colKind or (tabsC[1] and tabsC[1].key) or "item"
  end
  if TPm().IsCollection(kind) then S.colKind = kind end
  S.kind = kind
  S.sel = nil
  RefreshTabs()
  RefreshSubTabs()
  RebuildList()
  RenderPreview()
  RefreshInspector(true)
end
TD.SetKind = SetKind

-------------------------------------------------------------------------------------------------------------------
-- Construction
-------------------------------------------------------------------------------------------------------------------
-- Confirmation en deux clics : 1er clic = le bouton demande confirmation (4 s), 2e clic = action
local function Confirmable(btn, text, fn)
  btn:SetScript("OnClick", function(self)
    if self._armed then
      self._armed = nil
      self._lbl:SetText(text)
      fn()
      return
    end
    self._armed = true
    self._lbl:SetText(L["TTD_CONFIRM"])
    self._lbl:SetTextColor(1, 0.45, 0.45)
    C_Timer.After(4, function()
      if self._armed then self._armed = nil; self._lbl:SetText(text); self._lbl:SetTextColor(1, 1, 1) end
    end)
  end)
end

local function ApplyPreset(key)
  local db = DB()
  db.designPreset = key
  db.designTemplates = nil
  S.cache = {}
  S.sel = nil
  Changed(true)
end

local function Build()
  win = CreateFrame("Frame", "AishCoreTooltipDesigner", UIParent)
  win:SetSize(WIN_W, WIN_H)
  win:SetPoint("CENTER")
  win:SetFrameStrata("FULLSCREEN")
  win:SetToplevel(true)
  win:EnableMouse(true)
  win:SetMovable(true)
  win:SetClampedToScreen(true)
  win:RegisterForDrag("LeftButton")
  win:SetScript("OnDragStart", win.StartMoving)
  win:SetScript("OnDragStop", win.StopMovingOrSizing)
  SW.ApplyPanelBackground(win)
  tinsert(UISpecialFrames, "AishCoreTooltipDesigner")

  local title = win:CreateFontString(nil, "OVERLAY")
  title:SetFont(ns.Media.fontGui, 15)
  title:SetPoint("TOPLEFT", 16, -14)
  title:SetTextColor(Accent())
  title:SetText(L["TTD_TITLE"])
  local close = SW.CreateCloseButton(win, 22)
  close:SetPoint("TOPRIGHT", -8, -8)

  -- Onglets + activation du type
  local prevTab
  for _, t in ipairs(KIND_TABS) do
    local kind = t[1]
    if kind ~= "collection" or #TPm().CollectionTabs() > 0 then
    local b = MakeBtn(win, L[t[2]], 120, function() SetKind(kind) end)
    -- Bordure d'1 pixel d'ecran (nette a toute echelle)
    if ns.SetPixelBackdrop then
      ns.SetPixelBackdrop(b, 1, WHITE)
      b:SetBackdropColor(0.08, 0.08, 0.12, 1)
    end
    if prevTab then b:SetPoint("LEFT", prevTab, "RIGHT", 6, 0) else b:SetPoint("TOPLEFT", win, "TOPLEFT", 260, -12) end
    tabs[kind] = b
    prevTab = b
    end
  end
  cbKind = SW.CreateCheckbox(win, L["TTD_ENABLE_KIND"], L["TTD_ENABLE_KIND_TT"], 200)
  cbKind:SetPoint("LEFT", prevTab, "RIGHT", 18, 0)
  cbKind.onChanged = function(v)
    DB()[TPm().ENABLE_KEY[S.kind]] = v and true or false
    local T = ns.Modules and ns.Modules.Tooltips
    if T and T.ApplySettings then T.ApplySettings() end
    if TD.onChanged then TD.onChanged() end
  end

  -- Gabarit pret
  local presets = {}
  for _, t in ipairs(ns.TooltipTemplates or {}) do
    presets[#presets + 1] = { value = t.key, text = L["TOOLTIP_TPL_" .. t.key:upper()] }
  end
  -- Choix dans la liste, puis "Appliquer" (deux clics) : remplace les modifications des trois types
  local ddPreset = SW.CreateDropdown(win, "", presets, 140)
  local bApply = SW.CreateActionBtn(win, L["TTD_APPLY_TPL"], 120)
  bApply:SetPoint("TOPRIGHT", win, "TOPRIGHT", -40, -12)
  ddPreset:SetPoint("RIGHT", bApply, "LEFT", -6, 0)
  local pendingPreset
  ddPreset.onChanged = function(v) if not loading then pendingPreset = v end end
  Confirmable(bApply, L["TTD_APPLY_TPL"], function() ApplyPreset(pendingPreset or DB().designPreset or "aish") end)
  win._preset = ddPreset

  -- Colonne gauche : liste
  local left = CreateFrame("Frame", nil, win)
  left:SetPoint("TOPLEFT", 12, -50)
  left:SetPoint("BOTTOMLEFT", 12, 79)
  left:SetWidth(LIST_W)
  local lbg = left:CreateTexture(nil, "BACKGROUND")
  lbg:SetAllPoints()
  lbg:SetColorTexture(0, 0, 0, 0.35)
  local sf = CreateFrame("ScrollFrame", nil, left)
  sf:SetPoint("TOPLEFT", 4, -4)
  sf:SetPoint("BOTTOMRIGHT", -4, 4)
  list = CreateFrame("Frame", nil, sf)
  list:SetSize(LIST_W - 8, 100)
  sf:SetScrollChild(list)
  sf:EnableMouseWheel(true)
  sf:SetScript("OnMouseWheel", function(self, d)
    if SW.SmoothScroll and SW.SmoothScroll(self, d, 60) then return end
    local m = math.max(0, list:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(m, self:GetVerticalScroll() - d * 60)))
  end)
  list:SetScript("OnUpdate", DragTick)

  -- Boutons sous la liste
  local bLine = MakeBtn(win, L["TTD_ADD_LINE"], 58, function() AddDivider("line") end)
  bLine:SetPoint("TOPLEFT", left, "BOTTOMLEFT", 0, -8)
  local bFade = MakeBtn(win, L["TTD_ADD_FADE"], 58, function() AddDivider("fade") end)
  bFade:SetPoint("LEFT", bLine, "RIGHT", 5, 0)
  local bSpace = MakeBtn(win, L["TTD_ADD_SPACE"], 58, function() AddDivider("space") end)
  bSpace:SetPoint("LEFT", bFade, "RIGHT", 5, 0)
  local bCols = MakeBtn(win, L["TTD_ADD_COLS"], 58, function() AddDivider("columns") end)
  bCols:SetPoint("LEFT", bSpace, "RIGHT", 5, 0)

  -- Centre : apercu
  -- Sous-types au-dessus de l'apercu
  subBar = CreateFrame("Frame", nil, win)
  subBar:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, 0)
  subBar:SetSize(400, 24)
  stage = CreateFrame("Frame", nil, win)
  stage:SetPoint("TOPLEFT", left, "TOPRIGHT", 12, -32)
  stage:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -(INSP_W + 24), 50)
  -- Fond : capture d'ecran en textures de la scene elle-meme (et non en cadres enfants) : rien ne peut plus passer
  -- devant l'apercu, quel que soit le niveau des cadres. Recadree (remplit la scene sans deformation).
  local shot = stage:CreateTexture(nil, "BACKGROUND")
  shot:SetTexture("Interface\\AddOns\\AishCore\\Media\\UI\\previewscreen.png")
  shot:SetPoint("TOPLEFT", 1, -1)
  shot:SetPoint("BOTTOMRIGHT", -1, 1)
  local shade = stage:CreateTexture(nil, "BORDER")
  shade:SetAllPoints(shot)
  shade:SetColorTexture(0, 0, 0, 0.55)
  local function FitShot()
    local w, h = stage:GetWidth(), stage:GetHeight()
    if not (w and h and w > 0 and h > 0) then return end
    local k = math.max(w / 1280, h / 720)
    local fx, fy = w / (1280 * k), h / (720 * k)
    shot:SetTexCoord(0.5 - fx / 2, 0.5 + fx / 2, 0.5 - fy / 2, 0.5 + fy / 2)
  end
  stage:SetScript("OnSizeChanged", FitShot)
  FitShot()
  -- Support de l'apercu : toute la scene (taille reelle), loin devant la capture d'ecran du fond
  holder = CreateFrame("Frame", nil, stage)
  holder:SetAllPoints(stage)
  holder:SetFrameLevel(stage:GetFrameLevel() + 10)
  holder:SetScale(ZOOM)
  panel = TPm().NewPanel(holder, win:GetFrameStrata())
  panel:SetClampedToScreen(false)

  -- Reinitialiser le type affiche (retour au gabarit pret)
  local bReset = SW.CreateActionBtn(win, L["TTD_RESET"], 130)
  Confirmable(bReset, L["TTD_RESET"], function()
    local db = DB()
    if db.designTemplates then db.designTemplates[S.kind] = nil end
    S.sel = nil
    Changed(true)
  end)
  bReset:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -(INSP_W + 24), 14)
  -- Supprimer le separateur selectionne
  -- Supprimer (separateur / colonnes selectionnes) : fond rouge, sous les boutons d'ajout
  local bDel = SW.CreateActionBtn(win, L["TTD_DELETE"], LIST_W - 8, { 0.42, 0.07, 0.07, 1 }, { 0.75, 0.2, 0.2, 1 })
  bDel:SetScript("OnClick", DeleteSel)
  bDel:SetPoint("TOPLEFT", bLine, "BOTTOMLEFT", 0, -5)

  -- Droite : reglages
  insp = CreateFrame("Frame", nil, win)
  insp:SetPoint("TOPRIGHT", win, "TOPRIGHT", -12, -50)
  insp:SetPoint("BOTTOMRIGHT", win, "BOTTOMRIGHT", -12, 14)
  insp:SetWidth(INSP_W)
  local ibg = insp:CreateTexture(nil, "BACKGROUND")
  ibg:SetAllPoints()
  ibg:SetColorTexture(0, 0, 0, 0.35)
  inspTitle = insp:CreateFontString(nil, "OVERLAY")
  inspTitle:SetFont(ns.Media.fontGui, 13)
  inspTitle:SetPoint("TOPLEFT", 10, -10)
  inspTitle:SetPoint("RIGHT", insp, "RIGHT", -10, 0)
  inspTitle:SetJustifyH("LEFT")
  inspTitle:SetTextColor(Accent())
  local isf = CreateFrame("ScrollFrame", nil, insp)
  isf:SetPoint("TOPLEFT", 4, -34)
  isf:SetPoint("BOTTOMRIGHT", -4, 4)
  insp.child = CreateFrame("Frame", nil, isf)
  insp.child:SetSize(INSP_W - 8, 100)
  isf:SetScrollChild(insp.child)
  isf:EnableMouseWheel(true)
  isf:SetScript("OnMouseWheel", function(self, d)
    if SW.SmoothScroll and SW.SmoothScroll(self, d, 60) then return end
    local m = math.max(0, insp.child:GetHeight() - self:GetHeight())
    self:SetVerticalScroll(math.max(0, math.min(m, self:GetVerticalScroll() - d * 60)))
  end)
  BuildInspector(insp.child)

  -- Mode de couleur : le nuancier n'apparait qu'en "personnalisee"
  for _, ws in pairs(groups) do
    for _, w in ipairs(ws) do
      if w._gridKind == "dropdown" and (w._colorMode or (w._key and (w._key:find("[Cc]olor$") or w._key == "color"))) then
        local orig = w.onChanged
        w.onChanged = function(v)
          w._curMode = v
          if orig then orig(v) end
        end
      end
    end
  end
  -- "pairMode" : pair / rightOnly
  for _, w in ipairs(groups.el or {}) do
    if w._key == "pairMode" then
      w.onChanged = function(v)
        if loading then return end
        local tpl = Editable(S.kind)
        local bl = tpl.blocks[S.sel]
        if not bl then return end
        bl.rightOnly = (v == "right") or nil
        bl.pair = (v == "join") and "join" or nil
        Changed()
      end
    end
  end

  -- Prechargement des polices de la liste (le jeu ne charge une police qu'a sa 1re utilisation : sans cela,
  -- le texte de l'apercu restait vide jusqu'a ce qu'une vraie infobulle l'utilise)
  local preload = CreateFrame("Frame", nil, win)
  preload:SetSize(1, 1)
  preload:SetPoint("TOPLEFT", win, "TOPLEFT", 2, -2)
  preload:SetAlpha(0.01)
  local preloaded = false
  local function Preload()
    if preloaded then return end
    preloaded = true
    for _, f in ipairs(ns.GetFontList and ns.GetFontList() or {}) do
      local path = type(f) == "table" and (f.value or f.path) or f
      if type(path) == "string" and path ~= "" then
        local fs = preload:CreateFontString(nil, "OVERLAY")
        if pcall(fs.SetFont, fs, path, 10, "") then
          fs:SetPoint("TOPLEFT")
          fs:SetText("Aa")
        end
      end
    end
  end

  win:SetScript("OnShow", function()
    win:Raise()   -- au-dessus des autres fenetres de la meme strate des l'ouverture
    Preload()
    loading = true
    ddPreset:SetValue(DB().designPreset or "aish")
    loading = false
    SetKind(S.kind)
    -- Panneau masque puis remontre apres les premiers rendus : force le jeu a le reclasser pour le dessin
    for _, d in ipairs({ 0, 0.2, 0.6 }) do
      C_Timer.After(d, function()
        if win:IsShown() and panel then panel:Hide(); panel:Show() end
      end)
    end
    -- Polices chargees par le jeu apres coup : apercu redessine (meme effet que changer de type a la main)
    for _, d in ipairs({ 0.3, 1 }) do
      C_Timer.After(d, function() if win:IsShown() then SetKind(S.kind) end end)
    end
  end)
  -- Niveau de la fenetre change (premier plan) : apercu recale et redessine (bordure du fond, icone...)
  win:SetScript("OnUpdate", function()
    if pvDrag then PvTick(); return end   -- glisser dans l'apercu : pas de nouveau rendu pendant le geste
    if stage and stage:GetFrameLevel() ~= lastBase then RenderPreview() end
  end)
  win:SetScript("OnHide", function()
    drag = nil
    if pvDrag then pvDrag = nil; if pvGhost then pvGhost:Hide() end; if pvMark then pvMark:Hide() end end
    if TD.onChanged then TD.onChanged() end
  end)
  win:Hide()
end

function TD.Open(kind)
  if not win then Build() end
  if kind then S.kind = kind end
  if win:IsShown() then SetKind(S.kind) else win:Show() end
end

function TD.Toggle()
  if win and win:IsShown() then win:Hide() else TD.Open() end
end

SLASH_AISHTOOLTIP1 = "/aishtooltip"
-- (pas de raccourci /att : commande de All The Things)
-- /aishtooltip debug : etat du panneau d'apercu (fenetre ouverte)
local function Diag(name, f)
  if not f then print("  " .. name .. " = nil"); return end
  local l, b, w, h = f:GetRect()
  print(string.format("  %s shown=%s visible=%s alpha=%.2f/%.2f scale=%.2f/%.2f strata=%s lvl=%d rect=%s,%s %sx%s pts=%d",
    name, tostring(f:IsShown()), tostring(f:IsVisible()), f:GetAlpha() or -1,
    f.GetEffectiveAlpha and f:GetEffectiveAlpha() or -1, f:GetScale() or -1, f:GetEffectiveScale() or -1,
    tostring(f:GetFrameStrata()), f:GetFrameLevel() or -1, tostring(l and math.floor(l)), tostring(b and math.floor(b)),
    tostring(w and math.floor(w)), tostring(h and math.floor(h)), f:GetNumPoints() or -1))
end
-- Cadres affiches au-dessus de l'apercu (strate plus haute, ou meme strate et niveau plus haut) qui couvrent son centre
local STRATA_N = { BACKGROUND = 1, LOW = 2, MEDIUM = 3, HIGH = 4, DIALOG = 5, FULLSCREEN = 6, FULLSCREEN_DIALOG = 7, TOOLTIP = 8 }
local function IsDescendant(f, root)
  local depth = 0
  while f and depth < 40 do
    if f == root then return true end
    local ok, par = pcall(f.GetParent, f)
    f = ok and par or nil
    depth = depth + 1
  end
  return false
end
local function CoverOne(f, cx, cy, ps, pl)
  if not f:IsVisible() or IsDescendant(f, panel) then return end
  local fl, fb, fw, fh = f:GetRect()
  if type(fl) ~= "number" or type(fw) ~= "number" then return end
  local fe = f:GetEffectiveScale()
  if cx < fl * fe or cx > (fl + fw) * fe or cy < fb * fe or cy > (fb + fh) * fe then return end
  local fs, flv = STRATA_N[f:GetFrameStrata()] or 0, f:GetFrameLevel()
  if fs > ps or (fs == ps and flv >= pl) then
    local par = f:GetParent()
    local dn = f.GetDebugName and f:GetDebugName() or "?"
    local line = string.format("%s / %s (parent %s) type=%s strata=%s lvl=%d alpha=%.2f taille=%dx%d souris=%s",
      tostring(f:GetName()), tostring(dn), tostring(par and (par.GetDebugName and par:GetDebugName() or par:GetName())),
      tostring(f:GetObjectType()), tostring(f:GetFrameStrata()), flv, f:GetEffectiveAlpha() or -1,
      math.floor(fw * fe + 0.5), math.floor(fh * fe + 0.5), tostring(f:IsMouseEnabled()))
    -- Textures visibles du cadre (fichier / couleur) : ce qu'il dessine par-dessus l'apercu
    for _, r in ipairs({ f:GetRegions() }) do
      if r:IsObjectType("Texture") and r:IsVisible() then
        local tex = r:GetTexture() or r:GetTextureFileID() or "couleur"
        local cr, cg, cb, ca = r:GetVertexColor()
        line = line .. string.format(" || texture %s a=%.2f couleur=%.2f,%.2f,%.2f,%.2f", tostring(tex), r:GetAlpha() or -1,
          cr or -1, cg or -1, cb or -1, ca or -1)
      end
    end
    line = line .. " || enfants=" .. select("#", f:GetChildren())
    return line
  end
end

local function CoverScan()
  if not (panel and EnumerateFrames) then print("  scan impossible"); return end
  local l, b, w, h = panel:GetRect()
  if not l then print("  panneau sans position"); return end
  local es = panel:GetEffectiveScale()
  local cx, cy = (l + w / 2) * es, (b + h / 2) * es
  local ps, pl = STRATA_N[panel:GetFrameStrata()] or 0, panel:GetFrameLevel()
  local n, errs, f = 0, 0, EnumerateFrames()
  while f do
    local ok, line = pcall(CoverOne, f, cx, cy, ps, pl)
    if not ok then
      errs = errs + 1
      if errs == 1 then print("  1re erreur : " .. tostring(line)) end
    elseif line then
      n = n + 1
      if n <= 15 then print("  devant : " .. line) end
    end
    f = EnumerateFrames(f)
  end
  print("  cadres devant l'apercu : " .. n .. " (illisibles : " .. errs .. ")")
end

local function DebugDump()
  print("|cffffcc00[AishTooltip]|r kind=" .. tostring(S.kind))
  Diag("win", win); Diag("stage", stage); Diag("holder", holder); Diag("panel", panel)
  if panel and panel.icon then Diag("panel.icon", panel.icon) end
  if panel then
    print("  nfs=" .. tostring(panel.nfs) .. " hits=" .. tostring(#panel.hits) .. " fontPending=" .. tostring(panel.fontPending)
      .. " tries=" .. tostring(panel.fontTries))
    local fs = panel.fs and panel.fs[1]
    if fs then
      local fl, fb, fw, fh = fs:GetRect()
      print("  fs1 '" .. tostring(fs:GetText()) .. "' shown=" .. tostring(fs:IsShown()) .. " visible=" .. tostring(fs:IsVisible())
        .. " rect=" .. tostring(fl) .. "," .. tostring(fb) .. " " .. tostring(fw) .. "x" .. tostring(fh)
        .. " largeur texte=" .. tostring(fs:GetStringWidth()) .. " font=" .. tostring((fs:GetFont())))
    end
  end
  local T = ns.Modules and ns.Modules.Tooltips
  if T and T.SkinState and panel then print("  skin : " .. tostring(T.SkinState(panel))) end
  local ok, err = pcall(CoverScan)
  if not ok then print("  scan : erreur " .. tostring(err)) end
end
TD.DebugDump = DebugDump

SlashCmdList.AISHTOOLTIP = function(msg)
  if msg and msg:lower():find("debug") then
    DebugDump()
    return
  end
  TD.Toggle()
end
