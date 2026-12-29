# Kaelith Station Management

X4: Foundations Â· Renab Â· 0.16

**0.16 Internal Distribution** lets a trade station source goods from your own factories at the maximum buy price while selling at Market Competitive prices. Restart X4, load your existing save and open **Station Management > Manage > Pricing > Internal Distribution**. With automation enabled, choose **Run now** or wait one game minute.

The mode verifies a player-only purchase rule before setting the maximum bid. This temporarily overrides any saved purchase rule for that ware. Changing pricing modes brings the configured purchase rule back. The buy price can exceed the sale price because the internal leg uses your own ships and stations. Use this on distribution hubs, since it also blocks external suppliers of inputs such as energy cells.

Sales follow the existing external bid scan, fallback pricing and minimum sale price. Your sales rules and **Sell all but** reserves still apply. For an open market hub choose **Unrestricted** sales. Ware pricing overrides take priority over station and global defaults. Clear an existing ware pricing override to inherit the station mode. This update leaves current pricing selections and account budgets unchanged.

**0.15 ware editor** shows four wares per page. Use **Next wares**, **Previous wares** or the alphabetical range selector under **Ware overrides**. Editing a reserve or minimum price keeps the current page open. Automation continues to review all wares. Existing settings carry over after restarting X4.

**0.14 scanner fix** checks each stocked ware against its ordinary station sell offer, including resource surpluses. Existing saves keep their pricing, rules and reserves. Restart X4, load the save and wait one game minute or choose **Run now**. Reopen Station Management to view the result. **No sell offer** means the station lacks an offer for that ware. **No external bid** means the scan completed without an eligible buyer.

**Market Competitive** follows the best known external bid within manager range. Choose it per ware or as a station or global default. Set **Min sale (Cr)** to protect your minimum price. Existing saves keep their pricing selections and reserves.

Under **Ware overrides**, enter the number of units to keep in **Sell all but**. Zero makes all stock eligible for sale. **Clear override** returns to the previous reserve policy. Managed pricing and faction rules remain independent.

Use **Reset to default** for global settings. **Clear override** restores the global value at a station or the station value for a ware. Clearing a profile also clears its bundled price, buy, sell and surplus settings. Cancelling the menu leaves the current value intact.

[Download 0.16](https://github.com/renab/x4-kaelith-station-management/raw/refs/heads/main/Kaelith-Station-Management-0.16.zip)

Open Player Information / Account Management / Station Management. Starts paused. Manages operating accounts, construction, prices and faction rules.



## Installation

Copy the `kaelith_stations` directory into X4â€™s `extensions` directory. The file `extensions/kaelith_stations/content.xml` should be directly inside the mod directory. Check dependencies in the manifest and enable the mod in Extensions. Restart X4. Back up your saves first.

[Mod documentation](kaelith_stations/README.md)

Development tools may require a local X4 installation, extracted schemas or external test fixtures. Game files, other mods, saves and local logs are excluded.
