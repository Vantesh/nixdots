{
  apps.shell.television =
    {
      lib,
      config,
      options,
      osConfig,
      pkgs,
      ...
    }:
    let
      search = lib.getExe pkgs.nix-search-tv;
      host = "${config.home.sessionVariables.NH_OS_FLAKE}#nixosConfigurations.${osConfig.networking.hostName}";
      optionChannel = name: label: path: prefixLength: {
        metadata = {
          inherit name;
          description = "Inspect ${label} options in the local checkout";
        };
        source.command = ''
          nix eval --raw ${lib.escapeShellArg host} --apply 'h:
            let lib = h.pkgs.lib; in
            lib.concatMapStringsSep "\n" (o: lib.showOption (lib.drop ${toString prefixLength} o.loc))
              (lib.collect lib.isOption h.${path})
          ' | grep -E '^[a-zA-Z0-9_."-]+$'
        '';
        preview.command = ''
          nix eval --raw ${lib.escapeShellArg "${host}.${path}"}.'{}' --apply 'o:
            let
              show = v:
                if builtins.isFunction v then "<function>"
                  else if builtins.isAttrs v then
                    if v.type or null == "derivation" then v.name
                    else "<attributes: " + builtins.concatStringsSep ", " (builtins.attrNames v) + ">"
                else if builtins.isPath v then toString v
                else v;
              value = if builtins.isList o.value then map show o.value else show o.value;
            in "Defined in:\n" + builtins.concatStringsSep "\n" o.files
              + "\n\nValue:\n" + (if o.isDefined then builtins.toJSON value else "<unset>")
          '
        '';
      };
      nixChannel = name: { index, description }: {
        metadata = { inherit name description; };
        # Keep the single-quoted preview argument intact.
        source.command = "${search} print --indexes ${index} | grep -vE \"^Indexing packages|/ indexing failed:|'\"";
        preview.command = "${search} preview --indexes ${index} -- '{}'";
      };
    in
    {
      # The NixOS flake exposes the evaluated Home Manager config, not its options.
      lib.stark = { inherit options; };
      programs = {
        fish.interactiveShellInit = lib.mkAfter ''
          function __zoxide_zi --description "Jump to a directory using Television"
              set -l query (string join " " -- $argv)
              set -l result (command tv zoxide --input "$query" --keybindings 'enter = "confirm_selection"')
              or return $status
              test (count $result) -eq 1; and test -n "$result"
              or return 1
              __zoxide_cd -- "$result"
          end
        '';
        bash.initExtra = lib.mkMerge [
          # Atuin must bind history after Television.
          (lib.mkBefore ''
            eval "$(${lib.getExe config.programs.television.package} init bash)"
          '')
          # Override zi after Home Manager initializes Zoxide.
          (lib.mkOrder 2100 ''
            __zoxide_zi() {
              local result
              result=$(command tv zoxide --input "$*" --keybindings 'enter = "confirm_selection"') || return "$?"
              [[ -n "$result" && "$result" != *$'\n'* ]] || return 1
              __zoxide_cd "$result"
            }
          '')
        ];
        television = {
          enable = true;
          extraPackages = [ ];
          enableBashIntegration = false;
          enableZshIntegration = false;
          enableNushellIntegration = false;
          settings = fromTOML (builtins.readFile ./config.toml);
          channels =
            lib.mapAttrs nixChannel {
              nixpkgs-unstable = {
                index = "nixpkgs";
                description = "Search rolling Nixpkgs releases (not the repository pins)";
              };
              nixos-options = {
                index = "nixos";
                description = "Search NixOS unstable options";
              };
              home-manager-options = {
                index = "home-manager";
                description = "Search the upstream Home Manager manual";
              };
            }
            // {
              stark-config = {
                metadata = {
                  name = "stark-config";
                  description = "Inspect installed application configuration";
                  requirements = [ "stark" ];
                };
                source.command = "stark config --list";
                preview.command = "stark config '{}'";
              };
              nixos-config = optionChannel "nixos-config" "NixOS" "options" 0;
              home-manager-config =
                optionChannel "home-manager-config" "Home Manager"
                  "config.home-manager.users.${config.home.username}.lib.stark.options"
                  3;
              nixos-generations = {
                metadata = {
                  name = "nixos-generations";
                  description = "Compare each generation with the previous available one";
                  requirements = [ "stark" ];
                };
                source = {
                  command = "stark gen | tac";
                  display = ''{split:\t:0}  {split:\t:1}'';
                  output = ''{split:\t:0}'';
                  no_sort = true;
                };
                preview.command = ''stark gen diff {split:\t:0}'';
              };
            };
        };
      };
      xdg.configFile."fish/functions/__tv_entries.fish".source = ./__tv_entries.fish;
      xdg.configFile."television/cable" = {
        source = ./cable;
        recursive = true;
      };
    };

  flake.modules.homeManager.desktop =
    { appEnabled, lib, ... }:
    lib.mkIf (appEnabled "television") {
      programs.television.settings.ui.theme = "noctalia";
      programs.noctalia.settings.theme.templates.user.television = {
        input_path = "${./theme.toml}";
        output_path = "$XDG_CONFIG_HOME/television/themes/noctalia.toml";
      };
    };
}
