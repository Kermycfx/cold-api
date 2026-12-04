local function coreResource()
    local name = GlobalState.coldcoreResource
    if name and GetResourceState(name) == "started" then return name end
    for _, n in ipairs({ "coldcore", "cold-core" }) do
        if GetResourceState(n) == "started" then return n end
    end
end

ApiConfig = Config
ApiName = "cold-api"
ApiCommand = "coldapi"
ApiAce = "cold-api.refresh"
ApiEvent = "cold-api"

local API = "https://discord.com/api/v10/"
local members = {}
local guildCache = { at = 0 }

local function useColdcore()
    return Config.UseColdcoreBot ~= false and coreResource() ~= nil
end

local function token()
    local t = GetConvar("cold_api_token", "")
    if t == "" then t = Config.BotToken or "" end
    return t
end

local function guildId()
    local g = GetConvar("cold_api_guild", "")
    if g == "" then g = Config.GuildId or "" end
    return g
end

local function request(path)
    local p = promise.new()
    PerformHttpRequest(API .. path, function(code, body, headers)
        p:resolve({ code = code, body = body, headers = headers })
    end, "GET", "", { Authorization = "Bot " .. token(), ["Content-Type"] = "application/json" })
    local res = Citizen.Await(p)
    if res.code == 429 then
        local ok, data = pcall(json.decode, res.body or "")
        Wait(math.ceil(((ok and data and data.retry_after) or 1) * 1000))
        return request(path)
    end
    return res
end

local function discordIdOf(src)
    for _, id in ipairs(GetPlayerIdentifiers(src) or {}) do
        if id:sub(1, 8) == "discord:" then return id:sub(9) end
    end
    return nil
end

local function avatarUrl(id, user, member)
    if member and member.avatar then
        return ("https://cdn.discordapp.com/guilds/%s/users/%s/avatars/%s.png"):format(guildId(), id, member.avatar)
    end
    if user and user.avatar then
        local ext = user.avatar:sub(1, 2) == "a_" and "gif" or "png"
        return ("https://cdn.discordapp.com/avatars/%s/%s.%s"):format(id, user.avatar, ext)
    end
    return "https://cdn.discordapp.com/embed/avatars/0.png"
end

local function member(src)
    local id = discordIdOf(src)
    if not id then return nil end
    local cached = members[id]
    if cached and os.time() - cached.at < (Config.CacheSeconds or 60) then return cached end
    if token() == "" or guildId() == "" then return nil end
    local res = request(("guilds/%s/members/%s"):format(guildId(), id))
    local entry
    if res.code == 200 then
        local data = json.decode(res.body or "{}") or {}
        local user = data.user or {}
        entry = { roles = data.roles or {}, nick = data.nick, name = user.global_name or user.username, avatar = avatarUrl(id, user, data) }
    elseif res.code == 404 then
        entry = { roles = {} }
    else
        return cached
    end
    entry.at = os.time()
    members[id] = entry
    return entry
end

local function core() return exports[coreResource() or "coldcore"] end

ApiBackend = {}

function ApiBackend.roles(src)
    if useColdcore() then
        local ok, roles = pcall(function() return core():discordRoles(src) end)
        return ok and roles or nil
    end
    local m = member(src)
    return m and m.roles or nil
end

function ApiBackend.user(src)
    if useColdcore() then
        local ok, data = pcall(function() return core():discordData(src) end)
        return ok and type(data) == "table" and { name = data.name, avatar = data.avatar } or nil
    end
    return member(src)
end

function ApiBackend.guild()
    if useColdcore() then
        local ok, g = pcall(function() return core():discordGetGuildInfo() end)
        return ok and g or nil
    end
    if guildCache.data and os.time() - guildCache.at < 300 then return guildCache.data end
    if token() == "" or guildId() == "" then return nil end
    local res = request(("guilds/%s?with_counts=true"):format(guildId()))
    if res.code == 200 then
        guildCache = { data = json.decode(res.body or "{}"), at = os.time() }
    end
    return guildCache.data
end

function ApiBackend.clearUser(src)
    if useColdcore() then return pcall(function() core():discordClearUserCache(src) end) end
    local id = discordIdOf(src)
    if id then members[id] = nil end
end

function ApiBackend.clearAll()
    if useColdcore() then return pcall(function() core():discordClearAllCaches() end) end
    members = {}
    guildCache = { at = 0 }
end

function ApiBackend.staff(src)
    if not useColdcore() then return nil end
    local ok, perms = pcall(function() return core():discordGetUserPermissions(src) end)
    if not ok or type(perms) ~= "table" then return nil end
    return perms.IsOwner and "owner" or perms.IsManagement and "management" or perms.IsStaff and "staff" or nil
end

CreateThread(function()
    Wait(5000)
    if useColdcore() then
        print("^5[cold-api]^7 Using coldcore's Discord bot.")
    elseif token() == "" or guildId() == "" then
        print("^1[cold-api]^7 No Discord bot set. Add `set cold_api_token \"...\"` and `set cold_api_guild \"...\"` to server.cfg, or run coldcore.")
    else
        local res = request("guilds/" .. guildId())
        if res.code == 200 then
            print("^5[cold-api]^7 Connected to Discord.")
        else
            print(("^1[cold-api]^7 Discord bot can't read the server (HTTP %s). Check the token, guild ID and the Server Members intent."):format(res.code))
        end
    end
end)
