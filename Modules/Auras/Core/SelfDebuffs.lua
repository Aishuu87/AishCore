-- Modules/Auras/Core/SelfDebuffs.lua
-- Debuffs sur soi (ns.SelfDebuffSpells, ex. Ame affaiblie sur Forever) : l'AuraContainer natif de Forever ne lie
-- aucun debuff du joueur, quel que soit le filtre (verifie en jeu : /aishdebug testfilter). Rendu Lua a la place :
--   - le groupe natif du sort n'est pas cree : son initializeFrame (style exact de la destination) est garde ;
--   - il est applique a un faux bouton qui imite l'API native (SetIcon, SetDurationBar, SetDurationCooldown,
--     SetApplicationCount), alimente par le scan (donnees d'aura lisibles sur Forever) ;
--   - ce bouton prend la tete de la ligne des debuffs ; le conteneur natif cible est decale derriere lui.
-- Rien ne s'active sur Retail (ns.SelfDebuffSpells y est vide).
local addonName, _addon = ...; _addon.Auras = _addon.Auras or {}; local ns = _addon.Auras

local pairs, ipairs, pcall, GetTime = pairs, ipairs, pcall, GetTime

-- dest -> getter du conteneur natif cible, cle de config, croissance par defaut, cle d'activation
-- (noms croises d'origine : la grille native "CircleBars" sert la destination "freebars" et inversement)
local DESTS = {
    icons      = { target = "GetIconsNativeContainerTarget",     cfg = "icons",      growth = "LEFT", gap = 2, on = "iconsEnabled" },
    iconlist   = { target = "GetIconListNativeContainerTarget",  cfg = "iconlist",   growth = "DOWN", gap = 3, on = "iconlistEnabled" },
    freebars   = { target = "GetCircleBarsNativeContainerTarget", cfg = "freebars",  growth = "DOWN", gap = 6, on = "freebarsEnabled", fixed = "DOWN" },
    circlebars = { target = "GetFreeBarsNativeContainerTarget",  cfg = "circlebars", growth = "DOWN", gap = 1, on = "circlebarsEnabled" },
}
local REPOSITION = {
    icons      = "RepositionIconsNativeGridTarget",
    iconlist   = "RepositionIconListNativeGridTarget",
    freebars   = "RepositionCircleBarsNativeGridTarget",
    circlebars = "RepositionFreeBarsNativeGridTarget",
}

-- Conteneur natif joueur (rangee des buffs) et sa fonction de placement, par destination
local PLAYER = {
    icons      = { get = "GetIconsNativeContainer",       repo = "RepositionIconsNativeGrid" },
    iconlist   = { get = "GetIconListNativeContainer",    repo = "RepositionIconListNativeGrid" },
    freebars   = { get = "GetCircleBarsNativeContainer",  repo = "RepositionCircleBarsNativeGrid" },
    circlebars = { get = "GetFreeBarsNativeContainer",    repo = "RepositionFreeBarsNativeGrid" },
}
local counts  = {}   -- [dest] = buffs joueur actifs dans la rangee (longueur de la rangee native)
local inits   = {}   -- [dest][spellID] = options du groupe natif (initializeFrame, layout)
local buttons = {}   -- [dest][spellID] = faux bouton
local holders = {}   -- [dest] = cadre qui porte les faux boutons
local bases   = {}   -- [dest] = ancrage d'origine du conteneur cible { point, rel, relPoint, x, y }
local shown   = {}   -- [dest] = liste des entrees affichees
local casts = {}   -- [debuff] = heure du dernier lancer sur soi (repli en combat, cf. TRIGGERS)
local stats = {}   -- [dest] = texte : entrees recues / debuff present / active / masquage

local function Active() return _addon.IsForever and ns.SelfDebuffSpells and next(ns.SelfDebuffSpells) ~= nil end

-- Remplace c:AddAuraGroup(key, ns.PlayerAuraFilter(spellID), opts) des grilles joueur
function ns.AddPlayerAuraGroup(c, dest, spellID, groupKey, opts)
    if Active() and ns.SelfDebuffSpells[spellID] then
        inits[dest] = inits[dest] or {}
        if inits[dest][spellID] ~= opts then
            inits[dest][spellID] = opts
            if buttons[dest] and buttons[dest][spellID] then buttons[dest][spellID]:Hide(); buttons[dest][spellID] = nil end
        end
        return
    end
    c:AddAuraGroup(groupKey, ns.PlayerAuraFilter(spellID), opts)
end

local function Cfg(dest) return ns.db and ns.db[DESTS[dest].cfg] or (ns.Defaults and ns.Defaults[DESTS[dest].cfg]) or {} end
local function Growth(dest) return DESTS[dest].fixed or Cfg(dest).growth or DESTS[dest].growth end
local function Gap(dest) return Cfg(dest).rowGap or DESTS[dest].gap end

local Layout, Num   -- definies plus bas

local function Holder(dest)
    local h = holders[dest]
    if h then return h end
    h = CreateFrame("Frame", nil, UIParent)
    h:SetSize(1, 1)
    h:Hide()
    -- Barres de duree : valeur pilotee ici (le jeu ne le fait que pour les vrais boutons natifs)
    h:SetScript("OnUpdate", function(self)
        local now = GetTime()
        -- Opacite de la rangee des buffs (fondu hors combat, "combat uniquement", suivi du cercle central)
        local getP = ns[PLAYER[dest].get]
        local cP = getP and getP()
        if cP then
            local okA, a = pcall(cP.GetAlpha, cP)
            a = okA and Num(a)
            if a then self:SetAlpha(a) end
        end
        local expired
        for _, b in pairs(buttons[dest] or {}) do
            -- Duree ecoulee : masque (en combat, le scan garde la derniere donnee connue)
            if b._sdUsed and b._sdDur and b._sdDur > 0 and b._sdStart + b._sdDur <= now then
                expired = true
                b._sdUsed = nil
                b:Hide()
            end
            if b._sdUsed and b._sdBars and b._sdDur and b._sdDur > 0 then
                local rem = math.max(0, b._sdStart + b._sdDur - now)
                for _, it in ipairs(b._sdBars) do
                    local elapsed = it.o and Enum and Enum.StatusBarTimerDirection
                        and it.o.direction == Enum.StatusBarTimerDirection.ElapsedTime
                    pcall(it.bar.SetMinMaxValues, it.bar, 0, b._sdDur)
                    pcall(it.bar.SetValue, it.bar, elapsed and (b._sdDur - rem) or rem)
                end
            end
        end
        if expired then
            local list = shown[dest]
            for i = #(list or {}), 1, -1 do if not list[i]._sdUsed then table.remove(list, i) end end
            pcall(Layout, dest)
        end
    end)
    holders[dest] = h
    return h
end

-- Faux bouton : memes methodes que l'auraButton natif, puis initializeFrame de la destination
local function Button(dest, sid)
    buttons[dest] = buttons[dest] or {}
    local b = buttons[dest][sid]
    if b then return b end
    local opts = inits[dest] and inits[dest][sid]
    if not (opts and opts.initializeFrame) then return nil end
    b = CreateFrame("Button", nil, Holder(dest))
    b:EnableMouse(false)
    -- Taille retenue a la pose (relue sur un cadre ancre a un conteneur natif, elle peut etre secrete)
    local rawSize = b.SetSize
    b.SetSize = function(self, w, h) self._sdW, self._sdH = w, h; return rawSize(self, w, h) end
    local lay = opts.layout
    if lay and lay.elementWidth and lay.elementHeight then b:SetSize(lay.elementWidth, lay.elementHeight) else b:SetSize(26, 26) end
    b.CanBeAccessedInContext = function() return true end
    b.SetIcon = function(self, tex) self._sdIcon = tex end
    b.SetDurationBar = function(self, bar, o) self._sdBars = self._sdBars or {}; self._sdBars[#self._sdBars + 1] = { bar = bar, o = o } end
    b.SetDurationCooldown = function(self, cd) self._sdCDs = self._sdCDs or {}; self._sdCDs[#self._sdCDs + 1] = cd end
    b.SetApplicationCount = function(self, fs) self._sdCount = fs end
    local ok, err = pcall(opts.initializeFrame, b)
    if not ok and ns._debug then print("|cffff4444[SelfDebuffs]|r " .. dest .. " " .. sid .. " : " .. tostring(err)) end
    buttons[dest][sid] = b
    return b
end

-- Donnees d'une entree de scan -> faux bouton
local issecret = issecretvalue or function() return false end
function Num(v)
    if type(v) ~= "number" or issecret(v) then return nil end
    return v
end
local function Fill(b, e)
    local a = e.aura
    local okI, icon = pcall(function() return a and a.icon end)
    if b._sdIcon then
        if okI and icon then b._sdIcon:SetTexture(icon)
        else
            local fn = (C_Spell and C_Spell.GetSpellTexture) or GetSpellTexture
            local okT, tex = pcall(fn, e.spellID)
            if okT and tex then b._sdIcon:SetTexture(tex) end
        end
    end
    local start, dur = Num(e.directStart), Num(e.directDuration)
    if not start and a then
        pcall(function()
            local d, x = Num(a.duration), Num(a.expirationTime)
            if d and d > 0 and x then start, dur = x - d, d end
        end)
    end
    b._sdStart, b._sdDur = start, dur
    for _, cd in ipairs(b._sdCDs or {}) do
        if start and dur and dur > 0 then pcall(cd.SetCooldown, cd, start, dur) else pcall(cd.Clear, cd) end
    end
    for _, it in ipairs(b._sdBars or {}) do
        if not (dur and dur > 0) then pcall(it.bar.SetMinMaxValues, it.bar, 0, 1); pcall(it.bar.SetValue, it.bar, 1) end
    end
    if b._sdCount then
        local n = Num(e.stacks) or 0
        pcall(b._sdCount.SetText, b._sdCount, n > 1 and n or "")
    end
end

-- Place les faux boutons en tete de la ligne des debuffs, conteneur cible decale derriere
local function H(p) return (p:find("LEFT") and "LEFT") or (p:find("RIGHT") and "RIGHT") or "" end
local function V(p) return (p:find("TOP") and "TOP") or (p:find("BOTTOM") and "BOTTOM") or "" end

-- Point rp de la rangee des buffs (conteneur natif joueur), en coordonnees UIParent "CENTER" : ancrage retenu
-- de la rangee + longueur calculee (buffs joueur actifs x taille d'un element). Lisible sur Forever, sans rien
-- lire sur le conteneur natif lui-meme.
local function PtOn(point, left, bottom, w, h)
    local px = point:find("LEFT") and left or (point:find("RIGHT") and left + w) or (left + w / 2)
    local py = point:find("BOTTOM") and bottom or (point:find("TOP") and bottom + h) or (bottom + h / 2)
    return px, py
end
local function PlayerPoint(dest, rel, rp)
    local getP = ns[PLAYER[dest].get]
    local cP = getP and getP()
    if not cP or rel ~= cP then return nil end
    local pb = cP._sdBase
    if not pb or pb[2] ~= UIParent or (pb[3] or "CENTER") ~= "CENTER" then return nil end
    local pp, ax, ay = pb[1], pb[4] or 0, pb[5] or 0
    local growth = Growth(dest)
    local isH = (growth == "LEFT" or growth == "RIGHT")
    -- Element : taille du faux bouton (meme builder que la rangee), espacement du layout natif
    local ew, eh, sp = 26, 26, Gap(dest)
    for _, b in pairs(buttons[dest] or {}) do ew, eh = b._sdW or ew, b._sdH or eh; break end
    for _, o in pairs(inits[dest] or {}) do
        if o.layout and o.layout.elementSpacing then sp = o.layout.elementSpacing end
        break
    end
    local n = counts[dest] or 0
    if dest == "iconlist" and (Cfg(dest).layout == "center_dual") then n = math.ceil(n / 2) end
    local len = (n > 0) and (n * (isH and ew or eh) + (n - 1) * sp) or 0
    local depth = (n > 0) and (isH and eh or ew) or 0
    local w, hgt = isH and len or depth, isH and depth or len
    local left = pp:find("LEFT") and ax or (pp:find("RIGHT") and ax - w) or (ax - w / 2)
    local bottom = pp:find("BOTTOM") and ay or (pp:find("TOP") and ay - hgt) or (ay - hgt / 2)
    return PtOn(rp or "CENTER", left, bottom, w, hgt)
end

function Layout(dest)
    local getC = ns[DESTS[dest].target]
    local c = getC and getC()
    local base = c and c._sdBase
    local h = holders[dest]
    local list = shown[dest]
    if not (c and base) then if h then h:Hide() end; return end
    local growth, rg = Growth(dest), Gap(dest)
    local isH = (growth == "LEFT" or growth == "RIGHT")
    local p, rel, rp, x, y = base[1], base[2], base[3], base[4], base[5]

    if not list or #list == 0 then
        if h then h:Hide() end
        pcall(function() c._sdClear(c); c._sdSet(c, p, rel, rp, x, y) end)
        return
    end

    h = Holder(dest)
    local total, depth = 0, 0
    for i, b in ipairs(list) do
        local w, hh = b._sdW or 26, b._sdH or 26
        local along = isH and w or hh
        depth = math.max(depth, isH and hh or w)
        b:ClearAllPoints()
        if growth == "LEFT" then b:SetPoint("RIGHT", h, "RIGHT", -total, 0)
        elseif growth == "RIGHT" then b:SetPoint("LEFT", h, "LEFT", total, 0)
        elseif growth == "UP" then b:SetPoint("BOTTOM", h, "BOTTOM", 0, total)
        else b:SetPoint("TOP", h, "TOP", 0, -total) end
        total = total + along + (i < #list and rg or 0)
    end
    if isH then h:SetSize(total, depth) else h:SetSize(depth, total) end
    h._sdW, h._sdH = isH and total or depth, isH and depth or total
    pcall(function() h:SetFrameStrata(c:GetFrameStrata()); h:SetScale(c:GetScale()) end)
    local getP = ns[PLAYER[dest].get]
    local cP = getP and getP()
    local okA, alpha = pcall(function() return (cP or c):GetAlpha() end)
    h:SetAlpha((okA and Num(alpha)) or 1)
    h:ClearAllPoints()
    -- Ancrage direct a la rangee des buffs : refuse par le jeu des qu'elle affiche une aura ("forbidden aspects")
    local okP = pcall(h.SetPoint, h, p, rel, rp, x, y)
    if not okP then
        h:ClearAllPoints()
        local px, py = PlayerPoint(dest, rel, rp)
        if not px then h:Hide(); return end
        h:SetPoint(p, UIParent, "CENTER", px + (x or 0), py + (y or 0))
    end
    h:Show()

    local hv, vv = H(p), V(p)
    pcall(function()
        c._sdClear(c)
        if growth == "LEFT" then c._sdSet(c, vv .. "RIGHT", h, vv .. "LEFT", -rg, 0)
        elseif growth == "RIGHT" then c._sdSet(c, vv .. "LEFT", h, vv .. "RIGHT", rg, 0)
        elseif growth == "UP" then c._sdSet(c, "BOTTOM" .. hv, h, "TOP" .. hv, 0, rg)
        else c._sdSet(c, "TOP" .. hv, h, "BOTTOM" .. hv, 0, -rg) end
    end)
end

-- GetPoint d'un conteneur natif peut etre secret : l'ancrage pose par l'addon est retenu a l'appel de SetPoint.
-- Les deplacements de ce fichier passent par les methodes d'origine (_sdSet / _sdClear), sans rien retenir.
local function Hook(c)
    if not c then return false end
    if c._sdSet then return true end
    local rawSet, rawClear = c.SetPoint, c.ClearAllPoints
    c._sdSet, c._sdClear = rawSet, rawClear
    c.SetPoint = function(self, ...) self._sdBase = { ... }; return rawSet(self, ...) end
    c.ClearAllPoints = function(self) self._sdBase = nil; return rawClear(self) end
    return true
end

-- Apres chaque repositionnement natif : ancrage d'origine retenu, puis tete de ligne reappliquee
if _addon.IsForever then
    for dest, fname in pairs(REPOSITION) do
        local orig = ns[fname]
        if orig then
            ns[fname] = function(...)
                local getC = ns[DESTS[dest].target]
                local hooked = Hook(getC and getC())
                local okO, r = pcall(orig, ...)
                if not okO then ns._sdErr = fname .. " : " .. tostring(r) end
                local c = getC and getC()
                -- Conteneur cree par cet appel : intercepte maintenant, ancrage repose une seconde fois
                if c and not hooked and Hook(c) then pcall(orig, ...) end
                -- Rangee des buffs : son ancrage sert a placer la tete de ligne quand l'ancrage direct est refuse
                local getP = ns[PLAYER[dest].get]
                local cP = getP and getP()
                if cP and not cP._sdSet then
                    Hook(cP)
                    local repo = ns[PLAYER[dest].repo]
                    if repo then pcall(repo) end
                end
                if c and Active() then
                    local okL, errL = pcall(Layout, dest)
                    if not okL then ns._sdErr = "Layout " .. dest .. " : " .. tostring(errL) end
                end
                return r
            end
        end
    end
end

-- /aishdebug aspects : etat par destination
function ns.SelfDebuffDebug(P)
    P(string.format("  SelfDebuffs : actif=%s  Forever=%s  combat=%s  derniere erreur=%s", tostring(Active()), tostring(_addon.IsForever),
        tostring(ns._inCombat), tostring(ns._sdErr)))
    P("  dernier lancer : " .. tostring(ns._sdCast))
    for sid, at in pairs(casts) do P(string.format("  lancer retenu %d : il y a %.1f s", sid, GetTime() - at)) end
    for _, dest in ipairs({ "icons", "iconlist", "freebars", "circlebars" }) do
        P("  " .. dest .. " scan : " .. tostring(stats[dest]))
        local ok, err = pcall(function()
            local n, nb, used = 0, 0, 0
            for _ in pairs(inits[dest] or {}) do n = n + 1 end
            for _, b in pairs(buttons[dest] or {}) do nb = nb + 1; if b._sdUsed then used = used + 1 end end
            local h = holders[dest]
            local hs = "nil"
            if h then
                local okS, vis = pcall(function() return h:IsShown() and "visible" or "cache" end)
                hs = (okS and vis or "secret") .. " taille=" .. tostring(h._sdW) .. "x" .. tostring(h._sdH)
            end
            local getC = ns[DESTS[dest].target]
            local c = getC and getC()
            P(string.format("  %s : captures=%d  boutons=%d (utilises %d)  liste=%d  base=%s  conteneur=%s  holder=%s",
                dest, n, nb, used, shown[dest] and #shown[dest] or -1, tostring(c and c._sdBase and c._sdBase[1]),
                tostring(c ~= nil), hs))
        end)
        if not ok then P("  " .. dest .. " : erreur " .. tostring(err)) end
    end
end

-- Scan:Run : entrees de chaque destination (avant le remplacement par l'apercu)
function ns.SelfDebuffUpdate(byDest)
    if not Active() then return end
    local ok, err = pcall(ns._SelfDebuffUpdate, byDest)
    if not ok then ns._sdErr = "Update : " .. tostring(err) end
end
-- En combat, Forever masque toutes les auras du joueur (lecture vide) et le journal de combat est interdit
-- (ADDON_ACTION_FORBIDDEN, cf. Events.lua). Repli : le sort qui pose le debuff, lance par le joueur sur lui-meme.
-- [debuff] = { cast = sort declencheur (tous rangs, compare par nom), dur = duree du debuff }
local TRIGGERS = {
    [6788] = { cast = 17, dur = 15 },   -- Ame affaiblie <- Mot de pouvoir : Bouclier
}
local sentTarget = {}   -- [castGUID] = true si la cible du lancer est le joueur

local GetName = (C_Spell and C_Spell.GetSpellName) or GetSpellInfo
local function SameSpell(id, ref)
    if issecret(id) then return false end
    if id == ref then return true end
    local okA, a = pcall(GetName, id)
    local okB, b = pcall(GetName, ref)
    return okA and okB and type(a) == "string" and not issecret(a) and a == b
end

local castEv = CreateFrame("Frame")
if _addon.IsForever then
    castEv:RegisterUnitEvent("UNIT_SPELLCAST_SENT", "player")
    castEv:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
end
castEv:SetScript("OnEvent", function(_, event, unit, a2, a3, a4)
    if not Active() then return end
    if event == "UNIT_SPELLCAST_SENT" then
        -- (unit, targetName, castGUID, spellID) : sans cible (lancer sur soi automatique) ou cible = joueur
        local tgt, guid = a2, a3
        if issecret(guid) then ns._sdCast = "SENT : castGUID secret"; return end
        -- Ecarte seulement un lancer sur un AUTRE allie (cible amicale ou membre du groupe de ce nom) : avec un ennemi
        -- en cible, le lancer automatique sur soi peut porter le nom de l'ennemi
        local self_ = true
        if type(tgt) == "string" and not issecret(tgt) and tgt ~= "" and tgt ~= UnitName("player") then
            local function Friendly(u)
                if not UnitExists(u) or UnitIsUnit(u, "player") then return false end
                local okN, n = pcall(UnitName, u)
                if not okN or issecret(n) or n ~= tgt then return false end
                local okF, f = pcall(UnitIsFriend, "player", u)
                return okF and not issecret(f) and f and true or false
            end
            if Friendly("target") or Friendly("focus") or Friendly("mouseover") then self_ = false end
            local n = GetNumGroupMembers and GetNumGroupMembers() or 0
            local pre = (IsInRaid and IsInRaid()) and "raid" or "party"
            for i = 1, n do if Friendly(pre .. i) then self_ = false end end
        end
        if guid then sentTarget[guid] = self_ end
        ns._sdCast = string.format("SENT cible=%s -> sur soi=%s", issecret(tgt) and "secret" or tostring(tgt), tostring(self_))
        return
    end
    -- UNIT_SPELLCAST_SUCCEEDED (unit, castGUID, spellID)
    local guid, sid = a2, a3
    if issecret(guid) or issecret(sid) then
        ns._sdCast = "SUCCEEDED : " .. (issecret(sid) and "spellID secret" or "castGUID secret")
        -- spellID lisible seul : lancer accepte sans verifier la cible
        if issecret(sid) then return end
    end
    local self_
    if not issecret(guid) then self_ = sentTarget[guid]; sentTarget[guid] = nil end
    ns._sdCast = string.format("SUCCEEDED sort=%s bouclier=%s sur soi=%s", tostring(sid), tostring(SameSpell(sid, 17)), tostring(self_))
    if self_ == false then return end
    for debuff, t in pairs(TRIGGERS) do
        if ns.SelfDebuffSpells[debuff] and SameSpell(sid, t.cast) then
            casts[debuff] = GetTime()
            if ns.ScanAuras then C_Timer.After(0, function() pcall(ns.ScanAuras) end) end
        end
    end
end)

-- Entree synthetique (debuff pose par le joueur en combat, illisible) pour cette destination
local function Synthetic(dest, sid, have)
    local t, at = TRIGGERS[sid], casts[sid]
    if not (t and at) or have then return nil end
    if not (ns._inCombat or (InCombatLockdown and InCombatLockdown())) then return nil end
    if GetTime() >= at + t.dur then return nil end
    local wl = ns.whitelistByDest and ns.whitelistByDest[dest]
    if not (wl and wl[sid]) then return nil end
    return { spellID = sid, unit = "player", stacks = 0, directStart = at, directDuration = t.dur }
end

local function UpdateDest(dest, conf, byDest)
        local list = shown[dest] or {}
        shown[dest] = list
        local before = #list
        for i = #list, 1, -1 do list[i] = nil end
        local enabled = not (ns.db and (ns.db[conf.on] == false or ns.db.useNativeCDM))
        local hiding = ns.IsAuraHidingContext and ns.IsAuraHidingContext()
        for _, b in pairs(buttons[dest] or {}) do b._sdUsed = nil end
        local found = false
        for _, e in ipairs(byDest[dest] or {}) do if e.spellID and ns.SelfDebuffSpells[e.spellID] then found = true end end
        stats[dest] = string.format("recues=%d present=%s active=%s masque=%s", #(byDest[dest] or {}), tostring(found),
            tostring(enabled), tostring(hiding))
        if enabled and not hiding then
            local entries, have = {}, {}
            for _, e in ipairs(byDest[dest] or {}) do
                if e.spellID and ns.SelfDebuffSpells[e.spellID] then entries[#entries + 1] = e; have[e.spellID] = true end
            end
            for sid in pairs(TRIGGERS) do
                local e = ns.SelfDebuffSpells[sid] and Synthetic(dest, sid, have[sid])
                if e then entries[#entries + 1] = e end
            end
            for _, e in ipairs(entries) do
                do
                    local b = Button(dest, e.spellID)
                    if b then
                        Fill(b, e)
                        -- Entree du cache deja expiree : ignoree
                        if not (b._sdDur and b._sdDur > 0 and b._sdStart + b._sdDur <= GetTime()) then
                            b:Show(); b._sdUsed = true; list[#list + 1] = b
                        end
                    end
                end
            end
        end
        for _, b in pairs(buttons[dest] or {}) do if not b._sdUsed then b:Hide() end end
        local n = 0
        for _, e in ipairs(byDest[dest] or {}) do
            local sid = e.spellID
            if sid and e.unit == "player" and not ns.SelfDebuffSpells[sid]
               and not (ns.GetPetAuraUnit and ns.GetPetAuraUnit(sid)) then n = n + 1 end
        end
        local maxB = Cfg(dest).maxBars
        if dest ~= "icons" and type(maxB) == "number" and n > maxB then n = maxB end
        counts[dest] = n
        if #list > 0 or before > 0 then Layout(dest) end
end
function ns._SelfDebuffUpdate(byDest)
    for dest, conf in pairs(DESTS) do
        local ok, err = pcall(UpdateDest, dest, conf, byDest)
        if not ok then ns._sdErr = "Update " .. dest .. " : " .. tostring(err) end
    end
end
