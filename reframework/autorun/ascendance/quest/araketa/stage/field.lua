local core = require("ascendance.core")
local identity = require("ascendance.enemy.identity")
local arrays = require("ascendance.enemy.arrays")
local refs = require("ascendance.enemy.refs")
local quest = require("ascendance.quest.araketa.mission.definition")
local routes = require("ascendance.quest.araketa.stage.routes")
local terrain = require("ascendance.quest.araketa.stage.terrain")
local residents = require("ascendance.enemy.residents")
local plains = {}

local bindings = {
    area = { "app.user_data.EnemyStageResident", "get_AreaMove()" },
    data = { "ace.cInstanceGuidArray`1<app.user_data.EmParamAreaMove.cPatternData>", "get_DataArray()" },
    guid = { "app.user_data.EmParamAreaMove.cPatternData", "get_InstanceGuid()" },
    pattern = { "app.user_data.EmParamAreaMove", "getPatternData(System.Int32)" },
    prefab = { "app.user_data.DialogueEffectPrefabData", "get_EfcPrefab()" },
    duplicate = { "via.Prefab", "duplicate()" },
    path = { "via.Prefab", "get_Path()" },
    queued = { "via.Prefab", "get_Standby()" },
    standby = { "via.Prefab", "set_Standby(System.Boolean)" },
    ready = { "via.Prefab", "get_Ready()" },
}

local api = core.api(bindings)
local spider = core.enum("app.EnemyDef.ID", "EM0070_00_0")
local native = "gamedesign/enemy/commondata/stageresident/data/em0070_00_0_stageresident.user"

local function retain(p, obj)
    local ref = refs.hold(assert(obj))
    p.refs[#p.refs+1] = ref
    return ref
end

local function load(p,path,expected)
    local obj = retain(p,assert(sdk.create_userdata(bindings.area[1],path),path))
    local area = assert(obj:call(api.area),"Missing Field area data")

    if not expected then
        return
    end

    local list = area:get_field("_PatternDataList"):call(api.data)
    assert(arrays.length(list)==1,"Unexpected Field routes")
    local row=arrays.entry(list, 0)
    local guid=row:call(api.guid)
    local a,b=guid:read_dword(0) & 0xffffffff,guid:read_dword(4) & 0xffffffff
    local c,d=guid:read_dword(8) & 0xffffffff,guid:read_dword(12) & 0xffffffff
    local tail=string.pack("<I4I4",c,d)

    local key=string.format("%08x-%04x-%04x-%04x-%012x",a,b & 0xffff,b >> 16,
        string.unpack(">I2",tail),(string.unpack(">I6",tail,3)))
    local hash=a ~ b ~ c ~ d
    local signed=hash<0x80000000 and hash or hash-0x100000000

    assert(key==expected and hash~=0 and core.same(row,area:call(api.pattern,signed)),"Wrong Field route")
    return hash
end

local function manager(p)
    return p and not p.closed and core.same(p.manager,sdk.get_managed_singleton("app.EnemyManager"))
end

local function prepare(p)
    for key in pairs(bindings)do
        assert(api[key],"Missing Field method "..key)
    end

    local locale=require("ascendance.quest.araketa.data.eyrie")
    local data=locale.terrain
    p.locale,p.stage=locale,quest.stage
    local herd,extra=locale.routes.EM0167_00_0,locale.routes.EM0070_00_0

    assert(manager(p) and p.stage==data.stage and spider==data.spider and herd.guid==quest.route,
        "Invalid Field mission")
    p.boss=quest.shared.."araketa_stage.user"
    p.spec={id=spider,path=extra.path,guid=extra.guid,resident=extra.resident}
    load(p,p.boss,herd.guid)
    load(p,native)
    p.route=load(p,extra.resident:gsub("%.user%.3$",".user"),extra.guid)

    local user=retain(p,assert(sdk.create_userdata(bindings.prefab[1],data.user),data.user))
    local source=assert(user:call(api.prefab),"Missing Field graph prefab")
    local copy=retain(p,source:call(api.duplicate))
    assert(not core.same(source,copy)
        and copy:call(api.path):lower():gsub("\\","/")==data.prefab,"Invalid Field graph prefab")
    p.prefab=copy
    copy:call(api.standby,true)
end

local function ready(p)
    assert(manager(p) and p.prefab and p.prefab:call(api.queued) and not p.closing,"Field unavailable")
    assert(not p.failure,p.failure)
    return p.prefab:call(api.ready)==true
end

function plains.ready(p)
    local ok,value=pcall(ready,p)
    if not ok then
        return nil,value
    end

    return value
end

function plains.prepare(owner)
    local p={manager=owner,refs={}}
    local ok,why=pcall(prepare,p)
    if not ok then
        local closed,err=plains.cleanup(p)
        if not closed then
            return nil,tostring(why).." ("..tostring(err)..")",p
        end

        return nil,why
    end

    return p
end

local function owns(p,enemy)
    return p and p.live and not p.failure and not p.closing and p.enemy==enemy and manager(p)
        and p.residents==p.terrain.residents and p.residents.active and routes.ready(p.routes) and terrain.ready(p.terrain)~=nil
end

function plains.owns(p,enemy)
    return core.guard("Field ownership",owns,p,enemy)==true
end

local function step(p,full)
    if not p.live or p.closing then
        return false
    end

    local now,last=os.clock(),p.checked
    if p.armed and last and now>=last and now-last<0.25 and terrain.steady(p.terrain) then
        return true
    end

    p.checked=nil

    if (not p.armed or p.terrain.retiring) and not p.terrain.active(full) then
        return false
    end

    assert(p.residents==p.terrain.residents and p.residents.active,"Field residents changed")
    assert(routes.ready(p.routes))

    if p.terrain.retiring then
        if not plains.idle(p) then
            return false
        end

        assert(terrain.deactivate(p.terrain))
        p.armed=false
    end

    if not p.armed then
        local valid,reason=terrain.ready(p.terrain)
        assert(valid~=nil,reason)

        if not valid then
            return false
        end

        assert(terrain.activate(p.terrain))
        p.armed=true
    end

    local bound,reason=terrain.update(p.terrain,full)
    assert(bound~=nil,reason)
    p.checked=bound and now or nil
    return bound
end

function plains.update(p,full)
    if not p or p.closed then
        return nil,"Field unavailable"
    end

    if p.failure then
        return nil,p.failure
    end

    local ok,result=pcall(step,p,full)
    if not ok then
        p.failure=tostring(result)
        core.fail("Araketa Field",p.failure)
        return nil,p.failure
    end

    return result
end

local function activate(p,enemy,opts)
    assert(core.same(p.manager,enemy.manager) and enemy.id==identity.id and enemy.fixed==identity.fixed,"Wrong Field enemy")

    assert(type(opts.active)=="function" and type(opts.selected)=="function" and type(opts.owns)=="function",
        "Missing Field ownership")
    p.enemy=enemy

    p.residents=assert(residents.prepare(enemy,{
        {id=enemy.id,path=p.boss},
        {id=spider,path=native,native=true,route=p.route},
    }))

    assert(residents.gate(p.residents,p.stage,function()return terrain.applies(p.terrain)end,
        function()return plains.update(p)end))

    local t,reason,partial=terrain.prepare(enemy,{
        residents=p.residents,locale=p.locale,prefab=p.prefab,active=opts.active,selected=opts.selected,owns=opts.owns,visiting=opts.visiting,late=opts.late,onUnload=opts.onUnload,
    })

    p.terrain=t or partial
    assert(t,reason)
    p.routes=assert(routes.prepare(p.manager,{p.spec}))

    -- Both create and onLoadPackage copy the stage resident before updateDispersion.
    assert(residents.activate(p.residents))
    assert(routes.activate(p.routes))
    p.live=true
end

function plains.activate(p,enemy,opts)
    local valid,why=plains.ready(p)
    if not valid or p.enemy then
        return nil,why or "Field unavailable"
    end

    local ok,reason=pcall(activate,p,enemy,opts)
    if not ok then
        local closed,err=plains.deactivate(p)
        if not closed then
            return nil,tostring(reason).." ("..tostring(err)..")"
        end

        return nil,reason
    end

    return true
end

local function idle(p)
    if p.routes and p.routes.depth~=0 then
        return false,"Field route registration active"
    end

    if p.residents and not residents.idle(p.residents) then
        return false,"Field residents in use"
    end

    if p.terrain then
        return terrain.idle(p.terrain)
    end

    return true
end

function plains.idle(p)
    local ok,value,why=pcall(idle,p)
    if not ok then
        core.fail("Araketa Field",value)
        return false,value
    end

    return value,why
end

local function deactivate(p)
    p.closing=true

    if p.terrain then
        assert(terrain.cleanup(p.terrain))
        p.terrain=nil
    end

    if p.routes then
        assert(routes.release(p.routes),"Field route still in use")
        p.routes=nil
    end

    if p.residents then
        assert(residents.cleanup(p.residents))
        p.residents=nil
    end

    p.live,p.armed,p.closing,p.enemy,p.failure,p.checked=nil,nil,nil,nil,nil,nil
end

function plains.deactivate(p)
    local available,reason=plains.idle(p)
    if not available then
        return false,reason
    end

    return pcall(deactivate,p)
end

local function close(p)
    if p.prefab then
        p.prefab:call(api.standby,false)
        p.prefab=nil
    end

    for i=#p.refs,1,-1 do
        refs.drop(p.refs[i])
        p.refs[i]=nil
    end

    p.manager,p.closed=nil,true
end

function plains.cleanup(p)
    local ok,reason=plains.deactivate(p)
    if not ok then
        return false,reason
    end

    return pcall(close,p)
end

return plains
