{
  flake.modules.nixos.desktop =
    {
      config,
      ...
    }:
    {
      programs.noctalia = {
        enable = true;
        systemd.enable = true;
        recommendedServices.enable = true;
      };
    };

  flake.modules.homeManager.desktop =
    {
      config,
      osConfig,
      pkgs,
      withDataHome,
      ...
    }:
    {
      home.packages = [
        pkgs.ddcutil
        (withDataHome pkgs.gpu-screen-recorder "gpu-screen-recorder" "gpu-screen-recorder")
        pkgs.wl-clipboard
      ];

      assertions = [
        {
          assertion = !(config.systemd.user.services ? noctalia);
          message = "Noctalia must run only through the NixOS user service.";
        }
      ];

      programs.noctalia = {
        enable = true;
        package = null;
        systemd.enable = false;
        settings = {
          brightness.enable_ddcutil = true;
          calendar.enabled = true;
          location.auto_locate = true;
          shell = {
            launch_apps_as_systemd_services = true;
            password_style = "random";
            polkit_agent = true;
            clipboard_history_max_entries = 300;
            screen_time_enabled = true;
            screenshot.directory = "~/Pictures/Screenshots";
            window_switcher.mru = true;
            greeter_sync.auto_sync = osConfig.services.displayManager.noctalia-greeter.enable;
          };
        };
      };
    };
}
