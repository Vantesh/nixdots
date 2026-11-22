{
  flake.modules.nixos.desktop =
    { config, profiles, ... }:
    let
      inherit (config.stark) user;
    in
    {
      imports = [ profiles.shell ];
      services.oo7.enable = true;
      qt.enable = true;
      security.polkit.enablePkexecWrapper = true;
      home-manager.users.${user}.services.udiskie = {
        enable = true;
        notify = false;
        tray = "never";
      };
      systemd.services."home-manager-${user}".environment.GIO_USE_VFS = "local";
    };
}
