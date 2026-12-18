{
  flake.modules.homeManager.shell = {
    programs.bat = {
      enable = true;
      config = {
        map-syntax = [
          "*.ino:C++"
          ".ignore:Git Ignore"
        ];
        paging = "never";
        style = "plain";
        wrap = "never";
      };
    };
  };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pins,
      ...
    }:
    {
      programs.bat.config.theme = "noctalia";
      programs.noctalia.settings.theme.templates.user.bat = {
        # The community hook also edits Home Manager's read-only bat/config.
        input_path = "${pins.noctaliaTemplates}/bat/bat.tmTheme";
        output_path = "$XDG_CONFIG_HOME/bat/themes/noctalia.tmTheme";
        post_hook = "${lib.getExe config.programs.bat.package} cache --build";
      };
    };
}
