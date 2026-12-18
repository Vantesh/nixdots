{
  apps.agents.opencode =
    {
      appEnabled,
      lib,
      pins,
      ...
    }:
    let
      settings = lib.importJSON ./opencode.json;
      plugins = [
        "@tarquinen/opencode-dcp@${pins._meta.dcp.version}"
        "@dietrichgebert/ponytail@${pins._meta.ponytail.version}"
      ];
      mcp = settings.mcp // {
        servers = removeAttrs settings.mcp.servers (lib.optional (!(appEnabled "atuin")) "atuin");
      };
    in
    {
      programs.opencode.enable = true;
      programs.uv.enable = true;
      home.sessionVariables.PONYTAIL_DEFAULT_MODE = "lite";

      # Link defaults only where the user has no local config.
      xdg.configFile = {
        "stark/opencode.json".text = lib.mkDefault (builtins.toJSON (settings // { inherit mcp plugins; }));
        "stark/cli.json".source = lib.mkDefault ./cli.json;
      };
    };

  flake.modules.homeManager.desktop =
    {
      appEnabled,
      config,
      lib,
      ...
    }:
    lib.mkIf (appEnabled "opencode") {
      programs.noctalia.settings.theme.templates.community_ids = [ "opencode" ];
      noctaliaOutputs = [ "${config.xdg.configHome}/opencode/themes/matugen.json" ];
    };

  flake.modules.homeManager.home =
    {
      config,
      appEnabled,
      lib,
      ...
    }:
    let
      opencode = "${config.xdg.configHome}/opencode";
      defaults = "${config.xdg.configHome}/stark";
      enabled = appEnabled "opencode";
    in
    {
      agentInstructionDirs.opencode = opencode;
      home.activation.opencodeDefaults = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
        ${lib.optionalString enabled "run mkdir -p -m 0700 ${lib.escapeShellArg opencode}"}
        for name in opencode.json cli.json; do
          target=${lib.escapeShellArg opencode}/$name
          source=${lib.escapeShellArg defaults}/$name
          if ! ${lib.boolToString enabled}; then
            [[ -L "$target" ]] && readlink -z -- "$target" | grep -zFxq -- "$source" || continue
            run unlink "$target"
          elif [[ ! -e "$target" && ! -L "$target" && ! -e "''${target}c" ]]; then
            run ln -sT "$source" "$target"
          fi
        done
      '';
    };
}
