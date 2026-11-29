{
  apps.shell.rbw =
    {
      lib,
      pkgs,
      rbwPinentry,
      ...
    }:
    {
      programs.rbw.enable = true;
      _module.args.rbwPinentry = lib.mkDefault pkgs.pinentry-curses;
      home.packages = [ rbwPinentry ];

      # Merge at activation: email and other runtime state stay out of the store.
      home.activation.configureRbw = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
        run ${pkgs.python3}/bin/python3 -I ${./configure.py} ${lib.getExe rbwPinentry}
      '';

      # Prefer the session's existing agent; otherwise use rbw without exporting a key.
      xdg.configFile."environment.d/20-ssh.conf".text = ''
        SSH_AUTH_SOCK=''${SSH_AUTH_SOCK:-''${XDG_RUNTIME_DIR}/rbw/ssh-agent-socket}
      '';
    };

  flake.modules.homeManager.desktop =
    {
      appEnabled,
      lib,
      pkgs,
      ...
    }:
    {
      # appEnabled itself comes from _module.args, so guard only this value.
      _module.args.rbwPinentry = lib.mkIf (appEnabled "rbw") pkgs.pinentry-qt;
    };
}
