{
  flake.modules.homeManager.desktop =
    {
      pkgs,
      ...
    }:
    {
      home.packages = [ pkgs.kitty ];
      xdg.terminal-exec = {
        enable = true;
        settings.default = [ "kitty.desktop" ];
      };
      xdg.configFile = {
        "kitty/kitty.conf".text = builtins.readFile ./kitty.conf;
      };
    };
}
