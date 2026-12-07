{
  # The whole desktop shell: bar, wallpaper, notifications/OSD, polkit agent,
  # launcher and the Wi-Fi, Bluetooth, audio, weather, updates, clipboard,
  # emoji, wallpaper and power menus. The QML lives in ./shell; `qs ipc call ui toggle <name>` opens a menu.
  flake.modules.homeManager.desktop =
    {
      config,
      flakeDir,
      lib,
      pkgs,
      ...
    }:
    let
      glyphnames = pkgs.fetchurl {
        url = "https://raw.githubusercontent.com/ryanoasis/nerd-fonts/v3.5.0/glyphnames.json";
        hash = "sha256-CELhoPai49j6f9IrWqtP+Th4JpyMLJFVswfwAOrqD5Q=";
      };

      # "<symbol> <name>" per line: every emoji, then every Nerd Font glyph
      symbols = pkgs.runCommand "symbols.txt" { nativeBuildInputs = [ pkgs.jq ]; } ''
        sed -ne 's/^.*; fully-qualified.*# \(\S*\) \S* \(.*$\)/\1 \2/p' \
          ${pkgs.unicode-emoji}/share/unicode/emoji/emoji-test.txt > $out
        jq -r 'to_entries[] | select(.key != "METADATA") | "\(.value.char) \(.key)"' \
          ${glyphnames} >> $out
      '';

      # Everything the QML runs, so it doesn't depend on what else is installed
      runtimeInputs = [
        pkgs.bash
        pkgs.coreutils
        pkgs.brightnessctl
        pkgs.cliphist
        pkgs.curl
        pkgs.jq
        pkgs.matugen
        pkgs.wl-clipboard
        pkgs.systemd
        pkgs.dotfiles-scripts.updates
        pkgs.dotfiles-scripts.updater
        config.programs.foot.package
      ];

      quickshell = pkgs.symlinkJoin {
        name = "quickshell-wrapped";
        paths = [ pkgs.quickshell ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/quickshell \
            --prefix PATH : ${lib.makeBinPath runtimeInputs} \
            --set QS_SYMBOLS ${symbols} \
            --set QS_FLAKE_DIR ${flakeDir}
          ln -sf quickshell $out/bin/qs
        '';
        meta.mainProgram = "quickshell";
      };
    in
    {
      programs.quickshell = {
        enable = true;
        package = quickshell;
        configs.default = ./shell;
        systemd.enable = true;
      };

      systemd.user.services.quickshell = {
        Unit = {
          PartOf = [ config.wayland.systemd.target ];
          # The config is a store path, so restart when it changes
          X-Restart-Triggers = [ "${./shell}" ];
        };
        # Apps started from the launcher live in this unit's cgroup; a restart
        # (SUPER+SHIFT+b, or a switch started from the updates menu) mustn't kill them
        Service.KillMode = "process";
      };
    };
}
