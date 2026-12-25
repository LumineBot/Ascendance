local core = require("ascendance.core")
local response = require("ascendance.enemy.partner_response")

return response.new {
    label = "Araketa",
    state = require("ascendance.quest.araketa.npc.dive"),
    data = require("ascendance.quest.araketa.data.npc"),
    herd = true,
    range = true,
    other = assert(core.enum("app.EnemyDef.ID", "EM0070_00_0")),
    timed = { "run", "jump" },
    move = { run = "run", shell = "shell", guard = "guard" },
    jump = { jump = true },
}
