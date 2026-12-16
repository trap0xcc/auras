-- A wand macro you can press as often as you like: "!" keeps Shoot running instead of switching it
-- off on the next press, as the plain spell does. It shoots only at a living enemy. Made by the line
-- in the README (see bar-macro). NOT YET SEEN IN THE CLIENT.
require("bar-macro").offer("Wand-Trap", "#showtooltip Shoot\n/cast [@mouseover,harm,nodead][harm,nodead] !Shoot", "macros.wand")
