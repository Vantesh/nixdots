{
  flake.modules.homeManager.home = { config, lib, ... }: {
    home.activation.checkGitConfig = lib.hm.dag.entryBefore [ "writeBoundary" ] ''
      gitConfig=${lib.escapeShellArg "${config.xdg.configHome}/git/config"}
      if [[ -f "$gitConfig" && ! -L "$gitConfig" ]]; then
        echo "Merge $gitConfig into ~/.gitconfig and move the original aside before switching." >&2
        exit 1
      fi
    '';

    programs.git = {
      enable = true;
      settings = {
        init.defaultBranch = "main";
        core.untrackedCache = true;
        transfer.fsckObjects = true;
        fetch.prune = true;
        push.autoSetupRemote = true;
        pull.rebase = true;
        rebase.autoSquash = true;
        rebase.missingCommitsCheck = "error";
        merge.conflictStyle = "zdiff3";
        rerere.enabled = true;

        commit.verbose = true;
        diff.algorithm = "histogram";
        diff.colorMoved = "plain";
        status.showStash = true;
        stash.showPatch = true;
        help.autocorrect = "prompt";
        column.ui = "auto";
        branch.sort = "-committerdate";
        tag.sort = "version:refname";
        log.abbrevCommit = true;
        log.graphColor = "blue,yellow,cyan,magenta,green,red";

        color.branch = {
          current = "magenta";
          local = "default";
          remote = "yellow";
          upstream = "green";
          plain = "blue";
        };
        color.decorate = {
          HEAD = "red";
          branch = "blue";
          tag = "yellow";
          remoteBranch = "magenta";
        };
      };

      ignores = [
        ".DS_Store"
        ".AppleDouble"
        ".LSOverride"
        "Thumbs.db"
        "ehthumbs.db"
        "Desktop.ini"
        "*.sw[k-p]"
        "*~"
        "*.sublime-workspace"
        ".scratch/"
      ];
    };
  };
}
