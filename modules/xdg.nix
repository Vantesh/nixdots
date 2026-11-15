let
  # These programs build paths from HOME even when XDG variables are set.
  withDataHome =
    pkgs: package: command: directory:
    pkgs.symlinkJoin {
      inherit (package) name;
      paths = [ package ];
      nativeBuildInputs = [ pkgs.makeWrapper ];
      postBuild = ''
        wrapProgram "$out/bin/${command}" \
          --run 'export HOME="''${XDG_DATA_HOME:-$HOME/.local/share}/${directory}"' \
          --run '${pkgs.coreutils}/bin/mkdir -p -m 700 -- "$HOME" || exit 1'
      '';
    };
in
{
  perSystem = { pkgs, ... }: {
    packages.android-tools = withDataHome pkgs pkgs.android-tools "adb" "android";
  };

  flake.modules.homeManager.desktop = { pkgs, ... }: {
    _module.args.withDataHome = withDataHome pkgs;
    xdg.userDirs = {
      enable = true;
      createDirectories = true;
    };
  };

  flake.modules.homeManager.shell =
    {
      config,
      lib,
      osConfig,
      ...
    }:
    let
      inherit (config.xdg)
        cacheHome
        configHome
        dataHome
        stateHome
        ;
    in
    {
      xdg = {
        enable = true;
        localBinInPath = true;
      };
      home = {
        preferXdgDirectories = true;
        # Absolute paths avoid environment.d ordering dependencies.
        sessionVariables = {
          CARGO_HOME = "${dataHome}/cargo";
          RUSTUP_HOME = "${dataHome}/rustup";

          GOPATH = "${dataHome}/go";
          GOMODCACHE = "${cacheHome}/go/mod";
          NODE_REPL_HISTORY = "${stateHome}/node_repl_history";
          PNPM_HOME = "${dataHome}/pnpm";

          PYTHON_HISTORY = "${stateHome}/python/history";
          PYTHONPYCACHEPREFIX = "${cacheHome}/python";
          PYTHONUSERBASE = "${dataHome}/python";

          _JAVA_OPTIONS = "-Djava.util.prefs.userRoot=${configHome}/java";
          DOCKER_CONFIG = "${configHome}/docker";
          ANDROID_USER_HOME = "${dataHome}/android";
          WINEPREFIX = "${dataHome}/wine";
          GNUPGHOME = "${dataHome}/gnupg";
          CUDA_CACHE_PATH = "${cacheHome}/nv";

          SQLITE_HISTORY = "${stateHome}/sqlite_history";
          MYSQL_HISTFILE = "${stateHome}/mysql_history";
          LESSHISTFILE = "${stateHome}/less_history";
        };
        sessionPath = [
          "${dataHome}/cargo/bin"
          "${dataHome}/go/bin"
          "${dataHome}/npm/bin"
        ];
      };
      programs.npm = {
        enable = true;
        package = null;
        settings = {
          prefix = "${dataHome}/npm";
          cache = "${cacheHome}/npm";
          init-module = "${configHome}/npm/config/npm-init.js";
          logs-dir = "${stateHome}/npm/logs";
        };
      };
      programs.man.package = lib.mkIf osConfig.documentation.man.man-db.enable (lib.mkDefault null);
      systemd.user.tmpfiles.rules = [ "d %S/python 0700" ];
    };
}
