local startup = {}
local installed

-- REFramework drains pending hooks after leaving the script lock (0x1c6982, 0x1c67a8).
function startup.install()
    if installed then
        return true
    end

    assert(require("ascendance.quest.common.catalog").install())
    assert(require("ascendance.quest.common.lookup").install())
    assert(require("ascendance.quest.common.labels").install())
    assert(require("ascendance.quest.common.supplies").install())
    assert(require("ascendance.quest.common.results").install())
    assert(require("ascendance.quest.common.rewards").install())
    assert(require("ascendance.quest.common.clear").install())
    assert(require("ascendance.quest.common.rank").install())
    assert(require("ascendance.quest.common.badge").install())
    assert(require("ascendance.quest.common.fixed").install())
    assert(require("ascendance.quest.common.support").install())
    assert(require("ascendance.quest.common.support.slinger").install())
    assert(require("ascendance.enemy.catalog").install())
    assert(require("ascendance.enemy.party").install())
    assert(require("ascendance.enemy.camera").install())
    assert(require("ascendance.enemy.statuses").install())
    assert(require("ascendance.enemy.owners").install())
    assert(require("ascendance.enemy.finish").install())
    assert(require("ascendance.enemy.records").install())
    assert(require("ascendance.enemy.response").install())
    assert(require("ascendance.enemy.combat_range").prepare())
    assert(require("ascendance.enemy.residents").prime())
    assert(require("ascendance.enemy.shell_pool").install())
    assert(require("ascendance.enemy.danger").install())
    assert(require("ascendance.enemy.size").install())
    assert(require("ascendance.enemy.presentation").install())
    installed = true
    return true
end

return startup
