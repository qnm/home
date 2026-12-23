{
  config,
  pkgs,
  lib,
  ...
}:
let
  workOrg = import ./workorg.nix;
  settingsPath = "${config.programs.claude-code.configDir}/settings.json";
  declared = config.home.file.${settingsPath}.source;
in
{
  # Skills are cloned from their upstreams and wired up by ./skills.nix.
  programs.claude-code = {
    enable = true;
    package = pkgs.claude-code;

    settings = {
      enabledPlugins = {
        "growth-skills@growth-skills" = true;
        "pstack@pstack-claude" = true;
      };
      extraKnownMarketplaces = {
        pstack-claude = {
          source = {
            source = "github";
            repo = "michael-denyer/pstack-claude";
          };
        };
        growth-skills = {
          source = {
            source = "github";
            repo = "amberelectric/growth-skills";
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
        "Bash(snow *)"
        "Bash(snowsql *)"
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
        command = "bunx -y ccstatusline@2.2.34";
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
        filesystem = {
          allowWrite = [
            "~/Developer/${workOrg}"
          ];
        };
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
    merged=$(${pkgs.coreutils}/bin/mktemp)
    ${lib.getExe pkgs.jq} -s -f ${./claude-code/merge-settings.jq} "$base" "$previous" ${declared} >"$merged"
    run install -m 600 "$merged" "$target.tmp"
    run mv -f "$target.tmp" "$target"
    run install -m 600 ${declared} "$previous"
    rm -f "$base" "$merged"
  '';
}
