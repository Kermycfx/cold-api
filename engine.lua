local Config = ApiConfig
local B = ApiBackend
local NAME = ApiName
local granted = {}
local roleByName = {}

local function log(msg) print(("^5[%s]^7 %s"):format(NAME, msg)) end
local function debug(msg) if Config.Debug then log(msg) end end

local function active() if ApiActive then return ApiActive() end return not GlobalState.coldcoreApiOn end

local function discordIdOf(src)
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        if id:sub(1, 8) == "discord:" then return id:sub(9) end
    end
    return nil
end

local function validRole(r) return r ~= nil and tostring(r):match("^%d+$") ~= nil end

local function forEachAce(fn)
    for group, aces in pairs(Config.GroupAces or {}) do
        for _, ace in ipairs(aces) do fn(group, ace) end
    end
end

local function applyGroupAces()
    forEachAce(function(group, ace) ExecuteCommand(("add_ace %s %s allow"):format(group, ace)) end)
    for _, link in ipairs(Config.GroupInherits or {}) do
        ExecuteCommand(("add_principal %s %s"):format(link.child, link.parent))
    end
    for _, entry in ipairs(Config.Roles or {}) do
        if entry.name and validRole(entry.role) then roleByName[entry.name:lower()] = tostring(entry.role) end
    end
end

local function removeGroupAces()
    forEachAce(function(group, ace) ExecuteCommand(("remove_ace %s %s allow"):format(group, ace)) end)
    for _, link in ipairs(Config.GroupInherits or {}) do
        ExecuteCommand(("remove_principal %s %s"):format(link.child, link.parent))
    end
end

local function rolesOf(src)
    local roles = B.roles(src)
    if type(roles) ~= "table" then return nil end
    local set = {}
    for _, r in ipairs(roles) do set[tostring(r)] = true end
    return set, roles
end

local function syncPlayer(src, forceRefresh)
    if not active() then return nil end
    local discordId = discordIdOf(src)
    if not discordId then return {} end
    if forceRefresh then B.clearUser(src) end

    local held = rolesOf(src)
    if not held then return nil end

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

AddEventHandler("playerConnecting", function(_, _, deferrals)
    if not active() then return end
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

CreateThread(function()
    while true do
        Wait(math.max(60, Config.RefreshInterval or 300) * 1000)
        for _, id in ipairs(GetPlayers()) do
            syncPlayer(tonumber(id))
            Wait(200)
        end
    end
end)

local started = false
local function start()
    if started or not active() then return end
    started = true
    applyGroupAces()
    CreateThread(function()
        Wait(3000)
        for _, id in ipairs(GetPlayers()) do syncPlayer(tonumber(id)) Wait(200) end
    end)
end

AddEventHandler("onResourceStart", function(res)
    if res == GetCurrentResourceName() then SetTimeout(2000, start) end
end)

AddEventHandler("onResourceStop", function(res)
    if res ~= GetCurrentResourceName() or not started then return end
    for discordId, groups in pairs(granted) do
        for group in pairs(groups) do
            ExecuteCommand(("remove_principal identifier.discord:%s %s"):format(discordId, group))
        end
    end
    removeGroupAces()
end)

RegisterCommand(ApiCommand, function(src, args)
    if not active() then return end
    local reply = function(msg)
        if src == 0 then log(msg) else TriggerClientEvent("chat:addMessage", src, { args = { NAME, msg } }) end
    end
    if src ~= 0 and not IsPlayerAceAllowed(src, ApiAce) then return reply("No permission.") end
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
        reply(("Usage: /%s refresh [id] | /%s groups <id>"):format(ApiCommand, ApiCommand))
    end
end, false)

local function resolveRole(role)
    if role == nil then return nil end
    if validRole(role) then return tostring(role) end
    local name = tostring(role):lower()
    if roleByName[name] then return roleByName[name] end
    local guild = B.guild()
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
    local u = B.user(src)
    return u and u.name or nil
end

function api.GetDiscordNickname(src)
    local u = B.user(src)
    return u and (u.nick or u.name) or nil
end

function api.GetDiscordAvatar(src)
    local u = B.user(src)
    return u and u.avatar or nil
end

function api.GetRoleIdFromRoleName(name) return resolveRole(name) end

function api.GetGuildRoleList()
    local list = {}
    local guild = B.guild()
    for _, r in ipairs(guild and guild.roles or {}) do list[r.name] = tostring(r.id) end
    return list
end

function api.GetGuildName() local g = B.guild() return g and g.name end
function api.GetGuildDescription() local g = B.guild() return g and g.description end
function api.GetGuildIcon()
    local g = B.guild()
    if not g or not g.icon then return nil end
    local ext = g.icon:sub(1, 2) == "a_" and "gif" or "png"
    return ("https://cdn.discordapp.com/icons/%s/%s.%s"):format(g.id, g.icon, ext)
end
function api.GetGuildSplash()
    local g = B.guild()
    return g and g.splash and ("https://cdn.discordapp.com/splashes/%s/%s.png"):format(g.id, g.splash) or nil
end
function api.GetGuildMemberCount() local g = B.guild() return g and g.approximate_member_count end
function api.GetGuildOnlineMemberCount() local g = B.guild() return g and g.approximate_presence_count end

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
function api.GetStaffLevel(src) return B.staff and B.staff(src) or nil end

function api.CheckEqual(a, b)
    local ra, rb = resolveRole(a), resolveRole(b)
    return ra ~= nil and ra == rb
end
function api.GetDiscordEmail() return nil end
function api.IsDiscordEmailVerified() return nil end
function api.ResetCaches() B.clearAll() end
function api.ClearCache(src)
    src = tonumber(src)
    if src and GetPlayerName(src) then B.clearUser(src) end
end

for name, fn in pairs(api) do
    exports(name, fn)
end

local CLIENT_ALLOWED = {
    IsRolePresent = true, GetDiscordRoles = true, GetPlayerGroups = true, HasGroup = true,
    GetDiscordName = true, GetDiscordAvatar = true, GetStaffLevel = true,
}
RegisterNetEvent(ApiEvent .. ":request", function(requestId, what, arg)
    local src = source
    if not CLIENT_ALLOWED[what] then return end
    TriggerClientEvent(ApiEvent .. ":response", src, requestId, api[what](src, arg))
end)

ApiExports = api
