{
  flake.modules.homeManager.desktop =
    {
      pkgs,
      lib,
      osConfig,
      centeredFloat,
      launchBinding,
      ...
    }:
    {
      home.packages = [ pkgs.kitty ];
      programs.noctalia.settings.theme.templates.user.kitty = {
        # The built-in hook touches kitty.conf, a read-only Home Manager link.
        input_path = "${osConfig.programs.noctalia.package}/share/noctalia/assets/templates/kitty/kitty.conf";
        output_path = "$XDG_CONFIG_HOME/kitty/themes/noctalia.conf";
        post_hook = "pkill -USR1 -x kitty || true";
      };
      wayland.windowManager.hyprland.settings = {
        bind = [
          (launchBinding "SUPER + SHIFT + RETURN"
            "xdg-terminal-exec --app-id='kitty.FloatingTerm' --title='FloatingTerm'"
            "Toggle floating terminal"
          )
        ];
        window_rule = [
          (centeredFloat "floating-terminals" {
            initial_class = "^kitty\\.(FloatingTerm|SystemUpdate)$";
          } "0.8" "0.8")
        ];
      };
      xdg.terminal-exec = {
        enable = true;
        settings.default = [ "kitty.desktop" ];
      };
      xdg.configFile = {
        "kitty/kitty.conf".text = builtins.readFile ./kitty.conf;
        "kitty/open-actions.conf".text = lib.mkBefore (builtins.readFile ./open-actions.conf);
        "kitty/search.py".source = ./search.py;
      };
    };
}
