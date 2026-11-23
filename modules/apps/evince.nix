{ mimeDefaults, ... }:
{
  apps.desktop.evince = { pkgs, centeredFloat, ... }: {
    home.packages = [ pkgs.evince ];
    xdg.mimeApps.defaultApplications = mimeDefaults "documentViewer" "org.gnome.Evince.desktop";
    wayland.windowManager.hyprland.settings.window_rule = [
      (centeredFloat "evince" { class = "^org\\.gnome\\.Evince$"; } "0.7" "0.7")
    ];
  };
}
