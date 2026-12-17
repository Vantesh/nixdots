{
  apps.desktop.localsend = { pkgs, centeredFloat, ... }: {
    home.packages = [ pkgs.localsend ];
    wayland.windowManager.hyprland.settings.window_rule = [
      (centeredFloat "localsend" { class = "^(localsend|org\\.localsend\\.localsend_app)$"; } "0.7" "0.7")
    ];
  };
}
