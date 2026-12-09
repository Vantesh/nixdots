{
  flake.modules.homeManager.shell =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    {
      # Zoxide's interactive picker uses fzf unless Television overrides it.
      home.packages = lib.optional (!config.programs.television.enable) pkgs.fzf;

      programs.zoxide = {
        enable = true;
        options = [
          "--cmd"
          "cd"
        ];
      };
    };
}
