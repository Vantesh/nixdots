{
  flake.modules.nixos.system = {
    programs.nh.enable = true;
    nix = {
      settings = {
        use-xdg-base-directories = true;
        experimental-features = [
          "nix-command"
          "flakes"
        ];
      };

      channel.enable = false;
    };

    nixpkgs.config.allowUnfree = true;
  };
}
