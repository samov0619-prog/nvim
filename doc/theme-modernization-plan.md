# Theme and visual clarity plan

Status (2026-12-30): the user applied Kitty settings on Linux and macOS and
accepted the new default in real projects and plugins. Keep the current light
palette. Native terminal switching is implemented; see stage 3 for coverage.

## Current controls

- `:ThemeProfile` reports the active profile, mode and mode source.
  `:ThemeProfile baseline` restores the old look and diagnostic display;
  `:ThemeProfile candidate` returns to the new one. For a separate baseline
  process run `nvim --cmd "let g:theme_profile='baseline'"`.
- Candidate: errors have red undercurls, signs and grey inline messages.
  Warnings, info and hints retain signs. `Space dw` toggles warning text for
  this process, initially off. `Space dd` toggles all diagnostics. `Ctrl-W d`
  opens details. End-of-line `¬` stays visible.
- `lua/config/theme/palettes.lua` owns Sonokai overrides and local UI colors;
  `lua/config/theme/init.lua` applies profiles and groups. Diagnostic visibility
  lives in `lua/config/diagnostic-display.lua`. Kitty selects the terminal
  background; Neovim's TUI detects it on startup and on changes. `ColorSchemePre`
  reads `vim.o.background` on each Sonokai load. No extra detector or mode file
  is needed by Neovim. Avoid setting `background` explicitly in startup config.
- See `tests/fixtures/theme/README.md` for the isolated visual check and samples.
  The selected Kitty settings are **12 pt, 120% cell height, 4 pt padding**.
  Linux keeps NotoSansM Nerd Font Mono and its symbol maps; the standalone Mac
  config keeps Noto Sans Mono. The user deployed the settings separately.

## Goal and agreed direction

Make code and mistakes easier to read, taking WebStorm's visual hierarchy and
spacing as references without copying its interface or losing Neovim's minimalism.
Keep Sonokai and its successful dark syntax highlighting. Explore a deeper,
neutral, nearly black background inspired by OpenCode, not OpenCode's syntax map.

Requirements:

- Preserve both the current dark appearance and the custom light appearance as
  accessible comparison references before changing them.
- Preserve Sonokai's diversity, assignment of colors to code elements, and useful
  styles. Do not globally desaturate or darken syntax colors.
- Make actual errors stand out against a quieter normal editing state.
- Add breathing room without blindly increasing the font or maximizing line count.
- Keep syntax, diagnostics, diffs, plugin surfaces and mode switching coherent.
- Use Kitty as the supported terminal and source of automatic light/dark state.
  Neovide support is not required for this work.
- Make the ownership of theme colors explicit, including colors currently inside
  individual plugin/config modules.

Non-goals: replacing Sonokai, building a theme engine, adding decoration plugins,
changing language servers/parsers/provider policies, replacing accepted float
borders, rewriting plugin internals, or changing unrelated behavior.

## Baseline, scope and permissions

The Neovim checkout was clean before this plan was added. Its starting revision is
`e8834cb3cdae861e849811906731210b57da91f4` on `main` (three local commits ahead of
the locally recorded upstream). This is the reference, not `origin/main`.
Record a fresh revision/status before implementation and account for later edits.

Relevant repositories:

- `/home/samov/.config/nvim`: theme profiles, shared palette, diagnostics and tests.
- `/home/samov/nix-config`: scoped Kitty settings and their documentation/tests.
  This checkout already has unrelated modified/untracked files; preserve them.
- `/home/samov/dev/experiments/ws-nvim-lab`: existing frontend repros may be used
  as additional read-only examples, not modified or treated as passing typechecks.

Use a dedicated feature branch for implementation, after explicit branch/checkout
approval and inspection of the user's branch/commit naming style. Do not create a
branch merely to write this plan. Cross-repository changes need separate scope
tracking. Do not stash, discard, integrate, or rewrite existing work. Do not run
remote Git operations. Commits require a separate explicit request.

## Comparison design: baseline and candidate

Use two small appearance profiles in the same config, not branch switching for
every visual comparison:

| Profile | Purpose |
| --- | --- |
| `baseline` | Frozen current palette and presentation, including diagnostic visibility |
| `candidate` | The proposed appearance, changed in individually testable stages |

- Provide a small public-API user command,
  `:ThemeProfile baseline` / `:ThemeProfile candidate`, with completion and a way
  to inspect the current profile, mode and mode source. Keep the control
  unobtrusive; no permanent new panel or toolbar.
- A profile applies to the whole Neovim process, not one split/tab. Switching must
  update loaded plugins and restore profile-owned options without touching code,
  cursor, views, diagnostics data, Git state or session layout.
- Support selecting a profile at process startup for side-by-side comparison.
  Default to `baseline` until the user accepts `candidate`; do not persist an
  experimental selection automatically.
- Light/dark mode and baseline/candidate profile are separate axes. All four
  combinations must be supported and testable.
- The baseline freezes visible behavior, not a permanent duplicate of the entire
  config. Shared plumbing is allowed only after comparison against captured
  original results. Do not silently redefine the baseline to match a refactor.
- Keep the original revision and captured expectations as independent references:
  comparing two profiles that share a new bug is not sufficient verification.
- Compare Kitty geometry in separate test OS windows using supported launch
  overrides. In-editor profile switching cannot change font metrics or padding.
  Preserve normal Fish configuration, history, environment and HOME/XDG paths.
- Compare the same file, cursor, viewport, font, window size and wrap policy.
  Record deliberate exceptions, such as the sticky header in WebStorm.

The current mode detector may remain available during migration. Do not run old
and new detectors concurrently so they compete to select a mode. Any temporary
fallback needs one owner, a clear reason and a removal condition.

## Proposed architecture

Keep a thin layer around supported Sonokai settings and native Neovim APIs. No DSL,
palette generator, plugin discovery framework or new runtime theme dependency.

Suggested ownership (final filenames can follow implementation needs):

| Location | Owns |
| --- | --- |
| `lua/config/theme/init.lua` | Profile selection, mode state and idempotent lifecycle |
| `lua/config/theme/palettes.lua` | Baseline/candidate colors and named UI roles for both modes |
| `lua/config/theme/groups.lua` | Local highlight definitions and links consuming those roles |
| `lua/plugins/themes.lua` | Sonokai declaration and thin startup wiring |
| Existing diagnostic configuration | Profile-specific visibility, not diagnostic production |
| Existing plugin/config modules | Behavior/layout and documented highlight references |

Keep Sonokai's syntax palette and mapping intact initially. Name local UI roles by
meaning: surface, border, muted text, diff line/word backgrounds, merge states,
completion marker and statusline accents. Preserve intentionally distinct colors
instead of forcing every role onto one generic accent.

Move presentation literals from theme-related plugin/config code into this explicit
palette where appropriate. Prefer existing highlight links and deriving colors
from standard groups when that already gives a correct result. Do not relocate
unrelated content colors, generated file icons or domain-specific colors merely
because they are HEX literals. Do not build a cross-application theme generator;
document the small Neovim/Kitty surface correspondences instead.

Use `ColorSchemePre` to prepare Sonokai overrides before loading, and native
`ColorScheme` refreshes for local/plugin presentation. Keep one owner per local
group and a documented update order; avoid recursive colorscheme reloads, stale
Lua module caches, duplicate autocmds and behavior that depends on the active diff
window. Preserve necessary existing fixes until their removal conditions are met.

## Implementation sequence and acceptance gates

### 1. Capture the original appearance

- [ ] Record versions, Git revision, Sonokai revision, relevant options, effective
  palette, terminal geometry and available language/plugin integrations.
- [ ] Capture representative dark/light screenshots and effective highlight data
  before moving code. Preserve links plus resolved `fg`, `bg`, `sp` and styles;
  normalize generated/session-specific groups rather than copying all of them.
- [ ] Cover ordinary editing, search/selection, diagnostics, floats, completion,
  statusline, diff and merge views, including late-loaded plugins.
- [ ] Reuse the supplied screenshots as motivation, not the sole baseline.
  They were taken on macOS; local Linux captures are separate evidence.

Gate: original references exist, their coverage/limitations are recorded, and
returning to the original appearance does not require destructive Git operations.

### 2. Extract shared presentation and implement A/B selection

- [x] Capture the original groups and compare the extracted baseline against
  both references. The accepted trial determined the candidate differences.
- [x] Centralize relevant colors from `themes.lua`, `float-style`, completion,
  Diffview presentation, merge-preview visuals, markdown zebra and lualine.
  Keep existing behavior modules and accepted border/diff fixes intact.
- [x] Ensure lualine keeps its intended Sonokai integration and refreshes on
  profile/mode changes; do not accidentally replace it with generated defaults.
- [ ] Test repeated profile switching before/after plugin loading, in normal and
  diff windows. Check no leakage of `winhighlight`, spell, cursor-line or options.

Gate: palette extraction and A/B switching preserve the captured visual contracts.
Any discrepancy is explained and fixed before aesthetic changes.

### 3. Use native Kitty-driven light/dark switching

- [x] Verify Kitty's existing automatic light/dark theme files and desktop-mode
  integration independently on Linux and macOS; use the installed versions.
- [x] Let Neovim's native terminal notifications and background query drive
  `background`, which reloads Sonokai with the selected profile's palette.
- [x] Retire the per-Neovim `dark-notify`/theme-file watcher after confirming
  native terminal signals. Preserve the shared system file and scripts.
- [x] Make `background` reflect the actual light/dark palette. Retain existing
  defensive appearance fixes until their behavior is verified in the new path.
- [ ] Handle startup and an ordinary colorscheme reload consistently, with no
  stuck mode, duplicate reload storm or plugin-specific stale surfaces.

Gate: startup in either mode and repeated OS dark/light transitions work for both
profiles on the target systems, including from an open diff/merge/picker view.
Terminal protocol support alone does not count as a live integration test.

Evidence: the user confirmed macOS light startup and `:set background?` tracking
both OS transitions with the preceding config. On Linux, isolated Kitty 0.49.1
with Neovim 0.12.4 and the new theme wiring passed both initial colors and
round trips in both profiles (including `diff`), one reload per transition.
This exercised Kitty `set-colors`, not an automated desktop preference change.
After syncing, check the normal configuration in a fresh process on both systems:
switch the OS theme and back, run `:ThemeProfile` after each switch, and verify
the reported mode and visible backgrounds agree, including in an open plugin.

### 4. Establish a quieter diagnostic hierarchy

- [x] Keep all existing diagnostic producers and their severities unchanged.
- [x] Give errors strong, distinguishable underlines/signs and severity priority.
  Keep warning/formatting information available without whole-block underlines or
  permanent inline messages; show details through existing navigation/floats.
- [x] After the initial quiet trial, the user requested inline errors by default
  and opt-in warning text via `Space dw`. Retain the existing diagnostic float.
- [ ] Keep spelling enabled/available where useful, but compare an explicitly
  quieter spelling style so comment typos do not resemble code errors.
- [x] Keep end-of-line markers and trailing whitespace/tab indicators by request.
- [ ] Baseline must restore the original display policy without clearing stored
  diagnostics or enabling namespaces/buffers that the user disabled.

Gate: an intact example looks calm; deleting one closing brace produces a clear
error signal. Restoring it clears the new errors. Warning/hint details remain
accessible. Exact diagnostic counts/locations are not hardcoded across servers.

### 5. Deepen the dark background without replacing syntax

- [x] User selected Near Black (`#0a0a0a`, `#141414`, `#1e1e1e`) over the
  original and Graphite in the first Linux trial.
- [ ] Preserve Sonokai's original dark syntax colors, assignments and styles.
  Adjust syntax only for a demonstrated problem and with a recorded exception.
- [ ] Coordinate cursor line, inactive windows, statusline, menus, floats,
  selections, search, folds and terminal edges; avoid leftover bright slabs.
- [ ] Evaluate more readable neutral punctuation separately. Treat it as an
  intentional syntax exception, not an unnoticed consequence of palette changes.
- [ ] Keep diff line and word layers, merge states, diagnostic highlights and
  completion markers distinct and readable on the darker surfaces.

Gate: syntax diversity is preserved, UI surfaces remain distinguishable, and
active text/search/diff/diagnostic states are readable in real use.

### 6. Tune spacing and the light theme separately

- [x] Compared 14 pt at 100% and 120%, then 14 pt at 100% vs 12 pt at 120%.
  User chose 12 pt at 120%. Confirm on macOS after the separate Kitty handoff.
- [ ] Independently compare modest padding changes (roughly 8–12 pt horizontal
  as a starting experiment). Evaluate internal Neovim gutters/panels separately.
- [ ] Record both source lines and display rows: wrapping can consume space even
  when line spacing is tight. Do not globally change wrap policy merely to win
  a screenshot comparison or conceal a regression.
- [ ] Check glyphs, undercurls, borders, Powerline separators, cursor/mouse
  alignment, terminal tabs/splits and shell usability before accepting geometry.
- [ ] Preserve light syntax initially. Trial individual hue/saturation/lightness
  changes only if adjacent code categories remain distinguishable; a higher
  contrast ratio against white alone is not sufficient.
- [ ] Prefer terminal geometry overrides for trials. Automatic Kitty theme files
  can override color launch options; validate any terminal color trials through
  its documented mechanisms rather than assuming CLI colors take precedence.
- [ ] Integrate accepted settings into the Nix Kitty module only after comparison.
  Do not modify active terminal instances or deploy a Nix generation silently.

Gate: the user accepts comfort and clarity, not just higher density. No damaged
terminal UI and no loss of color discrimination in either mode.

### 7. Accept, document and retire migration scaffolding

- [ ] Finish the coverage matrices below; record passes, intentional differences,
  unavailable checks and remaining issues honestly.
- [x] User explicitly selected candidate as the default; retain baseline.
- [ ] Document actual profile/startup commands, ownership, OS-switch behavior,
  accepted Kitty values and the route back to baseline.
- [ ] Remove obsolete detector code only after its replacement gate passes.
  Retain the baseline comparison profile until the user agrees it is no longer
  useful. No automatic deletion of evidence or history.
- [ ] Commit or deployment only on separate explicit request/approval.

## Reproducible example corpus

Add a small documented corpus under `tests/fixtures/theme/`, with a coverage index.
Prefer existing fixtures/real examples when suitable; do not add a new application,
dependency stack or server just to display colors. Deliberately invalid cases are
clearly labelled and isolated from valid fixtures.

| Coverage | Representative examples |
| --- | --- |
| JS / TypeScript | Vanilla DOM code, modules, classes, properties, methods, types, generics, unions, async/await, strings/templates/regex, comments and punctuation |
| JSX / TSX | Component tags vs variables/types, props, expressions, fragments, generics and embedded JS/TS; test both JS JSX and TypeScript TSX |
| Vue | Existing Vue 2 and Vue 3 paths, template directives/components, script TS/JS and scoped style/injections; do not change provider profiles |
| HTML / CSS / SCSS | Plain HTML without a framework, attributes/entities, selectors, variables, nesting, units and embedded content |
| JSON / JSONC / JSON5 | Keys vs values, comments where supported, booleans/null/numbers and escapes |
| Rust / Python / PHP | Common declarations, types, imports, methods, strings, attributes/decorators/macros and comments; PHPDoc and mixed content where supported |
| Configuration / backend | Nix, Lua, Vimscript/vimdoc/query, Bash, SQL, Dockerfile, YAML, TOML, XML, SSH config and HTTP |
| Other installed languages | Go plus gomod/gosum, Java, and any additional filetypes found during the initial inventory |
| Text / Git | Markdown headings/code fences/tables/links/tasks, Mermaid, plain text, diff/patch, gitcommit, gitconfig, gitignore and gitrebase |

Include valid code, the missing-closing-brace incident, a type error, a warning,
an unused-symbol hint, spelling, formatting-only differences and long lines.
Include a small diff with additions/deletions and intraline edits, plus a disposable
merge/conflict scenario. Never manufacture a merge in the user's live repository.

Every case states what should be distinguishable. Test syntax-only rendering first,
then actual available LSP semantic highlighting. Synthetic diagnostics verify UI
policy deterministically; they are not evidence that a real server detected a bug.
Record missing parsers/servers instead of installing them automatically.

## Plugin and interface coverage

For each applicable row, check both modes and profiles, then switch after opening
the view. Verify return to an ordinary buffer as well as the plugin view itself.

| Area | Required states |
| --- | --- |
| Native UI | Active/inactive split, gutter/signs, cursor/matching brackets, search, visual selection, folds, messages, command line and embedded terminal |
| LSP and diagnostics | Hover, signature, references, diagnostic float, error/warn/hint/unused/deprecated states |
| Blink | Matching/selected items, kinds, menu/docs borders, ghost text and existing completion-availability marker |
| FzfLua | Picker, file preview, command palette and selection; native/external preview where configured |
| MiniFiles / NvimTree | Active/inactive columns/tree, modified state, titles, icons, popup/help and existing known border exceptions |
| Lualine | Modes, active/inactive sections, filename/branch, diagnostics, diff and progress, tabs/winbar and merge labels |
| Gitsigns / blame | Added/changed/deleted signs, hunk/blame presentation and accepted popup limitations |
| Diffview | File panel, history, both panes, cursor line, line/word diff, added text, readonly review, open/close and theme switching |
| Merge preview | Pane labels, pending/resolved focus, line/word ranges, gutter/separators, help and restoration on exit |
| Markdown / Mermaid | Rendered and raw text, code fences, table stripes, viewport behavior and themed image rendering when available |
| Other installed UI | Lazy/Mason without installs, UFO preview, trainer/help, DAP View existing UI without starting a debug target, log highlighting and other presentation integrations found during inventory |

## Verification rules and evidence

- Add focused local tests for palette/profile completeness, highlight links/styles,
  intentional-difference allowlists, late plugin loading and repeated switching.
  Compare candidate against captured original expectations, not only itself.
- For the extraction stage expect no unexplained visual changes. Later stages
  must allowlist purposeful changes, keeping original dark syntax assignments
  protected except for explicitly accepted exceptions.
- Extend/reuse relevant existing tests: `float-style.lua`, `completion.lua`,
  `command-palette-ui.lua`, `statuscolumn.lua`, `markdown.lua`,
  `markdown-viewport.lua`, `diffview-updates.lua`, `merge-preview-scroll.lua` and
  `mermaid-preview.lua`, according to their actual setup/cost. Inspect each before
  running; not every existing test is a small static check.
- Reuse language infrastructure (`ts-toolchain`, `ts-vue-lsp`, Python/Rust tests)
  without changing provider policy. Real LSP checks depend on available toolchains;
  Rust save/check paths can invoke Cargo/Clippy and must not run accidentally.
- No project builds, parser compilation, package installs, debug targets, Nix
  evaluation/build/activation or resource-intensive checks without explicit
  command/scope approval. No automatic server-driven build as a test side effect.
- Headless tests do not establish font rendering, perceived comfort, OS/Kitty
  integration or macOS behavior. User visual acceptance remains necessary.
- Store reproducible fixtures/tests in the project. Store accepted screenshots
  and small normalized reference data in an agreed durable evidence location,
  not Downloads or `/tmp` as the only copy. Do not copy private business code
  into transferable artifacts; use sanitized examples.

## Current progress

- [x] Agree on Sonokai retention, dark syntax preservation, Kitty integration,
  no Neovide requirement, shared palette ownership and staged comparison.
- [x] Write this plan and identify initial source locations/coverage.
- [x] Created `theme-clarity` from the local reference after approval. Captured
  68 normalized entries per mode before refactoring. The worktree also contained
  separate C tooling and keymap changes; these are not part of the theme work.
- [x] Passed `tests/theme-preview-check.lua`, `tests/float-style.lua`,
  `tests/completion.lua`, `tests/statuscolumn.lua`, `tests/keymap-cleanup.lua`
  with `nvim -n --headless -u NONE -i NONE -l <path>`, plus the `contract` case
  of `tests/markdown.lua`. Verified configured lualine's normal section on
  profile/mode changes with its Obsession dependency loaded. Checked syntax
  parsing and highlight captures on the 11 additional samples, not real LSP.
- [x] User accepted project and plugin appearance and applied Kitty settings on
  both devices. Further light palette changes are deferred by request.
- [ ] Confirm full-session OS switching with the updated configuration on both
  systems. The visual trial did not cover every individual matrix cell.
