# roadmap

Getting yoke into the tab right-click menu, where Chrome puts it, without
waiting on upstream.

**Status: shipped and running.** Phases 0–2 are done. What remains is keeping
the patch alive across releases, and deleting it if upstream ever lands its own.

## What we know

- herdr is **Apache-2.0** as of v0.8.0 (relicensed from AGPL). Fork, patch, run,
  redistribute — all fine.
- herdr is Rust, but **not pure Rust to build**. It vendors `libghostty-vt` and
  compiles it with **zig**, pinned to **0.15.2** (`minimum_zig_version` in
  `vendor/libghostty-vt/build.zig.zon`, and what their CI installs). Fedora ships
  zig 0.16.0, which will not build a 0.15-era `build.zig`.
  `build.rs` reads a `ZIG` env var, so the pinned toolchain lives out of the way:

  ```sh
  ~/.local/lib/zig-0.15.2/zig          # ziglang.org tarball, sha256 verified
  ```

  Not a system package — a build-time pin for one repo, re-checked whenever
  upstream bumps `minimum_zig_version`. `sync-herdr` checks it every run.
- herdr also pins **Rust 1.96.1** in `rust-toolchain.toml`, and rustup resolves
  that from the **working directory**. Building with `--manifest-path` from
  elsewhere silently uses your default toolchain. Always `cd` into the repo.
- Release cadence is roughly **every 1–2 weeks** stable, previews in between.
  Call it ~25 syncs a year.
- **Upstream's test suite is not green on its own.** Some tests are
  order-dependent and fail in a full run while passing alone. A gate demanding
  zero failures would block forever, so the gate compares against the same tag
  built without the patch and fails only on *new* names.
- Several `update::` tests assert `!stdin().is_terminal()` and panic while
  holding a global env mutex, poisoning it for everything after. Run the suite
  from a real terminal without `</dev/null` and one cause becomes five failures.
- `CONTRIBUTING.md` is strict: issues are bugs only, features need maintainer
  alignment through a Discussion first, non-maintainer PRs must be titled
  `fix: ...` and stay under an automated size budget. Four separate requests for
  plugin actions in context menus (#1511, #1671, #1776, #1830) were closed as
  not-planned. Discussion #1672 is open with 4 upvotes.

**Read that last point honestly: the official fix may never come.** Plan the fork
as permanent and treat an upstream landing as a bonus.

## Phase 0 — decouple the public release ✅

yoke works on stock herdr via keybindings alone. Nothing about shipping it
depends on the fork; the fork only buys the right-click entry point.

- [x] `dgnsrekt/herdr-yoke`, public, topic `herdr-plugin` (what the marketplace indexes)

## Phase 1 — fork and patch ✅

```
dgnsrekt/herdr           fork of herdrdev/herdr
  master                 tracks upstream, never edited
  yoke-menu              exactly ONE commit, rebased onto each release tag
```

One commit, not a merge history. Rebasing a single commit onto a tag is a
two-minute operation and conflicts point straight at what upstream changed.

The patch as built (+434/−13, 9 files) — note it does **not** change `items()`,
which was the original plan. Leaving that signature alone means every existing
menu test still asserts against the built-in lists untouched:

- `src/app/state.rs` — `plugin_menu_actions()` (enabled actions whose `contexts`
  match the menu) and `context_menu_entries()` (built-ins, then those).
- `src/ui/menus.rs`, `src/app/input/mouse.rs` — render, hit-testing, and sizing
  read the combined list.
- `src/app/input/modal.rs` — any index past `items().len()` dispatches to the
  plugin, focusing the clicked target first so the plugin sees the tab you
  right-clicked, and reporting `context_menu` as the invocation source.
- `src/api/schema/plugins.rs`, `src/app/api/plugins/manifest.rs` — the optional
  `when` precondition (`single_pane` / `split_panes`), parsed like `contexts`
  and evaluated in `plugin_menu_actions` against the clicked tab's pane count.

Because `PluginActionContext` already ships as
`global | workspace | tab | pane | selection`, one patch lights up all five.

**The patch never touches `docs/next/api/herdr-api.schema.json`.** `when` is
`#[schemars(skip)]` and `PluginActionCondition` derives no `JsonSchema`, so that
generated artifact stays byte-identical and the drift test passes with no
regeneration. Upstream rewrites that file on any schema change of their own;
staying out of it removes a conflict from every future rebase — and, worse than a
conflict, a stale copy would fail the drift test on our side only, which the gate
reads as a regression and refuses to install.

Two traps worth remembering when this gets rebased:

- `Workspace` derefs to the **active** tab, so `ws.layout.pane_count()` silently
  answers for the wrong tab. Go through `ws.tabs.get(tab_idx)`. There is a
  regression test (`condition_reads_the_clicked_tab_not_the_active_one`) that
  fails if someone "simplifies" it back.
- Test fixtures are built with `serde_json::from_value`, deliberately — a struct
  literal breaks every time upstream adds a field, and this patch is rebased onto
  every release.

## Phase 2 — sync on each release ✅

`bin/sync-herdr`, three subcommands split along the line that matters — `apply`
only touches a file on disk, `handoff` is the one that replaces the live server:

```sh
sync-herdr check      # newer release than the one we built? notify. silent otherwise.
sync-herdr apply      # rebase, build, gate, install — session untouched
sync-herdr handoff    # swap the running server to it, live, no restart
```

`check` goes on a timer. One crontab line, no unit files:

```
0 9 * * * ~/Development/herdr-plugins/herdr-yoke/bin/sync-herdr check
```

### The restart isn't necessary

The original plan here was wrong, and it's worth recording why.

`herdr update --handoff` hands a running session to a new binary without killing
panes — but `update` only ever installs **upstream's release**, and it no-ops if
the version on PATH already matches. A locally built binary reporting the same
version gets `already up to date`.

The handoff itself, though, is a plain API method: **`server.live_handoff`**,
and it takes an **`import_exe`** parameter. Calling it directly over the socket
is how a patched build takes over a live server. Verified in anger: 44 panes,
15 workspaces, 34 agents, swapped with nothing dropped and no reattach.

So the earlier warning — *"swapping the binary means stopping the server, and
that kills every pane"* — only applies across a **protocol change**. Same
protocol, `live_handoff` is free.

Across a protocol bump (0.7.5→0.8.0 was 17→19), do the stock upgrade first with
upstream's own path, and keep it separate from the patch so a bad restart has
one suspect instead of two:

```sh
cp ~/.local/share/herdr-yoke/herdr-<old> ~/.local/bin/herdr.new && mv -f ~/.local/bin/herdr.new ~/.local/bin/herdr
herdr --version          # must report the OLD version or update no-ops
herdr update --handoff   # upstream's release, upstream's handoff
sync-herdr apply && sync-herdr handoff   # then the patch on top
```

Before any of that, back up the thing that actually hurts to lose — not the
binary, the session:

```sh
cp ~/.config/herdr/session.json ~/.config/herdr/session.json.<version>
```

28KB describing every workspace and pane. A release can migrate its format, and
a rollback may not be able to read the new one.

### Traps this script exists to avoid

Every one of these failed **silently** — build finishes, nothing installed, exit 0:

- `[ -z "$x" ] && return 0` aborts the whole script under `set -e` when `x` is
  non-empty, which is exactly the interesting case.
- `cargo test` exits non-zero on failures and `grep` on no matches, so `pipefail`
  killed the run inside a command substitution.
- `run_tests` checks out the stock tag to compare, leaving `target/` full of
  **unpatched** artifacts. Install shipped upstream's binary and reported
  success. Now it rebuilds after the comparison and `cmp`s the installed file
  against the build before recording the tag.
- `install(1)` truncates in place and hits `ETXTBSY` against a running binary.
  Write beside it and `mv`.

## Phase 3 — port to the official fix

If upstream ever lands it:

- [ ] drop the patch commit, delete `yoke-menu`, reinstall stock herdr
- [ ] bump `min_herdr_version` in `herdr-plugin.toml`

The plugin itself needs **no changes** — it already declares
`contexts = ["tab", "workspace"]`, which is what the official fix would consume.
That's the whole reason it's declared now.

## Resolved

- ~~"Unyoke" and "Reverse" appear on every tab~~ — the patch now carries an
  optional `when` precondition on plugin actions (`single_pane` / `split_panes`),
  checked against the pane count of the tab you right-clicked. One item on an
  unsplit tab, the other two on a split one, never both sets. Generic: herdr
  knows nothing about yoke.
- ~~Menu order is alphabetical~~ — moot. The two states are disjoint now, and
  id-sort happens to give "Unyoke" above "Reverse yoked views", matching Chrome.

## Known rough edges

- **A hand-split tab counts as yoked**, because the gate is pane count, not yoke
  ownership. Both commands work there; only the labels presume. Tracking true
  ownership would need the plugin to report managed tabs back to herdr — new API
  surface on both sides, plus state that can drift. Deliberately not done.
- **`split_panes` means two *or more***, but `off`/`reverse` require exactly two.
  A 3-pane tab offers "Unyoke" and then declines with a toast.
- **The picker must be a `popup`, never an `overlay`.** An overlay joins the tab
  as a real pane, so `yoke on` counts itself as the second pane and refuses
  before anything draws. Don't pass `--placement` and override the manifest.
- **herdr's suite has order-dependent tests.** The gate diffs one run against one
  baseline run, so a flake looks like a regression — it re-runs each suspect
  alone before accusing the patch. Without that it false-alarms on most syncs.

## Risks worth naming

| Risk | Cost |
|---|---|
| Upstream never lands it | fork is permanent, ~25 rebases/year |
| Upstream refactors the menu code | conflicts; small surface, but real |
| Protocol bump between releases | stock upgrade first, then the patch; two steps |
| Upstream bumps `minimum_zig_version` | re-pin the zig tarball before the build works |
| Our patch diverges from theirs | if they land a different shape, Phase 3 is a rewrite, not a delete |

## Not doing

- No PR upstream for now. `CONTRIBUTING.md` requires maintainer alignment via
  Discussion before a feature PR, and #1672 already carries the request.
- No fifth issue. The bot auto-closes them.
- No `[update] version_check = false`. The earlier plan said to disable update
  checks and never run `herdr update`; with `live_handoff` doing the swap and
  `update` no-opping on a matching version, there's nothing to defend against —
  and the check is how you learn a release shipped.
