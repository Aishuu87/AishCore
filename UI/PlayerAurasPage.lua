-- UI/PlayerAurasPage.lua : page "Auras du joueur" du GUI (logique : Modules/PlayerAuras.lua).
-- Meme principe que la page Barres de vie : bloc epingle (titre + interrupteur du module, selecteur de barre (zones de
-- base, barres custom, ajout) + interrupteur de la barre, apercu de la barre : clic droit = sa section, bouton Tester).
-- Puis sections de la barre selectionnee (les sections custom sont masquees sur les zones de base).
local addonName, ns = ...
local L     = ns.L
local SW    = ns.SharedWidgets
local Theme = ns.Theme

local PREVIEW_H = 150
local TITLE_H, PIN_TOP_H = 30, 26
local PREVIEW_MAX_SCALE = 1.6
local GRAY = 0.35
-- Copie vers une autre barre : tous les reglages d'aspect, sauf la position et les filtres propres aux barres custom
local NOT_COPIED = { x = true, y = true, screenPoint = true, enabled = true, kind = true, name = true, spells = true, cats = true,
                     removeFromMain = true, maxDurationSec = true }

local function PA() return ns.Modules and ns.Modules.PlayerAuras end

-- Reglages d'aspect : les vraies auras ne les prennent qu'au /reload (boutons natifs stylés a leur creation).
-- Pendant l'edition, fausses auras sur la barre modifiee ; en quittant la page, proposition de /reload.
local LIVE_KEYS = { x = true, y = true, screenPoint = true, enabled = true,
                    fadeEnabled = true, fadeOocAlpha = true, fadeCombatAlpha = true, fadeHover = true }
StaticPopupDialogs["AISHCORE_PLAYERAURAS_RELOAD"] = {
  text = L["PA_RELOAD_PROMPT"],
  button1 = RELOADUI,
  button2 = L["CDM_RELOAD_LATER"],
  OnAccept = function() ReloadUI() end,
  timeout = 0,
  whileDead = true,
  hideOnEscape = true,
}
local function Root()
  ns.DB.playerAuras = ns.DB.playerAuras or {}
  return ns.DB.playerAuras
end
local function RGet(key)
  local v = ns.DB.playerAuras and ns.DB.playerAuras[key]
  if v == nil and ns.Defaults.playerAuras then v = ns.Defaults.playerAuras[key] end
  return v
end
-- Barre selectionnee : zone de base ("buffs" / "debuffs") ou barre custom ("c<n>")
local function Sel()
  local g, m = ns._playerAurasSelected, PA()
  if g and m and m.Exists(g) then return g end
  return "buffs"
end
local function GGet(key, g)
  local m = PA()
  return m and m.V(g or Sel(), key)
end
local function GTable(g)
  local m = PA()
  return m and m.WBar(g or Sel()) or {}
end
local function SelKind() local m = PA(); return m and m.Kind(Sel()) or "buffs" end
local function IsCustom() local m = PA(); return m and not m.IsBase(Sel()) end

local ANCHORS
local function AnchorOptions()
  if not ANCHORS then
    ANCHORS = {}
    for _, p in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
      ANCHORS[#ANCHORS + 1] = { value = p, text = L["SETTINGS_ANCHOR_" .. p] }
    end
  end
  return ANCHORS
end

-- Grise un widget et lui retire la souris, sans le masquer (cf. UI/UnitBarsPage.lua)
local function Gray(w, on, keepAlpha)
  if not w._grayBlock then
    local b = CreateFrame("Frame", nil, w)
    b:SetAllPoints(w)
    b:SetFrameLevel(w:GetFrameLevel() + 20)
    b:EnableMouse(true)
    w._grayBlock = b
  end
  w._grayBlock:SetShown(on)
  if not keepAlpha then w:SetAlpha(on and GRAY or 1) end
end
function ns.BuildPlayerAurasPage(container, W, NewLayout)
  local ctx = NewLayout(container)
  ctx.noGrid = true
  local GAP = 12
  local function Cols(n) return math.floor((W - (n - 1) * GAP) / n) end
  local function Span(n, k) return (k or 1) * Cols(n) + ((k or 1) - 1) * GAP end
  local function CB(label, tt, n) return SW.CreateCheckbox(container, label, tt, Span(n)) end
  local function SL(label, lo, hi, step, n) return SW.CreateSlider(container, label, lo, hi, step, Span(n), true) end
  local function DD(label, opts, n) return SW.CreateDropdown(container, label, opts, Span(n)) end
  local function AR(label, opts, n) return SW.CreateAlignRow(container, label, Span(n), opts, true) end
  local function COL(label, n) return SW.CreateColorButton(container, label, Span(n)) end
  local function Row(n, ...)
    local args = { ... }
    for i = 1, select("#", ...) do
      if not args[i] then
        local e = CreateFrame("Frame", nil, container)
        e:SetSize(Cols(n), 1)
        e._leEmpty = true
        args[i] = e
      end
    end
    ctx:AddRowCentered(GAP, unpack(args))
    ctx:Spacer(4)
  end
  -- Sous-section : titre suivi d'un filet (cf. UI/UnitBarsPage.lua)
  local function Sub(key)
    local f = CreateFrame("Frame", nil, container)
    f:SetSize(W, 18)
    local lbl = f:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(ns.Media.fontGui, 10)
    lbl:SetPoint("LEFT", f, "LEFT", 0, 0)
    lbl:SetTextColor(unpack(Theme.textDim))
    lbl:SetText(L[key])
    local line = f:CreateTexture(nil, "ARTWORK")
    line:SetHeight(1)
    if SW.PixelLine then SW.PixelLine(line) end
    line:SetPoint("LEFT", lbl, "RIGHT", 8, 0)
    line:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    line:SetColorTexture(1, 1, 1, 0.12)
    f._leKind, f._leText = "subheader", L[key]
    ctx:Spacer(4)
    ctx:Add(f)
  end
  local function Header(key)
    ctx:Spacer(6)
    ctx:Add(SW.CreateSectionHeader(container, L[key], W))
  end

  local rbound, gbound = {}, {}
  local RefreshAll, RefreshPreview, RefreshStates
  local pending = false
  local function Changed(key)
    -- Reglage d'aspect : apercu a l'ecran de la barre modifiee, /reload propose en quittant la page
    if key ~= false and not (key and LIVE_KEYS[key]) then
      ns._paReloadPending = true
      ns._paEditing = true
      local m = PA()
      if m and m.SetEditPreview then m.SetEditPreview(Sel()) end
    end
    if pending then return end
    pending = true
    C_Timer.After(0, function()
      pending = false
      local m = PA()
      if m then m.ApplySettings() end
      RefreshStates()
      RefreshPreview()
    end)
  end
  -- Liaisons : reglage commun (racine de playerAuras) / reglage du groupe selectionne
  local function RBind(w, key, kind)
    rbound[#rbound + 1] = { w = w, key = key, kind = kind }
    w.onChanged = function(v)
      if kind == "number" then v = tonumber(v) or v end
      Root()[key] = v
      Changed(false)
    end
    return w
  end
  local function GBind(w, key, kind)
    gbound[#gbound + 1] = { w = w, key = key, kind = kind }
    w.onChanged = function(v)
      if kind == "number" then v = tonumber(v) or v end
      GTable()[key] = v
      Changed(key)
    end
    return w
  end

  -- Bloc epingle : titre, selecteur, apercu -----------------------------------------------------------------------
  local pin = CreateFrame("Frame", nil, container)
  local title = SW.CreateSectionHeader(pin, L["SETTINGS_CAT_PLAYER_AURAS"], W)
  title:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, 0)
  ctx:PinnedTitle(title, pin)
  local cbModule = RBind(SW.CreateCheckbox(container, L["PA_ENABLE"], L["PA_ENABLE_TT"], W), "enabled", "bool")
  local origModule = cbModule.onChanged
  cbModule.onChanged = function(v)
    origModule(v)
    if ns.InvalidateSettingsPage then ns.InvalidateSettingsPage("modulesOverview") end
  end
  ctx:TitleToggle(cbModule)

  local top = CreateFrame("Frame", nil, pin)
  top:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, -TITLE_H)
  top:SetPoint("TOPRIGHT", pin, "TOPRIGHT", 0, -TITLE_H)
  top:SetHeight(PIN_TOP_H)
  -- Menu : zones de base, barres custom, puis ajout d'une barre (buffs ou debuffs)
  local function BarOptions()
    local m = PA()
    local opts = { { value = "buffs", text = L["PA_BUFFS"] }, { value = "debuffs", text = L["PA_DEBUFFS"] } }
    local ids = m and m.CustomIds() or {}
    if #ids > 0 then
      opts[#opts + 1] = { separator = true }
      for _, id in ipairs(ids) do
        local tag = m.Kind(id) == "debuffs" and L["PA_DEBUFFS"] or L["PA_BUFFS"]
        opts[#opts + 1] = { value = id, text = m.BarName(id) .. "  |cff808080(" .. tag .. ")|r" }
      end
    end
    if m and #ids < m.MAX_CUSTOM then
      opts[#opts + 1] = { separator = true }
      opts[#opts + 1] = { value = "__add_buffs", text = "|cff33dd66+|r " .. L["PA_ADD_BUFF_BAR"] }
      opts[#opts + 1] = { value = "__add_debuffs", text = "|cff33dd66+|r " .. L["PA_ADD_DEBUFF_BAR"] }
    end
    return opts
  end
  local groupDD = SW.CreateDropdown(top, "", BarOptions(), 420)
  groupDD:SetPoint("CENTER", top, "CENTER", -32, 0)
  local toggle = SW.CreateToggle(top, 54)
  toggle:SetPoint("LEFT", groupDD, "RIGHT", 12, 0)
  groupDD.onChanged = function(v)
    local kind = type(v) == "string" and v:match("^__add_(%a+)$")
    if kind then
      local m = PA()
      local id = m and m.AddCustom(kind)
      if id then
        ns._playerAurasSelected = id
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
      end
    else
      ns._playerAurasSelected = v
    end
    RefreshAll()
  end
  toggle.onChanged = function(v)
    GTable().enabled = v and true or false
    Changed(false)
  end
  -- Clic droit sur le menu : activer / desactiver, renommer et supprimer (barres custom)
  local function AskName(default, cb)
    StaticPopupDialogs["AISHCORE_PA_BAR_NAME"] = StaticPopupDialogs["AISHCORE_PA_BAR_NAME"] or {
      text = L["PA_RENAME_PROMPT"], button1 = OKAY, button2 = CANCEL, hasEditBox = 1, maxLetters = 40,
      timeout = 0, whileDead = true, hideOnEscape = true,
      OnShow = function(self, data)
        local eb = self.editBox or (self.GetEditBox and self:GetEditBox())
        if eb then eb:SetText(data and data.default or ""); eb:HighlightText(); eb:SetFocus() end
      end,
      OnAccept = function(self, data)
        local eb = self.editBox or (self.GetEditBox and self:GetEditBox())
        if eb and data and data.cb then data.cb(eb:GetText()) end
      end,
      EditBoxOnEnterPressed = function(eb, data)
        if data and data.cb then data.cb(eb:GetText()) end
        eb:GetParent():Hide()
      end,
      EditBoxOnEscapePressed = function(eb) eb:GetParent():Hide() end,
    }
    StaticPopup_Show("AISHCORE_PA_BAR_NAME", nil, nil, { default = default, cb = cb })
  end
  local function AskDelete(name, cb)
    StaticPopupDialogs["AISHCORE_PA_BAR_DELETE"] = StaticPopupDialogs["AISHCORE_PA_BAR_DELETE"] or {
      text = L["PA_DELETE_PROMPT"], button1 = YES, button2 = NO,
      timeout = 0, whileDead = true, hideOnEscape = true, showAlert = true,
      OnAccept = function(_, data) if data and data.cb then data.cb() end end,
    }
    StaticPopup_Show("AISHCORE_PA_BAR_DELETE", name, nil, { cb = cb })
  end
  local function RenameBar(id)
    local m = PA()
    if not (m and m.Exists(id) and not m.IsBase(id)) then return end
    AskName(m.BarName(id), function(txt)
      if not m.Exists(id) then return end
      txt = (txt or ""):match("^%s*(.-)%s*$")
      m.WBar(id).name = txt ~= "" and txt or nil
      m.ApplySettings()
      RefreshAll()
    end)
  end
  local function DeleteBar(id)
    local m = PA()
    if not (m and m.Exists(id) and not m.IsBase(id)) then return end
    AskDelete(m.BarName(id), function()
      if not m.Exists(id) then return end
      m.DeleteCustom(id)
      if Sel() == id or not m.Exists(Sel()) then ns._playerAurasSelected = m.Kind(id) end
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
      RefreshAll()
    end)
  end
  local function BarMenu(id)
    local m = PA()
    if not m then return end
    id = id or Sel()
    if not m.Exists(id) then return end
    local on = m.V(id, "enabled") ~= false
    local items = {
      { label = on and L["PA_BAR_DISABLE"] or L["PA_BAR_ENABLE"], onClick = function()
          m.WBar(id).enabled = not on
          Changed(false)
          RefreshAll()
        end },
    }
    if not m.IsBase(id) then
      items[#items + 1] = { label = L["PA_BAR_RENAME"], onClick = function() RenameBar(id) end }
      items[#items + 1] = { separator = true }
      items[#items + 1] = { label = L["PA_DELETE_BAR"], color = { 1, 0.35, 0.35 }, onClick = function() DeleteBar(id) end }
    end
    SW.ShowContextMenu(items)
  end
  -- Clic droit sur une entree de la liste ouverte : meme menu, pour cette barre
  groupDD.onRightClick = function(v)
    if type(v) == "string" and not v:match("^__add_") then
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
      BarMenu(v)
    end
  end
  do
    local ddBtn = groupDD._btn
    if ddBtn then
      ddBtn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
      local orig = ddBtn:GetScript("OnClick")
      ddBtn:SetScript("OnClick", function(self, button, ...)
        if button == "RightButton" then
          PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
          BarMenu()
        elseif orig then
          orig(self, button, ...)
        end
      end)
      ddBtn:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["PA_BAR_MENU_HINT"], 1, 1, 1)
        GameTooltip:Show()
      end)
      ddBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
    end
  end

  local preview = CreateFrame("Frame", nil, pin, "BackdropTemplate")
  preview:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, -(TITLE_H + PIN_TOP_H + 6))
  preview:SetPoint("TOPRIGHT", pin, "TOPRIGHT", 0, -(TITLE_H + PIN_TOP_H + 6))
  preview:SetHeight(PREVIEW_H)
  preview:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  preview:SetBackdropBorderColor(unpack(Theme.border))
  preview:SetClipsChildren(true)
  SW.ApplyPreviewScreen(preview)
  local hint = preview:CreateFontString(nil, "OVERLAY")
  hint:SetFont(ns.Media.fontGui, 10)
  hint:SetTextColor(1, 1, 1, 1)
  hint:SetShadowColor(0, 0, 0, 0.9)
  hint:SetShadowOffset(1, -1)
  hint:SetPoint("BOTTOMLEFT", preview, "BOTTOMLEFT", 8, 6)
  hint:SetText(L["PA_PREVIEW_HINT"])
  local m0 = PA()
  local pf = m0 and m0.CreatePreview(preview)

  -- Bouton Tester : fausses auras a l'ecran (jusqu'au nombre max), deplacables a la souris
  local testBtn = SW.CreateActionBtn(preview, L["PA_TEST"], 130)
  testBtn:SetPoint("BOTTOMRIGHT", preview, "BOTTOMRIGHT", -6, 6)
  testBtn:SetFrameLevel(preview:GetFrameLevel() + 60)
  local function TestLabel()
    local m = PA()
    testBtn._lbl:SetText((m and m.IsTest()) and L["PA_TEST_STOP"] or L["PA_TEST"])
  end
  testBtn:SetScript("OnClick", function()
    local m = PA()
    if not m then return end
    if not m.IsTest() and InCombatLockdown() then
      print("|cff00ccff[AishCore]|r " .. L["PA_TEST_COMBAT"])
      return
    end
    m.SetTest(not m.IsTest())
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    TestLabel()
  end)
  testBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["PA_TEST"], 1, 1, 1)
    GameTooltip:AddLine(L["PA_TEST_TT"], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  testBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
  local RefreshMoveBtn   -- bouton "Deplacer les auras", plus bas
  ns.PlayerAurasTestChanged = function()
    if not testBtn:IsVisible() then return end
    TestLabel()
    if RefreshMoveBtn then RefreshMoveBtn() end
  end

  local function PinUp()
    if ns.SettingsPin then ns.SettingsPin(pin, TITLE_H + PIN_TOP_H + 6 + PREVIEW_H) end
  end
  container:HookScript("OnShow", PinUp)
  container:HookScript("OnHide", function()
    if ns.SettingsUnpin then ns.SettingsUnpin(pin) end
    -- Test et deplacement coupes en quittant la page ou en fermant le GUI, pas quand la page est reconstruite
    -- (redimensionnement du GUI) : verifie une fois la nouvelle page en place
    C_Timer.After(0.2, function()
      if ns.DragAllowed and ns.DragAllowed("playerAuras") then return end
      local m = PA()
      ns._paEditing = nil
      if m and m.SetEditPreview then m.SetEditPreview(nil) end
      if ns._paReloadPending then
        ns._paReloadPending = nil
        StaticPopup_Show("AISHCORE_PLAYERAURAS_RELOAD")
      end
      if m and m.IsTest() then m.SetTest(false) end
      if m and m.IsMoveMode() then m.SetMoveMode(false) end
    end)
  end)

  -- Deplacement des zones + copie des reglages (comme la page Barres dynamiques) -----------------------------------
  ctx:Spacer(8)
  local moveBtn = SW.CreateActionBtn(container, L["PA_MOVE"], Cols(3))
  RefreshMoveBtn = function()
    local m = PA()
    moveBtn._lbl:SetText((m and m.IsMoveMode()) and L["PA_LOCK"] or L["PA_MOVE"])
  end
  moveBtn:SetScript("OnClick", function()
    local m = PA()
    if not m then return end
    if not m.IsMoveMode() and InCombatLockdown() then
      print("|cff00ccff[AishCore]|r " .. L["PA_TEST_COMBAT"])
      return
    end
    m.SetMoveMode(not m.IsMoveMode())
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    RefreshMoveBtn()
  end)
  local copyBtn = SW.CreateActionBtn(container, L["EXTRABARS_COPY_TO"], Cols(3))
  local function CopyTo(from, to)
    local m = PA()
    local src, dst = GTable(from), GTable(to)
    local d = ns.Defaults.playerAuras and ns.Defaults.playerAuras[m and m.Kind(from) or "buffs"] or {}
    for k in pairs(d) do
      if not NOT_COPIED[k] then
        local v = GGet(k, from)
        dst[k] = type(v) == "table" and CopyTable(v) or v
      end
    end
    for k, v in pairs(src) do
      if not NOT_COPIED[k] and d[k] == nil then dst[k] = type(v) == "table" and CopyTable(v) or v end
    end
    print("|cff00ccff[AishCore]|r " .. L["PA_COPIED"])
    Changed()
  end
  copyBtn:SetScript("OnClick", function()
    local from = Sel()
    local items = {}
    local m = PA()
    for _, g in ipairs(m and m.AllIds() or {}) do
      if g ~= from then
        items[#items + 1] = { label = m.BarName(g), onClick = function() CopyTo(from, g) end }
      end
    end
    SW.ShowContextMenu(items)
  end)
  copyBtn:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["PA_COPY_HINT"], 1, 1, 1, 1, true)
    GameTooltip:Show()
  end)
  copyBtn:HookScript("OnLeave", function() GameTooltip:Hide() end)
  ctx:AddRow(8, moveBtn, copyBtn)

  -- Barre custom : sorts suivis (section masquee sur les zones de base)
  local customFrom = #ctx.flow
  Header("PA_SEC_CUSTOM")
  local nameBox = CreateFrame("Frame", nil, container)
  nameBox:SetSize(Span(4, 2), 40)
  local nameLbl = nameBox:CreateFontString(nil, "OVERLAY")
  nameLbl:SetFont(ns.Media.fontGui, 11)
  nameLbl:SetTextColor(unpack(Theme.textNormal))
  nameLbl:SetPoint("TOPLEFT", nameBox, "TOPLEFT", 2, 0)
  nameLbl:SetText(L["PA_BAR_NAME"])
  local nameEdit = CreateFrame("EditBox", nil, nameBox, "InputBoxTemplate")
  SW.StyleEditBox(nameEdit)
  nameEdit:SetAutoFocus(false)
  nameEdit:SetMaxLetters(40)
  nameEdit:SetPoint("BOTTOMLEFT", nameBox, "BOTTOMLEFT", 6, 0)
  nameEdit:SetPoint("BOTTOMRIGHT", nameBox, "BOTTOMRIGHT", 0, 0)
  nameEdit:SetHeight(20)
  local function SaveName()
    if not IsCustom() then return end
    local txt = (nameEdit:GetText() or ""):match("^%s*(.-)%s*$")
    local t = GTable()
    local new = txt ~= "" and txt or nil
    if t.name == new then return end
    t.name = new
    local m = PA()
    if m then m.ApplySettings() end
    groupDD:SetOptions(BarOptions())
    groupDD:SetValue(Sel())
  end
  nameEdit:SetScript("OnEnterPressed", function(self) SaveName(); self:ClearFocus() end)
  nameEdit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  nameEdit:SetScript("OnEditFocusLost", SaveName)
  local delBtn = SW.CreateActionBtn(container, L["PA_DELETE_BAR"], Cols(4))
  delBtn:SetScript("OnClick", function() DeleteBar(Sel()) end)
  Row(4, nameBox, delBtn, false)
  -- Sorts de la barre custom : ID, nom, lien colle ou sort glisse depuis le grimoire
  Header("PA_SEC_SPELLS")
  local spHint = container:CreateFontString(nil, "OVERLAY")
  spHint:SetFont(ns.Media.fontGui, 10)
  spHint:SetTextColor(0.55, 0.55, 0.55, 1)
  spHint:SetJustifyH("LEFT")
  spHint:SetWordWrap(true)
  spHint:SetSize(W - 10, 28)
  spHint:SetText(L["PA_SPELLS_HINT"])
  ctx:Add(spHint)
  local spRow = CreateFrame("Frame", nil, container)
  spRow:SetSize(W, 24)
  local spInput = CreateFrame("EditBox", nil, spRow, "InputBoxTemplate")
  SW.StyleEditBox(spInput)
  spInput:SetSize(W - 126, 20)
  spInput:SetPoint("LEFT", spRow, "LEFT", 6, 0)
  spInput:SetAutoFocus(false)
  local spAdd = SW.CreateActionBtn(spRow, L["EXTRABARS_BL_ADD"], 110)
  spAdd:SetPoint("RIGHT", spRow, "RIGHT", 0, 0)
  ctx:Add(spRow)
  local PER_ROW, CH = 3, 24
  local chipW = math.floor((W - (PER_ROW - 1) * GAP) / PER_ROW)
  local spList = CreateFrame("Frame", nil, container)
  spList:SetSize(W, CH)
  local spEmpty = spList:CreateFontString(nil, "OVERLAY")
  spEmpty:SetFont(ns.Media.fontGui, 10)
  spEmpty:SetTextColor(0.55, 0.55, 0.55, 1)
  spEmpty:SetPoint("LEFT", spList, "LEFT", 6, 0)
  spEmpty:SetText(L["PA_SPELLS_EMPTY"])
  ctx:Add(spList)
  local chips = {}
  local RefreshSpells
  local function Spells()
    local t = GTable()
    if type(t.spells) ~= "table" then t.spells = {} end
    return t.spells
  end
  local function NewChip()
    local chip = CreateFrame("Button", nil, spList, "BackdropTemplate")
    chip:SetSize(chipW, CH)
    chip:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
    chip:SetBackdropColor(0.06, 0.06, 0.07, 1)
    chip:SetBackdropBorderColor(unpack(Theme.border))
    chip.icon = chip:CreateTexture(nil, "ARTWORK")
    chip.icon:SetSize(16, 16)
    chip.icon:SetPoint("LEFT", chip, "LEFT", 4, 0)
    chip.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    chip.fs = chip:CreateFontString(nil, "OVERLAY")
    chip.fs:SetFont(ns.Media.fontGui, 10)
    chip.fs:SetPoint("LEFT", chip.icon, "RIGHT", 5, 0)
    chip.fs:SetPoint("RIGHT", chip, "RIGHT", -6, 0)
    chip.fs:SetJustifyH("LEFT")
    chip.fs:SetWordWrap(false)
    chip.fs:SetTextColor(unpack(Theme.textDim))
    chip:SetScript("OnClick", function(self)
      local list = Spells()
      for i = #list, 1, -1 do
        if tonumber(list[i]) == self.spellID then table.remove(list, i) end
      end
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
      GameTooltip:Hide()
      RefreshSpells()
      Changed()
    end)
    chip:SetScript("OnEnter", function(self)
      self.fs:SetTextColor(unpack(Theme.textNormal))
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetSpellByID(self.spellID)
      GameTooltip:AddLine(L["PA_SPELLS_REMOVE"], 1, 0.82, 0)
      GameTooltip:Show()
    end)
    chip:SetScript("OnLeave", function(self)
      self.fs:SetTextColor(unpack(Theme.textDim))
      GameTooltip:Hide()
    end)
    return chip
  end
  RefreshSpells = function()
    for _, chip in ipairs(chips) do chip:Hide() end
    local ids = {}
    if IsCustom() then
      for _, sid in ipairs(Spells()) do
        sid = tonumber(sid)
        if sid then ids[#ids + 1] = sid end
      end
    end
    for i, sid in ipairs(ids) do
      local chip = chips[i] or NewChip()
      chips[i] = chip
      chip.spellID = sid
      chip.icon:SetTexture(C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(sid) or 134400)
      local name = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(sid)
      chip.fs:SetText((name or "#" .. sid) .. "  |cff808080" .. sid .. "|r")
      local col, r = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
      chip:ClearAllPoints()
      chip:SetPoint("TOPLEFT", spList, "TOPLEFT", col * (chipW + GAP), -r * (CH + GAP))
      chip:Show()
    end
    spEmpty:SetShown(#ids == 0)
    local rows = math.max(1, math.ceil(#ids / PER_ROW))
    local h = rows * CH + (rows - 1) * GAP
    if math.abs(spList:GetHeight() - h) > 0.5 then
      spList:SetHeight(h)
      if ctx._finalized then ctx:Relayout() end
    end
  end
  local function AddSpell(sid)
    if not (IsCustom() and sid) then
      print("|cff00ccff[AishCore]|r " .. L["PA_SPELLS_INVALID"])
      return
    end
    local list = Spells()
    for _, v in ipairs(list) do if tonumber(v) == sid then sid = nil; break end end
    if sid then list[#list + 1] = sid end
    spInput:SetText("")
    spInput:ClearFocus()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    RefreshSpells()
    Changed()
  end
  local function AddFromInput()
    local m = PA()
    AddSpell(m and m.ResolveSpell(spInput:GetText()))
  end
  local function AddFromCursor()
    local kind, _, _, c = GetCursorInfo()
    if kind == "spell" then
      ClearCursor()
      AddSpell(tonumber(c))
    end
  end
  spAdd:SetScript("OnClick", AddFromInput)
  spInput:SetScript("OnEnterPressed", AddFromInput)
  spInput:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
  spInput:SetScript("OnReceiveDrag", AddFromCursor)
  spInput:HookScript("OnMouseDown", AddFromCursor)
  ctx:HideIf(customFrom, function() return not IsCustom() end)

  -- General (commun) ------------------------------------------------------------------------------------------------
  Header("UNITBARS_SEC_GENERAL")
  Row(3, RBind(CB(L["PA_HIDE_BLIZZARD"], L["PA_HIDE_BLIZZARD_TT"], 3), "hideBlizzard", "bool"), false, false)

  -- Position ----------------------------------------------------------------------------------------------------------
  local scrW, scrH = math.ceil(UIParent:GetWidth()), math.ceil(UIParent:GetHeight())
  Header("PA_SEC_POSITION")
  local slX = SW.TrackDB(GBind(SL(L["SETTINGS_OFFSET_X"], -scrW, scrW, 1, 4), "x", "number"), function() return GGet("x") end)
  local slY = SW.TrackDB(GBind(SL(L["SETTINGS_OFFSET_Y"], -scrH, scrH, 1, 4), "y", "number"), function() return GGet("y") end)
  -- Point de l'ecran ou s'accroche la zone (9 points) : X / Y recalcules, la zone ne saute pas
  local ddScreen = GBind(DD(L["PA_SCREEN_ANCHOR"], AnchorOptions(), 4), "screenPoint", "string")
  do
    local orig = ddScreen.onChanged
    ddScreen.onChanged = function(v)
      local m = PA()
      if m then m.ConvertScreenPoint(Sel(), v) end
      orig(v)
      C_Timer.After(0, function() if ns.PlayerAurasPagePosChanged then ns.PlayerAurasPagePosChanged() end end)
    end
  end
  local resetBtn = SW.CreateActionBtn(container, L["PA_RESET_POS"], Cols(4))
  resetBtn:SetScript("OnClick", function()
    -- Valeurs effacees : retour aux defauts de la barre (zone de base ou barre custom)
    local t = GTable()
    t.x, t.y, t.screenPoint, t.growDirection, t.growUpward = nil, nil, nil, nil, nil
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    RefreshAll()
    Changed(false)
  end)
  Row(4, ddScreen, slX, slY, resetBtn)

  -- Visibilite (fondu), propre a chaque zone : meme logique que Extra > Integration > zone de buffs --------------
  Header("SETTINGS_SEC_VISIBILITY")
  local cbFade = GBind(CB(L["PA_FADE_ENABLE"], L["PA_FADE_ENABLE_TT"], 4), "fadeEnabled", "bool")
  local fadeWs = {
    GBind(SL(L["SETTINGS_VIS_ELVUI_BUFFS_OOC_ALPHA"], 0, 1, 0.05, 4), "fadeOocAlpha", "number"),
    GBind(SL(L["SETTINGS_VIS_ELVUI_BUFFS_COMBAT_ALPHA"], 0, 1, 0.05, 4), "fadeCombatAlpha", "number"),
    GBind(CB(L["SETTINGS_VIS_ELVUI_BUFFS_HOVER"], L["SETTINGS_VIS_ELVUI_BUFFS_HOVER_TT"], 4), "fadeHover", "bool"),
  }
  Row(4, cbFade, fadeWs[1], fadeWs[2], fadeWs[3])

  -- Filtres, interactions et tri ------------------------------------------------------------------------------------
  Header("PA_SEC_FILTERS")
  local cbHidePerm = GBind(CB(L["PA_HIDE_PERMANENT"], L["PA_HIDE_PERMANENT_TT"], 4), "hidePermanent", "bool")
  local cbEnchants = GBind(CB(L["PA_SHOW_ENCHANTS"], L["PA_SHOW_ENCHANTS_TT"], 4), "showEnchants", "bool")
  local cbCancel = GBind(CB(L["PA_RIGHT_CLICK_CANCEL"], L["PA_RIGHT_CLICK_CANCEL_TT"], 4), "rightClickCancel", "bool")
  Row(4, GBind(CB(L["PA_ONLY_PLAYER"], L["PA_ONLY_PLAYER_TT"], 4), "onlyPlayer", "bool"),
    cbHidePerm, GBind(CB(L["PA_SHOW_TOOLTIPS"], L["PA_SHOW_TOOLTIPS_TT"], 4), "showTooltips", "bool"), false)
  -- Reglages propres a un type de barre : rangees masquees par la mise en page (une transparence serait ecrasee par
  -- les animations du GUI). Annulation : barres de buffs ; enchantements : zone Buffs de base, hors Forever.
  local function RowIf(fn, n, ...)
    local from = #ctx.flow
    Row(n, ...)
    local item = ctx.flow[from + 1]
    if item then item.hideIf = fn end
  end
  local function EnchantsOK() return Sel() == "buffs" and not ns.IsForever end
  local cbCancel2 = GBind(CB(L["PA_RIGHT_CLICK_CANCEL"], L["PA_RIGHT_CLICK_CANCEL_TT"], 4), "rightClickCancel", "bool")
  RowIf(function() return not EnchantsOK() end, 4, cbCancel, cbEnchants, false, false)
  RowIf(function() return EnchantsOK() or SelKind() ~= "buffs" end, 4, cbCancel2, false, false, false)
  Sub("SETTINGS_TA_SEC_SORT")
  local sortOpts = {}
  for _, m in ipairs({ { "index", "SETTINGS_SORT_BLIZZARD_ORDER" }, { "shortFirst", "SETTINGS_SORT_SHORT_FIRST" },
                       { "longFirst", "SETTINGS_SORT_LONG_FIRST" }, { "alpha", "SETTINGS_SORT_ALPHA" },
                       { "playerFirst", "SETTINGS_SORT_PLAYER_FIRST" } }) do
    sortOpts[#sortOpts + 1] = { value = m[1], text = L[m[2]] }
  end
  Row(4, GBind(DD(L["SETTINGS_SORT"], sortOpts, 4), "sortMode", "string"),
    GBind(CB(L["SETTINGS_TA_REVERSE_SORT"], L["SETTINGS_TA_REVERSE_SORT_TT"], 4), "reverseSort", "bool"), false, false)
  -- Filtres propres aux barres custom (sous-section masquee sur les zones de base)
  local cfFrom = #ctx.flow
  Sub("PA_SUB_CUSTOM_FILTERS")
  local cbRemoveMain = GBind(CB(L["PA_REMOVE_FROM_MAIN"], L["PA_REMOVE_FROM_MAIN_TT"], 4), "removeFromMain", "bool")
  local slMaxDur = GBind(SL(L["PA_MAX_DURATION_SEC"], 0, 600, 5, 4), "maxDurationSec", "number")
  slMaxDur:HookScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_TOP")
    GameTooltip:SetText(L["PA_MAX_DURATION_SEC"], 1, 1, 1)
    GameTooltip:AddLine(L["PA_MAX_DURATION_SEC_TT"], 0.8, 0.8, 0.8, true)
    GameTooltip:Show()
  end)
  slMaxDur:HookScript("OnLeave", function() GameTooltip:Hide() end)
  Row(4, cbRemoveMain, slMaxDur, false, false)
  -- Categories de Blizzard (jetons du filtre natif), une rangee par type de barre
  local catRows, catChecks = {}, {}
  for _, kind in ipairs({ "buffs", "debuffs" }) do
    local m = PA()
    local cats = m and m.CATEGORIES[kind] or {}
    local ws = {}
    for i = 1, 4 do
      local c = cats[i]
      if c then
        local cb = CB(L[c.label], L[c.label .. "_TT"], 4)
        local token = c.token
        cb.onChanged = function(v)
          local t = GTable()
          t.cats = t.cats or {}
          t.cats[token] = v and true or nil
          Changed()
        end
        catChecks[#catChecks + 1] = { w = cb, token = token, kind = kind }
        ws[i] = cb
      else
        ws[i] = false
      end
    end
    catRows[kind] = #ctx.flow
    Row(4, ws[1], ws[2], ws[3], ws[4])
  end
  ctx:HideIf(cfFrom, function() return not IsCustom() end)
  for kind, from in pairs(catRows) do
    local k = kind
    -- Rangee de categories de l'autre type de barre masquee (index from + 1 : la rangee elle-meme)
    local item = ctx.flow[from + 1]
    if item then item.hideIf = function() return not IsCustom() or SelKind() ~= k end end
  end

  -- Icones : disposition, icones, bordure, balayage (sous-sections) ------------------------------------------------
  Header("PA_SEC_ICONS")
  Sub("PA_SEC_LAYOUT")
  local arDir = GBind(AR(L["SETTINGS_TA_SEC_DIRECTION"], {
    { k = "LEFT", l = L["SETTINGS_ALIGN_LEFT"] }, { k = "RIGHT", l = L["SETTINGS_ALIGN_RIGHT"] },
  }, 4), "growDirection", "string")
  local cbUp = GBind(CB(L["SETTINGS_TA_GROW_UP"], L["SETTINGS_TA_GROW_UP_TT"], 4), "growUpward", "bool")
  -- Nouveau coin de depart : X / Y recalcules avant l'application, la rangee ne saute pas a l'ecran
  for _, e in ipairs({ { arDir, "dir" }, { cbUp, "up" } }) do
    local orig = e[1].onChanged
    e[1].onChanged = function(v)
      local m = PA()
      if m then
        local dir, up = GGet("growDirection"), GGet("growUpward")
        if e[2] == "dir" then dir = v else up = v end
        m.ConvertAnchor(Sel(), dir, up)
      end
      orig(v)
      C_Timer.After(0, function() if ns.PlayerAurasPagePosChanged then ns.PlayerAurasPagePosChanged() end end)
    end
  end
  Row(4, GBind(SL(L["SETTINGS_TA_MAX_PER_ROW"], 1, 40, 1, 4), "maxAuras", "number"),
    GBind(SL(L["SETTINGS_TA_NUM_ROWS"], 1, 10, 1, 4), "numRows", "number"),
    GBind(SL(L["PA_MAX_TOTAL"], 1, 40, 1, 4), "maxTotal", "number"),
    GBind(SL(L["SETTINGS_TA_ROW_SPACING"], 0, 40, 1, 4), "rowSpacing", "number"))
  Row(4, arDir, cbUp, false, false)
  Sub("PA_SUB_ICONS")
  Row(4, GBind(SL(L["SETTINGS_TA_ICON_SIZE"], 12, 64, 1, 4), "iconSize", "number"),
    GBind(SL(L["SETTINGS_SPACING"], 0, 20, 1, 4), "iconSpacing", "number"),
    GBind(SL(L["PA_ICON_ZOOM"], 0, 0.3, 0.01, 4), "iconZoom", "number"), false)
  Sub("PA_SUB_BORDER")
  local cbBorder = GBind(CB(L["SETTINGS_SHOW_BORDER"], L["SETTINGS_TA_SHOW_BORDER_TT"], 4), "showBorder", "bool")
  local slBorder = GBind(SL(L["SETTINGS_TA_BORDER_THICKNESS"], 0, 4, 1, 4), "borderSize", "number")
  local colBorder = GBind(COL(L["SETTINGS_BORDER_COLOR"], 4), "borderColor", "color")
  local cbDispel = GBind(CB(L["PA_DISPEL_COLORS"], L["PA_DISPEL_COLORS_TT"], 4), "dispelColors", "bool")
  Row(4, cbBorder, slBorder, colBorder, false)
  RowIf(function() return SelKind() ~= "debuffs" end, 4, cbDispel, false, false, false)
  Sub("PA_SUB_SWIPE")
  local cbSwipe = GBind(CB(L["SETTINGS_TA_SHOW_SWIPE"], L["SETTINGS_TA_SHOW_SWIPE_TT"], 4), "showSwipe", "bool")
  local cbRevSwipe = GBind(CB(L["SETTINGS_TA_REVERSE_SWIPE"], L["SETTINGS_TA_REVERSE_SWIPE_TT"], 4), "reverseSwipe", "bool")
  Row(4, cbSwipe, cbRevSwipe, false, false)

  -- Texte de duree --------------------------------------------------------------------------------------------------
  Header("SETTINGS_TA_SEC_DURATION_TEXT")
  local cbDur = GBind(CB(L["PA_SHOW_DURATION"], nil, 4), "showDuration", "bool")
  local durWs = {
    GBind(DD(L["SETTINGS_TA_DURATION_FONT"], ns.GetFontList(), 4), "durationFont", "string"),
    GBind(DD(L["SETTINGS_TEXT_OUTLINE"], ns.GetTextOutlineStyles(), 4), "durationOutlineStyle", "string"),
    GBind(SL(L["SETTINGS_TA_DURATION_SIZE"], 6, 24, 1, 4), "durationFontSize", "number"),
    GBind(COL(L["SETTINGS_TA_DURATION_COLOR"], 4), "durationColor", "color"),
    GBind(DD(L["SETTINGS_TA_DURATION_ANCHOR"], AnchorOptions(), 4), "durationAnchor", "string"),
    GBind(DD(L["SETTINGS_TA_RELATIVE_POINT"], AnchorOptions(), 4), "durationRelPoint", "string"),
    GBind(SL(L["SETTINGS_OFFSET_X"], -50, 50, 1, 4), "durationOffX", "number"),
    GBind(SL(L["SETTINGS_OFFSET_Y"], -50, 50, 1, 4), "durationOffY", "number"),
  }
  Row(4, cbDur, false, false, false)
  Row(4, durWs[1], durWs[2], durWs[3], durWs[4])
  Row(4, durWs[5], durWs[6], durWs[7], durWs[8])

  -- Texte des stacks ------------------------------------------------------------------------------------------------
  Header("SETTINGS_TA_SEC_STACKS_TEXT")
  Row(4, GBind(DD(L["SETTINGS_TA_STACKS_FONT"], ns.GetFontList(), 4), "countFont", "string"),
    GBind(DD(L["SETTINGS_TEXT_OUTLINE"], ns.GetTextOutlineStyles(), 4), "countOutlineStyle", "string"),
    GBind(SL(L["SETTINGS_TA_STACKS_SIZE"], 6, 24, 1, 4), "countFontSize", "number"),
    GBind(COL(L["SETTINGS_TA_STACKS_COLOR"], 4), "countColor", "color"))
  Row(4, GBind(DD(L["SETTINGS_TA_TEXT_ANCHOR"], AnchorOptions(), 4), "countAnchor", "string"),
    GBind(DD(L["SETTINGS_TA_RELATIVE_POINT"], AnchorOptions(), 4), "countRelPoint", "string"),
    GBind(SL(L["SETTINGS_OFFSET_X"], -50, 50, 1, 4), "countOffX", "number"),
    GBind(SL(L["SETTINGS_OFFSET_Y"], -50, 50, 1, 4), "countOffY", "number"))

  ctx:Spacer()
  ctx:Finalize()

  -- Apercu : la barre choisie dans le menu. Clic droit = section de l'element : rangee = Icones, texte des stacks,
  -- texte de duree ; fond vide = Visibilite.
  local textZones = {}
  local rowZone
  local function OpenSection(labelKey)
    local panel = ns.SettingsPanel
    if panel and panel.OpenSection then panel:OpenSection("playerAuras", L[labelKey]:upper(), true) end
  end
  local function NewZone(sectionKey, level)
    local z = CreateFrame("Button", nil, pf)
    z:SetFrameLevel(pf:GetFrameLevel() + level)
    z:RegisterForClicks("RightButtonUp")
    ns.AttachCursor(z, "preview")
    local hl = z:CreateTexture(nil, "OVERLAY")
    hl:SetAllPoints()
    hl:SetColorTexture(1, 1, 1, 0.12)
    hl:SetBlendMode("ADD")
    hl:Hide()
    local edges = {}
    for i = 1, 4 do edges[i] = z:CreateTexture(nil, "OVERLAY") end
    edges[1]:SetPoint("TOPLEFT");    edges[1]:SetPoint("TOPRIGHT");    edges[1]:SetHeight(1)
    edges[2]:SetPoint("BOTTOMLEFT"); edges[2]:SetPoint("BOTTOMRIGHT"); edges[2]:SetHeight(1)
    edges[3]:SetPoint("TOPLEFT");    edges[3]:SetPoint("BOTTOMLEFT");  edges[3]:SetWidth(1)
    edges[4]:SetPoint("TOPRIGHT");   edges[4]:SetPoint("BOTTOMRIGHT"); edges[4]:SetWidth(1)
    z._paint = function(hover)
      local c = Theme.accentText
      for _, t in ipairs(edges) do
        t:SetColorTexture(c[1], c[2], c[3], 0.9)
        t:SetShown(hover)
      end
      hl:SetShown(hover)
    end
    z:SetScript("OnEnter", function(self)
      self._paint(true)
      local m = PA()
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText((m and m.BarName(Sel()) or "") .. " : " .. L[sectionKey], 1, 1, 1)
      GameTooltip:AddLine(L["UNITBARS_PREVIEW_RCLICK"], 0.8, 0.8, 0.8)
      GameTooltip:Show()
    end)
    z:SetScript("OnLeave", function(self) self._paint(false); GameTooltip:Hide() end)
    z:SetScript("OnClick", function()
      PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
      OpenSection(sectionKey)
    end)
    z._paint(false)
    return z
  end
  if pf then
    pf:SetFrameLevel(preview:GetFrameLevel() + 5)
    rowZone = NewZone("PA_SEC_ICONS", 30)
    rowZone:SetPoint("TOPLEFT", pf.row, "TOPLEFT", -3, 3)
    rowZone:SetPoint("BOTTOMRIGHT", pf.row, "BOTTOMRIGHT", 3, -3)
  end
  -- Une zone par texte visible (stacks, duree) de chaque fausse icone, collee au texte (suit sa largeur)
  local function PlaceTextZones()
    local m = PA()
    if not (m and pf) then return end
    for i, icon in ipairs(pf.pool) do
      local z = textZones[i]
      if not z then
        z = { dur = NewZone("SETTINGS_TA_SEC_DURATION_TEXT", 40), cnt = NewZone("SETTINGS_TA_SEC_STACKS_TEXT", 45) }
        textZones[i] = z
      end
      local dur, cnt = m.PreviewTexts(icon)
      for _, e in ipairs({ { z.dur, dur }, { z.cnt, cnt } }) do
        local zone, fs = e[1], e[2]
        local txt = fs and fs:IsVisible() and fs:GetText()
        if txt and txt ~= "" and icon:IsShown() then
          zone:ClearAllPoints()
          zone:SetPoint("TOPLEFT", fs, "TOPLEFT", -2, 2)
          zone:SetPoint("BOTTOMRIGHT", fs, "BOTTOMRIGHT", 2, -2)
          zone:Show()
        else
          zone:Hide()
        end
      end
    end
  end
  -- Fond de l'apercu : clic droit = section Visibilite de la barre selectionnee
  local bgClick = CreateFrame("Button", nil, preview)
  bgClick:SetAllPoints()
  bgClick:SetFrameLevel(preview:GetFrameLevel() + 1)
  bgClick:RegisterForClicks("RightButtonUp")
  ns.AttachCursor(bgClick, "preview")
  bgClick:SetScript("OnClick", function()
    PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    OpenSection("SETTINGS_SEC_VISIBILITY")
  end)

  RefreshPreview = function()
    local m = PA()
    if not (m and pf) then return end
    m.StylePreview(pf, Sel())
    if rowZone then rowZone._paint(rowZone:IsMouseOver()) end
    local pw = preview:GetWidth()
    if not pw or pw < 50 then pw = W end
    pf:SetScale(math.max(0.2, math.min(PREVIEW_MAX_SCALE, (pw - 60) / math.max(1, pf:GetWidth()),
      (PREVIEW_H - 50) / math.max(1, pf:GetHeight()))))
    pf:ClearAllPoints()
    pf:SetPoint("CENTER", preview, "CENTER", 0, 8)
    PlaceTextZones()
    C_Timer.After(0.1, PlaceTextZones)   -- texte du compte a rebours pose par le widget Cooldown a l'image suivante
  end

  -- Grisages dependants
  RefreshStates = function()
    local off, buffs = title._moduleOff, SelKind() == "buffs"
    local fadeOn = GGet("fadeEnabled") == true
    for _, w in ipairs(fadeWs) do Gray(w, not fadeOn, off) end
    local borderOn = GGet("showBorder") ~= false
    Gray(slBorder, not borderOn, off)
    Gray(colBorder, not borderOn or (not buffs and GGet("dispelColors") ~= false), off)
    if not buffs then Gray(cbDispel, not borderOn, off) end
    Gray(cbRevSwipe, GGet("showSwipe") == false, off)
    for _, w in ipairs(durWs) do Gray(w, GGet("showDuration") == false, off) end
  end

  local function SetW(e, v)
    if e.kind == "bool" then
      if e.w.SetChecked then e.w:SetChecked(v and true or false) else e.w:SetValue(v and true or false) end
    elseif e.kind == "color" then
      if type(v) == "table" then e.w:SetColor(v[1], v[2], v[3], v[4]) end
    elseif v ~= nil then
      e.w:SetValue(v)
    end
  end
  local lastShape
  RefreshAll = function()
    do   -- apercu d'edition : suit la barre selectionnee
      local m = PA()
      if ns._paEditing and m and m.SetEditPreview then m.SetEditPreview(Sel()) end
    end
    groupDD:SetOptions(BarOptions())
    groupDD:SetValue(Sel())
    -- Sections propres aux barres custom : remises en page quand le type de barre selectionnee change
    local shape = (IsCustom() and "c" or "b") .. SelKind()
    if shape ~= lastShape then
      lastShape = shape
      if ctx._finalized then ctx:Relayout() end
    end
    if IsCustom() then
      if not nameEdit:HasFocus() then nameEdit:SetText(GGet("name") or "") end
      local cats = GGet("cats") or {}
      for _, e in ipairs(catChecks) do e.w:SetChecked(cats[e.token] == true) end
    end
    RefreshSpells()
    cbModule:SetChecked(RGet("enabled") == true)   -- a pu changer depuis la page Modules
    toggle:SetValue(GGet("enabled") ~= false)
    for _, e in ipairs(rbound) do if e.w ~= cbModule then SetW(e, RGet(e.key)) end end
    for _, e in ipairs(gbound) do SetW(e, GGet(e.key)) end
    TestLabel()
    RefreshMoveBtn()
    RefreshStates()
    RefreshPreview()
  end

  preview:SetScript("OnSizeChanged", function() RefreshPreview() end)
  -- Deplacement a la souris en mode test (Modules/PlayerAuras.lua, OnDragStop) : X / Y relus
  -- Clic droit sur une zone a l'ecran (UI/ModuleHoverOverlay.lua) : zone selectionnee relue
  ns.PlayerAurasPageRefresh = function() if container:IsVisible() then RefreshAll() end end
  ns.PlayerAurasPagePosChanged = function()
    if not container:IsVisible() then return end
    slX:SetValue(GGet("x") or 0)
    slY:SetValue(GGet("y") or 0)
  end
  container:HookScript("OnShow", function() RefreshAll() end)
  RefreshAll()
  if container:IsVisible() then PinUp() end
end
