-- Modules/VersionCheck.lua : une ligne dans le tchat quand un joueur de la guilde, du groupe ou un ami (Battle.net ou
-- liste d'amis) a une version d'AishCore plus recente (une fois par session), sur le modele d'OpenMap. Aucun acces a
-- Internet : la version passe par des messages d'addon (invisibles).
--   - envoi : guilde a la connexion, groupe quand on le rejoint, amis Battle.net en jeu (meme client) et amis du
--     personnage connectes, a la connexion puis a la leur (une fois par compte / nom et par session) ;
--   - reponse directe a qui annonce une version plus ancienne (pour qu'il l'apprenne aussi), une fois par joueur ;
--   - jamais en instance (messages d'addon restreints sur Midnight) ; textes secrets ignores ;
--   - versions publiees seulement (X.Y.Z exact) ; Retail et Forever comparees chacune a la sienne.
local addonName, ns = ...
local L = ns.L

local PREFIX = "AishCoreV"
local told = false
local answered = {}      -- joueur -> true (reponse deja envoyee)
local lastSent = {}      -- canal -> GetTime()
local wasInGroup = false

local function Secret(v) return ns.IsSecret and ns.IsSecret(v) or false end

local function Release(v)
  if type(v) ~= "string" then return end
  local a, b, c = v:match("^(%d+)%.(%d+)%.(%d+)$")
  if a then return tonumber(a), tonumber(b), tonumber(c) end
end

local function Newer(v, mine)
  local a, b, c = Release(v)
  local x, y, z = Release(mine)
  if not (a and x) or a > x + 1 then return false end   -- (un tel saut : erreur ou version inventee)
  return a > x or (a == x and (b > y or (b == y and c > z)))
end

local function Payload() return "V1 " .. ns.addonVersion .. " " .. ns.CLIENT end

local function CanSend()
  if not (C_ChatInfo and C_ChatInfo.SendAddonMessage) or not Release(ns.addonVersion) then return false end
  if IsInInstance and IsInInstance() then return false end
  return true
end

local function Send(channel, target)
  if not CanSend() then return end
  local key = target or channel
  local now = GetTime()
  if lastSent[key] and now - lastSent[key] < 60 then return end
  lastSent[key] = now
  pcall(C_ChatInfo.SendAddonMessage, PREFIX, Payload(), channel, target)
end

local function GroupChannel()
  if IsInGroup and LE_PARTY_CATEGORY_INSTANCE and IsInGroup(LE_PARTY_CATEGORY_INSTANCE) then return "INSTANCE_CHAT" end
  if IsInRaid and IsInRaid() then return "RAID" end
  if IsInGroup and IsInGroup() then return "PARTY" end
end

-- Battle.net : message d'addon a un compte de jeu precis (gameAccountID), une fois par compte et par session
local sentBN, sentFriend = {}, {}
local function SendBN(id)
  if not (BNSendGameData and Release(ns.addonVersion)) or (IsInInstance and IsInInstance()) then return end
  if type(id) ~= "number" or Secret(id) or sentBN[id] then return end
  sentBN[id] = true
  pcall(BNSendGameData, id, PREFIX, Payload())
end

-- Amis Battle.net connectes a WoW, sur le meme client (Retail / Forever). Une fiche de compte = une grosse table :
-- EachBNGame (tous les amis) seulement a la connexion, sinon EachBNGameOf(ami qui vient de changer)
local function HasBNApi()
  return C_BattleNet and C_BattleNet.GetFriendNumGameAccounts and C_BattleNet.GetFriendGameAccountInfo and BNGetNumFriends
end
local function EachBNGameOf(f, fn)
  local okN, na = pcall(C_BattleNet.GetFriendNumGameAccounts, f)
  for i = 1, (okN and type(na) == "number" and not Secret(na)) and na or 0 do
    local ok, g = pcall(C_BattleNet.GetFriendGameAccountInfo, f, i)
    if ok and type(g) == "table" and g.isOnline and g.clientProgram == BNET_CLIENT_WOW and g.gameAccountID
      and (not (g.wowProjectID and WOW_PROJECT_ID) or g.wowProjectID == WOW_PROJECT_ID) then
      fn(g.gameAccountID)
    end
  end
end
local function EachBNGame(fn)
  if not HasBNApi() then return end
  local n = BNGetNumFriends()
  if Secret(n) or type(n) ~= "number" then return end
  for f = 1, n do EachBNGameOf(f, fn) end
end

-- Amis du personnage (liste d'amis sans Battle.net) connectes : message d'addon direct
local function EachFriend(fn)
  if not (C_FriendList and C_FriendList.GetNumFriends and C_FriendList.GetFriendInfoByIndex) then return end
  for i = 1, C_FriendList.GetNumFriends() or 0 do
    local ok, info = pcall(C_FriendList.GetFriendInfoByIndex, i)
    if ok and type(info) == "table" and info.connected and type(info.name) == "string" and not Secret(info.name) then fn(info.name) end
  end
end

local function SendFriends()
  EachBNGame(SendBN)
  EachFriend(function(name)
    if sentFriend[name] then return end
    sentFriend[name] = true
    Send("WHISPER", name)
  end)
end

-- Version entendue : plus recente -> une ligne (une fois par session) ; plus ancienne -> on lui repond (`reply`)
local function Heard(text, key, reply)
  local version, client = text:match("^V1 (%S+) (%S+)")
  if not version or client ~= ns.CLIENT then return end
  if Newer(version, ns.addonVersion) then
    if not told then
      told = true
      print("|cff00b0ff[AishCore]|r " .. string.format(L["VERSION_NEWER"], version, ns.addonVersion))
    end
  elseif Newer(ns.addonVersion, version) and not answered[key] then
    answered[key] = true
    reply()
  end
end

local function OnMessage(prefix, text, channel, sender)
  if prefix ~= PREFIX then return end
  if Secret(text) or Secret(sender) or type(text) ~= "string" or type(sender) ~= "string" then return end
  local me = UnitName("player")
  local short = Ambiguate and Ambiguate(sender, "none") or sender
  if sender == me or short == me then return end
  Heard(text, sender, function() Send("WHISPER", sender) end)
end

local function OnBNMessage(prefix, text, channel, senderID)
  if prefix ~= PREFIX or Secret(text) or Secret(senderID) or type(text) ~= "string" then return end
  Heard(text, "bn" .. tostring(senderID), function() sentBN[senderID] = nil; SendBN(senderID) end)
end

-- Ami Battle.net / du personnage qui change (connexion...) : regroupe sur 5 s. BN_FRIEND_INFO_CHANGED donne l'index
-- de l'ami (seul relu) et tombe pour tout changement (zone, statut) ; sans index, tous les amis sont relus.
-- Relecture de tous les amis (~150 Ko de tables avec une longue liste) : une fois par minute au plus
local friendsPending, pendingAll, pendingChar = false, false, false
local pendingBN = {}
local lastFull = 0
local function FriendsLater(event, index)
  if event == "FRIENDLIST_UPDATE" then pendingChar = true
  elseif type(index) == "number" and not Secret(index) then pendingBN[index] = true
  else pendingAll = true end
  if friendsPending then return end
  friendsPending = true
  local delay = pendingAll and math.max(5, 60 - (GetTime() - lastFull)) or 5
  C_Timer.After(delay, function()
    friendsPending = false
    if pendingAll then
      lastFull = GetTime()
      EachBNGame(SendBN)
    elseif HasBNApi() then
      for idx in pairs(pendingBN) do EachBNGameOf(idx, SendBN) end
    end
    if pendingChar then
      EachFriend(function(name)
        if sentFriend[name] then return end
        sentFriend[name] = true
        Send("WHISPER", name)
      end)
    end
    wipe(pendingBN)
    pendingAll, pendingChar = false, false
  end)
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:RegisterEvent("GROUP_ROSTER_UPDATE")
f:RegisterEvent("CHAT_MSG_ADDON")
f:RegisterEvent("BN_CHAT_MSG_ADDON")
f:RegisterEvent("BN_FRIEND_INFO_CHANGED")
f:RegisterEvent("FRIENDLIST_UPDATE")
f:SetScript("OnEvent", function(_, event, ...)
  if event == "BN_FRIEND_INFO_CHANGED" or event == "FRIENDLIST_UPDATE" then
    if f.ready then FriendsLater(event, ...) end   -- un ami se connecte : envoye une fois par compte / nom et par session
  elseif event == "CHAT_MSG_ADDON" then
    OnMessage(...)
  elseif event == "BN_CHAT_MSG_ADDON" then
    OnBNMessage(...)
  elseif event == "PLAYER_LOGIN" then
    if C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix then pcall(C_ChatInfo.RegisterAddonMessagePrefix, PREFIX) end
    C_Timer.After(15, function()
      f.ready = true
      if IsInGuild and IsInGuild() then Send("GUILD") end
      local ch = GroupChannel()
      if ch then wasInGroup = true; Send(ch) end
      SendFriends()
    end)
  elseif event == "GROUP_ROSTER_UPDATE" then
    local ch = GroupChannel()
    if ch and not wasInGroup then C_Timer.After(3, function() local c2 = GroupChannel(); if c2 then Send(c2) end end) end
    wasInGroup = ch ~= nil
  end
end)
