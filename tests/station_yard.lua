-- Synthetic wharf with no hourly production, one resource and one product.
station.iswharf=true
station.cargo.helium=5
local now=90
function GetNPCBlackboard(_,k)
    if k=="$KaelithMarket_v1" then return {stamp=now} end
    return cfg
end
local sent=0
function AddUITriggeredEvent(_,event)
    assert(event=="Dispatch")
    sent=sent+1
end
cfg={active=1,funds=0,build=0,sRUY820_price=8,sRUY820_buy=-1,sRUY820_w_graphene_keep=17}
tick()
assert(sent==1 and rates.sRUY820_yard==1 and rates.sRUY820_share==75)
assert(prices.helium==100 and rules.buyhelium==-1 and limits.graphene==17)
assert(rates.sRUY820_w_helium_buffer==15)
cfg.sRUY820_w_helium_yardmin=2
station.cargo.helium=60
now=150
tick()
assert(prices.helium<100 and rates.sRUY820_w_helium_buffer==2)
station.cargo.helium=38
now=210
tick()
local usage=rates.sRUY820_w_helium_buffer
assert(usage>=21 and usage<=22)
tick()
assert(rates.sRUY820_w_helium_buffer==usage)
cfg.sRUY820_buy=-2
tick()
assert(rules.buyhelium==42 and limits.graphene==17)
local before=sent
cfg.sRUY820_cashless=0
tick()
assert(sent==before)
station.iswharf=false
cfg.sRUY820_cashless=1
tick()
assert(sent==before)
station.isshipyard=true
tick()
assert(sent==before+1)
print("PASS yard minimum, stock trend, urgent external pricing, reserves, pause and wharf detection")

-- Existing user choices survive the new default, including a zero share.
for _,share in ipairs({25,0,100}) do
    cfg.sRUY820_yardshare=share
    tick()
    assert(rates.sRUY820_share==share and limits.graphene==17)
end
cfg.sRUY820_yardshare=nil
tick()
assert(rates.sRUY820_share==75)
