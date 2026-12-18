{
  flake.modules = {
    nixos.system = { lib, ... }: {
      programs.fish = {
        enable = lib.mkDefault true;
        useBabelfish = true;
        # Keep the interactive listing shortcuts in Home Manager.
        shellAliases = {
          ls = null;
          ll = null;
        };
      };
    };

    homeManager.shell =
      {
        lib,
        pins,
        pkgs,
        ...
      }:
      {
        programs.fish = {
          enable = true;
          shellAliases.cp = "cp -i";

          interactiveShellInit = lib.mkAfter ''
            # Scripts must bypass interactive command wrappers.
            set -p fish_function_path ${./interactive} ${pins.safe-rm}/functions
            bind escape,escape 'fish_commandline_prepend sudo'
            set -g fish_greeting
            function clear --description 'Clear the screen and the command line'
                command clear
                commandline -f clear-screen
            end

            function prompt_newline --on-event fish_postexec
                printf "\n"
            end
          '';
        };

        home.packages = [ pkgs.ouch ];

        xdg.configFile."fish/functions" = {
          source = ./functions;
          recursive = true;
        };
      };
  };
}
