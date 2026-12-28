menu.refreshInfoFrame()
bar.rows[1][1].handlers.onClick()
local function selectField(label,id)
    for _,r in ipairs(screen.rows) do
        if r[1].label==label and r[2].handlers.onDropDownConfirmed then
            r[2].handlers.onDropDownConfirmed(nil,id)
            return
        end
    end
    error("Missing option "..label)
end
screen.rows[5][1].handlers.onClick()
selectField("Station profile","3")
assert(cfg.sRUY820_sell==-3)
selectField("Station profile",nil)
assert(cfg.sRUY820_sell==-3)
selectField("Station profile","inherit")
assert(not cfg.sRUY820_sell and not cfg.sRUY820_profile)
for _,r in ipairs(bar.rows) do
    if r[1].label=="All stations" then r[1].handlers.onClick() break end
end
for _,r in ipairs(screen.rows) do
    if r[1].label=="Global defaults" then r[1].handlers.onClick() break end
end
selectField("Station profile","3")
assert(cfg.sell==-3)
selectField("Station profile","reset")
assert(not cfg.sell and not cfg.profile)
print("PASS: station and global resets and cancellation")
