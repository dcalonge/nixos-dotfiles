# nixos-dotfiles

NixOS configuration for my two laptops (one AMD, one Intel): a flake that
builds the system and, through Home Manager, the user environment (the [Umbriel](https://docs.noctalia.dev/umbriel/) compositor,
the [Noctalia](https://noctalia.dev) desktop shell, foot, fish, Neovim, …). Migrated from my
[Arch dotfiles](https://github.com/dcalonge/dotfiles).

## Structure

The flake uses [flake-parts](https://flake.parts) with the
[dendritic pattern](https://github.com/mightyiam/dendritic): every `.nix` file
under `modules/` is a flake-parts module, loaded automatically by
[import-tree](https://github.com/denful/import-tree) (paths containing `/_` are
skipped). Each file implements one feature, named by its path, for every
configuration it applies to: it adds NixOS and Home Manager settings to a few
shared modules in `flake.modules`.

| Module | Contents |
| --- | --- |
| `nixos.base`, `homeManager.base` | what every machine gets: files in `modules/base/` |
| `nixos.desktop`, `homeManager.desktop` | the graphical setup: files in `modules/desktop/` |
| `nixos.<host>` | one machine: files in `modules/hosts/<host>/` |
| `nixvim.neovim` | Nixvim settings, loaded into `programs.nixvim` by `base/neovim/neovim.nix` |

Each folder only adds to the module it's named after, and each file in it is
one feature (`base/locale.nix`, `desktop/umbriel.nix`, …). A host lists exactly
the modules its `configuration.nix` imports, so a feature not every host wants
gets its own module and folder; `home-manager.nix` makes `nixos.base` and
`nixos.desktop` bring their Home Manager counterpart. To add a host, copy one
of `modules/hosts/`.

CI runs `nix flake check` on every push (both hosts built, Umbriel's config
check, formatting). The Monday `update` workflow bumps `flake.lock` and pushes
it only if it changed; laptops bring that lock down with the checkout (`nosu`
or `SUPER+u`) and never update inputs themselves.

## Components

- **Umbriel** — the [Wayland compositor](https://docs.noctalia.dev/umbriel/):
  master layout, keybinds, window rules and keyboard layouts in
  `modules/desktop/umbriel.nix`. Keybinds run `noctalia msg …` or
  `noctalia msg panel-toggle …`. Monitors are not arranged by Noctalia: set
  them under `programs.umbriel.settings.output` (per laptop in
  `hosts/<host>/home.nix`).
- **Noctalia** — the [desktop shell](https://noctalia.dev) from the `noctalia`
  flake input (`cachix` branch), configured in `modules/desktop/noctalia.nix`
  through its Home Manager module: `programs.noctalia.settings` becomes
  `~/.config/noctalia/config.toml`. Changes made in its settings window
  (`SUPER+i`) go to `~/.local/state/noctalia/settings.toml` and win over the
  Nix defaults. It draws the bar, wallpaper, notifications and OSD, lock screen,
  polkit prompt, clipboard history, screenshots, night light, launcher, Control
  Center and session menu. `SUPER+SHIFT+b` restarts `noctalia.service`. The
  bar's updates widget is a Luau plugin in
  `modules/desktop/noctalia-plugins/updates/`, loaded from the Nix store as a
  `path` plugin source.
- **Luciole** — the [file manager](https://docs.noctalia.dev/luciole/) from the
  `luciole` flake input (`modules/desktop/luciole.nix`): default app for
  folders, added to `xdg.portal.extraPortals`. Firefox, GTK 3 (`GTK_USE_PORTAL`)
  and Qt (`qt*ct`) are set to use the portal for the file picker.
- **Noctalia Greeter** — the login screen (`modules/desktop/greeter.nix`) on
  greetd with daniel preselected, so it only asks for the password. It starts
  the Umbriel session, and Noctalia copies its wallpaper, colours, font and
  monitor layout to the greeter on every login (`greeter-sync` hook,
  `auto_sync`) without a password prompt (`passwordlessSyncUsers`).
- **Theming** — Noctalia derives the palette from the wallpaper
  (`[theme] source = "wallpaper"`). Templates listed in
  `modules/desktop/theming.nix` (`theme.templates`) are its built-in ones (foot,
  GTK 3/4, Qt, btop, Umbriel, Luciole) and community ones (Pywalfox, LazyVim,
  opencode, bat, eza, lazygit, yazi, zathura), downloaded on first use. The app
  configs are read-only and include the generated files; hooks only reload the
  apps. Wallpapers live in `modules/desktop/walls/`, linked as `~/Pictures/walls`.
- **Nixvim** — a LazyVim-like Neovim in `modules/base/neovim/`, every plugin
  and treesitter parser from Nix (no lazy.nvim or Mason), with the `noctalia`
  colorscheme.
- **Scripts are packages** — `modules/desktop/scripts/` (`updater`, `updates`)
  built with `writeShellApplication`, exposed on Noctalia's `PATH` through
  `programs.noctalia.extraPackages`.
- **The rest** — foot, fish, Firefox with Betterfox and policy-installed
  extensions, yazi, btop, zathura, mpv, imv, Flatpaks (updated on activation),
  and the hardware bits per laptop (microcode, VA-API, zram, swap, thermald).

## Installing

Check the timezone, locale and console keyboard layout in
`modules/base/locale.nix`, and Umbriel's keyboard layouts
(`input.keyboard.layout`) in `modules/desktop/umbriel.nix`, first.

### From the NixOS minimal ISO

Boot the ISO, get online, then as root (`sudo -i`). This wipes the disk:
replace `/dev/nvme0n1` with yours (`lsblk`) and set `HOST` to `laptop-amd` or
`laptop-intel`. The host's `_hardware-configuration.nix` is regenerated from
the mounted disks, so it doesn't matter what it contained before.

```bash
HOST=laptop-amd

parted /dev/nvme0n1 -- mklabel gpt
parted /dev/nvme0n1 -- mkpart root ext4 1GB 100%
parted /dev/nvme0n1 -- mkpart ESP fat32 1MB 1GB
parted /dev/nvme0n1 -- set 2 esp on

mkfs.ext4 -L nixos /dev/nvme0n1p1
mkfs.fat -F 32 -n boot /dev/nvme0n1p2

mount /dev/disk/by-label/nixos /mnt
mount --mkdir -o umask=077 /dev/disk/by-label/boot /mnt/boot

# Binary caches from modules/base/nix.nix, so Noctalia and Umbriel are downloaded, not compiled
export NIX_CONFIG="experimental-features = nix-command flakes
extra-substituters = https://noctalia.cachix.org https://dcalonge-nixos.cachix.org
extra-trusted-public-keys = noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4= dcalonge-nixos.cachix.org-1:limaHGVVie6OiPhOFQQmWDLrQKQrByCbmxZgWjzoeHU="
nix-shell -p git --run \
  "git clone https://github.com/dcalonge/nixos-dotfiles /mnt/home/daniel/nixos-dotfiles"
cd /mnt/home/daniel/nixos-dotfiles
nixos-generate-config --root /mnt --show-hardware-config > modules/hosts/$HOST/_hardware-configuration.nix
nix-shell -p git --run "git add modules/hosts/$HOST"   # flakes only see tracked files

nixos-install --flake .#$HOST    # asks for the root password at the end
nixos-enter --root /mnt -c 'passwd daniel && chown -R daniel:users /home/daniel'
reboot
```

After rebooting, log in from Noctalia Greeter with daniel's password; it
starts Umbriel. Connect to Wi-Fi with `nmtui` or `SUPER+w`. Run `nix fmt`
before committing the generated hardware config, or the CI formatting check
fails.

### On an existing NixOS install

The first switch still uses `sudo`, because the current system doesn't have
`doas` yet. Activating the config installs `doas` and removes `sudo`. It also
passes the binary caches, which the current system doesn't know about yet, so
Noctalia and Umbriel are downloaded instead of compiled.

```bash
git clone https://github.com/dcalonge/nixos-dotfiles ~/nixos-dotfiles
cd ~/nixos-dotfiles
HOST=laptop-amd    # or laptop-intel
sudo nixos-generate-config --show-hardware-config > modules/hosts/$HOST/_hardware-configuration.nix
git add -A
sudo nixos-rebuild switch --flake .#$HOST \
  --option extra-substituters "https://noctalia.cachix.org https://dcalonge-nixos.cachix.org" \
  --option extra-trusted-public-keys "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4= dcalonge-nixos.cachix.org-1:limaHGVVie6OiPhOFQQmWDLrQKQrByCbmxZgWjzoeHU="
sudo passwd daniel    # if the user didn't exist before
```

## Day to day

| Task | Command |
| --- | --- |
| Apply config changes | `nh os switch` (`nos`) |
| Update from GitHub and switch | `nosu` (discards local changes), or `SUPER+u` (rebuilds only if GitHub has new commits, then updates Flatpaks) |
| Search packages | `nh search <name>` (`nhs`) |
| Try a package without installing it | `nix shell nixpkgs#<name>` (`ns`) |
| Run a package once without installing it | `nix run nixpkgs#<name>` (`nr`) |
| Format the repo | `nix fmt` |

- **Updates:** `nosu` and the `updater` script (`SUPER+u` or the bar's updates
  widget) both `git reset --hard @{upstream}` before switching, so all local
  work in the checkout is lost. The widget shows flake inputs updated on GitHub
  but not pulled yet and pending Flatpak updates, hides itself when there are
  none, checks hourly, on start, on resume, when `flake.lock` changes and when
  `updater` closes, and retries every minute while GitHub is unreachable.
- **Packages:** `home.packages` in `modules/desktop/session.nix` (user) or
  `environment.systemPackages` in `modules/base/packages.nix` (system), or a
  feature file. Prefer a Home Manager `programs.<name>` module. Flatpaks go in
  `services.flatpak.packages` in `modules/desktop/flatpak.nix` (they update on
  activation; apps installed by hand are left alone).
- **Settings:** edit the Nix module, never the read-only file in `~/.config`
  (this includes btop's options menu and GTK settings). Noctalia's own settings
  window writes `~/.local/state/noctalia/settings.toml`, which overrides the
  Nix config.
- **Neovim:** enable a plugin with `plugins.<name>.enable`, add language
  servers under `lsp.servers` and formatters to `extraPackages`.
- **Theme another app:** add its template ID (`noctalia theme --list-templates`,
  or Settings → Templates) to `theme.templates` in `modules/desktop/theming.nix`,
  read the template's hook to see what include it expects, and add that include
  to the app's Nix config.
- **Add a script:** add `modules/desktop/scripts/<name>.sh` (no shebang) and
  register it in `scripts/scripts.nix` with its packages; it's then available
  as `<name>` and `pkgs.dotfiles-scripts.<name>`.

`programs.nh.clean` garbage-collects weekly, keeping the last 14 days and at
least 5 generations.
