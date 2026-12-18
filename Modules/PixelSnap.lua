-- Modules/PixelSnap.lua : calage au pixel des barres et des textes.
-- Une barre fine (1-3 px) ou un texte dont le bord tombe entre deux pixels ecran est rendu tantot net, tantot
-- grossi / flou d'un pixel. Ce module recale, apres chaque mise en page, les cadres "barres + texte" d'AishCore :
-- tailles arrondies a un nombre entier de pixels physiques, coin haut-gauche de chaque element pose sur un pixel.
-- Ne touche qu'aux elements ancres en un seul point (ceux tendus entre deux ancres suivent leur parent, deja cale)
-- et jamais au remplissage d'une barre (gere par le jeu). Hors combat uniquement (cadres securises).
-- Toujours actif, sans reglage.
local addonName, ns = ...

local PixelSnap = {}
ns.Modules.PixelSnap = PixelSnap

-- Taille d'un pixel physique dans le repere d'un element
local function PixelUnit(region)
  local _, ph = GetPhysicalScreenSize()
  local ok, es = pcall(region.GetEffectiveScale, region)
  if not ok or not es or es <= 0 or not ph or ph <= 0 then return nil end
  return 768 / ph / es
end
ns.PixelUnit = PixelUnit

local function Plain(...)
  if not issecretvalue then return true end
  for i = 1, select("#", ...) do
    if issecretvalue((select(i, ...))) then return false end
  end
  return true
end

local function SnapRegion(r)
  local okF, forbidden = pcall(r.IsForbidden, r)
  if not okF or forbidden then return end
  local px = PixelUnit(r)
  if not px then return end
  local okN, n = pcall(r.GetNumPoints, r)
  if not okN or n ~= 1 then return end
  -- Taille entiere en pixels (pas pour un texte : sa largeur suit le texte)
  if r:GetObjectType() ~= "FontString" then
    local okS, w, h = pcall(r.GetSize, r)
    if okS and Plain(w, h) and w and h and w > 0 and h > 0 then
      local nw = math.max(1, math.floor(w / px + 0.5)) * px
      local nh = math.max(1, math.floor(h / px + 0.5)) * px
      if math.abs(nw - w) > 0.001 or math.abs(nh - h) > 0.001 then pcall(r.SetSize, r, nw, nh) end
    end
  end
  -- Coin haut-gauche sur un pixel : on decale l'ancre de la difference
  local okL, l, t = pcall(function() return r:GetLeft(), r:GetTop() end)
  if not (okL and l and t and Plain(l, t)) then return end
  local dx = math.floor(l / px + 0.5) * px - l
  local dy = math.floor(t / px + 0.5) * px - t
  if math.abs(dx) < 0.001 and math.abs(dy) < 0.001 then return end
  local okP, point, rel, relPoint, x, y = pcall(r.GetPoint, r, 1)
  if not (okP and point and Plain(x, y)) then return end
  pcall(r.SetPoint, r, point, rel, relPoint, (x or 0) + dx, (y or 0) + dy)
end

local function SnapTree(f, depth, skipScaled)
  if not f or depth > 8 then return end
  -- Globe en cours d'animation d'echelle (apparition, cf. ns.AnimateStagger) : a l'echelle 0,1 un pixel vaut dix fois
  -- plus, l'arrondi deformait taille et ancre pour de bon et les globes finissaient par deriver
  if skipScaled then
    local okSc, sc = pcall(f.GetScale, f)
    if okSc and sc and Plain(sc) and math.abs(sc - 1) > 0.001 then return end
  end
  SnapRegion(f)
  local fill = f.GetStatusBarTexture and f:GetStatusBarTexture()
  local okR, regions = pcall(function() return { f:GetRegions() } end)
  if okR then
    for _, r in ipairs(regions) do
      if r ~= fill and r.GetNumPoints then SnapRegion(r) end
    end
  end
  local okC, children = pcall(function() return { f:GetChildren() } end)
  if okC then
    for _, c in ipairs(children) do SnapTree(c, depth + 1, skipScaled) end
  end
end

-- Cadres concernes : un getter par module (les cadres sont crees tardivement ou a la demande)
local function G(name) return _G[name] end
local function M(name) return ns.Modules and ns.Modules[name] end
local TARGETS = {
  { mod = "CastBar",        roots = function() return { G("AishCoreCastBar") } end },
  { mod = "TargetCastBar",  roots = function() return { G("AishCoreTargetCastBar") } end },
  { mod = "FocusCastBar",   roots = function() return { G("AishCoreFocusCastBar") } end },
  { mod = "TopTargetBar",   roots = function() return { G("AishCoreTopTarget"), G("AishCoreTopTargetTarget") } end },
  { mod = "UnitBars",       roots = function()
      local UB = M("UnitBars"); local out = {}
      local bars = UB and UB.GetBars and UB.GetBars()
      if bars then for _, b in pairs(bars) do out[#out + 1] = b end end
      return out
    end },
  { mod = "XPBar",          roots = function() return { G("AishuuXPBarContainer") } end },
  { mod = "ExtraBars",      roots = function()
      local EB = M("ExtraBars"); local out = {}
      for i = 1, 5 do local b = EB and EB.GetBarFrame and EB.GetBarFrame(i); if b then out[#out + 1] = b end end
      return out
    end },
  { mod = "MenuBar",        roots = function() local MB = M("MenuBar"); return { MB and MB.GetHoverFrame and MB.GetHoverFrame() } end },
  { mod = "Location",       roots = function() local LO = M("Location"); return { LO and LO.GetHoverFrame and LO.GetHoverFrame() } end },
  { mod = "RotationHelper", roots = function() return { G("AishCoreRotationHelperBar") } end },
  -- Cercles : seulement leurs dots / orbes (petits ronds), pas les arcs ni les animations du cercle
  { mod = "ResourceCircle", fns = { "ApplySettings", "LayoutSecDots", "DetectSecondaryDots" }, skipScaled = true, roots = function()
      local out, bar = {}, G("AishCoreRingBar")
      if bar then for i = 1, 5 do if bar["dot" .. i] then out[#out + 1] = bar["dot" .. i] end end end
      for i = 1, 10 do local d = G("AishCoreSecDot" .. i); if d then out[#out + 1] = d end end
      return out
    end },
  { mod = "OutOfCombatResourceCircle", fns = { "ApplySettings", "LayoutSecDots", "DetectSecondaryDots" }, skipScaled = true, roots = function()
      local out = {}
      for i = 1, 10 do local d = G("AishCoreOCSecDot" .. i); if d then out[#out + 1] = d end end
      return out
    end },
}

local pending, queued = false, false
local function SnapTarget(t)
  local ok, roots = pcall(t.roots)
  if ok and roots then
    for _, f in pairs(roots) do pcall(SnapTree, f, 0, t.skipScaled) end
  end
end
function PixelSnap.SnapAll()
  pending = false
  if InCombatLockdown() then queued = true; return end
  for _, t in ipairs(TARGETS) do SnapTarget(t) end
end

-- Demandes ciblees : seulement le module remis en page (dirtyMods) ou le cadre affiche (dirtyFrames). Recaler toute
-- l'interface des qu'un cadre s'affichait en combat figeait l'image a chaque sortie de combat.
local dirtyMods, dirtyFrames = {}, {}
local modsPending, framesPending = false, false
local function FlushMods()
  modsPending = false
  if InCombatLockdown() then return end   -- repris au PLAYER_REGEN_ENABLED
  local list = dirtyMods
  dirtyMods = {}   -- le recalage peut relancer une demande pendant le parcours
  for t in pairs(list) do SnapTarget(t) end
end
local function RequestMod(t)
  dirtyMods[t] = true
  if modsPending then return end
  modsPending = true
  C_Timer.After(0, FlushMods)
end
-- Un cadre par image
local function FlushFrames()
  framesPending = false
  if InCombatLockdown() then return end   -- repris au PLAYER_REGEN_ENABLED
  local f, t = next(dirtyFrames)
  if not f then return end
  dirtyFrames[f] = nil
  pcall(SnapTree, f, 0, t.skipScaled)
  if next(dirtyFrames) then
    framesPending = true
    C_Timer.After(0, FlushFrames)
  end
end
local function RequestFrame(f, t)
  dirtyFrames[f] = t
  if framesPending then return end
  framesPending = true
  C_Timer.After(0, FlushFrames)
end
-- Sortie de combat : tout passe par la file, un cadre par image
local function ResumeAfterCombat()
  for t in pairs(dirtyMods) do
    dirtyMods[t] = nil
    local ok, roots = pcall(t.roots)
    if ok and roots then for _, f in pairs(roots) do RequestFrame(f, t) end end
  end
  local f, t = next(dirtyFrames)
  if f then RequestFrame(f, t) end
end

-- Regroupe les demandes (plusieurs reglages appliques dans la meme frame)
function PixelSnap.Request()
  if pending then return end
  pending = true
  C_Timer.After(0, PixelSnap.SnapAll)
end

-- Apres chaque mise en page d'un module concerne, et a chaque affichage de ses cadres
local hookedMods, hookedFrames = {}, setmetatable({}, { __mode = "k" })
local function HookAll()
  for _, t in ipairs(TARGETS) do
    local mod = M(t.mod)
    if mod and not hookedMods[t.mod] then
      for _, fn in ipairs(t.fns or { "ApplySettings" }) do
        if type(mod[fn]) == "function" then hooksecurefunc(mod, fn, function() RequestMod(t) end) end
      end
      hookedMods[t.mod] = true
    end
    local ok, roots = pcall(t.roots)
    if ok and roots then
      for _, f in pairs(roots) do
        if f and f.HookScript and not hookedFrames[f] then
          hookedFrames[f] = true
          f:HookScript("OnShow", function(self) RequestFrame(self, t) end)
        end
      end
    end
  end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("UI_SCALE_CHANGED")
ev:RegisterEvent("DISPLAY_SIZE_CHANGED")
ev:SetScript("OnEvent", function(_, event)
  if event == "PLAYER_REGEN_ENABLED" then
    if queued then queued = false; PixelSnap.Request() end
    ResumeAfterCombat()
    return
  end
  -- Cadres crees au login : on attend qu'ils existent et soient places
  C_Timer.After(1, function() HookAll(); PixelSnap.Request() end)
  C_Timer.After(4, function() HookAll(); PixelSnap.Request() end)
end)

function PixelSnap.ApplySettings() PixelSnap.Request() end

-- Contour de backdrop au pixel pres : epaisseur `n` en pixels physiques (un edgeSize de 1 unite d'interface vaut
-- 0,7 ou 1,3 pixel selon l'echelle : trait flou ou inegal), textures du contour calees sur la grille de pixels.
-- bgFile optionnel (fond du backdrop). Couleurs gardees ; refait a l'affichage et quand l'echelle change.
local pixelBackdrops = setmetatable({}, { __mode = "k" })   -- frame -> { n, bgFile }
local function ApplyPixelBackdrop(f, n, bgFile)
  local px = PixelUnit(f) or 1
  local size = math.max(1, math.floor(n + 0.5)) * px
  if f.__pxEdge == size and f.__pxBg == bgFile then return end
  local br, bgc, bb, ba = f:GetBackdropBorderColor()
  local cr, cg, cb, ca = f:GetBackdropColor()
  f:SetBackdrop({ bgFile = bgFile, edgeFile = "Interface\\Buttons\\WHITE8x8", edgeSize = size })
  f.__pxEdge, f.__pxBg = size, bgFile
  if br then f:SetBackdropBorderColor(br, bgc, bb, ba) end
  if bgFile and cr then f:SetBackdropColor(cr, cg, cb, ca) end
  for _, r in ipairs({ f:GetRegions() }) do
    if r.SetSnapToPixelGrid then r:SetSnapToPixelGrid(true); r:SetTexelSnappingBias(0) end
  end
end

function ns.SetPixelBackdrop(f, n, bgFile)
  if not (f and f.SetBackdrop) then return end
  local e = pixelBackdrops[f]
  if not e then
    e = {}
    pixelBackdrops[f] = e
    f:HookScript("OnShow", function(self)
      local d = pixelBackdrops[self]
      if d then ApplyPixelBackdrop(self, d.n, d.bg) end
    end)
  end
  e.n, e.bg = n, bgFile
  ApplyPixelBackdrop(f, n, bgFile)
end

local pxEv = CreateFrame("Frame")
pxEv:RegisterEvent("UI_SCALE_CHANGED")
pxEv:RegisterEvent("DISPLAY_SIZE_CHANGED")
pxEv:SetScript("OnEvent", function()
  for f, d in pairs(pixelBackdrops) do pcall(ApplyPixelBackdrop, f, d.n, d.bg) end
end)
