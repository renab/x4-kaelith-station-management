tick()
assert(station.money==0 and build.money==0)
menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
assert(screen.rows[5][1].label=="RUY-820   Manage")
screen.rows[5][1].handlers.onClick()
bar.rows[1][2].handlers.onClick()
assert(cfg.active==1)
tick()
assert(station.money==10537560 and build.money==1050000 and station.maximum==15806340)
assert(not next(prices) and not next(rules))
local cash=playercash
tick()
assert(cash==playercash)
station.money=station.money+10262683
tick()
assert(station.money==10537560 and playercash==cash+10262683)
playercash=5100000
station.money,build.money=0,0
tick()
assert(station.money==100000 and build.money==0 and playercash==5000000)
menu.accountData.transactions={{amount=1}}
playercash=50000000
tick()
assert(station.money==100000)
menu.accountData.transactions={}
supply,trade=100000,200000
tick()
assert(station.money==10540860)
supply,trade=0,0
cfg.sRUY820_minimum=12000000
tick()
assert(station.money==12000000)
prices.graphene=45
for _,r in ipairs(screen.rows) do
    if r[1].handlers.onDropDownConfirmed then break end
    if r[2].handlers.onDropDownConfirmed and r[1].label=="Station profile" then r[2].handlers.onDropDownConfirmed(nil,"3") end
end
assert(cfg.sRUY820_sell==-3)
tick()
assert(rules.sellgraphene==42 and limits.graphene==10 and prices.graphene>prices.helium)
station.cargo.graphene=80
tick()
assert(rules.sellgraphene==-1)
cfg.sRUY820_w_graphene_sell=123
tick()
assert(rules.sellgraphene==42)
bar.rows[1][2].handlers.onClick()
bar.rows[1][3].handlers.onClick()
assert(cfg.active==0 and prices.graphene==45 and not next(rules) and not next(limits))
cfg={active=1,minimum=0}
station.productionmoney=0
station.money=123456
tick()
assert(station.money==123456)
station.isplayerowned=false
tick()
assert(station.money==123456)
print("Tests passed: UI, opt-in, budget, reserve, construction, offers, recovery and ownership")
station.isplayerowned=true
cfg={active=1,sRUY820_fixed=7000000}
extensions={{enabled=true,id="ws_2837627166"}}
tick()
assert(cfg.active==0 and station.money==123456)
extensions={}
cfg.active=1
tick()
assert(station.money==7000000)
print("Conflict lockout and fixed budget passed")
