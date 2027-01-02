{
  config,
  pkgs,
  lib,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  workorg = pkgs.callPackage ./workorg.nix { };
  settingsPath = "${config.programs.claude-code.configDir}/settings.json";
  declared = config.home.file.${settingsPath}.source;
in
{
  # Skills are cloned from their upstreams and wired up by ./skills.nix.
  programs.mise.globalConfig.tools."npm:ccstatusline" = "2.2.34";

  programs.fish.functions.claude-update = lib.mkIf isDarwin {
    description = "Update claude-code to the latest release";
    body = ''
      set -l before (claude --version 2>/dev/null)
      brew update; and brew upgrade --cask claude-code@latest
      or return
      echo "claude-code: $before -> "(claude --version)
    '';
  };

  programs.claude-code = {
    enable = true;
    package = null;

    settings = {
      enabledPlugins = lib.optionalAttrs isDarwin {
        "growth-skills@growth-skills" = true;
        "pstack@pstack-claude" = true;
      };
      extraKnownMarketplaces = lib.optionalAttrs isDarwin {
        pstack-claude = {
          source = {
            source = "github";
            repo = "michael-denyer/pstack-claude";
          };
        };
      };
      disableWorkflows = true;
      cleanupPeriodDays = 60;
      permissions.deny = [
        "CronCreate"
        "CronDelete"
        "CronList"
        "Bash(git clean *)"
        "Bash(git restore *)"
        "Bash(git checkout -- *)"
        "Bash(git reset --hard *)"
        "Bash(git stash)"
        "Bash(git stash push *)"
        "Bash(git stash pop *)"
        "Bash(git stash apply *)"
        "Bash(git worktree remove *)"
        "Bash(pnpm store prune*)"
      ]
      ++ lib.optionals isDarwin [
        "Bash(snow *)"
        "Bash(snowsql *)"
      ]
      ++ [
        "Read(**/.env)"
        "Read(**/.env.*)"
        "Read(~/.ssh/**)"
        "Read(~/.aws/**)"
        "Read(~/.config/op/**)"
      ];
      env = {
        CLAUDE_CODE_SUBAGENT_MODEL = "sonnet";
        CLAUDE_CODE_AUTO_COMPACT_WINDOW = "400000";
        DISABLE_TELEMETRY = "1";
        DISABLE_ERROR_REPORTING = "1";
      };
      statusLine = {
        type = "command";
        command = "${config.xdg.dataHome}/mise/shims/ccstatusline";
        padding = 0;
        refreshInterval = 10;
      };
      sandbox = {
        enabled = true;
        allowUnsandboxedCommands = false;
        failIfUnavailable = true;
        excludedCommands = [
          "op *"
          "gh *"
          "git push"
          "git push *"
        ];
      }
      // lib.optionalAttrs isDarwin {
        network = {
          allowMachLookup = [ "com.apple.trustd.agent" ];
        };
      };
    };
  };

  home.file."${config.programs.claude-code.configDir}/CLAUDE.md".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Developer/qnm/home/claude-code/CLAUDE.md";

  home.file."${config.programs.claude-code.configDir}/pstack-models.md".source =
    config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Developer/qnm/home/claude-code/pstack-models.md";

  home.file.${settingsPath}.enable = lib.mkForce false;

  home.activation.claudeSettings = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    target=${lib.escapeShellArg settingsPath}
    previous=${lib.escapeShellArg "${config.programs.claude-code.configDir}/.settings-declared.json"}
    base=$(${pkgs.coreutils}/bin/mktemp)
    if [ -f "$target" ] && [ ! -L "$target" ]; then cat "$target" >"$base"; else echo '{}' >"$base"; fi
    [ -f "$previous" ] || echo '{}' >"$previous"
    # If the lookup fails, keep the org from last time, so a locked Keychain
    # does not remove the settings that name it. Non-darwin hosts skip work org
    # settings altogether.
    ${
      if isDarwin then
        ''
          org=$(${lib.getExe workorg}) || org=$(${lib.getExe pkgs.jq} -r '.extraKnownMarketplaces."growth-skills".source.repo // "" | split("/")[0] // ""' "$previous")
          [ -n "$org" ] || echo "workorg: no work org found, leaving it out of the Claude settings" >&2
        ''
      else
        ''org=""''
    }
    full=$(${pkgs.coreutils}/bin/mktemp)
    ${lib.getExe pkgs.jq} --arg org "$org" -f ${./claude-code/add-work-org.jq} ${declared} >"$full"
    merged=$(${pkgs.coreutils}/bin/mktemp)
    ${lib.getExe pkgs.jq} -s -f ${./claude-code/merge-settings.jq} "$base" "$previous" "$full" >"$merged"
    run install -m 600 "$merged" "$target.tmp"
    run mv -f "$target.tmp" "$target"
    run install -m 600 "$full" "$previous"
    rm -f "$base" "$full" "$merged"
  '';
}
