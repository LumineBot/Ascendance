local executor = require("ascendance.enemy.moves")
local data = require("ascendance.quest.teostra.data.moves")
local moves = {}

function moves.spec(id, overrides)
    assert(#data.rows == 174)
    assert(data.rows[162].unavailable == "TRAP_BIND")
    data.rows[174].singleLoop = true
    return executor.spec(id, overrides, data)
end

return moves
