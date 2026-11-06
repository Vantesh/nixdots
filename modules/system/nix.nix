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

        min-free = 5 * 1024 * 1024 * 1024;
        max-free = 15 * 1024 * 1024 * 1024;
      };

      channel.enable = false;
    };

    nixpkgs.config.allowUnfree = true;
  };
}
