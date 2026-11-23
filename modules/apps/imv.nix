{ mimeDefaults, ... }:
{
  apps.desktop.imv = { centeredFloat, ... }: {
    programs.imv.enable = true;
    xdg.mimeApps.defaultApplications = mimeDefaults "imageViewer" "imv.desktop";
    wayland.windowManager.hyprland.settings.window_rule = [
      ((centeredFloat "image-viewer" { class = "^imv$"; } "0.6" "0.6") // { opaque = true; })
    ];
  };
}
