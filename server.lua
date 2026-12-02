-- core-api: Discord roles -> ACE groups, plus a Discord API other resources can use.
--
-- It talks to Discord through coldcore (exports['coldcore']:discord*), so there is no second
-- bot token to set up and role lookups share coldcore's cache. Without coldcore it does nothing.
--
-- Groups are granted on the player's Discord identifier (identifier.discord:<id>) while they
-- connect, so anything that checks IsPlayerAceAllowed — vMenu, EasyAdmin, txAdmin, coldcore,
-- your own scripts — sees the permissions from the moment the player joins.

local RESOURCE = GetCurrentResourceName()
local core = nil           -- exports['coldcore'] once it's confirmed running
local granted = {}         -- [discordId] = { [group] = true } groups this resource added
local roleByName = {}      -- [lower-case name] = role id, from Config.Roles

local function log(msg) print(("^5[core-api]^7 %s"):format(msg)) end
local function debug(msg) if Config.Debug then log(msg) end end

-- ---------------------------------------------------------------------------
-- coldcore link
-- ---------------------------------------------------------------------------
local function coreReady()
    if core then return true end
    if GetResourceState("coldcore") ~= "started" then return false end
    core = exports["coldcore"]
    return true
end

CreateThread(function()
    for _ = 1, 30 do
        if coreReady() then break end
        Wait(1000)
    end
    if not core then
        log("^1coldcore is not running. core-api only works with coldcore: add `ensure coldcore` before `ensure core-api`.^7")
    end
end)

local function call(fn, ...)
    if not coreReady() then return nil end
    local ok, result = pcall(core[fn], core, ...)
    if not ok then
        debug(("coldcore:%s failed: %s"):format(fn, tostring(result)))
        return nil
    end
    return result
end

local function discordIdOf(src)
    for _, id in ipairs(GetPlayerIdentifiers(src)) do
        if id:sub(1, 8) == "discord:" then return id:sub(9) end
    end
    return nil
end

local function validRole(r) return r ~= nil and tostring(r):match("^%d+$") ~= nil end

-- ---------------------------------------------------------------------------
-- Group permissions from config
-- ---------------------------------------------------------------------------
local function applyGroupAces()
    for group, aces in pairs(Config.GroupAces or {}) do
        for _, ace in ipairs(aces) do
            ExecuteCommand(("add_ace %s %s allow"):format(group, ace))
        end
    end
    for _, link in ipairs(Config.GroupInherits or {}) do
        ExecuteCommand(("add_principal %s %s"):format(link.child, link.parent))
    end
    for _, entry in ipairs(Config.Roles or {}) do
        if entry.name and validRole(entry.role) then roleByName[entry.name:lower()] = tostring(entry.role) end
    end
end

local function removeGroupAces()
    for group, aces in pairs(Config.GroupAces or {}) do
        for _, ace in ipairs(aces) do
            ExecuteCommand(("remove_ace %s %s allow"):format(group, ace))
        end
    end
    for _, link in ipairs(Config.GroupInherits or {}) do
        ExecuteCommand(("remove_principal %s %s"):format(link.child, link.parent))
    end
end

-- ---------------------------------------------------------------------------
-- Player sync: Discord roles -> groups
-- ---------------------------------------------------------------------------
local function rolesOf(src)
    local roles = call("discordRoles", src)
    if type(roles) ~= "table" then return nil end
    local set = {}
    for _, r in ipairs(roles) do set[tostring(r)] = true end
    return set, roles
end

--- Re-read a player's roles and update their groups. Returns the list of groups they now have.
local function syncPlayer(src, forceRefresh)
    local discordId = discordIdOf(src)
    if not discordId then return {} end
    if forceRefresh then call("discordClearUserCache", src) end

    local held = rolesOf(src)
    if not held then return nil end -- Discord didn't answer; keep what they have

    local want = {}
    for _, entry in ipairs(Config.Roles or {}) do
        if validRole(entry.role) and held[tostring(entry.role)] then
            for _, group in ipairs(entry.groups or {}) do want[group] = true end
        end
    end

    local principal = "identifier.discord:" .. discordId
    local had = granted[discordId] or {}
    for group in pairs(had) do
        if not want[group] then ExecuteCommand(("remove_principal %s %s"):format(principal, group)) end
    end
    for group in pairs(want) do
        if not had[group] then ExecuteCommand(("add_principal %s %s"):format(principal, group)) end
    end
    granted[discordId] = want

    local list = {}
    for group in pairs(want) do list[#list + 1] = group end
    table.sort(list)
    debug(("%s -> %s"):format(GetPlayerName(src) or src, #list > 0 and table.concat(list, ", ") or "no groups"))
    return list
end

-- Grant before the player finishes connecting so vMenu etc. see the perms on join.
AddEventHandler("playerConnecting", function(name, _, deferrals)
    local src = source
    deferrals.defer()
    Wait(0)
    deferrals.update("Checking your Discord roles...")
    if not discordIdOf(src) then
        if Config.RequireDiscord then return deferrals.done(Config.NoDiscordMessage) end
        return deferrals.done()
    end
    syncPlayer(src)
    deferrals.done()
end)

AddEventHandler("playerJoining", function()
    local src = source
    CreateThread(function() syncPlayer(src) end)
end)

-- Groups stay on the Discord identifier while the server runs; they are cleared on restart.
AddEventHandler("playerDropped", function() end)

CreateThread(function()
    while true do
        Wait(math.max(60, Config.RefreshInterval or 300) * 1000)
        for _, id in ipairs(GetPlayers()) do
            syncPlayer(tonumber(id))
            Wait(200)
        end
    end
end)

AddEventHandler("onResourceStart", function(res)
    if res ~= RESOURCE then return end
    applyGroupAces()
    CreateThread(function()
        Wait(3000)
        for _, id in ipairs(GetPlayers()) do syncPlayer(tonumber(id)) Wait(200) end
    end)
end)

AddEventHandler("onResourceStop", function(res)
    if res ~= RESOURCE then return end
    for discordId, groups in pairs(granted) do
        for group in pairs(groups) do
            ExecuteCommand(("remove_principal identifier.discord:%s %s"):format(discordId, group))
        end
    end
    removeGroupAces()
end)

-- /coreapi refresh [id] | /coreapi groups <id>
RegisterCommand("coreapi", function(src, args)
    local reply = function(msg)
        if src == 0 then log(msg) else TriggerClientEvent("chat:addMessage", src, { args = { "core-api", msg } }) end
    end
    if src ~= 0 and not IsPlayerAceAllowed(src, "core-api.refresh") then return reply("No permission.") end
    local sub, target = args[1], tonumber(args[2])
    if sub == "refresh" then
        local targets = target and { target } or GetPlayers()
        for _, id in ipairs(targets) do
            id = tonumber(id)
            if GetPlayerName(id) then
                local groups = syncPlayer(id, true)
                reply(("%s: %s"):format(GetPlayerName(id), groups and #groups > 0 and table.concat(groups, ", ") or "no groups"))
            end
        end
    elseif sub == "groups" and target and GetPlayerName(target) then
        local id = discordIdOf(target)
        local list = {}
        for g in pairs(id and granted[id] or {}) do list[#list + 1] = g end
        reply(("%s: %s"):format(GetPlayerName(target), #list > 0 and table.concat(list, ", ") or "no groups"))
    else
        reply("Usage: /coreapi refresh [id] | /coreapi groups <id>")
    end
end, false)

-- ---------------------------------------------------------------------------
-- Exports (core-api names)
-- ---------------------------------------------------------------------------
local function guildInfo() return call("discordGetGuildInfo") end

local function resolveRole(role)
    if role == nil then return nil end
    if validRole(role) then return tostring(role) end
    local name = tostring(role):lower()
    if roleByName[name] then return roleByName[name] end
    local guild = guildInfo()
    for _, r in ipairs(guild and guild.roles or {}) do
        if r.name and r.name:lower() == name then return tostring(r.id) end
    end
    return nil
end

local api = {}

function api.GetDiscordId(src) return discordIdOf(src) end

function api.GetDiscordRoles(src)
    local _, roles = rolesOf(src)
    return roles or false
end

function api.IsRolePresent(src, role)
    local id = resolveRole(role)
    if not id then return false end
    local held = rolesOf(src)
    return held ~= nil and held[id] == true
end

function api.HasAnyRole(src, roles)
    for _, r in ipairs(roles or {}) do
        if api.IsRolePresent(src, r) then return true end
    end
    return false
end

function api.GetDiscordName(src)
    local data = call("discordData", src)
    return type(data) == "table" and data.name or nil
end

function api.GetDiscordAvatar(src)
    local data = call("discordData", src)
    return type(data) == "table" and data.avatar or nil
end

function api.GetRoleIdFromRoleName(name) return resolveRole(name) end

function api.GetGuildRoleList()
    local list = {}
    local guild = guildInfo()
    for _, r in ipairs(guild and guild.roles or {}) do list[r.name] = tostring(r.id) end
    return list
end

function api.GetGuildName() local g = guildInfo() return g and g.name end
function api.GetGuildDescription() local g = guildInfo() return g and g.description end
function api.GetGuildIcon()
    local g = guildInfo()
    if not g or not g.icon then return nil end
    local ext = g.icon:sub(1, 2) == "a_" and "gif" or "png"
    return ("https://cdn.discordapp.com/icons/%s/%s.%s"):format(g.id, g.icon, ext)
end
function api.GetGuildSplash()
    local g = guildInfo()
    return g and g.splash and ("https://cdn.discordapp.com/splashes/%s/%s.png"):format(g.id, g.splash) or nil
end
function api.GetGuildMemberCount() local g = guildInfo() return g and g.approximate_member_count end
function api.GetGuildOnlineMemberCount() local g = guildInfo() return g and g.approximate_presence_count end

-- Groups / ACE helpers
function api.GetPlayerGroups(src)
    local id = discordIdOf(src)
    local list = {}
    for g in pairs(id and granted[id] or {}) do list[#list + 1] = g end
    table.sort(list)
    return list
end
function api.HasGroup(src, group)
    local id = discordIdOf(src)
    return id ~= nil and granted[id] ~= nil and granted[id][group] == true
end
function api.HasPermission(src, ace) return IsPlayerAceAllowed(src, ace) end
function api.RefreshPlayer(src) return syncPlayer(tonumber(src), true) end

-- coldcore staff levels (Owner / Management / Staff from coldcore's config tags)
function api.GetStaffLevel(src)
    local perms = call("discordGetUserPermissions", src)
    if type(perms) ~= "table" then return nil end
    return perms.IsOwner and "owner" or perms.IsManagement and "management" or perms.IsStaff and "staff" or nil
end

-- Badger_Discord_API compatibility
function api.CheckEqual(a, b)
    local ra, rb = resolveRole(a), resolveRole(b)
    return ra ~= nil and ra == rb
end
function api.GetDiscordNickname(src) return api.GetDiscordName(src) end -- per-server nicknames aren't fetched
function api.GetDiscordEmail() return nil end                      -- needs OAuth; not available to bots
function api.IsDiscordEmailVerified() return nil end
function api.ResetCaches() call("discordClearAllCaches") end
function api.ClearCache(discordIdOrSrc)
    local src = tonumber(discordIdOrSrc)
    if src and GetPlayerName(src) then call("discordClearUserCache", src) end
end

for name, fn in pairs(api) do
    exports(name, fn)
end

-- Client scripts: TriggerServerEvent('core-api:request', reqId, 'IsRolePresent', 'Admin') and listen
-- for 'core-api:response' (reqId, result). Only read-only lookups about the calling player.
RegisterNetEvent("core-api:request", function(requestId, what, arg)
    local src = source
    local allowed = { IsRolePresent = true, GetDiscordRoles = true, GetPlayerGroups = true, HasGroup = true,
                      GetDiscordName = true, GetDiscordAvatar = true, GetStaffLevel = true }
    if not allowed[what] then return end
    TriggerClientEvent("core-api:response", src, requestId, api[what](src, arg))
end)
