-- Kaelith Station Management. Account amounts are whole credits. Only the
-- two native budget queries below return hundredths of a credit.
local ffi = require("ffi")
local C = ffi.C
ffi.cdef[[
    UniverseID GetPlayerID(void);
    const char* GetObjectIDCode(UniverseID objectid);
    int64_t GetSupplyBudget(UniverseID containerid);
    int64_t GetTradeWareBudget(UniverseID containerid);
    uint32_t GetNumAllTradeRules(void);
    uint32_t GetAllTradeRules(TradeRuleID* result, uint32_t resultlen);
    TradeRuleCounts GetTradeRuleInfoCounts(TradeRuleID id);
    bool GetTradeRuleInfo(TradeRuleInfo* info, TradeRuleID id);
    TradeRuleID CreateTradeRule(TradeRuleInfo info);
    bool HasContainerOwnTradeRule(UniverseID containerid, const char* ruletype, const char* wareid);
    TradeRuleID GetContainerTradeRuleID(UniverseID containerid, const char* ruletype, const char* wareid);
    void SetContainerTradeRule(UniverseID containerid, TradeRuleID id, const char* ruletype, const char* wareid, bool value);
    double GetContainerWareConsumption(UniverseID containerid, const char* wareid, bool ignorestate);
    bool GetContainerWareIsBuyable(UniverseID containerid, const char* wareid);
    bool GetContainerWareIsSellable(UniverseID containerid, const char* wareid);
    bool HasContainerSellLimitOverride(UniverseID containerid, const char* wareid);
    int32_t GetContainerSellLimit(UniverseID containerid, const char* wareid);
    void SetContainerSellLimitOverride(UniverseID containerid, const char* wareid, int32_t amount);
    void ClearContainerSellLimitOverride(UniverseID containerid, const char* wareid);
]]
local menu = Helper.getMenu("PlayerInfoMenu")
if not menu or not menu.createAccounts or menu.kaelithStations then
    DebugError("Kaelith Stations: missing or duplicate Accounts hook")
    return
end
local key = "$KaelithStations_v1"
local floor, ceil, min, max = math.floor, math.ceil, math.min, math.max
local function player() return ConvertStringTo64Bit(tostring(C.GetPlayerID())) end
local function read(board)
    local raw = GetNPCBlackboard(player(), board or key) or {}
    local cfg = {}
    for name, value in pairs(raw) do
        cfg[tostring(name):gsub("^%$", "")] = tonumber(value)
    end
    return cfg
end
local distribution,yardMode=7,8
local function usesMarket(mode) return mode==6 or mode==distribution or mode==yardMode end
local function save(cfg)
    cfg.market=nil
    for name,value in pairs(cfg) do
        if usesMarket(value) and (name=="price" or name:match("_price$")) then
            cfg.market=1
            break
        end
    end
    SetNPCBlackboard(player(), key, cfg)
end
local defaults = { funds=1, buffer=10, minimum=1000000, fixed=0, build=1, margin=5,
    profile=1, price=1, buy=0, sell=0, surplus=60, reserve=5000000, collect=1, cashless=1, haul=1, coverage=60, yardcover=60, yardfloor=15, urgent=10, yardshare=75 }
local function setting(cfg, prefix, field)
    return cfg[prefix..field] or cfg[field] or defaults[field]
end
local function money(n)
    local s = tostring(floor(n or 0))
    return s:reverse():gsub("(%d%d%d)", "%1,"):reverse():gsub("^,", "") .. " Cr"
end
local function code(id) return ffi.string(C.GetObjectIDCode(ConvertIDTo64Bit(id))) end
local function prefix(id) return "s"..code(id):gsub("[^%w]","").."_" end
local function fault(err) DebugError("Kaelith Stations: "..tostring(err)) end
local function busy()
    return menu.accountData and menu.accountData.transactions and next(menu.accountData.transactions) ~= nil
end
local function conflicts()
    local block,notes=false,{}
    for _,ext in ipairs(GetExtensionList()) do
        if ext.enabled then
            if ext.id=="ws_2837627166" or ext.id=="mschf_fh_transfers" then
                block=true
                notes[#notes+1]="Disable Finance Hub before enabling automation."
            elseif ext.id=="WarehouseFleets" then
                notes[#notes+1]="Check Warehouse Fleets withdrawals."
            elseif ext.id=="kuerteeUITradeAnalytics" then
                notes[#notes+1]="Avoid applying Trade Analytics profiles."
            end
        end
    end
    return block,notes
end

-- Preserve the native estimate even if every input has an assigned miner.
local function inspect(id, cfg, site)
    local name, cash, prod, build, owned = GetComponentData(id, "name","money","productionmoney","buildstorage","isplayerowned")
    if not owned then return end
    local u = ConvertIDTo64Bit(id)
    local p = prefix(id)
    local function get(field) return setting(cfg,p,field) end
    local a = {id=id, u=u, name=name, code=code(id), p=p, get=get, cash=cash, site=site}
    if site then
        build, a.cash = id, nil
    elseif cash and prod then
        local native = prod + (tonumber(C.GetSupplyBudget(u)) + tonumber(C.GetTradeWareBudget(u))) / 100
        a.estimate = ceil(max(0,native))
        a.target = max(get("minimum"),ceil(a.estimate * (100+get("buffer")) / 100))
        if get("fixed")>0 then a.target=get("fixed") end
    end
    if build then
        local have, need, mine = GetComponentData(build,"money","wantedmoney","isplayerowned")
        if mine and have and need then
            a.build, a.have, a.need = build, have, ceil(max(0,need)*(100+get("margin"))/100)
        end
    end
    return a
end
local function stations(cfg)
    local result, seen = {}, {}
    local function include(id,site)
        local ok, a = pcall(inspect,id,cfg,site)
        if not ok then fault(a)
        elseif a then
            result[#result+1] = a
            if a.build then seen[tostring(ConvertIDTo64Bit(a.build))] = true end
        end
    end
    for _,id in ipairs(GetContainedStationsByOwner("player",nil,true)) do include(id,false) end
    for _,id in ipairs(GetContainedBuildStoragesByOwner("player")) do
        if not seen[tostring(ConvertIDTo64Bit(id))] and not GetComponentData(id,"basestation") then include(id,true) end
    end
    table.sort(result,function(a,b) return a.name..a.code < b.name..b.code end)
    return result
end

-- Never spend expected collections. Re-read actual player cash and keep a
-- second ceiling in case a transfer is queued until the next engine frame.
local function finance(list,cfg)
    local reserve = setting(cfg,"","reserve")
    local available = max(0,floor(GetPlayerMoney()-reserve))
    local funded, swept = 0,0
    local function move(id,delta,target)
        if delta == 0 or not GetComponentData(id,"isplayerowned") then return end
        if delta > 0 then
            delta = min(delta,available,floor(GetPlayerMoney()-reserve))
            if delta <= 0 then return end
            available = available-delta
            SetMaxBudget(id,ceil(target*1.5))
            SetMinBudget(id,target)
            TransferPlayerMoneyTo(delta,id)
            funded = funded+delta
        else
            TransferMoneyToPlayer(-delta,id)
            swept = swept-delta
        end
    end
    -- Fund production before construction. Sweep only valid, positive targets.
    for _,a in ipairs(list) do
        if a.target and a.get("funds")==1 and a.target > a.cash then
            move(a.id,floor(a.target-a.cash),a.target)
        end
    end
    for _,a in ipairs(list) do
        if a.build and a.get("build")==1 and a.need > a.have then
            move(a.build,floor(a.need-a.have),a.need)
        end
    end
    for _,a in ipairs(list) do
        if a.target and a.target>0 and a.get("funds")==1 and a.get("collect")==1 and a.cash > a.target then
            move(a.id,ceil(a.target-a.cash),a.target)
        end
        if a.build and a.get("build")==1 and a.get("collect")==1 and a.need>0 and a.have>a.need then
            move(a.build,ceil(a.need-a.have),a.need)
        end
    end
    return funded,swept
end

-- Rule selectors: 0 = leave native settings, -1 = unrestricted,
-- -2 = player only, -3 = internal until surplus, positive = native rule ID.
local function rules()
    local ids, result = {}, { names={}, ids={} }
    Helper.ffiVLA(ids,"TradeRuleID",C.GetNumAllTradeRules,C.GetAllTradeRules)
    for _,raw in ipairs(ids) do
        local id = tonumber(raw)
        local info = ffi.new("TradeRuleInfo")
        info.numfactions = C.GetTradeRuleInfoCounts(id).numfactions
        info.factions = Helper.ffiNewHelper("const char*[?]",info.numfactions)
        if C.GetTradeRuleInfo(info,id) then
            result.names[id] = ffi.string(info.name)
            result.ids[#result.ids+1] = id
            if info.iswhitelist and info.numfactions==1 and ffi.string(info.factions[0])=="player" then result.own=id end
        end
    end
    table.sort(result.ids)
    return result
end
local function internal(r)
    if not r.own then
        local info = ffi.new("TradeRuleInfo")
        info.name = Helper.ffiNewString("Kaelith - Internal only")
        info.iswhitelist,info.numfactions = true,1
        info.factions = Helper.ffiNewHelper("const char*[?]",1)
        info.factions[0] = Helper.ffiNewString("player")
        local id = tonumber(C.CreateTradeRule(info))
        if not id or id<=0 then error("Could not create player-only rule") end
        r.own = id
        r.names[id] = "Kaelith - Internal only"
    end
    return r.own
end
local function isyard(a)
    local large,small=GetComponentData(a.id,"isshipyard","iswharf")
    return large or small
end
local function wares(a)
    local products,inputs,mixed,trade,cargo = GetComponentData(a.id,"availableproducts","pureresources","intermediatewares","tradewares","cargo")
    local found,items = {},{}
    for _,group in ipairs({products or {},inputs or {},mixed or {},trade or {}}) do
        for _,w in ipairs(group) do
            if not found[w] then
                found[w]=true
                local name,lo,hi = GetWareData(w,"name","minprice","maxprice")
                local cap = GetWareProductionLimit(a.id,w) or 0
                local kind = Helper.getContainerWareType(a.id,w)
                local stock = (cargo or {})[w] or 0
                items[#items+1] = {w=w,name=name or w,lo=lo,hi=hi,cap=cap,stock=stock,
                    fill=cap>0 and min(1,stock/cap) or nil,
                    input=kind=="resource" or kind=="intermediate",
                    buy=kind=="resource" or kind=="intermediate" or C.GetContainerWareIsBuyable(a.u,w),
                    sell=kind=="product" or kind=="intermediate" or C.GetContainerWareIsSellable(a.u,w)}
            end
        end
    end
    table.sort(items,function(x,y)
        if x.name==y.name then return x.w<y.w end
        return x.name<y.name
    end)
    return items
end
local function quote(item,mode,buy)
    if not item.fill or not item.lo or not item.hi or item.hi<=item.lo then return end
    -- Keep a bid/ask spread even where both sides trade the same ware.
    local center = 0.90 - 0.80*item.fill
    if mode==3 then center=min(0.94,center+0.14)
    elseif mode==4 then center=max(0.06,center-0.14)
    elseif mode==5 then center=0.5 end
    local v=item.lo+(item.hi-item.lo)*(center+(buy and -0.05 or 0.05))
    return buy and floor(v) or ceil(v)
end
local function warekey(a,item) return a.p.."w_"..item.w.."_" end
-- Market data is supplied by MD on the same review tick. A zero bid means
-- the search completed without a buyer. Missing data is not a zero bid.
local marketKey = "$KaelithMarket_v1"
local function marketQuote(item,cfg,k,book)
    local stockPrice=quote(item,2,false)
    if not stockPrice then return end
    local low=min(item.hi,max(item.lo,cfg[k.."floor"] or item.lo))
    local bid,now=book[k],book.stamp
    local since,last=k.."since",k.."laststock"
    if not now or not bid or bid>0 then
        cfg[since],cfg[last]=nil,nil
        return max(low,min(item.hi,bid and bid>0 and floor(bid) or stockPrice))
    end
    -- Step down by 5% of the ware price span per five game minutes.
    -- Repeated Run now clicks do not accelerate the discount.
    if not cfg[last] or item.stock<cfg[last] or not cfg[since] or now<cfg[since] then
        cfg[since]=now
    end
    cfg[last]=item.stock
    local steps=floor((now-cfg[since])/300)
    return max(low,stockPrice-steps*max(1,ceil((item.hi-item.lo)*0.05)))
end
local function trade(a,item,cfg,r,restore,book)
    local k,w,u = warekey(a,item),item.w,a.u
    local function get(field) return cfg[k..field] or a.get(field) end
    local mode = restore and 1 or get("price")
    local ask
    if usesMarket(mode) and item.sell then
        ask=marketQuote(item,cfg,k,book)
    else
        cfg[k.."since"],cfg[k.."laststock"]=nil,nil
    end
    for _,side in ipairs({"buy","sell"}) do
        local buy = side=="buy"
        local pk,rk=k.."oldprice"..side,k.."oldrule"..side
        local function applyRule(policy)
            if policy~=0 and item[side] then
                local own = C.HasContainerOwnTradeRule(u,side,w)
                local current = tonumber(C.GetContainerTradeRuleID(u,side,w))
                if cfg[rk]==nil then cfg[rk]=own and (current>0 and current or -1) or 0 end
                if policy==-3 then policy=(item.fill and item.fill*100>=a.get("surplus")) and -1 or -2 end
                if policy==-2 or (policy>0 and not r.names[policy]) then policy=internal(r) end
                if not own or (current>0 and current or -1)~=policy then C.SetContainerTradeRule(u,policy,side,w,true) end
            elseif cfg[rk]~=nil then
                local old=cfg[rk]
                if old>0 and not r.names[old] then old=internal(r) end
                C.SetContainerTradeRule(u,old==0 and -1 or old,side,w,old~=0)
                cfg[rk]=nil
            end
        end
        local supply=buy and mode==distribution and item.buy
        local price = mode~=1 and item[side] and quote(item,mode,buy)
        if supply then
            -- Never publish a maximum bid before verifying the player-only rule.
            -- Keep the user's saved policy intact for later mode changes.
            applyRule(-2)
            if not C.HasContainerOwnTradeRule(u,side,w) or tonumber(C.GetContainerTradeRuleID(u,side,w))~=r.own then
                error("Player-only purchases could not be verified for "..w)
            end
            price=item.hi
        elseif buy and mode==yardMode and item.buy and item.fill and price and isyard(a) then
            -- Normal paid bids remain subject to the selected purchase rule.
            -- Keep a spread on dual-purpose wares even in an emergency.
            if item.fill*100<a.get("urgent") then
                price=max(price,floor(item.lo+0.90*(item.hi-item.lo)))
            end
            if ask then price=max(item.lo,min(price,ask-1)) end
        elseif ask and price then
            price=buy and max(item.lo,min(price,ask-1)) or ask
        end
        if price then
            local manual = HasContainerWarePriceOverride(a.id,w,buy)
            local current = GetContainerWarePrice(a.id,w,buy)
            if cfg[pk]==nil then cfg[pk]=manual and current or -1 end
            if not manual or current~=price then SetContainerWarePriceOverride(a.id,w,buy,price) end
        elseif cfg[pk]~=nil then
            if cfg[pk]<0 then ClearContainerWarePriceOverride(a.id,w,buy)
            else SetContainerWarePriceOverride(a.id,w,buy,cfg[pk]) end
            cfg[pk]=nil
        end
        -- Restore or lower the bid before relaxing a distribution restriction.
        if not supply then applyRule(restore and 0 or get(side)) end
    end
    -- Unlike the global credit reserve, this is an absolute quantity for
    -- one station and ware. Nil uses the legacy policy. Zero offers all stock.
    local sk=k.."oldlimit"
    local keep=cfg[k.."keep"]
    local sell = get("sell")
    if not restore and item.sell and item.fill and (keep~=nil or mode~=1 or sell==-3) then
        local current=C.GetContainerSellLimit(u,w)
        local manual=C.HasContainerSellLimitOverride(u,w)
        if cfg[sk]==nil then cfg[sk]=manual and current or -1 end
        -- Preserve the original native setting for Clear and Restore. Keep
        -- the requested amount in the profile even if allocation shrinks.
        local limit=keep~=nil and min(keep,item.cap) or max(cfg[sk],ceil(item.cap*0.10))
        if not manual or current~=limit then C.SetContainerSellLimitOverride(u,w,limit) end
    elseif cfg[sk]~=nil then
        if cfg[sk]<0 then C.ClearContainerSellLimitOverride(u,w)
        else C.SetContainerSellLimitOverride(u,w,cfg[sk]) end
        cfg[sk]=nil
    end
end

local status="Preview targets before enabling automation."
-- Blackboard values are numeric. Keep identity in the key, never in a
-- dropdown index, display name or a floating point component id.
local function network(list,cfg)
    local nodes={}
    for _,a in ipairs(list) do
        if not a.site then nodes[a.p]={a=a,items={}} end
    end
    for k,v in pairs(cfg) do
        local p,src=k:match("^(s%w+_)from_(s%w+_)$")
        if v==1 and nodes[p] then nodes[p].src=src end
    end
    return nodes
end
local function depth(nodes,p,blocked)
    local seen,n={},0
    while p do
        if p==blocked or seen[p] or not nodes[p] then return nil end
        seen[p],n=true,n+1
        p=nodes[p].src
    end
    return n
end
local function withdrawals(cfg,k,item,now)
    local last,stamp=cfg[k.."sample"],cfg[k.."sampletime"]
    local hourly=cfg[k.."flow"] or 0
    -- Exponentially weighted net withdrawals. Repeated Run now at
    -- the same game time cannot manufacture a demand spike.
    if now and (not stamp or now<stamp or now-stamp>=30) then
        if stamp and last and now>stamp then
            local dt=now-stamp
            local weight=math.exp(-dt/3600)
            hourly=hourly*weight+max(0,last-item.stock)*3600/dt*(1-weight)
        else hourly=0 end
        cfg[k.."sample"],cfg[k.."sampletime"],cfg[k.."flow"]=item.stock,now,hourly
    end
    return hourly
end
local function regional(nodes,cfg,rates,now)
    local chain={}
    for p,node in pairs(nodes) do
        if node.src and next(node.items) then
            node.depth=depth(nodes,p)
            if node.depth then
                rates[p.."from_"..node.src]=1
                chain[#chain+1]=node
            end
            -- A lost supplier must never turn into unrestricted sourcing.
            rates[p.."regional"]=1
            rates[p.."haul"]=node.a.get("haul")
            for w in pairs(node.items) do rates[p.."w_"..w.."_relay"]=1 end
        end
    end
    table.sort(chain,function(a,b) return a.depth>b.depth end)
    for _,node in ipairs(chain) do
        local a,parent=node.a,nodes[node.src]
        for w,item in pairs(node.items) do
            local k=warekey(a,item)
            local keep=cfg[k.."keep"] or max(cfg[k.."oldlimit"] or 0,ceil(item.cap*0.10))
            local hourly=withdrawals(cfg,k,item,now)
            -- Seed unsold lines. Propagate unmet child demand even through
            -- empty intermediaries, without adding observed transfers twice.
            local seed=ceil(item.cap*0.05)
            local demand=max(seed,ceil(hourly*a.get("coverage")/60),item.downstream or 0)
            local target=min(item.cap,keep+demand)
            rates[k.."target"]=target
            rates[k.."trigger"]=min(target,keep+max(ceil(demand/2),item.downstream or 0))
            rates[k.."base"]=min(keep,target)
            local upstream=parent.items[w]
            if upstream then
                upstream.downstream=(upstream.downstream or 0)+max(0,target-item.stock)
            end
        end
    end
end

local function review(restore)
    local cfg=read()
    if not restore and cfg.active~=1 then return end
    if not restore and conflicts() then
        cfg.active=0
        save(cfg)
        status="Paused because Finance Hub is enabled."
        return
    end
    if busy() then status="Pending transfers. Confirm or cancel in Accounts first." return end
    local list=stations(cfg)
    local dispatch,rates=false,{}
    local nodes=network(list,cfg)
    local funded,swept,errors=0,0,0
    if not restore then funded,swept=finance(list,cfg) end
    local r=rules()
    local book=cfg.market==1 and not restore and read(marketKey) or {}
    for _,a in ipairs(list) do
        if not a.site and a.cash then
            local ok,err=pcall(function()
                for _,item in ipairs(wares(a)) do
                    trade(a,item,cfg,r,restore,book)
                    local k=warekey(a,item)
                    local mode=cfg[k.."price"] or a.get("price")
                    if not restore and item.buy and a.get("cashless")==1 and usesMarket(mode) then
                        if mode==yardMode and isyard(a) then
                            local flow=withdrawals(cfg,k,item,book.stamp)
                            local floorUnits=cfg[k.."yardmin"] or ceil(item.cap*a.get("yardfloor")/100)
                            rates[a.p.."yard"]=1
                            rates[a.p.."share"]=a.get("yardshare")
                            rates[k.."buffer"]=min(item.cap,max(floorUnits,ceil(flow*a.get("yardcover")/60)))
                            dispatch=true
                        elseif mode==distribution then
                            dispatch=true
                            if not item.input and item.sell and nodes[a.p].src then
                                nodes[a.p].items[item.w]=item
                            end
                        end
                        -- Include starved modules. MD independently verifies the live bid restriction.
                        if item.input and mode~=yardMode and (mode==distribution or (cfg[k.."buy"] or a.get("buy"))==-2) then
                            local rate=tonumber(C.GetContainerWareConsumption(a.u,item.w,true))
                            if rate and rate>0 then rates[k]=rate; dispatch=true end
                        end
                    end
                end
            end)
            if not ok then errors=errors+1; fault(a.code.." "..tostring(err)) end
        end
    end
    if restore then cfg.active=0 end
    save(cfg)
    status=restore and "Paused. Restored tracked ware settings." or ("Funded "..money(funded).."     Collected "..money(swept))
    -- Dispatch follows verified player-only rules and successful reserve updates.
    if dispatch and not restore and cfg.active==1 and cfg.market==1 and errors==0 then
        regional(nodes,cfg,rates,book.stamp)
        SetNPCBlackboard(player(),"$KaelithConsumption_v1",rates)
        AddUITriggeredEvent("KaelithStations","Dispatch",1)
    end
    if errors>0 then status=status.."   Check debug log ("..errors..")" end
end
local function run(restore)
    local ok,err=pcall(review,restore)
    if not ok then status="Review failed. See debug log."; fault(err) end
end
RegisterEvent("KaelithStations.Review",function() run(false) end)

local profiles = {
    {"Custom",1,0,0,60}, {"Factory",2,0,-2,60},
    {"Commercial factory",2,0,-3,60}, {"Mining depot",4,-2,-3,75},
    {"Distribution centre",2,-2,-2,60}, {"Trading station",5,-1,-1,60},
    {"Shipyard",3,0,-3,90}, {"Military installation",3,-2,-2,90}
}
local function option(id,text)
    return {id=tostring(id),text=text,icon="",displayremoveoption=false}
end
local function names(list)
    local out={}
    for i,label in ipairs(list) do out[i]=option(i,type(label)=="table" and label[1] or label) end
    return out
end
local prices=names({"Unmanaged","Stock based","Prioritize supply","Clear stock","Midpoint spread","Market Competitive","Internal Distribution","Shipyard Priority"})
local normalPrices={unpack(prices,1,#prices-1)}
local switches={option(1,"On"),option(0,"Off")}
local function policies(r,sell)
    local t={option(0,"Unmanaged"),option(-2,"Player only"),option(-1,"Unrestricted")}
    if sell then t[#t+1]=option(-3,"Surplus exports") end
    for _,id in ipairs(r.ids) do t[#t+1]=option(id,r.names[id]) end
    return t
end
local function button(cell,title,fn,active)
    cell:createButton({active=active~=false}):setText(title,{halign="center"})
    cell.handlers.onClick=fn
end
local function dropdown(cell,options,value,fn,inherit)
    local choices={}
    if inherit then
        choices[1]=option("inherit",value==nil and inherit or ("Clear override - "..inherit))
    else
        choices[1]=option("reset","Reset to default")
    end
    for _,v in ipairs(options) do choices[#choices+1]=v end
    local start=value==nil and "inherit" or tostring(value)
    local valid=false
    for _,v in ipairs(choices) do if v.id==start then valid=true end end
    if not valid then choices[#choices+1]=option(start,"Rule missing - internal") end
    cell:createDropDown(choices,{startOption=start,height=Helper.standardButtonHeight}):setTextProperties({fontsize=Helper.standardFontSize})
    cell.handlers.onDropDownConfirmed=function(_,id)
        if (inherit and id=="inherit") or (not inherit and id=="reset") then
            fn(nil)
            return
        end
        for _,v in ipairs(options) do
            if id==v.id and tonumber(id) then fn(tonumber(id)); return end
        end
    end
end
local page,selected
-- Limit simultaneous edit boxes, including the second field for market pricing.
-- The review loop still processes the complete list, even with the menu closed.
local warePage, pageSize = 1, 4
local function go(where,station)
    warePage=1
    page,selected=where,station
    menu.refreshInfoFrame(1,1)
end
local function header(t,title,fixed)
    local row=t:addRow(false,{fixed=fixed or false,bgColor=Color["row_background_blue"]})
    row[1]:setColSpan(5):createText(title,Helper.subHeaderTextProperties)
end
local function dashboard(frame,b,offset)
    local cfg=read()
    local list=stations(cfg)
    local station
    for _,a in ipairs(list) do if a.p==selected then station=a end end
    if selected and not station then page,selected="list",nil end
    local p=selected or ""
    local function get(field) return setting(cfg,p,field) end
    local function update(field,value,where)
        local current=read()
        local scope=where or p
        current[scope..field]=value
        if field=="profile" then
            local template=profiles[value]
            for i,f in ipairs({"price","buy","sell","surplus"}) do
                current[scope..f]=template and template[i+1] or nil
            end
        elseif (field=="price" or field=="buy" or field=="sell" or field=="surplus") and scope==p then
            current[scope.."profile"]=1
        end
        save(current)
        menu.refreshInfoFrame()
    end
    local t=frame:addTable(5,{tabOrder=1+(offset or 0),borderEnabled=true,width=b.width,x=b.x,y=b.y,maxVisibleHeight=b.height})
    t.properties.defaultInteractiveObject=true
    menu.setdefaulttable=nil
    t:setColWidthPercent(1,26)
    local footer=frame:addTable(3,{tabOrder=2+(offset or 0),borderEnabled=false,width=b.width,x=b.x,y=b.y})
    local active=cfg.active==1
    local block,notes=conflicts()
    header(t,"STATION MANAGEMENT     /     "..(active and "ACTIVE" or "PAUSED").."     /     "..money(GetPlayerMoney()).." available before reserve",true)
    local info=t:addRow(false,{fixed=true})
    info[1]:setColSpan(5):createText(status)
    for _,note in ipairs(notes) do t:addRow(false)[1]:setColSpan(5):createText(note) end
    local nav=footer:addRow(true,{fixed=true})
    button(nav[1],page=="list" and "Back to Accounts" or "All stations",function()
        if page=="list" then go(nil) else go("list") end
    end)
    button(nav[2],active and "Pause" or "Enable automation",function()
        status=active and "Paused. Existing orders and prices remain in effect." or "Enabled. Reviews run every game minute."
        update("active",active and 0 or 1,"")
    end,active or not block)
    button(nav[3],active and "Run now" or "Restore ware settings",function()
        if active and read().market==1 then
            status="Requested a fresh market review."
            AddUITriggeredEvent("KaelithStations","ReviewNow",1)
        else
            run(not active)
        end
        menu.refreshInfoFrame()
    end,not busy())
    if page=="list" then
        local row=t:addRow(true)
        button(row[1],"Global defaults",function() go("defaults") end)
        row[2]:setColSpan(4):createText("Player reserve   "..money(get("reserve")).."     /     "..#list.." accounts")
        header(t,"Review operating and construction targets before enabling. Open a station to override defaults.")
        for _,a in ipairs(list) do
            local r=t:addRow(true)
            local id=a.p
            button(r[1],a.code.."   Manage",function() go("station",id) end)
            r[2]:setColSpan(2):createText(a.name)
            r[4]:createText(profiles[a.get("profile")][1])
            r[5]:createText(prices[a.get("price")].text)
            for _,line in ipairs({{"Operations",a.cash,a.target,"funds"},{"Construction",a.have,a.need,"build"}}) do
                if line[2] and line[3] then
                    local detail=t:addRow(false)
                    detail[1]:createText(line[1])
                    detail[2]:createText(money(line[2]))
                    detail[3]:createText("Goal "..money(line[3]))
                    detail[4]:setColSpan(2):createText(a.get(line[4])==0 and "Unmanaged" or
                        (line[2]<line[3] and "Short "..money(line[3]-line[2]) or "Funded"))
                end
            end
        end
    else
        local ruleset=rules()
        local buys,sells=policies(ruleset,false),policies(ruleset,true)
        header(t,station and (station.name.."   /   "..station.code) or "Global defaults   /   Applies to every account without an override")
        local function control(label,field,opts,note)
            local r=t:addRow(true)
            r[1]:createText(label)
            local cell=r[2]:setColSpan(2)
            local value=cfg[p..field]
            if not station then value=get(field) end
            if type(opts)=="table" then
                local inherited
                if station then
                    inherited="Global"
                    for _,v in ipairs(opts) do if v.id==tostring(setting(cfg,"",field)) then inherited="Global - "..v.text end end
                end
                dropdown(cell,opts,value,function(v) update(field,v) end,inherited)
            else
                cell:createEditBox({description=label}):setText(tostring(get(field)))
                cell.handlers.onEditBoxDeactivated=function(_,input)
                    local v=tonumber((input:gsub("[, ]","")))
                    if v and v>=0 and v<=opts and v==floor(v) and v~=get(field) then update(field,v)
                    elseif not v or v<0 or v>opts or v~=floor(v) then
                        status="Enter a whole number from 0 to "..opts
                        menu.refreshInfoFrame()
                    end
                end
            end
            if station and type(opts)=="number" then
                button(r[4],value==nil and "Global" or "Reset",function() update(field,nil) end,value~=nil)
                r[5]:createText(note)
            else r[4]:setColSpan(2):createText(note) end
        end
        if not station then control("Player reserve", "reserve",2000000000,"Credits kept on hand") end
        control("Operating account","funds",switches,"Fund before construction")
        control("Operating minimum","minimum",2000000000,"Credits")
        control("Fixed target (0 = auto)","fixed",2000000000,"Overrides estimate and floor")
        control("Operating buffer","buffer",500,"% above estimate")
        control("Fund construction","build",switches,"Build storage account")
        control("Construction buffer","margin",100,"% above need")
        control("Collect surplus","collect",switches,"Only above positive targets")
        header(t,"Trade policies   /   Selecting a profile replaces the four settings below it.")
        control("Station profile","profile",names(profiles),"Ware overrides take priority")
        control("Pricing","price",station and isyard(station) and prices or normalPrices,"Managed default keeps 10% or more")
        control("Cashless restocking","cashless",switches,"Internal Distribution, Shipyard Priority and player-only factory inputs")
        control("Purchases","buy",buys,get("price")==distribution and "Player only for internal distribution" or "Choose any saved X4 trade rule")
        control("Sales","sell",sells,"Surplus opens sales to all factions")
        control("Export threshold","surplus",100,"% full")
        if station and not station.site then
            local yard=isyard(station)
            if yard then
                header(t,"Shipyard Priority   /   Enable in Pricing and turn on Cashless restocking")
                control("Minimum stock (%)","yardfloor",100,"Raises priority only. Target is full allocation.")
                control("Yard cover (minutes)","yardcover",1440,"Recent usage in addition to queued builds")
                control("Urgent below (%)","urgent",100,"Raise bids below this level. Purchases sets who can sell.")
                control("Pickup share (%)","yardshare",100,"Share per supplier and ware per review. Mixed loads aim for 90% of the hold.")
            end
            local nodes=network(list,cfg)
            local src=nodes[p].src
            header(t,"Regional Distribution   /   Internal Distribution trade wares with cashless restocking")
            local opts,keys,pos={},{},nil
            for _,a in ipairs(list) do
                if not a.site and depth(nodes,a.p,p) then
                    keys[#keys+1]=a.p
                    opts[#opts+1]=option(#keys,a.code.."   "..a.name)
                    if src==a.p then pos=#keys end
                end
            end
            if src and not pos then
                pos=-1
                opts[#opts+1]=option(-1,"Missing or cyclic link - choose another")
            end
            local line=t:addRow(true)
            line[1]:createText("Upstream supplier")
            dropdown(line[2]:setColSpan(4),opts,pos,function(id)
                if id==-1 then return end
                local current=read()
                local live=network(stations(current),current)
                if not live[p] or (id and not depth(live,keys[id],p)) then return end
                if live[p].src then current[p.."from_"..live[p].src]=nil end
                if id then current[p.."from_"..keys[id]]=1 end
                save(current)
                menu.refreshInfoFrame()
            end,"None - standard sourcing")
            if src then
                control("Restocking ships","haul",names({"All eligible traders","L / XL only","S / M only"}),"Applies to regional pickups only")
                control("Stock cover (minutes)","coverage",1440,"0 = minimum stock only")
                if get("cashless")~=1 or get("price")~=distribution then
                    header(t,"Requires Cashless restocking On and Internal Distribution pricing on each linked ware.")
                end
            end
            local plan=src and read("$KaelithConsumption_v1") or {}
            local listed={}
            if src and nodes[src] then
                for _,supply in ipairs(wares(nodes[src].a)) do
                    if supply.sell then listed[supply.w]=true end
                end
            end
            local marketView=cfg.market==1 and read(marketKey) or {}
            header(t,"Ware overrides   /   Stock level, pricing, purchase rule and sales rule")
            local items=wares(station)
            local pages=max(1,ceil(#items/pageSize))
            warePage=min(warePage,pages)
            if pages>1 then
                local nav=t:addRow(true)
                local function jump(n)
                    if selected~=station.p or not n or n<1 or n>pages or n==warePage then return end
                    warePage=n
                    menu.refreshInfoFrame()
                end
                button(nav[1],"Previous wares",function() jump(warePage-1) end,warePage>1)
                local ranges={}
                for n=1,pages do
                    local first,last=(n-1)*pageSize+1,min(n*pageSize,#items)
                    local label=items[first].name
                    if first<last then label=label.." - "..items[last].name end
                    ranges[n]=option(n,n.." / "..pages.."    "..label)
                end
                local picker=nav[2]:setColSpan(3)
                picker:createDropDown(ranges,{startOption=tostring(warePage),height=Helper.standardButtonHeight}):setTextProperties({fontsize=Helper.standardFontSize})
                picker.handlers.onDropDownConfirmed=function(_,id) jump(tonumber(id)) end
                button(nav[5],"Next wares",function() jump(warePage+1) end,warePage<pages)
            end
            for index=(warePage-1)*pageSize+1,min(warePage*pageSize,#items) do
                local item=items[index]
                local k=warekey(station,item)
                local r=t:addRow(true)
                r[1]:createText(item.name)
                local low=item.buy and item.fill and item.fill<0.1
                r[2]:createText(item.fill and ((low and "LOW  " or "")..floor(item.fill*100).."%  /  "..item.stock) or "No allocation")
                local function override(col,field,opts)
                    dropdown(r[col],opts,cfg[k..field],function(v) update(field,v,k) end,"Station")
                end
                override(3,"price",yard and prices or normalPrices)
                local mode=cfg[k.."price"] or station.get("price")
                if item.buy then
                    if mode==distribution then r[4]:createText("Player only (max)")
                    else override(4,"buy",buys) end
                end
                if yard and item.buy and mode==yardMode then
                    local row=t:addRow(true)
                    row[1]:createText("   Yard minimum")
                    local cell=row[2]
                    cell:createEditBox({description="Stock buffer in units"}):setText(tostring(cfg[k.."yardmin"] or ""))
                    cell.handlers.onEditBoxDeactivated=function(_,input)
                        if not input then return end
                        local digits=input:match("^%s*(.-)%s*$")
                        if digits=="" then update("yardmin",nil,k)
                        elseif digits:match("^%d+$") and tonumber(digits)<=2147483647 then
                            update("yardmin",tonumber(digits),k)
                        else status="Enter whole units or clear for the yard default"; menu.refreshInfoFrame() end
                    end
                    button(row[3],"Use default",function() update("yardmin",nil,k) end,cfg[k.."yardmin"]~=nil)
                    row[4]:setColSpan(2):createText("Priority buffer above queued demand")
                end
                if item.sell then
                    override(5,"sell",sells)
                    local keep=cfg[k.."keep"]
                    local reserve=t:addRow(true)
                    reserve[1]:createText("   Sell all but")
                    local edit=reserve[2]
                    edit:createEditBox({description=item.name.." - units to keep"}):setText(keep~=nil and tostring(keep) or "")
                    edit.handlers.onEditBoxDeactivated=function(_,input)
                        if input==nil then return end
                        local digits=input:match("^%s*(.-)%s*$")
                        if digits=="" then
                            if keep~=nil then update("keep",nil,k) end
                            return
                        end
                        if digits:find("[, ]") then
                            local groups=digits:gsub(" ",",")
                            local tail=groups:match("^%d%d?%d?(,.*)$")
                            if tail and tail:gsub(",%d%d%d","")=="" then digits=groups:gsub(",","") end
                        end
                        local n=digits:match("^%d+$") and tonumber(digits)
                        if not n or n>2147483647 then
                            status="Enter whole units from 0 to 2147483647 for "..item.name
                            menu.refreshInfoFrame()
                        elseif n~=keep then
                            update("keep",n,k)
                        end
                    end
                    button(reserve[3],"Clear override",function() update("keep",nil,k) end,keep~=nil)
                    local note
                    if keep==nil then
                        local managed=(cfg[k.."price"] or station.get("price"))~=1 or (cfg[k.."sell"] or station.get("sell"))==-3
                        note=managed and "Default (10% or more)" or "Native sell limit"
                    elseif keep==0 then note="Sell all available stock"
                    elseif not item.fill then note="Waiting for allocation"
                    elseif keep>=item.cap then note="Keep entire allocation"
                    else note="Units kept in stock" end
                    reserve[4]:setColSpan(2):createText(note)
                    if src and mode==distribution and item.buy and not item.input then
                        local msg="Awaiting review"
                        if cfg.active~=1 or station.get("cashless")~=1 then msg="Restocking paused"
                        elseif not nodes[src] or pos==-1 then msg="Check supplier link"
                        elseif not listed[item.w] then msg="Not sold by upstream supplier"
                        elseif not item.fill then msg="No storage allocation"
                        elseif plan[p.."from_"..src]==1 and plan[k.."target"] then
                            msg="Restock below "..floor(plan[k.."trigger"]).."  /  Target "..floor(plan[k.."target"]).." units"
                        end
                        local info=t:addRow(false)
                        info[1]:createText("   Regional supply")
                        info[2]:setColSpan(4):createText(msg)
                    end
                    if usesMarket(mode) then
                        local minprice=cfg[k.."floor"]
                        local line=t:addRow(true)
                        line[1]:createText("   Min sale (Cr)")
                        line[2]:createEditBox({description="Whole credits per unit of "..item.name}):setText(minprice and tostring(minprice) or "")
                        line[2].handlers.onEditBoxDeactivated=function(_,input)
                            if input==nil then return end
                            local value=input:match("^%s*(.-)%s*$")
                            if value=="" then update("floor",nil,k) return end
                            local n=value:match("^%d+$") and tonumber(value)
                            if n and n>=item.lo and n<=item.hi then
                                update("floor",n,k)
                            else
                                status="Enter "..item.lo.." to "..item.hi.." whole credits for "..item.name
                                menu.refreshInfoFrame()
                            end
                        end
                        button(line[3],"Clear floor",function() update("floor",nil,k) end,minprice~=nil)
                        local bid=marketView[k]
                        local label
                        if bid then
                            label=bid==0 and "No external bid" or "Best bid "..bid.." Cr"
                        elseif item.stock==0 then label="No stock"
                        elseif not marketView.stamp then label="Awaiting offer scan"
                        elseif marketView[k.."nosale"] then label="No sell offer"
                        elseif marketView[station.p.."scan"]==1 then label="Check manager"
                        elseif not marketView[station.p.."scan"] then label="Station not scanned"
                        else label="Ware not scanned" end
                        line[4]:setColSpan(2):createText(label.."  /  Min "..(minprice or item.lo))
                    end
                end
            end
        end
    end
    t.properties.maxVisibleHeight=b.height-footer:getFullHeight()-Helper.frameBorder
    footer.properties.y=b.y+min(t.properties.maxVisibleHeight,t:getFullHeight())
    if menu.settoprow then t:setTopRow(menu.settoprow) end
    if menu.setselectedrow then t:setSelectedRow(menu.setselectedrow) end
    menu.settoprow,menu.setselectedrow,menu.setselectedrow2=nil,nil,nil
    t:addConnection(1,2,true)
    footer:addConnection(2,2)
    return t,footer
end

local original=menu.createAccounts
menu.createAccounts=function(frame,props,offset)
    if page then return dashboard(frame,props,offset) end
    local t,bar=original(frame,props,offset)
    if bar and t then
        local r=bar:addRow(true,{fixed=true})
        button(r[1]:setColSpan(3),"Station Management",function() go("list") end,not busy())
        local h=props.height-bar:getFullHeight()-Helper.frameBorder
        bar.properties.y=props.y+min(h,t:getFullHeight())
        t.properties.maxVisibleHeight=bar.properties.y-props.y
    end
    return t,bar
end
menu.kaelithStations=true
