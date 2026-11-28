{
  config,
  inputs,
  lib,
  pins,
  ...
}:
let
  inherit (config.flake.modules) homeManager;
in
{
  flake.modules.nixos.system = { config, pkgs, ... }: {
    imports = [ inputs.home-manager.nixosModules.home-manager ];
    options.stark = {
      user = lib.mkOption { type = lib.types.nonEmptyStr; };
      personal = lib.mkOption {
        type = lib.types.bool;
        internal = true;
        default = false;
      };
    };
    config.users.users.${config.stark.user} = {
      isNormalUser = true;
      extraGroups = [ "wheel" ];
      shell = pkgs.fish;
    };
    config.home-manager = {
      useGlobalPkgs = true;
      useUserPackages = true;
      sharedModules = [
        homeManager.home
        { home.stateVersion = lib.mkDefault config.system.stateVersion; }
      ];
    };
  };
  flake.modules.homeManager.home = { osConfig, ... }: {
    _module.args = {
      inherit pins;
      inherit (osConfig.stark) personal;
      appEnabled = name: osConfig.apps.${name} or false;
    };
  };
}
