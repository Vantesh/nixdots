{ mimeDefaults, ... }:
{
  apps.desktop.zed =
    {
      config,
      centeredFloat,
      launchBinding,
      lib,
      ...
    }:
    {
      imports = [ ../_nixd.nix ];
      programs = {
        zed-editor = {
          enable = true;
          userSettings = lib.importJSON ./settings.json;
        };
        fish.shellAliases.code = "zeditor";
        noctalia.settings.theme.templates.community_ids = lib.mkAfter [ "zed" ];
      };
      home.sessionVariables.VISUAL = "zeditor --wait";
      xdg.mimeApps.defaultApplications = mimeDefaults "codeEditor" "dev.zed.Zed.desktop";
      xdg.configFile = {
        "kitty/kitty.conf".text = lib.mkBefore ''
          map kitty_mod+j launch --type=background --cwd=current uwsm-app -- zeditor .
        '';
        "kitty/open-actions.conf".text = ''
          protocol zed
          action launch --type=background xdg-open $URL
        '';
      };
      wayland.windowManager.hyprland.settings = {
        bind = [ (launchBinding "SUPER + C" "zeditor" "Open code editor") ];
        window_rule = [
          (centeredFloat "zed-settings" {
            class = "^(dev\\.zed\\.Zed)$";
            title = "^(Zed — Settings)";
          } "0.7" "0.7")
        ];
      };
      noctaliaOutputs = [ "${config.xdg.configHome}/zed/themes/noctalia.json" ];
    };
}
