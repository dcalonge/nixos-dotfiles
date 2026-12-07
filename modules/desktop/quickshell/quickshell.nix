{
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

      # Everything the QML runs
      runtimeInputs = [
        pkgs.bash
        pkgs.coreutils
        pkgs.procps
        pkgs.brightnessctl
        pkgs.cliphist
        pkgs.curl
        pkgs.jq
        pkgs.matugen
        pkgs.wl-clipboard
        pkgs.wlr-randr
        pkgs.gtklock
        pkgs.systemd
        pkgs.dotfiles-scripts.updates
        pkgs.dotfiles-scripts.updater
        config.programs.foot.package
        config.programs.wlr-monitor.package
      ];

      quickshell = pkgs.symlinkJoin {
        name = "quickshell-wrapped";
        paths = [ pkgs.quickshell ];
        nativeBuildInputs = [ pkgs.makeWrapper ];
        postBuild = ''
          wrapProgram $out/bin/quickshell \
            --prefix PATH : ${lib.makeBinPath runtimeInputs} \
            --set QS_SYMBOLS ${symbols} \
            --set QS_FLAKE_DIR ${flakeDir} \
            --set QS_ICON_THEME ${config.gtk.iconTheme.name} \
            --unset QT_QPA_PLATFORMTHEME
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

      # Apps it starts get their own scope (Ui.launch), so restarts don't kill them
      systemd.user.services.quickshell.Unit = {
        PartOf = [ config.wayland.systemd.target ];
        # The config is a store path, so restart when it changes
        X-Restart-Triggers = [ "${./shell}" ];
      };
    };
}
