-- Existing Market Competitive factory, starved input, plus a mixed ware.
local C=package.loaded.ffi.C
C.GetObjectIDCode=function(id) return id=="dream" and "MRC-248" or "ABC-000" end
station.availableproducts={"hullparts"}
station.pureresources={"graphene","refinedmetals"}
station.intermediatewares={"energycells"}
station.cargo={refinedmetals=3869,energycells=12849}
Helper.getContainerWareType=function(_,w)
    return w=="hullparts" and "product" or w=="energycells" and "intermediate" or "resource"
end
local hourly={graphene=960,refinedmetals=6720,energycells=1280}
C.GetContainerWareConsumption=function(id,w,ignore)
    assert(id=="dream" and ignore and hourly[w])
    return hourly[w]
end
cfg={active=1,funds=0,build=0,sMRC248_price=6,sMRC248_buy=-2,sMRC248_sell=-1,sMRC248_w_hullparts_keep=35}
local sent=0
function AddUITriggeredEvent(_,event)
    assert(event=="Dispatch")
    sent=sent+1
end
tick()
assert(sent==1 and rates.sMRC248_w_graphene_==960 and rates.sMRC248_w_refinedmetals_==6720)
assert(rates.sMRC248_w_energycells_==1280 and not rates.sMRC248_w_hullparts_)
assert(limits.hullparts==35 and rules.buygraphene==42 and prices.graphene<110)
cfg.sMRC248_w_graphene_buy=-1
cfg.sMRC248_w_energycells_price=1
tick()
assert(sent==2 and not rates.sMRC248_w_graphene_ and not rates.sMRC248_w_energycells_)
cfg.sMRC248_buy=-1
tick()
assert(sent==2)
cfg.sMRC248_w_graphene_price=7
tick()
assert(sent==3 and rates.sMRC248_w_graphene_==960 and prices.graphene==110 and rules.buygraphene==42)
cfg.sMRC248_cashless=0
tick()
assert(sent==3)
print("PASS factory rates, starved inputs, intermediates, policy and ware overrides")
