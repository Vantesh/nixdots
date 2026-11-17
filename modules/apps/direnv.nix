{
  flake.modules.homeManager.shell = {
    programs.direnv = {
      enable = true;
      enableGitIntegration = true;
      silent = true;
    };
    programs.git.ignores = [ ".envrc.local" ];
  };
}
