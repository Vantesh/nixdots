{
  flake.modules.homeManager.desktop =
    {
      pkgs,
      lib,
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
        "kitty/open-actions.conf".text = lib.mkBefore (builtins.readFile ./open-actions.conf);
        "kitty/search.py".source = ./search.py;
      };
    };
}
