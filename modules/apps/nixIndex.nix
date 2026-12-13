{ pins, ... }:
{
  flake.modules.homeManager.shell = {
    imports = [ pins.nix-index-database.homeModules.default ];
    programs.nix-index-database.comma.enable = true;
  };
}
