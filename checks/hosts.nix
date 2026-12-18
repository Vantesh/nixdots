{
  mkHost,
  lib,
  pkgs,
}:
let
  # Exercise a second user without Jarvis's personal profile or optional apps.
  host = mkHost "atlas" [
    ({ profiles, options, ... }: {
      imports = [
        profiles.desktop
        profiles.agents
      ];
      stark.user = "alice";
      system.stateVersion = lib.trivial.release;
      apps = lib.mapAttrs (_: _: false) options.apps;
      hardware.bluetooth.enable = false;
      networking.networkmanager.enable = false;
    })
  ];
  inherit (host) config;
  home = config.home-manager.users.alice;
  sandbox = builtins.replaceStrings [ "/home/alice" "/etc/brave" ] [ "./alice" "./brave" ];
in
{
  backups = import ./backups.nix { inherit pkgs home; };

  disable = builtins.seq config.system.build.toplevel.drvPath (
    pkgs.runCommand "disable-apps" { } ''
      mkdir -p alice/.config/opencode brave/policies/managed
      ln -s ./alice/.config/stark/cli.json alice/.config/opencode/cli.json
      echo local > alice/.config/opencode/opencode.json
      touch brave/policies/managed/{noctalia-color,local}.json
      run() { "$@"; }
      ${sandbox home.home.activation.opencodeDefaults.data}
      ${sandbox config.system.activationScripts.braveColor.text}
      test ! -L alice/.config/opencode/cli.json
      grep -Fx local alice/.config/opencode/opencode.json
      test ! -e brave/policies/managed/noctalia-color.json
      test -e brave/policies/managed/local.json
      touch "$out"
    ''
  );
}
