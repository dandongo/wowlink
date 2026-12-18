# the owner's WowLink fork

This folder is a git repo. Branches:

- `upstream`: unmodified WowLink releases by Toastee0 (CurseForge project 1833314), one commit per release.
- `main`: upstream plus our local patches (hearthCD, buffs/bagCD, questRewards/itemCache, target buttons,
  legacy block, `goal --keep-id` revisions, hub sheets (route/hub sheets, `wl.py sheets`, auto-open on arrival), tracker nav bar (Back/Home/Next, `/wl back|home|next`), status hearth/buffs lines, lookups queue). This is what gets installed.

Personal data (goals/, verdicts/, snapshots/, lookups.json, wowlink.json) is gitignored.

## The installed copy was overwritten (CurseForge, a manual update)

`wh.py check-updates` (also run by `wh.py sync` and the weekly maintenance run) flags `wowlink_addon` and prints:

    cd C:\dev\wowlink ; python tools\wl.py setup "C:\Program Files (x86)\World of Warcraft\_forever_"

That copies `main` back over the game's AddOns\WowLink (goals in Inbox.lua are kept). Then /reload in game.

## Taking a new upstream release

    git checkout upstream
    (unpack the new zip's files over this folder, then)
    git add -A && git commit -m "upstream: WowLink X.Y.Z"
    git checkout main && git merge upstream      # resolve conflicts in our patched spots
    python tests\harness.py                       # if present
    python tools\wl.py setup "C:\Program Files (x86)\World of Warcraft\_forever_"

Then in wowhelper: `wh.py check-updates wowlink_addon` (all patch markers must show present) and
`wh.py check-updates wowlink_addon --verified "X.Y.Z merged"`.
