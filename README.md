# nixos-dotfiles

NixOS configuration for my two laptops (one AMD, one Intel): a flake that
builds the system and, through Home Manager, the user environment (Umbriel,
a Quickshell desktop shell, Neovim, …).

## Structure

The flake uses [flake-parts](https://flake.parts) with the
[dendritic pattern](https://github.com/mightyiam/dendritic): every `.nix` file
under `modules/` is a flake-parts module, loaded automatically by
[import-tree](https://github.com/denful/import-tree) (paths containing `/_` are
skipped). Each file implements one feature, named by its path, for every
configuration it applies to: it adds NixOS and Home Manager settings to a few
shared modules in `flake.modules`.

| Module                                 | Contents                                                                   |
| -------------------------------------- | -------------------------------------------------------------------------- |
| `nixos.base`, `homeManager.base`       | what every machine gets: files in `modules/base/`                          |
| `nixos.desktop`, `homeManager.desktop` | the graphical setup: files in `modules/desktop/`                           |
| `nixos.<host>`                         | one machine: files in `modules/hosts/<host>/`                              |
| `nixvim.neovim`                        | Nixvim settings, loaded into `programs.nixvim` by `base/neovim/neovim.nix` |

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

- **Umbriel** — the Wayland compositor: master layout, keybinds, window rules
  and keyboard layouts in `modules/desktop/umbriel.nix`.
- **Quickshell** — the whole desktop shell in `modules/desktop/quickshell/`:
  bar with workspaces and tooltips, panels (Wi-Fi, Bluetooth, audio, power,
  updates, wallpaper, displays, weather, system), pickers (launcher,
  clipboard, emoji), notifications and OSD, lock screen, polkit prompt and the
  settings window. Keybindings call it with `qs ipc call ui toggle <name>`.
- **matugen** — colours follow the wallpaper. Templates in
  `theming/matugen/templates/` produce small colour files (`foot/colors.ini`,
  `quickshell/colors.json`, …) that the read-only app configs include.
- **Nixvim** — a LazyVim-like Neovim in `modules/base/neovim/`, every plugin
  and treesitter parser from Nix (no lazy.nvim or Mason).
- **The rest** — foot, fish, Firefox with Betterfox, yazi, btop, zathura, mpv,
  imv, Flatpaks, and the hardware bits per laptop (microcode, VA-API, zram,
  swap).

Login: tty1 asks for the password, the bash login shell runs
`exec start-umbriel`, which starts `umbriel-session.target` and with it
quickshell, cliphist and udiskie as user services. Home Manager uses the
system's `pkgs`, so the scripts overlay is available everywhere.

## Installing

Check the timezone, locale and console keyboard layout in
`modules/base/locale.nix`, and Umbriel's keyboard layouts (`input.keyboard.layout`) in
`modules/desktop/umbriel.nix`, first.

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

export NIX_CONFIG="experimental-features = nix-command flakes"
nix-shell -p git --run \
  "git clone https://github.com/dcalonge/nixos-dotfiles /mnt/home/daniel/nixos-dotfiles"
cd /mnt/home/daniel/nixos-dotfiles
nixos-generate-config --root /mnt --show-hardware-config > modules/hosts/$HOST/_hardware-configuration.nix
nix-shell -p git --run "git add modules/hosts/$HOST"   # flakes only see tracked files

nixos-install --flake .#$HOST    # asks for the root password at the end
nixos-enter --root /mnt -c 'passwd daniel && chown -R daniel:users /home/daniel'
reboot
```

After rebooting, log in on tty1 with daniel's password; Umbriel starts
automatically. Connect to Wi-Fi with `nmtui` or `SUPER+w`. Run `nix fmt`
before committing the generated hardware config, or the CI formatting check
fails.

### On an existing NixOS install

The first switch still uses `sudo`, because the current system doesn't have
`doas` yet. Activating the config installs `doas` and removes `sudo`.

```bash
git clone https://github.com/dcalonge/nixos-dotfiles ~/nixos-dotfiles
cd ~/nixos-dotfiles
HOST=laptop-amd    # or laptop-intel
sudo nixos-generate-config --show-hardware-config > modules/hosts/$HOST/_hardware-configuration.nix
git add -A
sudo nixos-rebuild switch --flake .#$HOST
sudo passwd daniel    # if the user didn't exist before
```

## Day to day

| Task                                     | Command                                                                                                      |
| ---------------------------------------- | ------------------------------------------------------------------------------------------------------------ |
| Apply config changes                     | `nh os switch` (`nos`)                                                                                       |
| Update from GitHub and switch            | `nosu` (discards local edits), or `SUPER+u` (rebuilds only if GitHub has new commits, then updates Flatpaks) |
| Search packages                          | `nh search <name>` (`nhs`)                                                                                   |
| Try a package without installing it      | `nix shell nixpkgs#<name>` (`ns`)                                                                            |
| Run a package once without installing it | `nix run nixpkgs#<name>` (`nr`)                                                                              |
| Format the repo                          | `nix fmt`                                                                                                    |

- **Packages:** `home.packages` in `modules/desktop/session.nix` (user) or
  `environment.systemPackages` in `modules/base/packages.nix` (system), or a
  feature file. Prefer a Home Manager `programs.<name>` module. Flatpaks go in
  `services.flatpak.packages` in `modules/desktop/flatpak.nix`.
- **Neovim:** enable a plugin with `plugins.<name>.enable`, add language
  servers under `lsp.servers` and formatters to `extraPackages`.
