{
  apps.shell.fastfetch = {
    programs.fastfetch.enable = true;
  };

  flake.modules.homeManager.desktop =
    { appEnabled, lib, ... }:
    lib.mkIf (appEnabled "fastfetch") {
      programs.noctalia.settings.theme.templates.user.fastfetch = {
        input_path = "${./config.jsonc}";
        output_path = "$XDG_CONFIG_HOME/fastfetch/config.jsonc";
      };
    };
}
