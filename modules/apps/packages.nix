{
  apps.shell.gh = { pkgs, ... }: { home.packages = [ pkgs.gh ]; };

  flake.modules.homeManager.shell = { pkgs, ... }: { home.packages = [ pkgs.nixfmt ]; };
}
