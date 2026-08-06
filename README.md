# yoke

Yoke two tabs side by side. Chrome's split view, for [herdr](https://herdr.dev).

A yoke binds exactly two animals side by side to work as one. Same idea: pick a
second tab, it comes to sit next to this one. Unyoke and it goes back to being
its own tab, name intact.

herdr already has panes. What it doesn't have is a *pairing between two existing
tabs* — the thing Chrome's split view actually is. That's this.

```
prefix+y        yoke a tab alongside this one — or unyoke, if it's already split
prefix+alt+y    swap which side is which
```

One key does both directions. It reads the tab and picks: picker when the tab
holds one pane, unyoke when it holds two.

## Install

```sh
herdr plugin install dgnsrekt/herdr-yoke
```

Requires herdr **0.8.0+**, plus `fzf` and `jq`.

Then add the keys to `~/.config/herdr/config.toml` and run
`herdr server reload-config` — no restart, panes untouched:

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

## What it does

`toggle` on an unsplit tab opens an fzf picker of the other single-pane tabs in
the workspace; choosing one moves its pane in beside yours as a 50/50 right
split, and remembers where it came from. `toggle` on a split tab moves that pane
back out to a fresh tab and restores its label. `reverse` is a plain pane swap.

The guest is tracked by `terminal_id`, not `pane_id` — pane ids compact when
panes close, terminal ids don't. So the pairing survives you closing other
things.

## Limits

- **Two, and only two.** `on` offers single-pane tabs only, and refuses if your
  tab is already yoked. That's the point of the name.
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
has no renderer. So this plugin declares it, and the entries appear for free if
that ever lands.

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
