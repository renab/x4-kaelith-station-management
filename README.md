# Kaelith Station Management

X4: Foundations · Renab · 0.26

## 0.26 Consolidated freight

Shipyard Priority now combines eligible wares from the same supplier and storage class on one trip. Cargo is measured in volume. The trader loads each ware at the supplier before returning to the yard. The logbook lists each ware separately under the same trader ID.

* The dispatcher aims for 90% utilization. A final line may fill the hold. Routine loads below 50% on L/XL or 25% on smaller ships can wait up to five game minutes from the first review with a shortfall. The next eligible review releases the load.
* A shortage against active or queued builds bypasses batching. Smaller traders get a chance to handle light urgent or expired loads before large ships retry in the same review. Eligibility checks and supplier availability still apply.
* **Pickup share** defaults to **75%** of the available offer after reserves and reservations, per supplier, ware and yard review. This is a ceiling shared by the yard's traders. Existing explicit percentages, including zero, are preserved.
* Restart and load an existing save. Active trips finish on their existing orders. New runs follow the updated rules at the next review. Market Competitive, regional routes and native external purchases keep their existing behavior.

## Shipyard Priority

In Player Information > Account Management > Station Management, manage a shipyard or wharf. Select **Pricing > Shipyard Priority**, enable **Cashless restocking**, and assign Trade for Commander ships to the yard. Enable automation and choose **Run now** or wait for the next review. Existing saves opt in per yard or per buy ware. Other pricing modes keep their behavior.

* The target is the full native buy demand, bounded by free storage and reduced by reserved arrivals. A low manual buy limit still applies. Remaining materials for active and queued builds come first. Next come shortages against the priority buffer, then the lowest projected fill fraction. A funded bid alone is not a delivery.
* The priority buffer is the larger of **Minimum stock** (15% of allocation by default) and **Yard cover** (60 minutes of smoothed net withdrawals by default). Enter a **Yard minimum** in units to replace the percentage for one ware. Clear it to return to the default. Simultaneous receipts may mask consumption. The buffer affects ranking only. It never caps restocking or changes Sell all but.
* **Purchases** controls native suppliers. Select **Unrestricted** for paid outside deliveries alongside internal supply, a named rule for selected partners or **Player only** for internal supply. Below **Urgent below** (10% by default), the bid rises to 90% of the price range, subject to the sale spread. Above that point regular stock pricing applies. Keep the yard operating account funded for native purchases.
* Internal pickups prefer reachable player stations with trade wares, then other eligible producers. Regional supplier links apply only to Internal Distribution. Active market offers, seller reserves, ware baskets, blacklists, range, ship safety and current orders still apply. Each yard can schedule up to **Pickup share** (default 75%) of each source's available offer per review, rounded down to whole units. This limit applies to the dispatcher only. It does not restrict native trade or guarantee a fixed stock floor.
* Each assignment updates the ranking before the next idle trader is considered. Several loads can ship together. A later review waits for the previous batch for that ware to finish. Existing logbook entries under **Internal Distribution - dispatched** indicate assignment, not arrival.

For an open trading network, leave factories on Market Competitive and use Internal Distribution with unrestricted sales at the trade centers. The yard can collect from those centers without requiring them to stop outside sales.

## 0.24 Friendly trader pickups

Restart X4 and load your save normally. Player stations now tolerate friendly civilian trade ships collecting tracked drops from the station or its build storage. This also covers a transport drone when the game identifies its parent trader. The protection works even with account management paused.

The game checks the live friendship threshold at pickup. Military ships, disguised collectors, current enemies and attackers keep the normal response. Explicit orders and fire authorisation rules remain in effect. Existing hostility from earlier incidents is left alone.

## 0.23 Regional Distribution

Restart X4 and load the existing save. All stations start with their previous supply policy. No save editing, extra funding or new trade rule is required.

1. Open **Player Information > Account Management > Station Management**. Manage the receiving station. Set **Pricing** to **Internal Distribution** and **Cashless restocking** to **On**.
2. Select its **Upstream supplier**. The source needs an available sell offer for each ware and must allow player trade. Set **Sell all but** at the source to protect local stock. Leave the first station in the chain on standard sourcing.
3. Choose **Restocking ships** (all, L/XL or S/M) and **Stock cover** (default 60 game minutes). Size limits apply only to regional pickups. Eligible ships can still sell externally. Assign Trade for Commander ships to each receiver and keep each hop within its buying range.
4. Enable automation and choose **Run now** or wait a game minute. Reopen the station to see thresholds and missing sale lines. Check the general log for **Internal Distribution - dispatched**. Existing orders can finish.
5. To extend A to B to C, set B's supplier to A and C's to B. Multiple children can share B. Loops are excluded. Replace a missing supplier or clear the dropdown to restore standard sourcing.

Only Internal Distribution trade wares participate. Production inputs keep their existing dispatch logic. The target adds the largest of 5% of allocation, smoothed net stock withdrawals over the chosen coverage period and outstanding downstream needs to the local sell reserve. Concurrent receipts can mask withdrawals. A zero coverage period keeps the seed and downstream demand. Top up below half the working stock or earlier for child shortages. Inbound reservations reduce the load and a tracked delivery blocks a duplicate. Routine pickups wait for 70% of the smaller of the shortage and hold space, unless sellable stock has run out.

Automatic station traders leave player-to-player trades for linked wares to the dispatcher. This protects the route in both directions while leaving external customers and Market Competitive pricing in place. Free traders, third-party orders, manual trades and already reserved trips are outside that filter. Blacklists, ware baskets, sell rules, construction priority, ship safety and per-ware reserves still apply. A stopped dispatcher releases the automatic filter after 125 game seconds.

**0.22** protects player S/M traders from taking containers tracked by another station or its build storage. It filters Interworlds automatic pickups even when pricing is paused. On upgrade, a trader already collecting protected cargo drops that temporary job and resumes trading. Mixed jobs are re-evaluated on the next trade scan. Explicit Collect orders still work and can provoke a response. Restart X4 and load your existing save. This does not clear hostility from previous incidents.

**0.21** works with Fleet Doctrine 1.90 Supply Construction. When construction priority is enabled, cashless dispatch can defer a matching ware for one review. The priority signal expires after 15 seconds. Factories with less than one hour of input coverage bypass the delay. Per-ware reserves and external prices stay in effect. Load an existing save normally. Fleet Doctrine is optional.

**0.20** checks Logistics Guidance direction for export-only traders and hubs while keeping sector limits separate.

**0.19 Manufacturing supply** extends cashless Internal Distribution to production resources and intermediate wares. It also works with existing Market Competitive inputs set to player-only purchases (-2). Leave automation and **Cashless restocking** on. Restart X4 and load your save, then choose **Run now** or wait for the next review. No account or pricing changes are required.

Each station sends its idle traders for the eligible input with the fewest estimated production hours left. The estimate divides stock plus reserved incoming units by hourly consumption, including stalled modules. A trader skips unavailable routes and supplies. Factory inputs come before trade stock on mixed stations. A funded bid alone does not count as a factory shipment. Trade hubs still leave funded demand to the manager.

The live buy offer must be player-only. Supplier **Sell all but** reserves, external Market Competitive prices, trader ware lists and route restrictions still apply. The dispatch snapshot now counts verified factory inputs under `$inputs`.

**0.18 Cashless dispatch fix** reads the station's trade ware list even when a ware is out of stock. It checks supplier membership using the engine's ware lookup. Existing Internal Distribution settings carry over. Restart X4, load your save and select **Run now** or wait one game minute. Look for **Internal Distribution - dispatched** in the general logbook to confirm an assignment.

For troubleshooting, the save retains the most recent dispatch review in `global.$KaelithDispatch_v1`. Each station entry records trade wares, eligible wares, verified player-only bids, shortfalls, idle ships, route checks passed, supply matches, temporary offers, delivery reservations and paired orders sent. The snapshot is replaced each review. It does not count completed deliveries.

**0.17 Cashless restocking** supplements Internal Distribution when the station account limits native buy orders. Restart X4 and load your current save. Existing Internal Distribution hubs use it automatically while automation is active. Under **Station Management > Manage**, set **Cashless restocking** to Off to use funded orders alone. This switch also has a global default. No operating account settings change automatically.

For trade hubs, each successful review checks the player-only buy rule, including for empty buy offers. It leaves funded demand to the manager. For the uncovered share it assigns an idle, empty Trade for Commander ship to collect real goods from a player station with an eligible sell offer. Trade wares with the lowest stock relative to their shortfall get priority. The ship's ware selection, purchase range, blacklists, available cargo space and the supplier's Sell all but reserve still apply. The hub needs a manager and appropriate storage and docks. Another Internal Distribution hub for that ware is excluded as a source.

The script reserves a zero-credit delivery before ordering pickup. It allows one supplemental shipment per hub and ware at a time. Existing runs finish after you pause automation or change modes. Look for **Internal Distribution - dispatched** in the general logbook. This confirms assignment, not arrival. Check inventory and the ship's orders to confirm delivery. The normal buy quantity in the station UI can remain low. External sales continue to use Market Competitive pricing and your configured rules and minimums.

**0.16 Internal Distribution** lets a trade station source goods from your own factories at the maximum buy price while selling at Market Competitive prices. Restart X4, load your existing save and open **Station Management > Manage > Pricing > Internal Distribution**. With automation enabled, choose **Run now** or wait one game minute.

The mode verifies a player-only purchase rule before setting the maximum bid. This temporarily overrides any saved purchase rule for that ware. Changing pricing modes brings the configured purchase rule back. The buy price can exceed the sale price because the internal leg uses your own ships and stations. Use this on distribution hubs, since it also blocks external suppliers of inputs such as energy cells.

Sales follow the existing external bid scan, fallback pricing and minimum sale price. Your sales rules and **Sell all but** reserves still apply. For an open market hub choose **Unrestricted** sales. Ware pricing overrides take priority over station and global defaults. Clear an existing ware pricing override to inherit the station mode. This update leaves current pricing selections and account budgets unchanged.

**0.15 ware editor** shows four wares per page. Use **Next wares**, **Previous wares** or the alphabetical range selector under **Ware overrides**. Editing a reserve or minimum price keeps the current page open. Automation continues to review all wares. Existing settings carry over after restarting X4.

**0.14 scanner fix** checks each stocked ware against its ordinary station sell offer, including resource surpluses. Existing saves keep their pricing, rules and reserves. Restart X4, load the save and wait one game minute or choose **Run now**. Reopen Station Management to view the result. **No sell offer** means the station lacks an offer for that ware. **No external bid** means the scan completed without an eligible buyer.

**Market Competitive** follows the best known external bid within manager range. Choose it per ware or as a station or global default. Set **Min sale (Cr)** to protect your minimum price. Existing saves keep their pricing selections and reserves.

Under **Ware overrides**, enter the number of units to keep in **Sell all but**. Zero makes all stock eligible for sale. **Clear override** returns to the previous reserve policy. Managed pricing and faction rules remain independent.

Use **Reset to default** for global settings. **Clear override** restores the global value at a station or the station value for a ware. Clearing a profile also clears its bundled price, buy, sell and surplus settings. Cancelling the menu leaves the current value intact.

[Download 0.24](https://github.com/renab/x4-kaelith-station-management/raw/refs/heads/main/Kaelith-Station-Management-0.24.zip)

Open Player Information / Account Management / Station Management. Starts paused. Manages operating accounts, construction, prices and faction rules.



## Installation

Copy the `kaelith_stations` directory into X4â€™s `extensions` directory. The file `extensions/kaelith_stations/content.xml` should be directly inside the mod directory. Check dependencies in the manifest and enable the mod in Extensions. Restart X4. Back up your saves first.

[Mod documentation](kaelith_stations/README.md)

Development tools may require a local X4 installation, extracted schemas or external test fixtures. Game files, other mods, saves and local logs are excluded.
