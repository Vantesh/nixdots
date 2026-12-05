{
  flake.modules.nixos = {
    system =
      { config, lib, ... }:
      let
        inherit (config) services;
        inherit (config.documentation.man) cache;
      in
      {
        preservation.preserveAt."/persist".directories =
          lib.optionals services.fwupd.enable [
            { directory = "/var/lib/fwupd"; }
            { directory = "/var/cache/fwupd"; }
          ]
          ++ lib.optional services.upower.enable { directory = "/var/lib/upower"; }
          ++ lib.optional services.power-profiles-daemon.enable {
            directory = "/var/lib/power-profiles-daemon";
          }
          ++ lib.optional services.fprintd.enable {
            directory = "/var/lib/fprint";
            mode = "0700";
          }
          ++ lib.optional services.accounts-daemon.enable { directory = "/var/lib/AccountsService"; }
          ++ lib.optional services.timesyncd.enable {
            directory = "/var/lib/systemd/timesync";
            inInitrd = true;
          }
          ++ lib.optional (cache.enable && cache.generateAtRuntime) {
            directory = "/var/cache/man";
            user = "mandb";
            group = "mandb";
          };
      };

    desktop = {
      preservation.preserveAt."/persist".directories = [
        {
          directory = "/var/lib/systemd/backlight";
          inInitrd = true;
        }
      ];
    };
  };
}
