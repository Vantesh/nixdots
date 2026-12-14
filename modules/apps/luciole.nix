{ pins, mimeDefaults, ... }:
let
  luciole = pkgs: pins.luciole.packages.${pkgs.stdenv.hostPlatform.system}.default;
in
{
  flake.modules.nixos.desktop =
    { pkgs, ... }:
    {
      # Upstream includes Glycin loaders and Bubblewrap for thumbnailers.
      nix.settings = {
        extra-substituters = [ "https://noctalia.cachix.org" ];
        extra-trusted-public-keys = [
          "noctalia.cachix.org-1:pCOR47nnMEo5thcxNDtzWpOxNFQsBRglJzxWPp3dkU4="
        ];
      };

      # Luciole uses GVfs for trash and remote folders.
      services.gvfs.enable = true;
      xdg.portal.extraPortals = [ (luciole pkgs) ];
      xdg.portal.config.hyprland."org.freedesktop.impl.portal.FileChooser" = [
        "luciole"
        "gtk"
      ];
    };

  flake.modules.homeManager.desktop =
    {
      config,
      lib,
      centeredFloat,
      launchBinding,
      ...
    }:
    {
      programs.noctalia.settings.theme.templates.builtin_ids = lib.mkAfter [ "luciole" ];
      noctaliaOutputs = [ "${config.xdg.configHome}/luciole/colors.toml" ];
      wayland.windowManager.hyprland.settings = {
        bind = [ (launchBinding "SUPER + E" "luciole" "Open file manager") ];
        window_rule = [
          (centeredFloat "file-manager-main" { class = "^(dev\\.noctalia\\.luciole)$"; } "0.8" "0.8")
          (centeredFloat "file-manager-chooser" {
            class = "^(dev\\.noctalia\\.luciole-chooser)$";
          } "0.65" "0.65")
          (centeredFloat "file-manager-terminal" {
            class = "^(dev\\.noctalia\\.luciole\\.terminal)$";
          } "0.7" "0.7")
        ];
      };
      xdg.mimeApps.defaultApplications = mimeDefaults "fileManager" "dev.noctalia.luciole.desktop";
      xdg.configFile."luciole/config.toml".text = ''
        [browser]
        terminal_command = "xdg-terminal-exec --app-id=dev.noctalia.luciole.terminal"
        view_mode = "grid"
        show_hidden = true
        single_window = true
        show_permanent_deletion = true
        show_preview = false
        always_show_tab_bar = false
        compact_menus = false
        background_opacity = 0.85
        density = "comfortable"
        grid_icon_size = 64
        filename_truncation = "end"
        hidden_last = true
        sidebar_width = 250
        chooser_hidden_last = true
        chooser_show_hidden = true
      '';
    };
}
