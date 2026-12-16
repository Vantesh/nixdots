{
  flake.modules.homeManager.desktop =
    {
      lib,
      config,
      personal,
      ...
    }:
    let
      inherit (lib.generators) mkLuaInline toLua;
      bindWith = flags: key: action: description: {
        _args = [
          key
          (mkLuaInline action)
          (flags // { inherit description; })
        ];
      };
      bind = bindWith { };
      repeatKey = bindWith { repeating = true; };
      drag = bindWith { mouse = true; };
      dispatch = name: args: "hl.dsp.${name}(${toLua { } args})";
      launch = command: dispatch "exec_cmd" "uwsm-app -- ${command}";
      ipc = command: launch "noctalia msg ${command}";
      layout = name: message: ''runtime.layout_msg("${name}", "${message}")'';
      scroll = layout "scrolling";
      fullscreen =
        mode:
        dispatch "window.fullscreen" {
          inherit mode;
          action = "toggle";
        };
      desktop = ''require("show_desktop").toggle'';
      gesture =
        fingers: direction: mods: action:
        { inherit fingers direction action; } // lib.optionalAttrs (mods != null) { inherit mods; };
      airplaneNotice = lib.escapeShellArg ''case "$(rfkill list)" in *"Soft blocked: yes"*) notify-send "rfkill" "Airplane mode is on" -u critical --icon wifi;; esac'';

      arrow =
        direction: x: y:
        let
          key = lib.toUpper direction;
          target.direction = builtins.substring 0 1 direction;
          resize = {
            inherit x y;
            relative = true;
          };
        in
        [
          (bind "SUPER + ${key}" (dispatch "focus" target) "Move focus ${direction}")
          (bind "SUPER + SHIFT + ${key}" (dispatch "window.move" target) "Move window ${direction}")
          (repeatKey "SUPER + ALT + ${key}" (dispatch "window.resize" resize) "Resize window ${direction}")
        ];

      workspaces = lib.concatMap (
        id:
        let
          workspace = toString id;
          key = if id == 10 then "0" else workspace;
        in
        [
          (bind "SUPER + ${key}" (dispatch "focus" { inherit workspace; }) "Switch to workspace ${workspace}")
          (bind "SUPER + SHIFT + ${key}" (dispatch "window.move" {
            inherit workspace;
          }) "Move window to workspace ${workspace}")
          (bind "SUPER + ALT + ${key}" (dispatch "window.move" {
            inherit workspace;
            follow = false;
          }) "Move to workspace ${workspace} (silent)")
        ]
      ) (lib.range 1 10);

      shellBindings = [
        (bind "SUPER + SPACE" (ipc "panel-toggle launcher") "Open app launcher")
        (bind "ALT + SPACE" (ipc "panel-toggle launcher") "Open app launcher")
        (bind "SUPER + SHIFT + SPACE" (ipc "panel-toggle control-center") "Open control center")
        (bind "SUPER + N" (ipc "panel-toggle noctalia/notes:panel") "Open notes")
        (bind "SUPER + comma" (ipc "panel-toggle launcher /emo ") "Open emoji picker")
        (bind "SUPER + V" (ipc "panel-toggle clipboard") "Open clipboard manager")
        (bind "SUPER + W" (ipc "panel-toggle wallpaper") "Open wallpaper picker")
        (bind "SUPER + TAB" (ipc "window-switcher hold") "Open window switcher")
        (bind "SUPER + SHIFT + DELETE" (ipc "session logout") "Logout")
        (bind "XF86PowerOff" (ipc "panel-toggle session") "Open power menu")
        (bind "SUPER + Escape" (ipc "panel-toggle session") "Open session menu")
        (bind "SUPER + SHIFT + I" (ipc "caffeine-toggle") "Toggle idle inhibitor")
        (bind "SUPER + SHIFT + N" (ipc "nightlight-force-toggle") "Toggle forced night light")
        (bind "SUPER + slash" (ipc "settings-open") "Open Noctalia settings")

        (bind "Print" (ipc "screenshot-region") "Screenshot region")
        (bind "SUPER + S" (ipc "screenshot-region") "Screenshot region")
        (bind "SUPER + Print" (ipc "screenshot-fullscreen") "Screenshot focused monitor")
        (bind "CTRL + Print" (ipc "screenshot-fullscreen pick") "Pick monitor to screenshot")
        (bind "SHIFT + Print" (ipc "screenshot-fullscreen all") "Screenshot all monitors")
        (bind "ALT + Print" (ipc "screenshot-annotate") "Freeze screen and annotate screenshot")
        (bind "SUPER + SHIFT + S" (ipc "screenshot-annotate") "Freeze screen and annotate screenshot")
        (bind "SUPER + G" (ipc "plugin noctalia/screen_recorder:service all toggle")
          "Toggle screen recorder"
        )

        (hardware "XF86MonBrightnessUp" (ipc "brightness-up current 5") "Increase brightness")
        (hardware "XF86MonBrightnessDown" (ipc "brightness-down current 5") "Decrease brightness")
        (hardware "XF86AudioRaiseVolume" (ipc "volume-up 5") "Increase volume")
        (hardware "XF86AudioLowerVolume" (ipc "volume-down 5") "Decrease volume")
        (hardware "XF86AudioMute" (ipc "volume-mute") "Toggle audio mute")
        (hardware "XF86AudioMicMute" (ipc "mic-mute") "Toggle microphone mute")
        (media "XF86AudioNext" (ipc "media next") "Next media track")
        (media "XF86AudioPause" (ipc "media toggle") "Pause/play media")
        (media "XF86AudioPlay" (ipc "media toggle") "Play media")
        (media "XF86AudioPrev" (ipc "media previous") "Previous media track")
        (media "XF86AudioStop" (ipc "media stop") "Stop media")
      ]
      ++ lib.optional personal (
        bind "SUPER + F2" (ipc "panel-toggle vantesh/hyprbinds:cheatsheet") "Open keybinds help"
      );
      hardware = bindWith {
        locked = true;
        repeating = true;
      };
      media = bindWith { locked = true; };
      byKey = builtins.groupBy (
        binding: builtins.head binding._args
      ) config.wayland.windowManager.hyprland.settings.bind;
      duplicates = builtins.attrNames (lib.filterAttrs (_: entries: builtins.length entries > 1) byKey);
    in
    {
      _module.args.launchBinding = key: command: bind key (launch command);
      assertions = [
        {
          assertion = duplicates == [ ];
          message = "Duplicate Hyprland shortcuts: ${lib.concatStringsSep ", " duplicates}";
        }
      ];
      wayland.windowManager.hyprland.extraLuaFiles.show_desktop = {
        content = ./show_desktop.lua;
        autoLoad = false;
      };
      wayland.windowManager.hyprland.settings = {
        gameMode._var = {
          general = {
            gaps_in = 0;
            gaps_out = 0;
            border_size = 1;
          };
          animations.enabled = false;
          decoration = {
            rounding = 0;
            active_opacity = 1;
            inactive_opacity = 1;
            shadow.enabled = false;
            blur.enabled = false;
          };
        };
        bind = [
          (bind "SUPER + RETURN" (launch "xdg-terminal-exec") "Open terminal")
          (bind "SUPER + L" (launch "loginctl lock-session $XDG_SESSION_ID") "Lock screen")
          (hardware "XF86RFKill" (launch "sh -c ${airplaneNotice}") "Toggle airplane mode")

          (bind "SUPER + CTRL + ALT + LEFT" (dispatch "window.move" {
            monitor = "-1";
          }) "Move window to previous monitor")
          (bind "SUPER + CTRL + ALT + RIGHT" (dispatch "window.move" {
            monitor = "+1";
          }) "Move window to next monitor")
          (bind "SUPER + CTRL + LEFT" (dispatch "window.move" {
            workspace = "r-1";
          }) "Move window to previous workspace")
          (bind "SUPER + CTRL + RIGHT" (dispatch "window.move" {
            workspace = "r+1";
          }) "Move window to next workspace")
          (bind "SUPER + mouse_down" (dispatch "focus" { workspace = "e-1"; }) "Previous workspace (scroll)")
          (bind "SUPER + mouse_up" (dispatch "focus" { workspace = "e+1"; }) "Next workspace (scroll)")

          (bind "SUPER + F" (fullscreen "maximized") "Toggle fake fullscreen")
          (bind "SUPER + SHIFT + F" (fullscreen "fullscreen") "Toggle real fullscreen")
          (bind "SUPER + A" "runtime.toggle_float" "Float active window")
          (bind "SUPER + SHIFT + C" "hl.dsp.window.center()" "Center window")
          (bind "SUPER + Y" "hl.dsp.window.pin()" "Pin floating window")
          (bind "SUPER + D" desktop "Show desktop")
          (bind "SUPER + Q" "hl.dsp.window.close()" "Close active window")
          (bind "SUPER + SHIFT + Q" "hl.dsp.window.kill()" "Force-close active window")
          (drag "SUPER + mouse:272" "hl.dsp.window.drag()" "Hold to move window")
          (drag "SUPER + mouse:273" "hl.dsp.window.resize()" "Hold to resize window")

          (bind "SUPER + J" (layout "dwindle" "togglesplit") "Toggle split direction (dwindle)")
          (bind "SUPER + SHIFT + J" (layout "dwindle" "swapsplit") "Swap split (dwindle)")
          (bind "SUPER + ALT + bracketleft" (scroll "colresize -conf") "Narrow column (scrolling)")
          (bind "SUPER + ALT + bracketright" (scroll "colresize +conf") "Widen column (scrolling)")
          (bind "SUPER + SHIFT + bracketleft" (scroll "move -col") "Scroll columns left (scrolling)")
          (bind "SUPER + SHIFT + bracketright" (scroll "move +col") "Scroll columns right (scrolling)")
          (bind "SUPER + SHIFT + mouse_down" (scroll "move +col") "Scroll columns right (scrolling)")
          (bind "SUPER + SHIFT + mouse_up" (scroll "move -col") "Scroll columns left (scrolling)")
          (bind "SUPER + SHIFT + G" "hl.dsp.group.toggle()" "Toggle window group")
          (bind "SUPER + bracketleft" "hl.dsp.group.prev()" "Previous tab in group")
          (bind "SUPER + bracketright" "hl.dsp.group.next()" "Next tab in group")

          (bind "SUPER + SHIFT + R" "hl.dsp.reload_config()" "Reload Hyprland config")
          (bind "SUPER + F1" "runtime.game_mode(gameMode)" "Toggle game mode")
          (repeatKey "SUPER + equal" "runtime.zoom(1.1)" "Zoom in")
          (repeatKey "SUPER + minus" "runtime.zoom(1 / 1.1)" "Zoom out")
          (repeatKey "SUPER + BackSpace" "runtime.zoom()" "Reset zoom")
        ]
        ++ arrow "left" (-30) 0
        ++ arrow "right" 30 0
        ++ arrow "up" 0 (-30)
        ++ arrow "down" 0 30
        ++ workspaces
        ++ shellBindings;

        gesture = [
          (gesture 4 "down" null (mkLuaInline desktop))
          (gesture 3 "pinch" "CTRL" (mkLuaInline "runtime.toggle_float"))
          (gesture 3 "swipe" "ALT" "resize")
          (gesture 3 "swipe" "CTRL" "move")
          (gesture 4 "up" null (
            mkLuaInline ''function() hl.exec_cmd("uwsm-app -- noctalia msg window-switcher") end''
          ))
        ];
      };
    };
}
