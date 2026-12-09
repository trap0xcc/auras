-- Your own settings, applied on every `make install` (and after RESET_CONFIG=1 empties everything):
-- over what is set in the game. Copy this file to config.local.lua (which git ignores) and edit it.
-- Nothing here reaches the repository or an export. `make config` writes what the game has saved in
-- the same shape, to compare with this file.
--
-- Settings by name (every one is in lib/setting-list.lua), in three places: `account` for every
-- character, `characters["First Last"]` for one (with `profile`, the profile it uses), and
-- `profiles` by name. A name or a value of the wrong kind stops the install with a message.
-- `minimap` and `window` say where the Trap button and the settings window sit (copy them from
-- make config), so a RESET_CONFIG=1 does not send them back to their defaults:
--     minimap = { minimapPos = 215 },
--     window = { x = 300, y = 200, w = 720, h = 600 },
return {
    account = {
        pet = { name = "Mini Diablo" },
        trinkets = { preference = { "Transformative Cocoon", "Satchel of Potions" } },
    },
}
