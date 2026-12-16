{ pins, self, ... }:
{
  perSystem = { pkgs, ... }: {
    packages.lez = pkgs.runCommand "lez" { } ''
      tar -xzf ${pins.lez-x86_64} lez
      install -Dm755 lez "$out/bin/lez"
      mkdir -p "$out/share/fish/vendor_completions.d"
      "$out/bin/lez" --completions fish > "$out/share/fish/vendor_completions.d/lez.fish"
    '';
  };

  flake.modules.homeManager.shell =
    { pkgs, ... }:
    {
      home.packages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.lez ];
      xdg.configFile = {
        "lez/config.toml".text = ''
          [icons]
          icons = "auto"

          [theme]
          name = "rounded"
          color_scale = "size"
        '';
        "lez/themes/rounded.yml".source = ./rounded.yml;
      };
    };
}
