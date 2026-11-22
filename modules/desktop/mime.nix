{ lib, ... }:
let
  types = lib.importJSON ./mimeTypes.json;
in
{
  _module.args.mimeDefaults = role: desktop: lib.genAttrs types.${role} (_: desktop);

  flake.modules.homeManager.desktop = {
    xdg.mimeApps.enable = true;
    assertions = [
      {
        assertion = lib.allUnique (lib.concatLists (builtins.attrValues types));
        message = "Each MIME type must appear only once in mimeTypes.json.";
      }
    ];
  };
}
