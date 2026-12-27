{ config, ... }:

{
  programs = {
    git.lfs.enable = true;
    git = {
      enable = true;
      signing.format = null;

      settings = {
        user = {
          name = "PandeCode";
          email = "pandeshawnbenjamin@gmail.com";
        };

        init.defaultBranch = "main";
        color.ui = "auto";

        alias = {
          p = "push";
          puhs = "push";
          psuh = "push";
          pshu = "push";
          sphu = "push";
          phsu = "push";

          ignore = "update-index --assume-unchanged";
          ignored = ''!git ls-files -v | grep "^[[:lower:]]"'';
          unignore = "update-index --no-assume-unchanged";
          squash = ''!f(){ git reset --soft HEAD~''${1} && git commit --edit -m"$(git log --format=%B --reverse HEAD..HEAD@{1})"; };f'';

          lg = "log --all --color --graph --pretty=format:'%Cred%h%Creset -%C(yellow)%d%Creset %s %Cgreen(%cr) %C(bold blue)<%an>%Creset' --abbrev-commit";
          l = "log --pretty=format:'%C(yellow)%h %ad%Cred%d %Creset%s%Cblue [%cn]' --decorate --date=short";
          a = "add";
          ap = "add -p";
          c = "commit --verbose";
          ca = "commit -a --verbose";
          cm = "commit -m";
          cam = "commit -a -m";
          m = "commit --amend --verbose";
          d = "diff";
          ds = "diff --stat";
          dc = "diff --cached";
          s = "status -s";
          sc = ''show --pretty="" --name-only HEAD'';
          co = "checkout";
          cob = "checkout -b";
          b = "for-each-ref --sort=-authordate --format='%(authordate)%09%(objectname:short)%09%(refname:short)' refs/heads";
          la = "config --get-regexp ^alias\\.";
        };
      };
    };

    # jj reads its own config, so it gets the same name and email as git
    jujutsu = {
      enable = true;
      # base.nix puts jj on every machine, for root too
      package = null;
      settings = {
        inherit (config.programs.git.settings) user;

        ui.default-command = "log";

        # every repo of mine has one owner, so a bookmark on origin is always
        # mine to push; `jj git init` in an old git repo tracks main at once
        remotes.origin.auto-track-bookmarks = "*";

        # `jj bookmark advance` moves main to the newest commit that has a
        # message and changes, never onto the empty working copy
        revsets.bookmark-advance-to = "closest_pushable(@)";
        revset-aliases."closest_pushable(to)" =
          ''heads(::to & mutable() & ~description(exact:"") & (~empty() | merges()))'';

        aliases = {
          # `jj c msg`: commit like git would, refusing an empty working
          # copy, then move main onto the new commit
          c = [
            "util"
            "exec"
            "--"
            "bash"
            "-c"
            # bash
            ''
              set -euo pipefail
              if [ "$(jj log --no-graph -r @ -T empty)" = true ]; then
                echo "jj c: nothing changed in @, nothing to commit" >&2
                exit 1
              fi
              if [ $# -eq 0 ]; then
                jj commit
              else
                jj commit -m "$*"
              fi
              jj bookmark advance
            ''
            ""
          ];
          push = [
            "git"
            "push"
          ];
          fetch = [
            "git"
            "fetch"
          ];
          # every commit, not only the ones near @
          la = [
            "log"
            "-r"
            "all()"
          ];
        };
      };
    };

    delta = {
      enable = true;
      enableGitIntegration = true;
      enableJujutsuIntegration = true;
      # delta shares bat's themes but does not read its config
      options = {
        syntax-theme = config.programs.bat.config.theme;
        ${config.stylix.polarity} = true;
      };
    };

    gh = {
      enable = true;
      gitCredentialHelper.enable = true;
    };

    lazygit = {
      enable = true;
      settings.gui = {
        nerdFontsVersion = "3";
        border = "single";
      };
    };
  };
}
