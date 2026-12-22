# AGENTS.md

Context for coding agents working in this repo (`noctalia` branch). Keep it
current when you add or move a module, script or convention.

## What this is

NixOS flake for two laptops (`laptop-amd`, `laptop-intel`). It builds the NixOS
system and, through Home Manager, the user environment: Umbriel (the Wayland
compositor), Noctalia (the desktop shell), Luciole (file manager), Noctalia
Greeter on greetd, foot, fish, Nixvim, Firefox, Flatpaks. Migrated from the
Arch dotfiles (https://github.com/dcalonge/dotfiles). User-facing overview is
`README.md`.

This branch (`noctalia`) replaces the `main` branch's Quickshell shell and
matugen setup: Noctalia does the bar, panels, lock screen, clipboard,
screenshots and theming, and its official NixOS/Home Manager modules are used.
`main` has `quickshell/`, `theming/matugen/`, tty1 autologin and `mini-matugen`
for Neovim; none of that exists here. Don't mix the two when editing.

## Structure (dendritic pattern)

Every `.nix` file under `modules/` is a flake-parts module, auto-loaded by
import-tree (`./modules` in `flake.nix`). import-tree skips any path segment
starting with `_` (e.g. `_hardware-configuration.nix`), so those are pulled in
explicitly with `import`/`imports`. Each file implements one feature and adds
to the shared aggregate modules in `flake.modules`:

| Module | Folder | Meaning |
| --- | --- | --- |
| `nixos.base`, `homeManager.base` | `modules/base/` | every machine |
| `nixos.desktop`, `homeManager.desktop` | `modules/desktop/` | graphical setup |
| `nixos.<host>` | `modules/hosts/<host>/` | one laptop; its HM overrides go in `home.nix` |
| `nixvim.neovim` | `modules/base/neovim/` | Nixvim, imported by `neovim.nix` |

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
  the generated `umbriel/config.toml`. Noctalia's settings are not validated by
  a repo check; an invalid settings key can break `noctalia.service` at runtime
  (check with `journalctl --user -u noctalia`).
- CI (`.github/workflows/check.yml`): `nix flake check` on push/PR and
  `nix fmt -- --check` over tracked `.nix` files. `.github/workflows/update.yml`:
  Mondays it runs `nix flake update`, checks both laptops, commits and pushes
  `flake.lock`. Do not bump `flake.lock` in unrelated changes; pull before
  pushing.

## Recipes

**New feature / setting.** New file in the folder of the module it belongs to,
returning `{ flake.modules.nixos.<module> = ...; flake.modules.homeManager.<module> = ...; }`.
Use the Home Manager `programs.<name>` module when one exists instead of hand
writing config.

**Packages.** User: `home.packages` in `modules/desktop/session.nix` (or the
feature's own HM module). System: `environment.systemPackages` in
`modules/base/packages.nix`. Flatpaks: `services.flatpak.packages` in
`modules/desktop/flatpak.nix`; on this branch `update.onActivation = true`, so
they update on every switch.

**Scripts.** `modules/desktop/scripts/<name>.sh` (no shebang) + entry in
`scripts/scripts.nix` with its `runtimeInputs`. `bashOptions = [ ]` in
`scripts.nix`: `errexit`, `nounset` and `pipefail` are **off**, so check exit
codes yourself. `@flakeDir@` is replaced with `config.flakeDir`.
`writeShellApplication` still runs shellcheck at build time. Scripts are in
`home.packages` (user `PATH`) and, for the ones Noctalia plugins run
(`updates`, `updater`), in `programs.noctalia.extraPackages`.
- `updater` opens a floating foot (`foot -a foot-floating -e bash -c …`), does
  `git fetch` + `git reset --hard @{upstream}` (destroys local changes in the
  checkout) and either `nh os switch` or, if nothing changed, `flatpak update`.
- `updates` prints one line per pending item: `flake input: <name>` (inputs
  whose `flake.lock` hash differs from `@{upstream}`) and `flatpak: <app>`;
  exits non-zero when the fetch fails.
- `updater` needs `flatpak` on the floating foot's `PATH` (not in
  `runtimeInputs`; it comes from the system/user profile).

**Noctalia (`modules/desktop/noctalia.nix`).** Configured through the official
HM module (`inputs.noctalia.homeModules.default`): `programs.noctalia.settings`
becomes `~/.config/noctalia/config.toml`. Settings changed in Noctalia's own
settings window (`SUPER+i`) are written to `~/.local/state/noctalia/settings.toml`
and override the Nix defaults, so when the user reports a setting being ignored,
check that file first. Noctalia is the shell: bar (`bar.default` widgets),
`control_center`, `idle` (lock/suspend timeouts), `lockscreen`, `osd`, `shell`
(launcher, panels, screenshots, polkit agent, `launch_apps_as_systemd_services`),
`theme`, `wallpaper`, `widget`, `location`, `plugins`. `noctalia msg <cmd>` is
the IPC used by keybinds (`noctalia msg --help` lists commands, including
`settings-toggle`, `panel-toggle`, `screenshot-region`, `nightlight-toggle`,
`session lock-and-suspend`, `volume-up`, `media toggle`, `keyboard-layout-cycle`).
Restart with `systemctl --user restart noctalia.service` (`SUPER+SHIFT+b`).
Noctalia does not arrange monitors: configure them in
`programs.umbriel.settings.output` (per host in `hosts/<host>/home.nix`).

**Noctalia plugins (`modules/desktop/noctalia-plugins/<name>/`).** Loaded from
the Nix store as a `path` plugin source: `noctalia.nix` copies the folder with a
`runCommand` and substitutes `@flakeDir@` in `updates/service.luau`
(`substituteInPlace … --replace-fail @flakeDir@ ${flakeDir}`). Add that
substitution if a new plugin file needs `@flakeDir@`. A plugin has `plugin.toml`
(`id`, `name`, `version`, `plugin_api`, `author`, `icon`, `description`,
`dependencies`, `[[service]]`/`[[widget]]` with `id` and `entry`), Luau
service (`noctalia.runAsync`, `noctalia.state.set/watch`, `update()`,
`onResume()`, `noctalia.fileInfo`, `noctalia.nowMs`,
`noctalia.setUpdateInterval`) and widget (`barWidget.setVisible/setGlyph/setText/setTooltip`,
`update()`, `onClick()`). Enable it in `programs.noctalia.settings.plugins.enabled`
and its settings under `plugin_settings."<owner>/<name>"`. The `dotfiles` source
is enabled alongside `official`/`community` git sources. The updates plugin's
service state is `entries`/`failed` and its `recheck` state key triggers a
re-check when `updater` closes.

**Umbriel (`modules/desktop/umbriel.nix`).** Keybinds, layout, window rules,
keyboard layout (`input.keyboard.layout`). `settings.include.optional.files`
includes `noctalia.toml` (colours written by Noctalia) and `outputs.toml`;
those live in `~/.config/umbriel` and are not HM-managed. Keybinds call scripts,
`noctalia msg …` or `noctalia msg panel-toggle <panel>`; `locked` wraps bindings
allowed on the lock screen. Per-host overrides go in
`modules/hosts/<host>/home.nix` under `programs.umbriel.settings` (mpv hwdec,
lid events disabling/enabling `eDP-1`). `umbriel msg config-reload` reloads the
config (`Mod+Shift+R`).

**Login / greeter (`modules/desktop/greeter.nix`).** `services.displayManager.noctalia-greeter`
runs on greetd, preselects `username`, syncs without a password
(`passwordlessSyncUsers`), has its own cursor, keyboard layout
(`keyboard.layout`) and appearance settings. The HM side sets
`shell.greeter_sync.auto_sync = true` and `hooks.started = "<noctalia> msg greeter-sync"`
so Noctalia pushes wallpaper/colours/font/layout to the greeter. Greeter starts
the Umbriel session (`start-umbriel`), which starts `umbriel.service`; Noctalia
starts from the session target. `session.nix` only enables udiskie (clipboard
is Noctalia's; no cliphist). `doas` replaces `sudo` in the built system (first
switch on an existing install still uses `sudo`).

**Luciole (`modules/desktop/luciole.nix`).** File manager from the `luciole`
flake input: `programs.luciole` settings, default for `inode/directory`,
`xdg.portal.extraPortals`, `GTK_USE_PORTAL=1`. Firefox sets
`widget.use-xdg-desktop-portal.file-picker = 1` and Qt sets
`Interface.standard_dialogs = "xdgdesktopportal"`, so their file pickers use
Luciole. `services.gvfs` is enabled for the portal.

**Theming (Noctalia).** `modules/desktop/theming.nix` sets
`programs.noctalia.settings.theme.templates` (`builtin_ids`, `community_ids`,
both enabled) and GTK/Qt/cursor/font basics. Noctalia derives colours from the
wallpaper (`theme.source = "wallpaper"`; `theme.builtin` is the fallback); the
wallpaper dir is `~/Pictures/walls`, a `mkOutOfStoreSymlink` to
`modules/desktop/walls` (new walls land in the repo untracked; `bing_daily.jpg`
is ignored). Community templates are downloaded by Noctalia on first use
(needs network); program hooks need their tools in
`programs.noctalia.extraPackages` (e.g. `python3` with `pillow`). App configs
are read-only store links that *include* the generated files, and template
hooks only reload the apps: foot `include` `foot/themes/noctalia`, zathura
`include` `zathura/noctaliarc`, GTK `@import` `gtk-3.0/noctalia.css` and
`gtk-4.0/noctalia.css`, Qt `color_scheme_path` `qt5ct`/`qt6ct` `colors/noctalia.conf`,
btop `color_theme = "noctalia"`, Umbriel `include.optional.files` `noctalia.toml`.
To theme another app: add the template ID, read its hook to see the include it
expects, and add that include to the app's Nix config.

**Neovim (Nixvim).** Files in `modules/base/neovim/` add to
`flake.modules.nixvim.neovim`, imported by `neovim.nix` into `programs.nixvim`.
Plugins with `plugins.<name>.enable`, LSP servers under `lsp.servers`,
formatters/linters in `extraPackages`, keymaps in `keymaps.nix`, options in
`options.nix`. Everything comes from Nix (no lazy.nvim/Mason). Colours come
from the Noctalia LazyVim community template: `xdg.configFile."nvim/lazyvim.json"`
is set to `{}` to enable it and `autocmds.lua` calls
`pcall(vim.cmd.colorscheme, "noctalia")` on startup.

**Hosts.** `modules/hosts/<host>/configuration.nix` defines
`flake.nixosConfigurations.<host>` and `flake.modules.nixos.<host>` (hardware
config import, hostname, microcode, GPU/VA-API, zram %, thermald). `home.nix`
holds per-laptop HM overrides under
`flake.modules.nixos.<host>.home-manager.users.${config.username}` (mpv hwdec,
Umbriel lid events). To add a host copy a folder and rename.
`_hardware-configuration.nix` is generated (`nixos-generate-config`) and must
be `git add`ed (flakes only see tracked files).

**Abbreviations.** `nos`=`nh os switch`, `nhs`, `ns`, `nr` are fish
abbreviations in `shell.nix`. `nosu` is `git fetch` +
`git reset --hard @{upstream}` + `nh os switch`: it throws away **all** local
work in the checkout. The `updater` script does the same reset.

## Conventions and gotchas

- Style: 2-space indent, `with pkgs;` only inside lists as the existing files
  do, module args as the repo has them (`{ config, inputs, ... }:`), options
  read via `config.username` / `config.flakeDir`. Use `lib.getExe`/`lib.getExe'`
  and `pkgs.formats.*` instead of hardcoded store paths or hand-written config
  strings.
- Format with `nix fmt` (nixfmt) before finishing; CI runs `nix fmt -- --check`
  over tracked `.nix` files. It does not touch Luau, shell or Python files.
- Build/eval check: `nix flake check` builds both hosts (slow but
  authoritative). Faster eval:
  `nix eval .#nixosConfigurations.laptop-amd.config.system.build.toplevel.drvPath`.
  Do not run `nixos-rebuild switch`/`nh os switch` on this machine unless
  asked; the user switches.
- Flakes only see git-tracked files: `git add` a new `.nix` file (and any new
  asset it reads, e.g. a Noctalia plugin file) before evaluating, or the build
  ignores it.
- Generated files in `~/.config` are read-only store links (collisions are
  renamed `*.hm-backup` on first activation). Never tell the user to edit them;
  edit the Nix module. Prefer `programs.<name>` modules over `xdg.configFile`
  unless the file must be written at runtime (Noctalia colours/templates,
  `umbriel/outputs.toml`, bat/lazygit configs the template hooks edit).
  Activation scripts (`home.activation`) are not used for config here; seeding
  at build/activation is only for runtime state.
- Noctalia runtime state lives in `~/.local/state/noctalia/` and overrides
  `~/.config/noctalia/config.toml`; settings changed there shadow the Nix
  config until removed or changed in Nix.
- Noctalia's built-in/community templates and plugins are fetched from the
  network on first use; a fresh host needs network for them. Don't vendor them
  into the repo.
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
- Commit style: short imperative or area prefix, e.g. `feat(noctalia): …`,
  `flake.lock: Update`.
- Keep diffs minimal and scoped; no unrelated refactors or renames.
