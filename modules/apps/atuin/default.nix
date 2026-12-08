{
  apps.shell.atuin =
    {
      config,
      lib,
      ...
    }:
    {
      programs = {
        # Keep Fish's Up search and give Atuin precedence over Television.
        fish.interactiveShellInit = lib.mkAfter ''
          for mode in default insert
              bind -M $mode --erase up
              bind -M $mode ctrl-r _atuin_search
          end
        '';
        atuin = {
          enable = true;
          settings = fromTOML (builtins.readFile ./config.toml);
        };
      };

      home.sessionVariables = {
        ATUIN_HOME = "${config.xdg.dataHome}/atuin";
        ATUIN_CONFIG_DIR = "${config.xdg.configHome}/atuin";
        ATUIN_DATA_DIR = config.home.sessionVariables.ATUIN_HOME;
        ATUIN_LOGS__DIR = "${config.xdg.stateHome}/atuin";
      };
    };

  flake.modules.homeManager.desktop =
    { appEnabled, lib, ... }:
    lib.mkIf (appEnabled "atuin") {
      programs.atuin.settings.theme.name = "noctalia";
      programs.noctalia.settings.theme.templates.user.atuin = {
        input_path = "${./theme.toml}";
        output_path = "$XDG_DATA_HOME/atuin/themes/noctalia.toml";
      };
    };
}
