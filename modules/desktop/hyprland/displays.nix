{
  flake.modules.homeManager.desktop =
    {
      osConfig,
      lib,
      config,
      ...
    }:
    let
      displays = osConfig.desktop.displays;
      music = config.musicPlayer;
      monitors = {
        primary = displays.primary.output;
        secondary = displays.secondary.output;
      };
      secondaryWorkspace = 10;
      primaryWorkspace = 1;
      layout = {
        inherit
          monitors
          secondaryWorkspace
          primaryWorkspace
          music
          ;
        placementRules =
          map (id: {
            workspace = toString id;
            monitor = monitors.primary;
            default = id == primaryWorkspace;
          }) (lib.range primaryWorkspace (secondaryWorkspace - 1))
          ++ [
            {
              workspace = toString secondaryWorkspace;
              monitor = monitors.secondary;
              layout = "scrolling";
              layout_opts.direction = "left";
              default = true;
              persistent = true;
            }
          ];
        musicRule = lib.optionalAttrs (music != null) {
          name = "music-workspace";
          match.class = "^${lib.escapeRegex music}$";
          workspace = "${toString secondaryWorkspace} silent";
          no_initial_focus = true;
        };
      };
    in
    {
      options.musicPlayer = lib.mkOption {
        type = lib.types.nullOr lib.types.str;
        internal = true;
        default = null;
      };
      config.wayland.windowManager.hyprland = lib.mkIf (displays != null) {
        settings = {
          monitor = [
            displays.primary
            displays.secondary
          ];
          bind = lib.mkAfter [
            {
              _args = [
                "SUPER + F12"
                (lib.generators.mkLuaInline ''require("movie_mode").toggle'')
                { description = "Toggle movie mode"; }
              ];
            }
          ];
          workspace_rule = [
            {
              workspace = "w[tv1]";
              gaps_out = 1;
              gaps_in = 1;
            }
            {
              workspace = "special:exposed";
              gaps_out = 60;
              gaps_in = 30;
              border_size = 5;
              no_shadow = true;
            }
          ];
        };
        extraConfig = ''require("workspaces")'';
        extraLuaFiles = {
          workspaces = {
            content = ./workspaces.lua;
            autoLoad = false;
          };
          movie_mode = {
            content = ./movie_mode.lua;
            autoLoad = false;
          };
          displays = {
            content = "return ${lib.generators.toLua { } layout}";
            autoLoad = false;
          };
        };
      };
    };
}
