# AGENTS.md

Context for coding agents working in this repo. Keep it current when you add or
move a module, script or convention.

## What this is

NixOS flake for two laptops (`laptop-amd`, `laptop-intel`). It builds
the NixOS system and, through Home Manager, the user environment: Umbriel (the
Wayland compositor), Quickshell (the whole desktop shell), foot, fish, Nixvim,
Firefox, Flatpaks. Migrated from the Arch dotfiles
(https://github.com/dcalonge/dotfiles). User-facing overview is `README.md`.

## Structure (dendritic pattern)

Every `.nix` file under `modules/` is a flake-parts module, auto-loaded by
import-tree (`./modules` in `flake.nix`). import-tree skips any path segment
starting with `_` (e.g. `_hardware-configuration.nix`, `theming/_palettes.nix`),
so those are pulled in explicitly with `import`/`imports`. Each file implements
one feature and adds to the shared aggregate modules in `flake.modules`:

| Module                                 | Folder                  | Meaning                                        |
| -------------------------------------- | ----------------------- | ---------------------------------------------- |
| `nixos.base`, `homeManager.base`       | `modules/base/`         | every machine                                  |
| `nixos.desktop`, `homeManager.desktop` | `modules/desktop/`      | graphical setup                                |
| `nixos.<host>`                         | `modules/hosts/<host>/` | one laptop; its HM overrides go in `home.nix`  |
| `nixvim.neovim`                        | `modules/base/neovim/`  | Nixvim, imported by `neovim.nix`               |

- `modules/user.nix` defines the flake-parts options `config.username`
  (`daniel`) and `config.flakeDir` (`/home/daniel/nixos-dotfiles`, derived from
  it). Use them; never hardcode the path or user.
- `modules/home-manager.nix`: importing `nixos.base`/`nixos.desktop` brings the
  matching `homeManager` module for the user. `flakeDir` is passed to Home
  Manager as `extraSpecialArgs`, so HM modules can take `{ flakeDir, ... }:`.
- `flake.modules.*` are the only way features are shared. Files get `config`
  and `inputs` as normal flake-parts module args; do not add `specialArgs`.
- A host lists exactly the modules its `configuration.nix` imports. A feature
  not wanted on every host gets its own module/folder and is listed only on
  the hosts that want it.
- `modules/checks.nix`: `nix flake check` builds `system.build.toplevel` per
  host (NixOS + HM + scripts + Nixvim) and runs `umbriel config validate` on
  the generated `umbriel/config.toml`.
- CI (`.github/workflows/check.yml`): `nix flake check` on push/PR and
  `nix fmt -- --check` over tracked `.nix` files. `.github/workflows/update.yml`:
  Mondays it runs `nix flake update`, checks both laptops, commits and pushes
  `flake.lock`. Do not bump `flake.lock` in unrelated changes; pull before
  pushing.

## Recipes

**New feature / setting.** New file in the folder of the module it belongs to,
returning `{ flake.modules.nixos.<module> = ...; flake.modules.homeManager.<module> = ...; }`.
Use the Home Manager `programs.<name>` module when one exists instead of hand
writing config. Check a key is valid by building/evaluating; an invalid Umbriel
key fails `umbriel config validate`.

**Packages.** User: `home.packages` in `modules/desktop/session.nix` (or the
feature's own HM module). System: `environment.systemPackages` in
`modules/base/packages.nix`. Flatpaks: `services.flatpak.packages` in
`modules/desktop/flatpak.nix`; they update through `nosu`/`SUPER+u`
(`update.onActivation = false`), and Flatpaks installed by hand are left alone.

**Scripts.** `modules/desktop/scripts/<name>.sh` (no shebang) + entry in
`scripts/scripts.nix` with its `runtimeInputs`. Note `bashOptions = [ ]` in
`scripts.nix`: `errexit`, `nounset` and `pipefail` are **off**, so check exit
codes yourself (`|| exit 1` as in `screenshot.sh`). `@flakeDir@` in the text is
replaced with `config.flakeDir`. `writeShellApplication` still runs shellcheck
at build time, so quote properly and avoid unused vars. Exposed as
`pkgs.dotfiles-scripts.<name>` and on the user `PATH`; keybinds in
`umbriel.nix` call them by store path. `updater.py` is the flake-update UI: the
`updater` wrapper runs it as the user and the `updater-root` wrapper is
launched through `pkexec` as a socket broker for the root-only steps (do not
invoke `updater-root` directly; it requires `PKEXEC_UID`).

**Quickshell (`modules/desktop/quickshell/shell/`, QML).**

- `shell.qml`: `popups` table maps `Ui.open` name -> `[file, place]` (`right`,
  `right-bare`, `top`, `middle`, `overlay`). Add a panel = one file in
  `panels/` using `widgets/Panel.qml` (`icon`, `title`, `meta`, `actions`,
  `keys`), a `handleKey(event)` for its own keys and a row in `popups`. A
  keybind opens it with `qs ipc call ui toggle <name>`.
- `widgets/`: shared UI (`Panel`, `Menu` fuzzel-like filter list, `Action`,
  `Toggle`, `Slider`, `Input`, `Tile`, `Entry`, `Tooltip`, `IconButton`, …).
  Reuse them; don't restyle ad hoc.
- `services/`: singletons (`Theme`, `Preferences`, `Ui`, `Displays`,
  `Wallpaper`, `Weather`, `Updates`, `Brightness`, `NotificationHistory`).
  `Ui.toggle/close/push/pop` navigate panels, `Ui.exec(cmd, done)` runs a
  command and captures stdout, `Ui.launch(cmd)` starts an app.
- `Theme.qml` is the only source of colours/fonts/sizes (`Theme.bg`, `fg`,
  `accent`, `error`, `fontSize`, `pad`, `scale`, `px`, `pxCeil`, `center`,
  `animFast`, `easeOut`, `direction(event)`, `activates(event)`). Colours come
  from `~/.config/quickshell/colors.json` written by matugen. Never hardcode
  colours or pixel sizes: use `Theme.scale()/px()` with the window's
  `devicePixelRatio` (see `Panel.qml`/`shell.qml`). `?` shows panel key help.
- `pragma ComponentBehavior: Bound` and `required property` on delegates.
  Panels must work from the keyboard (arrows/jk, Enter/Space, Esc; `Theme.activates`).
- The HM module (`quickshell.nix`) points `programs.quickshell.configs.default`
  at `shell/` with `mkOutOfStoreSymlink`, so edits there need no rebuild: run
  `systemctl --user restart quickshell.service` (`SUPER+SHIFT+b`), check logs
  with `journalctl --user -u quickshell`. The service env sets
  `QS_FLAKE_DIR`, `QS_ICON_THEME`, `QSG_RENDER_LOOP=basic`; commands run from
  the shell are found on the user `PATH` (or call them by store path as
  `umbriel.nix` does). `Ui.launch` wraps commands in a transient systemd user
  scope so they outlive Quickshell restarts.

**Umbriel (`modules/desktop/umbriel.nix`).** Keybinds, layout, window rules,
keyboard layout. `settings.include.optional.files` includes `colors.toml`
(matugen) and `monitors.toml` (Displays panel) which live in `~/.config/umbriel`.
Bindings call scripts/`qs ipc call …`; `locked` wraps bindings allowed on the
lock screen. Per-host overrides go in `modules/hosts/<host>/home.nix` under
`programs.umbriel.settings`.

**Theming (matugen).** `modules/desktop/theming/theming.nix` generates
`matugen/config.toml` from `matugenTargets` (template in
`matugen/templates/`, output path, optional `post_hook`). Colour files are not
Home Manager-managed so matugen can rewrite them; missed files are seeded at
activation from a build-time matugen run on the default wallpaper. App configs
are read-only and include/select the colour file (foot/zathura include it,
btop sets `color_theme = "matugen"`, Quickshell watches `colors.json`). To
theme another app: template + `matugenTargets` entry + include.
`_matugen-themes.nix` maps exact palettes in `_palettes.nix` to Material roles
for `matugen json`. `~/Pictures/walls` is a symlink to `theming/walls`, so
images added from the wallpaper panel land in the repo as untracked files
(`bing_daily.jpg` is ignored).

**Neovim (Nixvim).** Files in `modules/base/neovim/` add to
`flake.modules.nixvim.neovim`, imported by `neovim.nix` into
`programs.nixvim`. Enable plugins with `plugins.<name>.enable`, LSP servers
under `lsp.servers`, formatters/linters in `extraPackages` (e.g. `coding.nix`),
keymaps in `keymaps.nix`, options in `options.nix`. Everything comes from Nix
(no lazy.nvim/Mason). Colourscheme is `mini-matugen` driven by
`~/.config/nvim/lua/config/matugen-theme.yaml`.

**Hosts.** `modules/hosts/<host>/configuration.nix` defines
`flake.nixosConfigurations.<host>` and `flake.modules.nixos.<host>` (hardware
config import, hostname, microcode, GPU/VA-API, zram %, thermald). `home.nix`
holds per-laptop HM overrides under
`flake.modules.nixos.<host>.home-manager.users.${config.username}` (mpv hwdec,
Umbriel lid events). To add a host copy a folder and rename.
`_hardware-configuration.nix` is generated (`nixos-generate-config`) and must
be `git add`ed (flakes only see tracked files).

**Login/session.** tty1 skips login (`session.nix`), bash `profileExtra` execs
`start-umbriel`; Umbriel starts the session target running quickshell (also
polkit agent and lock), cliphist, udiskie. `doas` replaces `sudo` in the built
system (first switch on an existing install still uses `sudo`). `nos`=`nh os
switch`, `nhs`, `ns`, `nr` are fish abbreviations in `shell.nix`. `nosu` is
`git fetch` + `git merge --ff-only @{upstream}` + `nh os switch`: it advances
only when local `HEAD` is an ancestor of upstream and refuses divergent or
conflicting local work instead of discarding it.

## Conventions and gotchas

- Style: 2-space indent, `with pkgs;` only inside lists as the existing files
  do, module args as the repo has them (`{ config, inputs, ... }:`), options
  read via `config.username` / `config.flakeDir`. Use `lib.getExe`/`lib.getExe'`
  and `pkgs.formats.*` instead of hardcoded store paths or hand-written config
  strings.
- Format with `nix fmt` (nixfmt) before finishing; CI runs `nix fmt -- --check`
  over tracked `.nix` files. It does not touch QML, shell or Python files.
  In QML use `Quickshell.env("HOME")` (as `Theme.qml` does) instead of literal
  home paths.
- Build/eval check: `nix flake check` builds both hosts (slow but
  authoritative). Faster eval:
  `nix eval .#nixosConfigurations.laptop-amd.config.system.build.toplevel.drvPath`.
  Do not run `nixos-rebuild switch`/`nh os switch` on this machine unless
  asked; the user switches.
- Flakes only see git-tracked files: `git add` a new `.nix` file (and any new
  asset it reads) before evaluating, or the build ignores it.
- Generated files in `~/.config` are read-only store links (collisions are
  renamed `*.hm-backup` on first activation). Never tell the user to edit them;
  edit the Nix module. Prefer `programs.<name>` modules over `xdg.configFile`
  unless the file must be writable at runtime (matugen colours, `monitors.toml`).
  Activation scripts (`home.activation`) are only for runtime setup/seeding
  missing files, not for installing config.
- `stateVersion` is 26.05; don't bump. `nixpkgs` is nixos-unstable. Don't add
  overlays or `allowUnfree` for one package if a module option already covers it.
- Unknown/unfamiliar files may be the user's work in progress: read before
  changing, don't delete or rewrite unrelated code.
- `modules/base/opencode/AGENTS.md` is the user's _global_ opencode
  instructions (deployed to `~/.config/opencode/AGENTS.md`); this file is
  repo-local context. Keep the two separate.

## Git

- Do not commit, push, amend or rewrite history unless the user explicitly asks.
- Do not stage changes as a side effect of other work.
- Commit style: short imperative or area prefix, e.g. `flake.lock: Update`.
- Keep diffs minimal and scoped; no unrelated refactors or renames.
