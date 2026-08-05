# yoke

Yoke two tabs side by side. Chrome's split view, for [herdr](https://herdr.dev).

A yoke binds exactly two animals side by side to work as one. Same idea: pick a
second tab, it comes to sit next to this one. Unyoke and it goes back to being
its own tab, name intact.

herdr already has panes. What it doesn't have is a *pairing between two existing
tabs* — the thing Chrome's split view actually is. That's this.

```
yoke on        pick a tab, bring it alongside      (Chrome: "Add tab to new split view")
yoke reverse   swap which side is which            (Chrome: "Reverse views")
yoke off       send it back to its own tab         (Chrome: "Separate views")
```

## Install

```sh
herdr plugin install dgnsrekt/herdr-yoke
```

Needs `fzf` and `jq`.

## Keys

Add to `~/.config/herdr/config.toml`, then `herdr server reload-config`:

```toml
[[keys.command]]
key = "prefix+y"
type = "plugin_action"
command = "dgnsrekt.yoke.on"
description = "yoke a tab alongside"

[[keys.command]]
key = "prefix+alt+y"
type = "plugin_action"
command = "dgnsrekt.yoke.reverse"
description = "reverse yoked views"

[[keys.command]]
key = "prefix+alt+u"
type = "plugin_action"
command = "dgnsrekt.yoke.off"
description = "unyoke"
```

## Why not the right-click menu?

Chrome puts this in the tab context menu. herdr's tab menu is hardcoded in core
— `src/app/state.rs`:

```rust
ContextMenuKind::Tab { .. } => &["New tab", "Rename", "Close"],
```

`ContextMenuState::items()` returns `&'static [&'static str]`, and there are
zero plugin references anywhere in `src/ui/menus.rs` or `src/app/input/modal.rs`.
No plugin can reach that menu today.

herdr *does* already accept `contexts = ["tab"]` on a plugin action (it's in the
0.7.5 API schema: `global | workspace | tab | pane | selection`), so this
plugin declares it. The day herdr renders tab-context plugin actions in that
menu, yoke shows up there with no changes.

## What it does

`on` moves the chosen tab's pane into your tab as a 50/50 right split and
remembers where it came from. `off` moves it back out to a fresh tab and
restores the label. `reverse` is a plain pane swap.

The guest is tracked by `terminal_id`, not `pane_id` — pane ids compact when
panes close, terminal ids don't. So the pairing survives you closing other
things.

## Limits

- **Two, and only two.** `on` only offers single-pane tabs, and refuses if your
  tab is already yoked. That's the point of the name.
- **Same workspace only.** Cross-workspace yoking is possible (`pane move
  --workspace`) but the picker doesn't offer it yet.
- **Vertical only.** No orientation toggle. Chrome has one; add it when you want it.
- **The tab id changes on unyoke.** herdr drops the emptied tab, so `off`
  creates a new one and renames it. The label comes back; the id doesn't.
- **No right-click menu.** See above. Wants a herdr core change.
- **`on` opens the picker as an overlay pane** because a plugin action runs
  headless and fzf needs a tty. Overlay closes when you pick or hit Esc.

## Test

```sh
./yoke selftest
```

Covers the candidate filter and state paths without touching a live session.
The rest was verified by hand against a running herdr: yoke → reverse → unyoke
round-trips with the label restored.

## Prior art

Chromium calls this SxS. Worth reading if you want the full version:

- `components/tabs/public/split_tab_data.h` — the pairing object
- `chrome/browser/ui/tabs/tab_strip_model.h` — `AddToNewSplit`, `ReverseTabsInSplit`, `UpdateSplitRatio`
- `chrome/browser/ui/tabs/split_tab_menu_model.h` — the command set worth copying
- `chrome/browser/ui/views/frame/multi_contents_view.cc` — rendering
- `chrome/browser/resources/tab_search/split_view/app.ts` — their tab picker

First commit 2025-02-04, default-on in Chrome 145 (Feb 2026). A year, for
"put two things next to each other."
