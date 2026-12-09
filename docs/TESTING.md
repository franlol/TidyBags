# In-game checklist

## Opening
- [ ] B, the backpack button and each bag button open and close the window; any bag button closes it when open (also a different bag than the one that opened it), and B works after it
- [ ] Escape closes it; the close button closes it
- [ ] Opens by itself at a vendor and at a mailbox, closes when leaving
- [ ] No Blizzard bag frame shows at any time

## Items
- [ ] Right click uses, equips and sells; Shift-click splits; drag and drop works
- [ ] Ctrl-click dresses up, Shift-click links in chat
- [ ] Items used in combat work, no "blocked action" (`/console taintLog 1`)
- [ ] New items glow until hovered (they keep glowing after closing; the reagent bag's stop when the bags close, the game does it); quest items show their mark; cooldowns spin
- [ ] Junk shows the coin at a vendor and is grey when the option is on
- [ ] Item level on equipment; quality border on and off, both looks
- [ ] Search greys what does not match; cleared when the window closes
- [ ] Item tooltips (live, saved, locked slots) sit beside the window level with the item: right when the screen has room, else left; compare tooltips go to the same side; no jump on tooltip refresh (hold shift)
- [ ] Filter button: menu opens beside the window (right if room, else left), top aligned, never over the bags; lists only the rarities and types in the bags; checks keep it open; same group = any, groups together = all; BoE dims bound items; Junk / Sellable / Not sellable; button looks pressed (Blizzard) or has the accent border (Flaty) while on; works with the search and on other characters (BoE only after they log in once); cleared when the window closes

## Bags
- [ ] Reagent bag: apart (title + free count) or with the rest
- [ ] Keyring (once the character has a key): apart or with the rest; rows of 4 that grow as it fills; its slot in the bag slots row takes a key from the cursor; the keyring button of the bag bar opens the window
- [ ] No authenticator: 4 locked slots at the end and the add-slots button (its popup)
- [ ] Bag slots row: hover dims the other bags' items with the search dimming, marks and glows covered too, cooldowns faded (search state comes back on leave); an outline (accent / gold) wraps the hovered bag's slots, following rows; drag a bag out and in;
      right click shows the game's bag options
- [ ] Sort button sorts; right click shows the cleanup options
- [ ] Bag slots row: same size and spacing as the item slots; shown bags: accent border (Flaty) or the bag bar's open-bag highlight (Blizzard); click a bag (backpack, bags, reagent bag, keyring) hides its slots and dims it like a search miss; click again shows them; the free count follows; an item on the cursor still goes into the bag; old "Hidden" reagent/keyring settings show as unchecked bags

## Characters
- [ ] Another character appears after it logs in once
- [ ] Its bags show read only, with tooltips; search filters them
- [ ] Tooltip counts per character and total; off in options
- [ ] Forgetting a character in options removes it

## Options
- [ ] Enabled on/off with the bags open: they stay open in the other look; closed: they stay closed
- [ ] Enabled off: B opens Blizzard's own bags (they update, sort, search), no tooltip counts, other options greyed; on again: TidyBags
- [ ] Every change shows at once on the open bags, both looks
- [ ] Columns, item size, spacing, scale; lock position; reset position
- [ ] The window's top stays put when it grows or shrinks (bag toggles, item size, columns); dragging keeps the new place after a reload
- [ ] Texts: count and item level font, size, outline, position and offsets; they keep their size on screen when the item size changes; Reset
- [ ] Profiles: new, copy, reset, delete; language switch rebuilds the window

## Bank
Every view draws from one description (View.lua), so the bank looks and works as the bags: check it side by side with the bags view.
- [ ] `/tb bank` at a banker: "At a banker: yes", the game shows the bank, bags/slots/items match the bank window; away: "no", the counts stay
- [ ] Bank button (next to the characters button): pressed look (accent border Flaty, checked highlight Blizzard); title "Name · Bank"; click again: the bags
- [ ] Same item look as the bags view, both looks, live and saved: one border per item (quality or flat), empty slots the same, item level, junk grey
- [ ] Row: the bank (bank icon), then its bags (their icons, tooltip the bag); free counts while live; click hides / shows its slots; hover outlines the bag's slots and dims the rest (live and saved, other characters too)
- [ ] 8 columns; the window keeps at least the bags' width
- [ ] Never visited: "Visit a banker to see this bank.", no row, no free count
- [ ] Live at the banker: left click picks up, right click moves to the bags, shift click splits, modified clicks link; right click in the bags moves into the bank; changes in either window show at once; a bag on the cursor goes into a bank bag slot, a bank bag drags out; sort button sorts the bank (tooltip "Clean Up Bank"); the game's search greys bank items
- [ ] Walking away / closing the bank window: the saved bank at once, with the last change; sort greyed; "Saved 1 Min ago"
- [ ] A bank saved before this version shows without visiting the banker again
- [ ] Search and filter in the bank view; while searching, the bank button counts the matches on the other side
- [ ] Characters menu: "Warband Bank" last once seen (only if the game has it)
- [ ] Closing and opening again shows the bags of the character in play
- [ ] Tooltips: "3" bags only, "Bank 20" bank only, "3 · Bank 20" both; money tooltip
- [ ] Other characters' banks show after they visit a banker once
