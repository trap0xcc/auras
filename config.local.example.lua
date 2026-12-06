-- Your own settings, applied on every `make install`: over the pack's defaults, over whatever is set
-- in the game, and with RESET_CONFIG=1 too. Copy this file to config.local.lua (which git ignores)
-- and edit it. Nothing here reaches the repository's defaults or an export.
--
-- One entry per aura, by its name, shaped like that aura's `config` table in its aura.lua. A name or
-- a setting that does not exist stops the install with a message, so a typo cannot pass unnoticed.
return {
    ["General - Elixirs and Scrolls 1"] = { general = { tiers = { tier = 1 } } },
}
