{
  apps.desktop.cava = { config, lib, ... }: {
    programs.cava = {
      enable = true;
      settings.color.theme = "noctalia";
    };
    programs.noctalia.settings.theme.templates.builtin_ids = lib.mkBefore [ "cava" ];
    noctaliaOutputs = [ "${config.xdg.configHome}/cava/themes/noctalia" ];
  };
}
