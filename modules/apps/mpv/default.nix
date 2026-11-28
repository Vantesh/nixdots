{ mimeDefaults, ... }:
{
  apps.desktop.mpv =
    { pins, centeredFloat, ... }:
    {
      programs.mpv.enable = true;
      xdg.mimeApps.defaultApplications = mimeDefaults "mediaPlayer" "mpv.desktop";
      wayland.windowManager.hyprland.settings.window_rule = [
        (
          (centeredFloat "mpv" { class = "^mpv$"; } "0.7" "0.7")
          // {
            opaque = true;
            idle_inhibit = "focus";
          }
        )
      ];

      xdg.configFile = {
        "mpv/mpv.conf".source = ./mpv.conf;
        "mpv/input.conf".source = ./input.conf;
        "mpv/script-opts/modernz.conf".text = ''
          keeponpause=bottombar
          scalewindowed=0.85
          scalefullscreen=0.85
          osc_height=30
        '';
        "mpv/scripts/modernz.lua".source = "${pins.modern-glass}/modernz.lua";
        "mpv/scripts/thumbz.lua".source = "${pins.modern-glass}/thumbz.lua";
      };
    };
}
