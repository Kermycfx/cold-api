Config = {}

-- Discord bot. If coldcore is running, cold-api uses coldcore's bot and these are ignored.
-- Otherwise put these in server.cfg (keeps the token out of this file):
--   set cold_api_token "your bot token"
--   set cold_api_guild "your server (guild) ID"
-- The bot needs the Server Members intent and must be in your Discord server.
Config.GuildId = ''              -- used if cold_api_guild isn't set
Config.UseColdcoreBot = true     -- false = always use the token above, even with coldcore running
Config.CacheSeconds = 60         -- how long a player's roles are cached

-- How often (seconds) everyone's Discord roles are re-checked so role changes apply in game.
Config.RefreshInterval = 300

-- Kick players who connect without Discord open/linked.
Config.RequireDiscord = false
Config.NoDiscordMessage = 'You need Discord open and linked to FiveM to join this server.'

-- Print what groups each player gets.
Config.Debug = false

-- ---------------------------------------------------------------------------
-- Discord role -> ACE groups.
-- Anyone with the role is added to every group listed. `name` lets other scripts check the role
-- by name, e.g. exports['cold-api']:IsRolePresent(source, 'Admin').
-- Put the role's ID in `role` (Discord: Server Settings > Roles > right-click > Copy Role ID).
-- ---------------------------------------------------------------------------
Config.Roles = {
    { name = 'Owner',     role = '', groups = { 'group.owner', 'group.admin', 'group.vmenu_admin' } },
    { name = 'Admin',     role = '', groups = { 'group.admin', 'group.vmenu_admin' } },
    { name = 'Moderator', role = '', groups = { 'group.moderator', 'group.vmenu_moderator' } },
    { name = 'Staff',     role = '', groups = { 'group.staff', 'group.vmenu_staff' } },
    { name = 'LEO',       role = '', groups = { 'group.leo', 'group.vmenu_leo' } },
    { name = 'Fire',      role = '', groups = { 'group.fire' } },
    { name = 'Member',    role = '', groups = { 'group.member', 'group.vmenu_member' } },
}

-- ---------------------------------------------------------------------------
-- Permissions given to each group when the server starts (add_ace <group> <ace> allow).
-- This replaces writing these lines in server.cfg. Anything you already have in server.cfg or
-- vMenu's permissions.cfg keeps working alongside this.
--
-- vMenu: these are vMenu's own permission names. vMenu reads them when a player joins, so a
-- player whose Discord roles change needs to reconnect for vMenu to see it.
-- ---------------------------------------------------------------------------
Config.GroupAces = {
    ['group.owner'] = {
        'command',              -- every server command
        'coldcore.admin',       -- /screenshot
    },
    ['group.admin'] = {
        'coldcore.admin',
        'easyadmin',            -- EasyAdmin, if you use it
        'cold-api.refresh',     -- /coldapi refresh
    },
    ['group.moderator'] = {
        'easyadmin.kick',
        'easyadmin.spectate',
        'easyadmin.teleport',
    },

    -- vMenu groups
    ['group.vmenu_admin'] = {
        'vMenu.Everything',
    },
    ['group.vmenu_moderator'] = {
        'vMenu.OnlinePlayers.Menu',
        'vMenu.OnlinePlayers.Kick',
        'vMenu.OnlinePlayers.Teleport',
        'vMenu.OnlinePlayers.Spectate',
        'vMenu.OnlinePlayers.Summon',
        'vMenu.NoClip',
        'vMenu.PlayerOptions.All',
        'vMenu.VehicleOptions.All',
        'vMenu.VehicleSpawner.All',
    },
    ['group.vmenu_staff'] = {
        'vMenu.OnlinePlayers.Menu',
        'vMenu.OnlinePlayers.Teleport',
        'vMenu.NoClip',
        'vMenu.VehicleOptions.All',
        'vMenu.VehicleSpawner.All',
    },
    ['group.vmenu_leo'] = {
        'vMenu.VehicleSpawner.Menu',
        'vMenu.VehicleSpawner.SpawnByName',
        'vMenu.PlayerAppearance.All',
        'vMenu.WeaponOptions.All',
    },
    ['group.vmenu_member'] = {
        'vMenu.PlayerAppearance.All',
        'vMenu.VehicleOptions.Menu',
        'vMenu.VehicleSpawner.Menu',
        'vMenu.MiscSettings.All',
        'vMenu.VoiceChat.All',
    },
}

-- Groups that inherit everything another group has (add_principal <child> <parent>).
-- e.g. admins also get everything moderators have.
Config.GroupInherits = {
    { child = 'group.owner', parent = 'group.admin' },
    { child = 'group.admin', parent = 'group.moderator' },
    { child = 'group.moderator', parent = 'group.staff' },
}
