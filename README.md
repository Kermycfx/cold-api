# cold-api

Discord roles to ACE permissions, plus a Discord API other resources can use. Works on its own with any framework, or with **coldcore**.

> Using coldcore? It already has cold-api built in (`modules/api`). You don't need this resource. If you run both, cold-api stops giving groups and coldcore's copy does it. Set `Enabled = false` in coldcore's `modules/api/config.lua` to use cold-api instead.

## Install

```
ensure cold-api
add_ace resource.cold-api command allow
```

**Without coldcore**, give it a Discord bot in `server.cfg`:

```
set cold_api_token "your bot token"
set cold_api_guild "your Discord server ID"
```

The bot must be in your Discord server with the **Server Members** intent turned on (Discord Developer Portal > Bot > Privileged Gateway Intents).

**With coldcore**, it uses coldcore's bot automatically. Start coldcore first.

Then put your role IDs in `config.lua` (`Config.Roles`) and set what each group can do in `Config.GroupAces`.

## Works with

- **vMenu, EasyAdmin, txAdmin, and anything that uses `IsPlayerAceAllowed`.** Groups are added while the player connects. vMenu only reads permissions on join, so role changes need a reconnect.
- **Badger_Discord_API scripts.** cold-api `provide`s that name, so `exports['Badger_Discord_API']:IsRolePresent(...)` works unchanged.
- **Any framework** (ESX, QBCore, ox_core, standalone). It only needs the player's Discord identifier.

## Exports (server)

`GetDiscordId`, `GetDiscordRoles`, `IsRolePresent`, `HasAnyRole`, `GetDiscordName`, `GetDiscordNickname`, `GetDiscordAvatar`, `GetRoleIdFromRoleName`, `GetGuildRoleList`, `GetGuildName`, `GetGuildIcon`, `GetGuildSplash`, `GetGuildDescription`, `GetGuildMemberCount`, `GetGuildOnlineMemberCount`, `GetPlayerGroups`, `HasGroup`, `HasPermission`, `RefreshPlayer`, `GetStaffLevel` (coldcore only), `CheckEqual`, `ResetCaches`, `ClearCache`

Client scripts can ask about their own player: `TriggerServerEvent('cold-api:request', requestId, 'IsRolePresent', 'Admin')`, then listen for `cold-api:response` (`requestId, result`).

## Commands

| Command | Who | What |
|---|---|---|
| `/coldapi refresh [id]` | Console, `cold-api.refresh` ACE | Re-check Discord roles for one player, or everyone |
| `/coldapi groups <id>` | Console, `cold-api.refresh` ACE | Show which groups a player has |

## Credits

- Inspired by and compatible with [Badger_Discord_API](https://github.com/JaredScar/Badger_Discord_API) by Badger. cold-api is written from scratch and contains no code from it.

## Support

Need help? Join our Discord: [discord.gg/coldscripts](https://discord.gg/coldscripts)
