-- Golden Saucer. Separate buy and sell overrides, as in the game.
local C=package.loaded.ffi.C
C.GetObjectIDCode=function(id) return id=="dream" and "SAM-385" or "ABC-000" end
station.availableproducts={}
station.pureresources={}
station.tradewares={"rhydoniumcell"}
station.cargo={rhydoniumcell=80}
Helper.getContainerWareType=function() return "trade" end
C.GetContainerWareIsBuyable=function() return true end
C.GetContainerWareIsSellable=function() return true end
function GetWareData(w) return w,10390,14390 end
local buyPrice,sellPrice=13790,14390
function HasContainerWarePriceOverride(_,w,buy) return true end
function GetContainerWarePrice(_,w,buy) return buy and buyPrice or sellPrice end
function SetContainerWarePriceOverride(_,w,buy,value)
    if buy then
        if value==14390 then assert(rules.buyrhydoniumcell==42) end
        buyPrice=value
    else sellPrice=value end
end
local setRule=C.SetContainerTradeRule
C.SetContainerTradeRule=function(u,id,side,w,own)
    if side=="buy" and id~=42 then assert(buyPrice~=14390) end
    setRule(u,id,side,w,own)
end
local book={["$stamp"]=170494,["$sSAM385_w_rhydoniumcell_"]=12389}
function GetNPCBlackboard(_,key)
    if key=="$KaelithMarket_v1" then return book end
    return cfg
end
cfg={active=1,funds=0,build=0,sSAM385_buy=-1,sSAM385_sell=-1,
    sSAM385_w_rhydoniumcell_buy=-1,sSAM385_w_rhydoniumcell_keep=35}
local sent=0
function AddUITriggeredEvent(screen,control)
    assert(screen=="KaelithStations" and control=="Dispatch" and rules.buyrhydoniumcell==42)
    sent=sent+1
end
local function row(label)
    for _,r in ipairs(screen.rows) do if r[1].label==label then return r end end
    error(label)
end
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
row("SAM-385   Manage")[1].handlers.onClick()
row("Pricing")[2].handlers.onDropDownConfirmed(nil,"7")
assert(cfg.market==1 and row("rhydoniumcell")[4].label=="Player only (max)")
tick()
assert(sent==1)
row("Cashless restocking")[2].handlers.onDropDownConfirmed(nil,"0")
tick()
assert(sent==1 and cfg.sSAM385_cashless==0)
row("Cashless restocking")[2].handlers.onDropDownConfirmed(nil,"1")
tick()
assert(sent==2)
assert(buyPrice==14390 and sellPrice==12389 and rules.sellrhydoniumcell==-1)
assert(limits.rhydoniumcell==35 and cfg.sSAM385_w_rhydoniumcell_buy==-1)
row("   Min sale (Cr)")[2].handlers.onEditBoxDeactivated(nil,"13000")
row("   Sell all but")[2].handlers.onEditBoxDeactivated(nil,"0")
tick()
assert(buyPrice==14390 and sellPrice==13000 and limits.rhydoniumcell==0)
cfg.sSAM385_sell=-2
book["$sSAM385_w_rhydoniumcell_"]=0
tick()
assert(buyPrice==14390 and sellPrice==13000 and rules.sellrhydoniumcell==42)
row("rhydoniumcell")[3].handlers.onDropDownConfirmed(nil,"6")
tick()
assert(sent==4)
assert(buyPrice<sellPrice and rules.buyrhydoniumcell==-1 and limits.rhydoniumcell==0)
row("rhydoniumcell")[3].handlers.onDropDownConfirmed(nil,"7")
cfg.sSAM385_price=2
tick()
assert(cfg.market==1 and buyPrice==14390 and rules.buyrhydoniumcell==42)
bar.rows[1][2].handlers.onClick()
bar.rows[1][3].handlers.onClick()
assert(buyPrice==13790 and sellPrice==14390 and rules.buyrhydoniumcell==nil)
assert(cfg.sSAM385_w_rhydoniumcell_keep==0 and cfg.sSAM385_w_rhydoniumcell_floor==13000)
-- The engine refuses the purchase restriction. No unrestricted maximum bid.
C.SetContainerTradeRule=function() end
local failure
function DebugError(msg) failure=msg end
cfg.active=1
tick()
assert(sent==5)
assert(failure and failure:find("Player%-only purchases") and buyPrice==13790)
print("PASS: SAM-385 player-only maximum bids, market asks, floors, reserves, switching and restore")
