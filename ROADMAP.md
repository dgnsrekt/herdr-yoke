# roadmap

Getting yoke into the tab right-click menu, where Chrome puts it, without
waiting on upstream.

## What we know

- herdr is **Apache-2.0** as of v0.8.0 (relicensed from AGPL). Fork, patch, run,
  redistribute — all fine.
- herdr is **pure Rust**, no C toolchain in `Cargo.toml`. `cargo build --release`
  should just work. Rust 1.96 is already on the box.
- **v0.8.0 shipped 2026-08-03. We're on 0.7.5.** Already one release behind, so
  the patch gets written against `v0.8.0`, not against what's installed.
- Release cadence is roughly **every 1–2 weeks** stable, previews in between.
  Call it ~25 syncs a year.
- `CONTRIBUTING.md` is strict: issues are bugs only, features need maintainer
  alignment through a Discussion first, non-maintainer PRs must be titled
  `fix: ...` and stay under an automated size budget. Four separate requests for
  plugin actions in context menus (#1511, #1671, #1776, #1830) were closed as
  not-planned. Discussion #1672 is open with 4 upvotes.

**Read that last point honestly: the official fix may never come.** Plan the fork
as permanent and treat an upstream landing as a bonus.

## Phase 0 — decouple the public release

yoke works on stock herdr **today** via keybindings. Nothing about shipping it
depends on the fork.

- [ ] `gh repo create dgnsrekt/herdr-yoke`, topic `herdr-plugin` (that's what the
      marketplace indexes)
- [ ] verify `herdr plugin install dgnsrekt/herdr-yoke` on a clean path

Do this first. The fork is a personal nicety; the plugin is the product.

## Phase 1 — fork and patch

```
dgnsrekt/herdr           fork of herdrdev/herdr
  master                 tracks upstream, never edited
  yoke-menu              exactly ONE commit, rebased onto each release tag
```

One commit, not a merge history. Rebasing a single commit onto a tag is a
two-minute operation and conflicts point straight at what upstream changed.

The patch, scoped as tightly as possible:

- `src/app/state.rs` — `ContextMenuState::items()` returns
  `Vec<Cow<'static, str>>` instead of `&'static [&'static str]`; append plugin
  actions whose `contexts` match the open menu's kind.
- `src/app/input/modal.rs` — indices past the static length dispatch to
  `plugin.action.invoke`, carrying the menu's own context (`tab_idx` → `tab_id`).
- ~8 call sites use `.items()`, several with `.copied()` → `.cloned()`.

Because `PluginActionContext` already ships as
`global | workspace | tab | pane | selection`, one patch lights up all five.

Then:

- [ ] `cargo build --release`, install to `~/.local/bin/herdr`
- [ ] set `[update] version_check = false` in `config.toml` so herdr stops
      checking herdr.dev and never offers to overwrite our build
- [ ] **never run `herdr update`** — it replaces the binary with upstream's

## Phase 2 — sync on each release

`bin/sync-herdr`, one script:

```
fetch upstream tags
newest tag == recorded tag?  → exit 0, silently
rebase yoke-menu onto the new tag
cargo build --release
run checks, install, record the tag
```

Run it **notify-only** on a systemd user timer, daily. It reports; you apply by
hand:

```sh
herdr notification show "herdr v0.8.1" --body "yoke-menu needs a rebase" --sound request
```

Notify-only, not auto-apply, for one reason: **swapping the binary means
stopping the server, and stopping the server kills every pane process** unless
live handoff works. That's not something a timer should do to you at 3am while
agents are running. `herdr update --handoff` exists for exactly this, but it
downloads upstream's binary, so it's not a path we can use.

Plan binary swaps for when the session is quiet.

## Phase 3 — port to the official fix

If upstream ever lands it:

- [ ] drop the patch commit, delete `yoke-menu`, reinstall stock herdr
- [ ] re-enable `version_check`
- [ ] bump `min_herdr_version` in `herdr-plugin.toml`

The plugin itself needs **no changes** — it already declares
`contexts = ["tab", "workspace"]`, which is what the official fix would consume.
That's the whole reason it's declared now.

## Risks worth naming

| Risk | Cost |
|---|---|
| Upstream never lands it | fork is permanent, ~25 rebases/year |
| Upstream refactors the menu code | conflicts; small surface, but real |
| Binary swap kills running agents | plan it, don't automate it |
| Our patch diverges from theirs | if they land a different shape, Phase 3 is a rewrite, not a delete |

## Not doing

- No PR upstream for now. `CONTRIBUTING.md` requires maintainer alignment via
  Discussion before a feature PR, and #1672 already carries the request.
- No fifth issue. The bot auto-closes them.
