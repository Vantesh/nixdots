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
  sizesGiB = machine: (import ../installer/target.nix "/dev/vda" "/mnt" 32 machine).sizesGiB;
  hibernating = host.extendModules {
    modules = [ { systemd.sleep.settings.Sleep.AllowHibernation = true; } ];
  };
in
{
  backups = import ./backups.nix { inherit pkgs home; };

  swap =
    assert
      sizesGiB host == {
        esp = 5;
        swap = 8;
        minimum = 60;
      };
    assert
      sizesGiB hibernating == {
        esp = 5;
        swap = 32;
        minimum = 84;
      };
    pkgs.emptyFile;

  agent-instructions =
    let
      activate =
        profilesModule:
        let
          machine = mkHost "atlas" [
            {
              stark.user = "alice";
              system.stateVersion = lib.trivial.release;
            }
            profilesModule
          ];
        in
        sandbox machine.config.home-manager.users.alice.home.activation.agentInstructions.data;
      agents = chatgpt: { profiles, ... }: {
        imports = [ profiles.agents ];
        apps.chatgpt = chatgpt;
      };
    in
    pkgs.runCommand "agent-instructions" { } ''
      run() { "$@"; }
      cd "$TMPDIR"
      policy=.config/stark/agent-storage.md
      mkdir -p alice/.config/{stark,codex,opencode}
      echo policy > "alice/$policy"
      echo local > original
      cp original alice/.config/codex/AGENTS.md
      ${activate (agents true)}
      grep -Fx policy alice/.config/codex/AGENTS.md
      test -L alice/.config/opencode/AGENTS.md
      test -L alice/.agents/AGENTS.md

      ${activate (agents false)}
      cmp original alice/.config/codex/AGENTS.md
      test -L alice/.config/opencode/AGENTS.md

      oldGenPath=$PWD/previous
      mkdir -p "$oldGenPath/home-files/.config/stark"
      mv "alice/$policy" "$oldGenPath/home-files/$policy"
      ${activate ({ profiles, ... }: { imports = [ profiles.shell ]; })}
      test ! -L alice/.config/opencode/AGENTS.md
      test ! -L alice/.agents/AGENTS.md
      cmp original alice/.config/codex/AGENTS.md
      touch "$out"
    '';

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
