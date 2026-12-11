-- UI/TooltipsPage.lua : page "Infobulles" du GUI (logique : Modules/Tooltips.lua, notes : docs/TOOLTIPS.md).
-- Bloc epingle (titre + interrupteur, apercu : vraie infobulle du joueur et d'un objet), puis visibilite (globale ou
-- par type en colonnes, mode avance), position, fond et bordure, texte, barre de vie, unites, sorts et objets.
local addonName, ns = ...
local L     = ns.L
local SW    = ns.SharedWidgets
local Theme = ns.Theme

local MODES = {
  { k = "always", l = L["TOOLTIP_VIS_ALWAYS"], s = L["TOOLTIP_VIS_ALWAYS_SHORT"], tt = L["TOOLTIP_VIS_ALWAYS_TT"] },
  { k = "ooc",    l = L["TOOLTIP_VIS_OOC"],    s = L["TOOLTIP_VIS_OOC_SHORT"],    tt = L["TOOLTIP_VIS_OOC_TT"] },
  { k = "combat", l = L["TOOLTIP_VIS_COMBAT"], s = L["TOOLTIP_VIS_COMBAT_SHORT"], tt = L["TOOLTIP_VIS_COMBAT_TT"] },
}
-- Colonnes du mode avance : { titre, detail au survol }
local KIND_LABEL = {
  unit  = { L["TOOLTIP_KIND_UNIT"],  L["TOOLTIP_KIND_UNIT_TT"] },
  hud   = { L["TOOLTIP_KIND_HUD"],   L["TOOLTIP_KIND_HUD_TT"] },
  aura  = { L["TOOLTIP_KIND_AURA"],  L["TOOLTIP_KIND_AURA_TT"] },
  spell = { L["TOOLTIP_KIND_SPELL"], L["TOOLTIP_KIND_SPELL_TT"] },
  item  = { L["TOOLTIP_KIND_ITEM"],  L["TOOLTIP_KIND_ITEM_TT"] },
  map   = { L["TOOLTIP_KIND_MAP"],   L["TOOLTIP_KIND_MAP_TT"] },
}

function ns.BuildTooltipsPage(container, W, NewLayout)
  local TTm = ns.Modules and ns.Modules.Tooltips
  local ctx = NewLayout(container)
  local W2 = math.floor((W - 8) / 2)
  local W3 = math.floor((W - 16) / 3)
  local W4 = math.floor((W - 24) / 4)

  local function DB()
    ns.DB = ns.DB or {}
    ns.DB.tooltips = ns.DB.tooltips or {}
    return ns.DB.tooltips
  end
  local function GV(key)
    local v = DB()[key]
    if v == nil and ns.Defaults.tooltips then v = ns.Defaults.tooltips[key] end
    return v
  end

  local pv
  local RefreshStates
  local pending = false
  local function Changed()
    if pending then return end
    pending = true
    C_Timer.After(0, function()
      pending = false
      if TTm then TTm.ApplySettings() end
      if RefreshStates then RefreshStates() end
      if pv then pv:Refresh() end
    end)
  end

  local bound = {}
  local function Bind(w, key, kind)
    bound[#bound + 1] = { w = w, key = key, kind = kind }
    w._dbKey, w._subKey = "tooltips", key
    w.onChanged = function(v)
      if kind == "number" then v = tonumber(v) or v end
      DB()[key] = v
      Changed()
    end
    if kind == "number" then SW.TrackDB(w, function() return DB()[key] end) end
    return w
  end
  local function Check(label, key, tip, width) return Bind(SW.CreateCheckbox(container, label, tip, width or W3), key, "bool") end
  local function Slider(label, key, mn, mx, step, width) return Bind(SW.CreateSlider(container, label, mn, mx, step, width or W3), key, "number") end
  local function Drop(label, key, opts, width) return Bind(SW.CreateDropdown(container, label, opts, width or W3), key, "string") end
  local function Color(label, key, width) return Bind(SW.CreateColorButton(container, label, width or W3), key, "color") end
  -- Sous-titre (texte seul) dans une section
  local function SubTitle(text)
    local f = CreateFrame("Frame", nil, container)
    f:SetSize(W, 18)
    local lbl = f:CreateFontString(nil, "OVERLAY")
    lbl:SetFont(ns.Media.fontGui, 10)
    lbl:SetPoint("LEFT", f, "LEFT", 0, 0)
    lbl:SetTextColor(unpack(Theme.textDim))
    lbl:SetText(text)
    f._leKind, f._leText = "subheader", text
    return f
  end

  -- Bloc epingle : titre + interrupteur, apercu --------------------------------------------------------------------
  local TITLE_H, PREVIEW_H = 30, 320
  local pin = CreateFrame("Frame", nil, container)
  local title = SW.CreateSectionHeader(pin, L["SETTINGS_CAT_TOOLTIPS"], W)
  title:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, 0)
  ctx:PinnedTitle(title, pin)
  local box = CreateFrame("Frame", nil, pin, "BackdropTemplate")
  box:SetPoint("TOPLEFT", pin, "TOPLEFT", 0, -TITLE_H)
  box:SetPoint("TOPRIGHT", pin, "TOPRIGHT", 0, -TITLE_H)
  box:SetHeight(PREVIEW_H)
  box:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8x8", edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = 1 })
  box:SetBackdropBorderColor(unpack(Theme.border))
  box:SetClipsChildren(true)
  SW.ApplyPreviewScreen(box)
  pv = TTm and TTm.CreatePreview and TTm.CreatePreview(box)
  if pv then
    pv:SetPoint("TOPLEFT", box, "TOPLEFT", 16, -12)
    pv:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -16, 40)
    pv:SetFrameLevel(box:GetFrameLevel() + 5)
  end
  -- Bouton du concepteur, en bas a droite de l'apercu
  local btnEdit = SW.CreateActionBtn(box, L["TOOLTIP_DESIGN_EDIT"], 170)
  btnEdit:SetPoint("BOTTOMRIGHT", box, "BOTTOMRIGHT", -8, 8)
  btnEdit:SetFrameLevel(box:GetFrameLevel() + 30)
  btnEdit:SetScript("OnClick", function()
    local TD = ns.TooltipDesigner
    if not TD then return end
    TD.onChanged = function()
      if RefreshStates then RefreshStates() end
      if pv then pv:Refresh() end
      if container.__ttRefreshAll then container.__ttRefreshAll() end
    end
    TD.Open()
  end)
  -- Selecteur du type montre dans l'apercu, en bas a gauche
  if pv and TTm.PreviewTypes then
    local opts = {}
    for _, t in ipairs(TTm.PreviewTypes()) do opts[#opts + 1] = { value = t.key, text = L[t.label] } end
    local ddPv = SW.CreateDropdown(box, "", opts, 190)
    ddPv:SetPoint("BOTTOMLEFT", box, "BOTTOMLEFT", 8, 8)
    ddPv:SetFrameLevel(box:GetFrameLevel() + 30)
    ddPv:SetValue(TTm.pvSel or "gear")
    ddPv.onChanged = function(v) pv:SetType(v) end
  end
  local function PinUp()
    if ns.SettingsPin then ns.SettingsPin(pin, TITLE_H + PREVIEW_H) end
  end
  container:HookScript("OnShow", PinUp)
  container:HookScript("OnHide", function()
    if ns.SettingsUnpin then ns.SettingsUnpin(pin) end
  end)

  ctx:TitleToggle(Check(L["TOOLTIP_ENABLE"], "enabled", L["TOOLTIP_ENABLE_TT"], W))

  -- Visibilite : regle globale (3 cases exclusives), ou "Avance" : une colonne par type d'infobulle -----------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["SETTINGS_SEC_VISIBILITY"], W))
  local modeCbs, colCbs = {}, {}
  local RefreshVis
  for _, m in ipairs(MODES) do
    local cb = SW.CreateCheckbox(container, m.l, m.tt, W4)
    cb._noMaster = true
    cb._leId = "tooltips.visMode." .. m.k
    cb.onChanged = function()
      DB().visMode = m.k
      RefreshVis()
      Changed()
    end
    modeCbs[m.k] = cb
  end
  local cbAdv = Check(L["TOOLTIP_VIS_ADVANCED"], "visAdvanced", L["TOOLTIP_VIS_ADVANCED_TT"], W4)
  cbAdv._noMaster = true
  ctx:AddRow(8, modeCbs.always, modeCbs.ooc, modeCbs.combat, cbAdv)

  -- Colonnes du mode avance, separees par des filets grunge verticaux (comme la visibilite des Barres de vie)
  local visBox = CreateFrame("Frame", nil, container)
  local SEP, TITLE_ROW, CB_H = 16, 26, 26
  local kinds = TTm and TTm.KINDS or {}
  local nK = math.max(1, #kinds)
  local colW = math.floor((W - (nK - 1) * SEP) / nK)
  local divs = {}
  for i, kind in ipairs(kinds) do
    local x = (i - 1) * (colW + SEP)
    local t = CreateFrame("Button", nil, visBox)
    t:SetSize(colW, TITLE_ROW - 4)
    t:SetPoint("TOPLEFT", visBox, "TOPLEFT", x, -2)
    local fs = t:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.Media.fontGui, 12)
    fs:SetPoint("LEFT")
    fs:SetJustifyH("LEFT")
    fs:SetTextColor(Theme.accentText[1], Theme.accentText[2], Theme.accentText[3], 1)
    fs:SetText(KIND_LABEL[kind][1])
    if SW.FadeOverflow then SW.FadeOverflow(fs, colW, 14) end
    t:SetScript("OnEnter", function(self)
      GameTooltip:SetOwner(self, "ANCHOR_TOP")
      GameTooltip:SetText(KIND_LABEL[kind][1], 1, 1, 1)
      GameTooltip:AddLine(KIND_LABEL[kind][2], 0.85, 0.85, 0.85, true)
      GameTooltip:Show()
    end)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    colCbs[kind] = {}
    for j, m in ipairs(MODES) do
      local cb = SW.CreateCheckbox(visBox, m.s, nil, colW)   -- libelle court (colonnes etroites)
      cb:SetPoint("TOPLEFT", visBox, "TOPLEFT", x, -(TITLE_ROW + (j - 1) * CB_H))
      cb.onChanged = function()
        local db = DB()
        db.vis = db.vis or {}
        db.vis[kind] = m.k
        RefreshVis()
        Changed()
      end
      colCbs[kind][m.k] = cb
    end
    if i > 1 then
      local div = visBox:CreateTexture(nil, "ARTWORK")
      div:SetTexture("Interface\\AddOns\\AishCore\\Media\\UI\\DividerGrungeV.tga")
      div:SetWidth(8)
      div:SetPoint("TOP", visBox, "TOPLEFT", x - SEP / 2, -2)
      local sc = Theme.separator or { 1, 1, 1, 0.15 }
      div:SetVertexColor(sc[1], sc[2], sc[3], math.min(1, (sc[4] or 0.15) * 1.5))
      divs[#divs + 1] = div
    end
  end
  local visH = TITLE_ROW + #MODES * CB_H + 6
  visBox:SetSize(W, visH)
  visBox._leAfter = "tooltips.visAdvanced"   -- mode disposition : sous la rangee de la case "Avance"
  for _, d in ipairs(divs) do d:SetHeight(visH - 6) end
  local from = #ctx.flow
  ctx:Add(visBox)
  ctx:HideIf(from, function() return GV("visAdvanced") ~= true end)

  RefreshVis = function()
    local adv = GV("visAdvanced") == true
    local mode = GV("visMode") or "always"
    for k, cb in pairs(modeCbs) do
      cb:SetChecked(k == mode)
      SW.SetGrayReason(cb, "advanced", adv)   -- mode avance : la regle globale ne compte plus
    end
    local vis = DB().vis or {}
    local dv = ns.Defaults.tooltips and ns.Defaults.tooltips.vis or {}
    for kind, cbs in pairs(colCbs) do
      local v = vis[kind] or dv[kind] or "always"
      for k, cb in pairs(cbs) do cb:SetChecked(k == v) end
    end
  end
  local advChanged = cbAdv.onChanged
  cbAdv.onChanged = function(v)
    advChanged(v)
    RefreshVis()
    if ctx._finalized then ctx:Relayout(true) end
  end

  ctx:Spacer(4)
  local ddPeek = Drop(L["TOOLTIP_PEEK_KEY"], "peekKey", {
    { value = "none",  text = L["TOOLTIP_KEY_NONE"] },
    { value = "shift", text = SHIFT_KEY_TEXT or "Shift" },
    { value = "ctrl",  text = CTRL_KEY_TEXT or "Ctrl" },
    { value = "alt",   text = ALT_KEY_TEXT or "Alt" },
  })
  ctx:AddRow(8, ddPeek)

  -- Position -------------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_POSITION"], W))
  local arAnchor = Bind(SW.CreateAlignRow(container, L["TOOLTIP_ANCHOR"], W2, {
    { k = "default", l = L["TOOLTIP_ANCHOR_DEFAULT"] },
    { k = "cursor",  l = L["TOOLTIP_ANCHOR_CURSOR"] },
    { k = "fixed",   l = L["TOOLTIP_ANCHOR_FIXED"] },
  }, true), "anchor", "string")
  local slScale = Slider(L["TOOLTIP_SCALE"], "scale", 0.5, 2, 0.05, W4)
  ctx:AddRow(8, arAnchor, slScale)
  local ddSide = Drop(L["TOOLTIP_CURSOR_SIDE"], "cursorSide", {
    { value = "ANCHOR_CURSOR_RIGHT", text = L["SETTINGS_ALIGN_RIGHT"] },
    { value = "ANCHOR_CURSOR_LEFT",  text = L["SETTINGS_ALIGN_LEFT"] },
    { value = "ANCHOR_CURSOR",       text = L["SETTINGS_ALIGN_CENTER"] },
  })
  local slCX = Slider(L["SETTINGS_OFFSET_X"], "cursorX", -100, 100, 1)
  local slCY = Slider(L["SETTINGS_OFFSET_Y"], "cursorY", -100, 100, 1)
  ctx:AddRow(8, ddSide, slCX, slCY)
  local points = {}
  for _, p in ipairs({ "TOPLEFT", "TOP", "TOPRIGHT", "LEFT", "CENTER", "RIGHT", "BOTTOMLEFT", "BOTTOM", "BOTTOMRIGHT" }) do
    points[#points + 1] = { value = p, text = L["SETTINGS_ANCHOR_" .. p] }
  end
  local ddFixed = Drop(L["TOOLTIP_FIXED_POINT"], "fixedPoint", points)
  local slFX = Slider(L["SETTINGS_OFFSET_X"], "fixedX", -1500, 1500, 1)
  local slFY = Slider(L["SETTINGS_OFFSET_Y"], "fixedY", -900, 900, 1)
  ctx:AddRow(8, ddFixed, slFX, slFY)

  -- Fond et bordure ------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_BACKGROUND"], W))
  local EBm = ns.Modules and ns.Modules.ExtraBars
  local bgOpts = {}
  for _, d in ipairs(EBm and EBm.BG_TEXTURES or {}) do
    bgOpts[#bgOpts + 1] = { value = d.value, text = L["EXTRABARS_BG_TEX_" .. d.value:upper()] }
  end
  local ddBg = Drop(L["TOOLTIP_BG_TEXTURE"], "bgTexture", bgOpts)
  local colBg = Color(L["TOOLTIP_BG_COLOR"], "bgColor")
  local slEdge = Slider(L["CHAT_BG_EDGE"], "bgEdge", 1, 48, 1)
  ctx:AddRow(8, ddBg, colBg, slEdge)
  local slPad = Slider(L["CHAT_BG_PAD"], "bgPad", 0, 20, 1)
  local slBorder = Slider(L["EXTRABARS_BG_BORDER_SIZE"], "borderSize", 0, 4, 1)
  local ddBorder = Drop(L["TOOLTIP_BORDER_MODE"], "borderMode", {
    { value = "custom", text = L["TOOLTIP_BORDER_CUSTOM"] },
    { value = "themed", text = L["SETTINGS_UB_THEMED_COLORS"] },
    { value = "class",  text = L["TOOLTIP_BORDER_CLASS"] },
  })
  ctx:AddRow(8, slPad, slBorder, ddBorder)
  local colBorder = Color(L["EXTRABARS_BG_BORDER_COLOR"], "borderColor")
  local cbByContent = Check(L["TOOLTIP_BORDER_CONTENT"], "borderByContent", L["TOOLTIP_BORDER_CONTENT_TT"], W2)
  ctx:AddRow(8, colBorder, cbByContent)

  -- Texte ----------------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_TEXT"], W))
  -- Mode avance : police, contour, taille et couleur par type de champ (la couleur ne remplace que le blanc)
  local OUTLINES = {
    { value = "NONE",         text = L["CHAT_OUTLINE_NONE"] },
    { value = "OUTLINE",      text = L["TEXT_OUTLINE_THIN"] },
    { value = "THICKOUTLINE", text = L["TEXT_OUTLINE_THICK"] },
  }
  local cbTextAdv = Check(L["TOOLTIP_TEXT_ADVANCED"], "textAdvanced", L["TOOLTIP_TEXT_ADVANCED_TT"])
  cbTextAdv._noMaster = true
  local cbShadow = Check(L["CHAT_SHADOW"], "shadow", L["TOOLTIP_SHADOW_TT"])
  ctx:AddRow(8, cbTextAdv, cbShadow)
  local fromSimple = #ctx.flow
  local ddFont = Drop(L["SETTINGS_FONT"], "font", ns.GetFontList())
  local ddOutline = Drop(L["SETTINGS_TEXT_OUTLINE"], "outline", OUTLINES)
  ctx:AddRow(8, ddFont, ddOutline)
  local slHead = Slider(L["TOOLTIP_SIZE_HEADER"], "headerSize", 8, 24, 1)
  local slText = Slider(L["TOOLTIP_SIZE_TEXT"], "textSize", 8, 20, 1)
  local slSmall = Slider(L["TOOLTIP_SIZE_SMALL"], "smallSize", 7, 18, 1)
  ctx:AddRow(8, slHead, slText, slSmall)
  ctx:HideIf(fromSimple, function() return GV("textAdvanced") == true end)
  local fromAdv = #ctx.flow
  for _, f in ipairs({
    { "hdr", "TOOLTIP_FIELD_HEADER", "headerSize", 8, 24 },
    { "txt", "TOOLTIP_FIELD_TEXT",   "textSize",   8, 20 },
    { "sml", "TOOLTIP_FIELD_SMALL",  "smallSize",  7, 18 },
  }) do
    ctx:Add(SubTitle(L[f[2]]))
    local dF = Drop(L["SETTINGS_FONT"], f[1] .. "Font", ns.GetFontList(), W4)
    local dO = Drop(L["SETTINGS_TEXT_OUTLINE"], f[1] .. "Outline", OUTLINES, W4)
    local sS = Slider(L["SETTINGS_FONT_SIZE"], f[3], f[4], f[5], 1, W4)
    local cC = Color(L["TOOLTIP_TEXT_COLOR"], f[1] .. "Color", W4)
    ctx:AddRow(8, dF, dO, sS, cC)
  end
  ctx:Spacer(4)
  ctx:AddRow(8, Color(L["TOOLTIP_LABEL_COLOR"], "lblColor", W4))
  ctx:HideIf(fromAdv, function() return GV("textAdvanced") ~= true end)
  local textAdvChanged = cbTextAdv.onChanged
  cbTextAdv.onChanged = function(v)
    textAdvChanged(v)
    if ctx._finalized then ctx:Relayout(true) end
  end

  -- Icone & lueur --------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_DECOR"], W))
  local cbIcon = Check(L["TOOLTIP_SHOW_ICON"], "showIcon", L["TOOLTIP_SHOW_ICON_TT"])
  local slIcon = Slider(L["TOOLTIP_ICON_SIZE"], "iconSize", 16, 64, 1)
  ctx:AddRowCentered(8, cbIcon, slIcon)
  ctx:Depends(cbIcon, { slIcon })
  local cbGlow = Check(L["TOOLTIP_SHOW_GLOW"], "showGlow", L["TOOLTIP_SHOW_GLOW_TT"])
  local slGH = Slider(L["TOOLTIP_GLOW_HEIGHT"], "glowHeight", 10, 120, 1)
  local slGA = Slider(L["TOOLTIP_GLOW_ALPHA"], "glowAlpha", 0.05, 1, 0.05)
  ctx:AddRowCentered(8, cbGlow, slGH, slGA)
  local ddGS = Drop(L["TTD_GLOW_STYLE"], "glowStyle", {
    { value = "auto", text = L["TTD_GLOW_AUTO"] }, { value = "soft", text = L["TTD_GLOW_SOFT"] },
    { value = "grunge", text = L["TTD_GLOW_GRUNGE"] }, { value = "hard", text = L["TTD_GLOW_HARD"] },
  })
  ctx:AddRow(8, ddGS)
  ctx:Depends(cbGlow, { slGH, slGA, ddGS })

  -- Barre de vie ---------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_HEALTH"], W))
  local cbHealth = Check(L["TOOLTIP_HEALTH_SHOW"], "showHealthBar", L["TOOLTIP_HEALTH_SHOW_TT"], W)
  ctx:Add(cbHealth)
  local ddTex = Drop(L["SETTINGS_BAR_TEXTURE"], "healthTexture", ns.GetBarTextureList())
  local slHH = Slider(L["SETTINGS_HEIGHT"], "healthHeight", 1, 16, 1)
  local ddPos = Drop(L["TOOLTIP_HEALTH_POS"], "healthPos", {
    { value = "inside", text = L["TOOLTIP_HEALTH_INSIDE"] },
    { value = "below",  text = L["TOOLTIP_HEALTH_BELOW"] },
  })
  ctx:AddRow(8, ddTex, slHH, ddPos)
  local cbHealthClass = Check(L["TOOLTIP_HEALTH_CLASS"], "healthClassColor", L["TOOLTIP_HEALTH_CLASS_TT"], W)
  ctx:Add(cbHealthClass)

  -- Unites ---------------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_UNITS"], W))
  local cbClass = Check(L["TOOLTIP_CLASS_NAMES"], "classColorNames", L["TOOLTIP_CLASS_NAMES_TT"])
  local cbTitles = Check(L["TOOLTIP_HIDE_TITLES"], "hideTitles", nil)
  local cbAfk = Check(L["TOOLTIP_AFK_TAG"], "afkTag", L["TOOLTIP_AFK_TAG_TT"])
  ctx:AddRow(8, cbClass, cbTitles, cbAfk)
  local ddRealm = Drop(L["TOOLTIP_REALM"], "realm", {
    { value = "show", text = L["TOOLTIP_REALM_SHOW"] },
    { value = "star", text = L["TOOLTIP_REALM_STAR"] },
    { value = "hide", text = L["TOOLTIP_REALM_HIDE"] },
  })
  local cbLevel = Check(L["TOOLTIP_LEVEL_COLOR"], "levelColor", L["TOOLTIP_LEVEL_COLOR_TT"])
  local cbPvP = Check(L["TOOLTIP_HIDE_PVP"], "hidePvP", nil)
  ctx:AddRowCentered(8, ddRealm, cbLevel, cbPvP)
  local cbFaction = Check(L["TOOLTIP_HIDE_FACTION"], "hideFaction", nil)
  local cbRank = Check(L["TOOLTIP_GUILD_RANK"], "guildRank", nil)
  local colGuild = Color(L["TOOLTIP_GUILD_COLOR"], "guildColor")
  ctx:AddRowCentered(8, cbFaction, cbRank, colGuild)
  local colMine = Color(L["TOOLTIP_GUILD_COLOR_MINE"], "guildColorMine")
  ctx:AddRow(8, colMine)
  local cbTarget = Check(L["TOOLTIP_SHOW_TARGET"], "showTarget", L["TOOLTIP_SHOW_TARGET_TT"])
  local cbRole = Check(L["TOOLTIP_SHOW_ROLE"], "showRole", L["TOOLTIP_SHOW_ROLE_TT"])
  local cbInspect = Check(L["TOOLTIP_SHOW_INSPECT"], "showInspect", L["TOOLTIP_SHOW_INSPECT_TT"])
  ctx:AddRow(8, cbTarget, cbRole, cbInspect)
  local cbMount = Check(L["TOOLTIP_SHOW_MOUNT"], "showMount", L["TOOLTIP_SHOW_MOUNT_TT"])
  if C_PlayerInfo and C_PlayerInfo.GetPlayerMythicPlusRatingSummary then
    local cbMythic = Check(L["TOOLTIP_SHOW_MYTHIC"], "showMythic", nil)
    ctx:AddRow(8, cbMythic, cbMount)
  else
    ctx:AddRow(8, cbMount)
  end

  -- Sorts et objets ------------------------------------------------------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_SPELLS_ITEMS"], W))
  local cbThemed = Check(L["TOOLTIP_SPELL_THEMED"], "spellTitleThemed", L["TOOLTIP_SPELL_THEMED_TT"])
  local cbCount = Check(L["TOOLTIP_ITEM_COUNT_OPT"], "itemCount", L["TOOLTIP_ITEM_COUNT_OPT_TT"])
  local ddIDs = Drop(L["TOOLTIP_SHOW_IDS"], "showIDs", {
    { value = "never",  text = L["TOOLTIP_IDS_NEVER"] },
    { value = "shift",  text = L["TOOLTIP_IDS_SHIFT"] },
    { value = "ctrl",   text = L["TOOLTIP_IDS_CTRL"] },
    { value = "alt",    text = L["TOOLTIP_IDS_ALT"] },
    { value = "always", text = L["TOOLTIP_IDS_ALWAYS"] },
  })
  -- Champ "Lignes d'autres addons" des infobulles redessinees : touche pour l'afficher
  local ddExtras = Drop(L["TOOLTIP_SHOW_EXTRAS"], "showExtras", {
    { value = "never",  text = L["TOOLTIP_IDS_NEVER"] },
    { value = "shift",  text = L["TOOLTIP_IDS_SHIFT"] },
    { value = "ctrl",   text = L["TOOLTIP_IDS_CTRL"] },
    { value = "alt",    text = L["TOOLTIP_IDS_ALT"] },
    { value = "always", text = L["TOOLTIP_IDS_ALWAYS"] },
  })
  ctx:AddRowCentered(8, cbThemed, cbCount, ddIDs, ddExtras)

  -- Concepteur : infobulles redessinees selon un gabarit (Modules/TooltipPanel.lua) ---------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_DESIGNER"], W))
  local cbDesign = Check(L["TOOLTIP_DESIGN_ITEMS"], "designItems", L["TOOLTIP_DESIGN_ITEMS_TT"], W2)
  local tplOpts = {}
  for _, t in ipairs(ns.TooltipTemplates or {}) do
    tplOpts[#tplOpts + 1] = { value = t.key, text = L["TOOLTIP_TPL_" .. t.key:upper()] }
  end
  local ddTpl = Drop(L["TOOLTIP_DESIGN_TEMPLATE"], "designPreset", tplOpts)
  local ddOrig = Drop(L["TOOLTIP_DESIGN_ORIG_KEY"], "designOrigKey", {
    { value = "none",  text = L["TOOLTIP_KEY_NONE"] },
    { value = "shift", text = SHIFT_KEY_TEXT or "Shift" },
    { value = "ctrl",  text = CTRL_KEY_TEXT or "Ctrl" },
    { value = "alt",   text = ALT_KEY_TEXT or "Alt" },
  })
  local cbDesignSp = Check(L["TOOLTIP_DESIGN_SPELLS"], "designSpells", L["TOOLTIP_DESIGN_SPELLS_TT"], W2)
  local cbDesignUn = Check(L["TOOLTIP_DESIGN_UNITS"], "designUnits", L["TOOLTIP_DESIGN_UNITS_TT"], W2)
  ctx:AddRow(8, cbDesign, cbDesignSp, cbDesignUn)
  if C_PetJournal or C_MountJournal or C_ToyBox then
    ctx:AddRow(8, Check(L["TOOLTIP_DESIGN_COLLECTION"], "designCollection", L["TOOLTIP_DESIGN_COLLECTION_TT"], W2))
  end
  ctx:AddRowCentered(8, ddTpl, ddOrig)

  -- Animations des infobulles redessinees (panneaux du concepteur) ------------------------------------------------
  ctx:Spacer(6)
  ctx:Add(SW.CreateSectionHeader(container, L["TOOLTIP_SEC_ANIM"], W))
  local cbAnimIn = Check(L["TOOLTIP_ANIM_IN"], "animIn", L["TOOLTIP_ANIM_IN_TT"])
  local slAnimIn = Slider(L["TOOLTIP_ANIM_IN_TIME"], "animInTime", 0.1, 1, 0.1)
  local slAnimOff = Slider(L["TOOLTIP_ANIM_OFFSET"], "animOffset", 0, 40, 1)
  ctx:AddRow(8, cbAnimIn, slAnimIn, slAnimOff)
  local ddAnimDir = Drop(L["TOOLTIP_ANIM_DIR"], "animDir", {
    { value = "up",    text = L["TOOLTIP_ANIM_DIR_UP"] },
    { value = "down",  text = L["TOOLTIP_ANIM_DIR_DOWN"] },
    { value = "left",  text = L["TOOLTIP_ANIM_DIR_LEFT"] },
    { value = "right", text = L["TOOLTIP_ANIM_DIR_RIGHT"] },
  })
  local cbAnimOut = Check(L["TOOLTIP_ANIM_OUT"], "animOut", L["TOOLTIP_ANIM_OUT_TT"])
  local slAnimOut = Slider(L["TOOLTIP_ANIM_OUT_TIME"], "animOutTime", 0.1, 1, 0.1)
  ctx:AddRowCentered(8, ddAnimDir, cbAnimOut, slAnimOut)

  ctx:Spacer()
  ctx:Finalize()

  local function DesignOn(key) return GV("enabled") == true and GV(key) == true end
  -- Grise un reglage remplace par l'editeur ; le survol du cache explique pourquoi
  local function Designed(w, on)
    SW.SetGrayReason(w, "ttDesign", on)
    local b = w._grayBlockSW
    if b and not b._ttHint then
      b._ttHint = true
      b:SetScript("OnEnter", function(self)
        if not (w._grayReasons and w._grayReasons.ttDesign) then return end
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L["TOOLTIP_DESIGN_OVERRIDE_TT"], 1, 1, 1, 1, true)
        GameTooltip:Show()
      end)
      b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
  end

  -- Grisages : reglages sans effet dans le mode de position choisi, couleur de bordure hors "Personnalisee"
  RefreshStates = function()
    local a = GV("anchor") or "default"
    for _, w in ipairs({ ddSide, slCX, slCY }) do SW.SetGrayReason(w, "ttAnchor", a ~= "cursor") end
    for _, w in ipairs({ ddFixed, slFX, slFY }) do SW.SetGrayReason(w, "ttAnchor", a ~= "fixed") end
    SW.SetGrayReason(colBorder, "ttBorder", (GV("borderMode") or "custom") ~= "custom")
    SW.SetGrayReason(slEdge, "ttBg", (GV("bgTexture") or "solid") == "solid")
    local inOn, outOn = GV("animIn") ~= false, GV("animOut") ~= false
    for _, w in ipairs({ slAnimIn, slAnimOff, ddAnimDir }) do SW.SetGrayReason(w, "ttAnim", not (inOn or outOn)) end
    SW.SetGrayReason(slAnimIn, "ttAnimIn", not inOn)
    SW.SetGrayReason(slAnimOut, "ttAnimOut", not outOn)
    -- Editeur d'infobulles : la vraie infobulle est masquee sous le panneau, ces reglages ne s'y voient plus.
    -- Restent actifs : fond, texte (infobulles non redessinees : devises, carte, quetes... et police par defaut
    -- de l'editeur), texture de barre (repli de l'editeur), style de lueur ("auto" de l'editeur), unites.
    local dIt, dSp, dUn = DesignOn("designItems"), DesignOn("designSpells"), DesignOn("designUnits")
    local dPe = DesignOn("designCollection")
    for _, w in ipairs({ cbHealth, slHH, ddPos, cbHealthClass }) do Designed(w, dUn) end
    for _, w in ipairs({ cbIcon, slIcon }) do Designed(w, dIt and dSp) end
    for _, w in ipairs({ cbGlow, slGH, slGA }) do Designed(w, dIt and dSp and dUn) end
    -- A l'inverse : sans aucun type redessine, gabarit, touche et animations n'ont pas d'effet
    local none = not (dIt or dSp or dUn or dPe)
    for _, w in ipairs({ ddTpl, ddOrig, ddExtras, cbAnimIn, slAnimIn, slAnimOff, ddAnimDir, cbAnimOut, slAnimOut }) do
      SW.SetGrayReason(w, "ttNoDesign", none)
    end
  end

  local function RefreshAll()
    local cfg = ns.GetCfg("tooltips") or {}
    for _, e in ipairs(bound) do
      local v = cfg[e.key]
      if v == nil and ns.Defaults.tooltips then v = ns.Defaults.tooltips[e.key] end
      if e.kind == "bool" then
        e.w:SetChecked(v and true or false)
      elseif e.kind == "color" then
        if type(v) == "table" then e.w:SetColor(v[1], v[2], v[3], v[4]) end
      elseif v ~= nil then
        e.w:SetValue(v)
      end
    end
    RefreshVis()
    RefreshStates()
    if pv then pv:Refresh() end
  end
  container:HookScript("OnShow", RefreshAll)
  container.__ttRefreshAll = RefreshAll
  RefreshAll()
  if container:IsVisible() then PinUp() end
end
