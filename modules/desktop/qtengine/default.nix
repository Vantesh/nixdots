{
  flake.modules.homeManager.desktop = { pkgs, ... }: {
    home = {
      packages = [
        pkgs.qtengine
        pkgs.darkly
      ];
      sessionVariables.QT_QPA_PLATFORMTHEME = "qtengine";
    };
    xdg.configFile."qtengine/config.json".source = ./config.json;
  };
}
