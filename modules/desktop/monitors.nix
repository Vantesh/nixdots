{ lib, ... }:
let
  monitor = lib.mkOption {
    type = lib.types.submodule {
      options = {
        output = lib.mkOption { type = lib.types.nonEmptyStr; };
        position = lib.mkOption {
          type = lib.types.nonEmptyStr;
          default = "auto";
        };
        mode = lib.mkOption {
          type = lib.types.nonEmptyStr;
          default = "preferred";
        };
        scale = lib.mkOption {
          type = lib.types.numbers.positive;
          default = 1;
        };
      };
    };
  };
in
{
  flake.modules.nixos.desktop =
    { config, ... }:
    let
      cfg = config.desktop;
    in
    {
      options.desktop.displays = lib.mkOption {
        description = "Optional primary and secondary display layout.";
        default = null;
        type = lib.types.nullOr (
          lib.types.submodule {
            options = {
              primary = monitor;
              secondary = monitor;
            };
          }
        );
      };
      config.assertions = [
        {
          assertion = cfg.displays == null || cfg.displays.primary.output != cfg.displays.secondary.output;
          message = "desktop.displays requires two different outputs";
        }
      ];
    };
}
