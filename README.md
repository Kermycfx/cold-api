# core-api

Discord roles → ACE permissions, plus a Discord API for other resources. Only works with **coldcore** (it uses coldcore's Discord bot, so there's no second token).

## Install
```
ensure coldcore
ensure core-api
add_ace resource.core-api command allow
```
Put your role IDs in `config.lua` (`Config.Roles`) and set the permissions each group gets in `Config.GroupAces`.

## Works with
- **vMenu, EasyAdmin, txAdmin, anything using `IsPlayerAceAllowed`** — groups are added while the player connects. vMenu only reads permissions on join, so role changes need a reconnect.
- **Badger_Discord_API scripts** — core-api `provide`s it, so `exports['Badger_Discord_API']:IsRolePresent(...)` works unchanged.

## Exports
`GetDiscordRoles`, `IsRolePresent`, `HasAnyRole`, `GetDiscordName`, `GetDiscordAvatar`, `GetDiscordId`, `GetRoleIdFromRoleName`, `GetGuildRoleList`, `GetGuildName`, `GetGuildIcon`, `GetGuildMemberCount`, `GetPlayerGroups`, `HasGroup`, `HasPermission`, `RefreshPlayer`, `GetStaffLevel`, `CheckEqual`, `ResetCaches`, `ClearCache`

## Commands
`/coreapi refresh [id]` and `/coreapi groups <id>` (console or `core-api.refresh`).
