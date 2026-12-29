-- Fake engine boundaries, real extension code and real Lua 5.1 runtime.
function same(x) return x end
function noop() end
function DebugError(err) error(err) end
ConvertStringTo64Bit,ConvertIDTo64Bit=same,same
playercash=30000000
station={name="Emerald Dream",money=0,productionmoney=9579600,buildstorage="build",isplayerowned=true,
    availableproducts={"graphene"},pureresources={"helium"},intermediatewares={},tradewares={},cargo={graphene=5,helium=80}}
build={name="Site",money=0,wantedmoney=1000000,isplayerowned=true}
db={dream=station,build=build}
cfg={}
function GetNPCBlackboard() return cfg end
function SetNPCBlackboard(_,key,data)
    if key=="$KaelithConsumption_v1" then rates=data else cfg=data end
end
function GetPlayerMoney() return playercash end
function GetComponentData(id,...)
    local t={}
    for i=1,select("#",...) do t[i]=db[id][select(i,...)] end
    return unpack(t,1,select("#",...))
end
function GetContainedStationsByOwner() return {"dream"} end
function GetContainedBuildStoragesByOwner() return {"build"} end
function GetWareData(w) return w,10,110 end
function GetWareProductionLimit() return 100 end
function TransferPlayerMoneyTo(n,id) playercash=playercash-n; db[id].money=db[id].money+n end
function TransferMoneyToPlayer(n,id) TransferPlayerMoneyTo(-n,id) end
function SetMinBudget(id,n) db[id].minimum=n end
function SetMaxBudget(id,n) db[id].maximum=n end
function RegisterEvent(_,fn) tick=fn end
prices,rules,limits={},{},{}
function HasContainerWarePriceOverride(_,w) return prices[w]~=nil end
function GetContainerWarePrice(_,w) return prices[w] or 50 end
function SetContainerWarePriceOverride(_,w,_,v) prices[w]=v end
function ClearContainerWarePriceOverride(_,w) prices[w]=nil end
local C={
    GetPlayerID=function() return 100 end,GetObjectIDCode=function(id) return id=="dream" and "RUY-820" or "ABC-000" end,
    GetSupplyBudget=function() return supply or 0 end,GetTradeWareBudget=function() return trade or 0 end,
    GetContainerWareConsumption=function() return 0 end,
    GetContainerWareIsBuyable=function() return false end,GetContainerWareIsSellable=function() return false end,
    HasContainerOwnTradeRule=function(_,s,w) return rules[s..w]~=nil end,
    GetContainerTradeRuleID=function(_,s,w) return rules[s..w] or 0 end,
    SetContainerTradeRule=function(_,id,s,w,own) rules[s..w]=own and id or nil end,
    HasContainerSellLimitOverride=function(_,w) return limits[w]~=nil end,
    GetContainerSellLimit=function(_,w) return limits[w] or 0 end,
    SetContainerSellLimitOverride=function(_,w,v) limits[w]=v end,
    ClearContainerSellLimitOverride=function(_,w) limits[w]=nil end,
    CreateTradeRule=function(info) assert(info.factions[0]=="player");return 42 end
}
package.loaded.ffi={C=C,cdef=noop,string=same,new=function()return {} end}
local function cell()
    local x={handlers={},setColSpan=same,createButton=same,createEditBox=same,createText=function(self,name) self.label=name;return self end,
        createDropDown=same,setTextProperties=same,setText=function(self,label) self.label=label;return self end}
    return x
end
frame={addTable=function()
    local t={properties={y=0},rows={},getFullHeight=function(self) return #self.rows*18 end,
        addConnection=noop,setColWidthPercent=noop,setSelectedRow=noop,setTopRow=noop}
    function t:addRow()
        local row={cell(),cell(),cell(),cell(),cell()}
        table.insert(self.rows,row)
        return row
    end
    return t
end}
Color={}
menu={accountData={transactions={}},createAccounts=function()return frame:addTable(),frame:addTable() end}
function menu.refreshInfoFrame() screen,bar=menu.createAccounts(frame,{x=0,y=0,width=1200,height=900},0) end
Helper={getMenu=function()return menu end,ffiVLA=noop,ffiNewString=same,ffiNewHelper=function()return {} end,
    getContainerWareType=function(_,w) return w=="graphene" and "product" or "resource" end,frameBorder=2}

function GetExtensionList() return extensions or {} end
