-- Two hops with a dry intermediate hub, an existing reserve and a changing market.
local C=package.loaded.ffi.C
local codes={dream="AAA-001",relay="BBB-002",edge="CCC-003"}
C.GetObjectIDCode=function(id) return codes[id] or "ABC-000" end
function GetContainedStationsByOwner() return {"edge","relay","dream"} end
for id,code in pairs(codes) do
    db[id]={name=code,money=1000000,productionmoney=0,isplayerowned=true,
        tradewares={"engineparts"},cargo={engineparts=0}}
end
Helper.getContainerWareType=function() return "trade" end
C.GetContainerWareIsBuyable=function() return true end
C.GetContainerWareIsSellable=function() return true end
function GetWareProductionLimit() return 1000 end
cfg={funds=0,build=0,active=1,price=7,market=1,sBBB002_w_engineparts_keep=35,sCCC003_w_engineparts_keep=0}
local now=100
function GetNPCBlackboard(_,k)
    if k=="$KaelithMarket_v1" then return {stamp=now} end
    return cfg
end
function AddUITriggeredEvent(_,name) assert(name=="Dispatch") end
local function row(label)
    for _,r in ipairs(screen.rows) do if r[1].label==label then return r end end
    error(label)
end
local function selectSource(id)
    row("Upstream supplier")[2].handlers.onDropDownConfirmed(nil,id)
end
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
tick()
assert(not rates.sBBB002_regional)
row("BBB-002   Manage")[1].handlers.onClick()
selectSource("1")
row("Restocking ships")[2].handlers.onDropDownConfirmed(nil,"2")
bar.rows[1][1].handlers.onClick()
row("CCC-003   Manage")[1].handlers.onClick()
selectSource("2")
tick()
assert(rates.sBBB002_from_sAAA001_==1 and rates.sCCC003_from_sBBB002_==1)
assert(rates.sBBB002_haul==2 and rates.sCCC003_haul==1)
assert(rates.sBBB002_w_engineparts_target==85 and rates.sCCC003_w_engineparts_target==50)
db.edge.cargo.engineparts=300
now=160
tick()
db.edge.cargo.engineparts=0
now=220
tick()
local target=rates.sCCC003_w_engineparts_target
assert(target>290 and target<=300 and rates.sBBB002_w_engineparts_target==target+35)
tick()
assert(rates.sCCC003_w_engineparts_target==target)
bar.rows[1][1].handlers.onClick()
row("AAA-001   Manage")[1].handlers.onClick()
selectSource("1")
assert(not cfg.sAAA001_from_sBBB002_ and not cfg.sAAA001_from_sCCC003_)
cfg.sAAA001_from_sCCC003_=1
tick()
assert(not rates.sBBB002_from_sAAA001_ and not rates.sCCC003_from_sBBB002_)
cfg.sAAA001_from_sCCC003_=nil
function GetContainedStationsByOwner() return {"edge","relay"} end
tick()
assert(not rates.sBBB002_from_sAAA001_ and rates.sBBB002_regional==1)
menu.refreshInfoFrame()
row("BBB-002   Manage")[1].handlers.onClick()
selectSource("inherit")
tick()
assert(not rates.sBBB002_regional and rates.sCCC003_from_sBBB002_==1)
assert(cfg.sBBB002_w_engineparts_keep==35 and cfg.sCCC003_w_engineparts_keep==0)
print("PASS regional UI, transit demand, idle reset, size, cycles, missing station, clear, reserves")
