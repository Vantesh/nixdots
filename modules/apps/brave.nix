{ mimeDefaults, ... }:
{
  flake.modules.nixos.desktop =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      policy = "/etc/brave/policies/managed/noctalia-color.json";
      setColor = pkgs.writeShellScript "brave-theme-color" ''
        set -eu
        export LC_ALL=C PATH=${pkgs.coreutils}/bin
        [[ $# == 1 && $1 =~ ^#[0-9a-fA-F]{6}$ ]] || exit 1
        install -d -m 0755 ${dirOf policy}
        tmp=$(mktemp ${policy}.XXXXXX)
        trap 'rm -f "$tmp"' EXIT
        printf '{"BrowserThemeColor":"%s"}\n' "$1" > "$tmp"
        chmod 0644 "$tmp"
        mv -fT "$tmp" ${policy}
      '';
      refresh = pkgs.writeShellScript "refresh-brave-color" ''
        set -eu
        color="''${XDG_CACHE_HOME:-$HOME/.cache}/noctalia/brave-color"
        [[ -f $color ]] || exit 0
        /run/wrappers/bin/sudo -n ${setColor} "$(<"$color")"
        ${pkgs.procps}/bin/pgrep -u "$UID" -x brave >/dev/null || exit 0
        exec ${pkgs.coreutils}/bin/timeout -k 1 5 brave --refresh-platform-policy --no-startup-window
      '';
    in
    {
      system.activationScripts.braveColor.text = ''
        if ! ${lib.boolToString config.apps.brave} || [[ ! -O ${policy} ]]; then
          rm -f ${policy}
        fi
      '';
      security.sudo-rs.extraRules = lib.optional config.apps.brave {
        users = [ config.stark.user ];
        runAs = "root";
        commands = [
          {
            command = toString setColor;
            options = [
              "NOPASSWD"
              "NOSETENV"
            ];
          }
        ];
      };
      home-manager.users.${config.stark.user}.programs.noctalia.settings.theme.templates.user.brave =
        lib.mkIf config.apps.brave
          {
            input_path = "${pkgs.writeText "brave-color" "{{ colors.surface.default.hex }}\n"}";
            output_path = "$XDG_CACHE_HOME/noctalia/brave-color";
            post_hook = toString refresh;
          };
      # Restore the last color after a cold boot clears /etc.
      systemd.user.services.noctalia.serviceConfig.ExecStartPost =
        lib.optional config.apps.brave "-${refresh}";
    };

  apps.desktop.brave =
    {
      centeredFloat,
      launchBinding,
      windowRule,
      lib,
      personal,
      ...
    }:
    let
      exact = values: "^(${lib.concatMapStringsSep "|" lib.escapeRegex values})$";
      lookup = values: lib.generators.toLua { } (lib.genAttrs values (_: true));
      classes = [
        "brave"
        "Brave"
        "brave-browser"
        "Brave-browser"
      ];
      signInTitles = [
        "Sign in - Google Accounts - Brave"
        "PayPal - Brave"
      ];
      class = exact classes;
      bitwardenClass = "^brave-nngceckbapebfimnlniiiahkandclblb-";
    in
    {
      wayland.windowManager.hyprland = {
        settings = {
          bind = [ (launchBinding "SUPER + B" "brave" "Open web browser") ];
          window_rule = [
            (windowRule "brave-opaque" { inherit class; } { opaque = true; })
            (windowRule "idle-inhibit-browser" { inherit class; } { idle_inhibit = "fullscreen"; })
            (centeredFloat "bitwarden-popup" { class = "${bitwardenClass}Default$"; } "0.3" "0.6")
            (windowRule "bitwarden-privacy" { class = "${bitwardenClass}.+$"; } { no_screen_share = true; })
            (centeredFloat "brave-sign-in" {
              inherit class;
              initial_title = exact signInTitles;
            } "0.3" "0.7")
            (centeredFloat "brave-task-manager" { initial_title = "^Task Manager - Brave$"; } "0.7" "0.7")
          ];
        };
        # Some popups only acquire their title after the initial window rules run.
        extraConfig = "runtime.watch_sign_in(${lookup classes}, ${lookup signInTitles})\n";
      };
      xdg.mimeApps.defaultApplications = mimeDefaults "browser" "brave-browser.desktop";
      programs.brave = {
        enable = true;
        commandLineArgs = [
          "--ozone-platform=wayland"
          "--password-store=gnome-libsecret"
        ]
        ++ lib.optionals personal [
          "\${XDG_RUNTIME_DIR:+--disk-cache-dir=\"$XDG_RUNTIME_DIR/brave-cache\"}"
          "--disk-cache-size=${toString (1024 * 1024 * 1024)}"
        ];
      };
    };
}
