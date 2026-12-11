-- Modules/AddonConflicts.lua : avertit au login quand un addon tiers remplace les mêmes éléments
-- qu'un module AishCore activé (barres d'action, tchat, boutons de la minimap). Popup commune
-- d'AishUISetup (ns.ShowSetupPopup) : désactiver les addons, désactiver le module, ou ignorer.
local addonName, ns = ...
local L = ns.L

-- Partie d'ElvUI (un seul addon pour tout) : seule sa section active compte, via E.private.
local function ElvPrivate(section)
  local E = ElvUI and ElvUI[1]
  local p = E and E.private and E.private[section]
  return p and p.enable ~= false and p or nil
end

-- addons = { { name, label, [active], [disable] } } : `active` (défaut : addon chargé) et
-- `disable` (défaut : DisableAddOn) pour les addons dont une seule partie gêne.
local function ElvEntry(section)
  return { name = "ElvUI", label = "ElvUI",
           active = function() return ElvPrivate(section) ~= nil end,
           disable = function() local p = ElvPrivate(section); if p then p.enable = false end end }
end

local RULES = {
  { key = "actionBars", label = "SETTINGS_CAT_ACTION_BARS", addons = {
      { name = "Bartender4" }, { name = "Dominos" }, { name = "EllesmereUIActionBars", label = "EllesmereUI Action Bars" },
      ElvEntry("actionbar") } },
  { key = "chat", label = "SETTINGS_CAT_CHAT", addons = {
      { name = "Chattynator" }, { name = "Prat-3.0", label = "Prat" }, { name = "Glass" },
      { name = "EllesmereUIChat", label = "EllesmereUI Chat" }, ElvEntry("chat") } },
  { key = "tooltips", label = "SETTINGS_CAT_TOOLTIPS", addons = {
      { name = "TipTac" }, { name = "TinyTooltip" }, { name = "EnhanceQoLTooltip", label = "EnhanceQoL Tooltip" },
      { name = "EllesmereUIBlizzardSkin", label = "EllesmereUI Blizzard Skin",
        active = function() return not (EllesmereUIDB and EllesmereUIDB.customTooltips == false) end,
        disable = function() EllesmereUIDB = EllesmereUIDB or {}; EllesmereUIDB.customTooltips = false end },
      ElvEntry("tooltip") } },
  { key = "addonCompartment", label = "SETTINGS_CAT_ADDON_COMPARTMENT", addons = {
      { name = "MinimapButtonButton" }, { name = "MBB", label = "MinimapButtonBag" }, { name = "HidingBar" } } },
}

local function Loaded(name) return C_AddOns.IsAddOnLoaded(name) and true or false end

local function IgnoreDB()
  AishaddonDB = AishaddonDB or {}
  AishaddonDB._conflictIgnore = AishaddonDB._conflictIgnore or {}
  return AishaddonDB._conflictIgnore
end

-- { { rule, addons = { entry, ... } }, ... } : modules activés en conflit, paires ignorées exclues
local function FindConflicts()
  local ignore, out = IgnoreDB(), {}
  for _, rule in ipairs(RULES) do
    local cfg = ns.GetCfg(rule.key)
    if cfg and cfg.enabled == true and ns.IsModuleAvailable(rule.key) then
      local hits
      for _, a in ipairs(rule.addons) do
        local on = Loaded(a.name) and (not a.active or a.active())
        if on and not ignore[rule.key .. ":" .. a.name] then
          hits = hits or {}
          hits[#hits + 1] = a
        end
      end
      if hits then out[#out + 1] = { rule = rule, addons = hits } end
    end
  end
  return out
end

local function Check()
  if not (ns.ShowSetupPopup and ns.DB) then return end
  local list = FindConflicts()
  if #list == 0 then return end

  local lines = {}
  for _, c in ipairs(list) do
    local names = {}
    for _, a in ipairs(c.addons) do names[#names + 1] = a.label or a.name end
    lines[#lines + 1] = string.format(L["CONFLICT_LINE"], L[c.rule.label], table.concat(names, ", "))
  end

  local function DisableAddons()
    for _, c in ipairs(list) do
      for _, a in ipairs(c.addons) do
        if a.disable then pcall(a.disable) else pcall(C_AddOns.DisableAddOn, a.name) end
      end
    end
    ReloadUI()
  end
  local function DisableModules()
    for _, c in ipairs(list) do
      ns.DB[c.rule.key] = ns.DB[c.rule.key] or {}
      ns.DB[c.rule.key].enabled = false
    end
    ReloadUI()
  end
  local function Ignore()
    local ignore = IgnoreDB()
    for _, c in ipairs(list) do
      for _, a in ipairs(c.addons) do ignore[c.rule.key .. ":" .. a.name] = true end
    end
  end

  ns.ShowSetupPopup("AishCoreAddonConflicts", L["CONFLICT_TITLE"],
    string.format(L["CONFLICT_PROMPT"], table.concat(lines, "\n")), {
      { L["CONFLICT_DISABLE_ADDONS"], true, DisableAddons },
      { L["CONFLICT_DISABLE_MODULES"], false, DisableModules },
      { L["CONFLICT_IGNORE"], false, Ignore },
      width = 220, height = 40, boxWidth = 740,
    })
end

-- Une fois par session, après les popups de setup du login (elles passent devant via la file)
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(self, _, isLogin, isReload)
  if not (isLogin or isReload) then return end
  self:UnregisterAllEvents()
  C_Timer.After(4, function() pcall(Check) end)
end)
