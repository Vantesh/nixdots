{ mimeDefaults, ... }:
{
  apps.desktop.qbittorrent =
    {
      pkgs,
      windowRule,
      windowSize,
      ...
    }:
    let
      class = "^(org\\.qbittorrent\\.qBittorrent)$";
    in
    {
      home.packages = [ pkgs.qbittorrent ];
      xdg.mimeApps.defaultApplications = mimeDefaults "torrentClient" "org.qbittorrent.qBittorrent.desktop";
      wayland.windowManager.hyprland.settings.window_rule = [
        (windowRule "float-qbittorrent" { inherit class; } { float = true; })
        (windowRule "qbittorrent-main" {
          inherit class;
          title = "^(qBittorrent.*)$";
        } { size = windowSize "0.7" "0.7"; })
        (windowRule "qbittorrent-preview" {
          inherit class;
          title = "^(Preview selection)$";
        } { size = windowSize "0.4" "0.9"; })
      ];
    };
}
