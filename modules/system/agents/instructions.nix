let
  policy = "stark/agent-storage.md";
in
{
  flake.modules.homeManager = {
    agents = {
      xdg.configFile.${policy}.source = ./storage.md;
    };
    home =
      {
        config,
        lib,
        appEnabled,
        pkgs,
        ...
      }:
      let
        inherit (config.xdg) configHome;
        enabled = builtins.hasAttr policy config.xdg.configFile;
        relative = lib.removePrefix "${config.home.homeDirectory}/" configHome;
        targets = lib.concatMap (name: [
          config.agentInstructionDirs.${name}
          (lib.boolToString (appEnabled name))
        ]) (builtins.attrNames config.agentInstructionDirs);
      in
      {
        # Keep destinations available for cleanup after disabling an app or the profile.
        options.agentInstructionDirs = lib.mkOption {
          type = lib.types.attrsOf lib.types.str;
          internal = true;
          default = { };
        };
        config.home.activation.agentInstructions = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
          if ${lib.boolToString enabled} || [[ -f "''${oldGenPath:-}/home-files/${relative}/${policy}" ]]; then
            run ${pkgs.python3}/bin/python3 -I ${./instructions.py} ${
              lib.escapeShellArgs (
                [
                  "${pkgs.coreutils}/bin/mv"
                  "${configHome}/${policy}"
                  "${config.home.homeDirectory}/.agents"
                  (lib.boolToString enabled)
                ]
                ++ targets
              )
            }
          fi
        '';
      };
  };
}
