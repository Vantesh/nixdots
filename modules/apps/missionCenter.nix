{
  flake.modules.homeManager.desktop =
    {
      pkgs,
      centeredFloat,
      launchBinding,
      ...
    }:
    {
      home.packages = [ pkgs.mission-center ];
      wayland.windowManager.hyprland.settings = {
        bind = [ (launchBinding "CTRL + ALT + DELETE" "missioncenter" "Open resource monitor") ];
        window_rule = [
          (centeredFloat "resource-monitor" {
            class = "^(io\\.missioncenter\\.MissionCenter)$";
          } "0.75" "0.75")
        ];
      };
    };
}
