{
  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      home.pointerCursor = {
        enable = true;
        package = lib.mkDefault pkgs.colloid-cursors;
        name = lib.mkDefault "Colloid-dark-cursors";
        size = lib.mkDefault 24;
        dotIcons.enable = false;
      };

      gtk = {
        enable = true;
        cursorTheme = lib.mkDefault {
          inherit (config.home.pointerCursor) name;
          inherit (config.home.pointerCursor.gtk) size;
        };
        theme = {
          name = "adw-gtk3";
          package = pkgs.adw-gtk3;
        };
        iconTheme = {
          name = "Colloid-Dark";
          package = pkgs.colloid-icon-theme;
        };
        colorScheme = "dark";
      };
    };
}
