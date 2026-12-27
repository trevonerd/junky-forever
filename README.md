# Junky Forever

Bag cleanup for World of Warcraft Forever 1.60.1. [CurseForge](https://www.curseforge.com/wow/addons/junky-forever) · [Changes](CHANGELOG.md)

Install the release ZIP with CurseForge or copy `ValoreScarti` into `World of Warcraft/_forever_/Interface/AddOns`. The folder name preserves your settings. Type **/junky**, **/junkvalue** or **/scarti**. Drag the tracker to move it. Escape closes the list.

## Controller mode (1.2.0 beta)

Enable the Gamepad UI in WoW Forever. Junky joins the game's window navigation when it opens. The floating tracker stays out of the focus cycle. At a merchant the list opens automatically by default. To open it elsewhere, put a macro containing `/junky` on your gamepad action bar.

- Move with the D-pad, scroll the list with the right stick and switch windows with the triggers. The gold top edge shows when Junky has focus.
- Press the bottom face button (A / Cross) on an item name to keep or mark that copy. Select it again in **All items** to clear the copy override. The tooltip shows the next action.
- Move right to the row's **Sell**, **Vendor?** or **List** button. Even a single vendor stack needs confirmation in controller mode. Focus starts on **Cancel**. Move right to **Confirm** to sell. **List** only stages the auction.
- Press the right face button (B / Circle) to cancel a preview or stop the next sale, return from Options or close the window. Closing cannot reverse a completed sale.
- Use **−** and **+** next to numeric options. Switching input styles cancels any current preview or remaining batch. The addon leaves your bindings alone.

## Sell at a merchant

Open the list to see your plan. The lower-left button cycles through Plan, Vendor, Auction, Review and All items. All items also shows gear outside the rules. Quest items are excluded.

Click **Sell vendor items** to preview eligible stacks and their total. Review the rows and click **Confirm**. The batch sells only the captured vendor stacks with a reliable item GUID. Each request waits for the slot to empty and the exact payment to arrive. Closing the panel, combat, a changed stack or a timeout stops further sales. Cancel stops the next request. It cannot undo completed sales. Start small and check the merchant's buyback tab if you need to recover a recent sale.

In mouse mode, **Sell** sells an individual vendor stack. **Vendor?** asks you to confirm an exception such as vendoring an auction candidate. A protected stack cannot be sold until the protection is cleared.

## Keep the right gear and supplies

- Right-click an item to mark or keep that copy. Shift-right-click restores automatic rules. Ctrl-right-click sets an item-wide rule, including other variants. Ctrl-Shift-right-click clears the item rule and copy overrides for that ID. A split or merge can change the GUID.
- Old gear compares matching slots, including both rings and trinkets. Rare and epic downgrades require opt-in. The class rule checks restrictions and current usability. Check weapon proficiencies and alternate builds before approving a sale.
- Other specializations defaults to Review. It applies only when the client returns an active spec and a nonempty item spec list. Missing spec data cannot establish a mismatch. Set pieces get reviewed. Saved equipment sets are protected when reported by the client.
- Choose Keep all, Old only or All common for food and drink. A reserve keeps whole stacks per item ID and can retain more than the minimum. Split the stack yourself for an exact amount. The game groups food and drink together. Check buff food manually.
- Materials and recipes are opt-in. Scrap is optional. If Scrap or another addon also sells automatically, disable its automatic sales before testing a batch here.

## Compare auction proceeds

Install Auctionator or Auctioneer and scan the market. Auto prefers Auctioneer, then Auctionator. Cached prices may be stale or missing. No sale rate is assumed. The split tracker shows vendor proceeds and estimated auction proceeds exactly once per selected stack, excluding Review and Keep.

Net estimate = floor(stack quote × (100 − selected cut) / 100). Auction requires a positive improvement and the configured minimum extra silver per stack. Choose the correct house in Options. Gray items without quotes go to the merchant. Other unpriced, unbound candidates default to Review. You can choose Vendor for missing quotes or turn off pricing with Vendor only.

At the auction house, open the Auction view and click **List** to select a stack in Blizzard's selling panel. Check quantity, current competition, deposit and price before posting. The tooltip can show the shortest-duration deposit and break-even chance when the client supplies that data. Estimates assume one successful sale. Expired listings can cost deposits. Bound items never receive an auction quote.

## Development

Use Python 3 and `python -m pip install lupa==2.9`. Run `python tests/run.py` from the root, then `python package.py` and `python tests/run.py Junky-Forever-1.2.0-beta.1.zip`. These Lua 5.1 checks simulate game APIs and controller callbacks. Verify focus travel, held inputs, right-stick scrolling, device disconnect, combat transitions, merchant limits and taint in a live client. The controller integration targets WoW Forever 1.60.1 build 71619.

For rollback, exit WoW, back up each character's ValoreScarti SavedVariables and the addon directory before updating. Restore both backups together to revert.

Copyright 2026 Marco Trevisani (trevonerd), Trevisoft. All rights reserved.
