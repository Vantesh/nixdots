{
  flake.modules.homeManager.desktop = { config, launchBinding, ... }: {
    programs.noctalia.settings = {
      plugins.enabled = [ "dmopp/nixos-updates" ];
      plugin_settings."dmopp/nixos-updates" = {
        flake_dir = config.home.sessionVariables.NH_OS_FLAKE;
        update_command = "stark update";
        terminal = "kitty --hold --class kitty.SystemUpdate --title 'Check NixOS updates' -e";
        check_flatpak = false;
      };
      widget.updates = {
        type = "dmopp/nixos-updates:updates";
        glyph = "snowflake";
        hide_when_up_to_date = true;
      };
    };
    wayland.windowManager.hyprland.settings.bind = [
      (launchBinding "SUPER + U" "noctalia msg plugin dmopp/nixos-updates:service all update"
        "Check NixOS updates"
      )
    ];
  };

  flake.modules.homeManager.shell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      root = ../../..;
      script = ./stark.py;
      source = lib.fileset.toSource {
        inherit root;
        fileset = lib.fileset.unions [
          script
          ../../../installer/state.json
        ];
      };
      cli = pkgs.writeShellScript "stark" ''
        export NH_OS_FLAKE=${lib.escapeShellArg config.home.sessionVariables.NH_OS_FLAKE}
        export PATH=${pkgs.dix}/bin:$PATH
        exec ${pkgs.python3}/bin/python3 -I ${source}/${lib.path.removePrefix root script} "$@"
      '';
    in
    {
      home.sessionVariables.NH_OS_FLAKE = "${config.home.homeDirectory}/Projects/stark";
      home.packages = [
        pkgs.tack
        (pkgs.runCommand "stark" { } ''
          install -Dm755 ${cli} "$out/bin/stark"
          install -Dm644 ${./stark.fish} "$out/share/fish/vendor_completions.d/stark.fish"
        '')
      ];
    };
}
