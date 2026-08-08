# yoke

**get yoked** — two tabs, side by side, one key.

![yoke: prefix+y pairs two tabs side by side, prefix+y puts them back](assets/yoke.gif)

```
prefix+y     yoke a tab alongside this one
prefix+y     unyoke it
```

▶︎ **48-second walkthrough** — [watch on X](https://x.com/DGNSREKT/status/2085489998132896205)
· [download](https://github.com/dgnsrekt/herdr-yoke/releases/download/v0.1.0/yoke-demo.mp4)

Same key both ways. It reads the tab and does the only sensible thing: picker if
you're alone, unyoke if you're paired. There is no menu to learn and no direction
to remember — just a word and its opposite.

A yoke binds exactly two animals side by side to work as one. Pick a second tab,
it comes to sit next to this one. Unyoke and it goes back to being its own tab,
name intact.

herdr already has panes. What it doesn't have is a *pairing between two existing
tabs* — the thing Chrome's split view actually is. That's this.

## Install

```sh
herdr plugin install dgnsrekt/herdr-yoke
```

Requires herdr **0.8.0+**, plus `fzf` and `jq`.

> **The picker flashes open and shuts again?** One of those two is missing. Run
> `./yoke on` from a shell and it will name the one it can't find.

Add the keys to `~/.config/herdr/config.toml`, then `herdr server reload-config`
— no restart, panes untouched:

```toml
[[keys.command]]
key = "prefix+y"
type = "plugin_action"
command = "dgnsrekt.yoke.toggle"
description = "yoke or unyoke this tab"

[[keys.command]]
key = "prefix+alt+y"
type = "plugin_action"
command = "dgnsrekt.yoke.reverse"
description = "reverse yoked views"
```

`prefix+y` and `prefix+alt+y` are unclaimed in herdr's defaults. If you've taken
them, `a b d f i m t u` are also free.

## How it works

On an unsplit tab, `prefix+y` opens an fzf picker of the other single-pane tabs
in the workspace. Choose one and its pane moves in beside yours as a 50/50 right
split — the live pane, not a respawn, so whatever was running keeps running.

On a yoked tab, `prefix+y` moves the guest back out to its own tab and restores
its label. `prefix+alt+y` swaps which side is which.

The guest is tracked by `terminal_id`, not `pane_id` — pane ids compact when
panes close, terminal ids don't. The pairing survives you closing other things.

## How it differs

herdr has two good plugins that move panes around, and if you want a full
relocation toolkit you should use one of them:

- [herdr-pane-mover](https://github.com/osamahbeig/herdr-pane-mover) — overlay
  menu: move this pane to another tab, workspace, or new tab; re-split
  side-by-side or stacked; swap with a neighbor.
- [drovr](https://github.com/AVGVSTVS96/herdr-drovr) — move a whole tab to
  another workspace, or a pane into any tab, via an fzf panel.

Both are **pane-centric and one-way**: take this pane, put it there, chosen from
a menu of operations. You decide the operation, then the destination.

yoke is **tab-centric and reversible**. The pair is a thing with a lifecycle: it
remembers where the guest came from and puts it back. That "un-" is the entire
point, and it's why one key can do both directions.

Do less, remember less.

## Limits

- **Two, and only two.** The picker offers single-pane tabs only, and refuses if
  your tab is already yoked. That's the point of the name.
- **Same workspace only.** Cross-workspace yoking is possible (`pane move
  --workspace`) but the picker doesn't offer it.
- **Vertical only.** No orientation toggle. Chrome has one; add it if you want it.
- **The tab id changes on unyoke.** herdr drops the emptied tab, so the guest
  comes back as a new one. The label returns; the id doesn't.
- **The picker must be a `popup`, never an `overlay`.** An overlay joins the tab
  as a real pane, and then `yoke on` counts itself as the second pane and
  refuses. Don't pass `--placement` and override the manifest.

## Why keys and not the right-click menu

Chrome puts this in the tab context menu. herdr can't yet — its menus are built
from a fixed list in core:

```rust
ContextMenuKind::Tab { .. } => &["New tab", "Rename", "Close"],
```

`ContextMenuState::items()` returns `&'static [&'static str]`, and nothing in
`src/ui/menus.rs` or `src/app/input/modal.rs` consults the plugin registry. herdr
*does* parse and store `contexts = ["tab"]` on a plugin action — the field just
has no renderer. This plugin declares it anyway, so the entries appear for free
if that ever lands. (herdr-pane-mover reached the same conclusion independently
and ships an overlay for the same reason.)

If you want it today, there's a working implementation:
[dgnsrekt/herdr@plugin-menu](https://github.com/dgnsrekt/herdr/tree/plugin-menu)
— 5 files, no schema or manifest changes, lint and tests clean against v0.8.0.
It's a patched herdr, which means owning a rebase per release; that trade wasn't
worth it for a gesture `prefix+y` already covers. Upstream discussion:
[herdrdev/herdr#1672](https://github.com/herdrdev/herdr/discussions/1672).

## Test

```sh
./yoke selftest
```

Covers the candidate filter and state paths without touching a live session. The
rest is verified by hand against a running herdr — yoke → reverse → unyoke
round-trips with the label restored.

`assets/make_gif.sh <screencast.mp4>` rebuilds the README loop. The trim points
are specific to the take it was cut from; the crop, palette settings and the
crossfade-back-to-frame-one trick are the reusable parts.

## Prior art

Chromium calls this SxS. Worth reading if you want the full version:

- `components/tabs/public/split_tab_data.h` — the pairing object
- `chrome/browser/ui/tabs/tab_strip_model.h` — `AddToNewSplit`, `ReverseTabsInSplit`, `UpdateSplitRatio`
- `chrome/browser/ui/tabs/split_tab_menu_model.h` — the command set worth copying
- `chrome/browser/ui/views/frame/multi_contents_view.cc` — rendering
- `chrome/browser/resources/tab_search/split_view/app.ts` — their tab picker

First commit 2025-02-04, default-on in Chrome 145 (Feb 2026). A year, for "put
two things next to each other."

## License

MIT
