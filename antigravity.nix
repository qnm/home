# Antigravity CLI (`agy`) and Antigravity App theming.
#
# Both surfaces store runtime state in mutable JSON files that Antigravity
# rewrites on its own, so like claude-code.nix we merge only the theme keys on
# activation rather than replacing the files with read-only store symlinks.
{
  config,
  lib,
  pkgs,
  ...
}:
let
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  jsonFormat = pkgs.formats.json { };

  cliDir = "${config.home.homeDirectory}/.gemini/antigravity-cli";
  cliSettingsPath = "${cliDir}/settings.json";
  appConfigPath = "${config.home.homeDirectory}/.gemini/config/config.json";
  appStoragePath =
    if isDarwin then
      "${config.home.homeDirectory}/Library/Application Support/Antigravity/app_storage.json"
    else
      "${config.xdg.configHome}/Antigravity/app_storage.json";

  # Native Antigravity CLI themes (https://antigravity.google/docs/themes).
  # `paintScreen` stays false so the terminal's own Catppuccin Mocha background
  # and opacity (configured via catppuccin/nix in home.nix) remain intact.
  catppuccinMochaTheme = {
    name = "Catppuccin Mocha";
    base = "dark";
    light = false;
    paintScreen = false;
    chromaStyle = "catppuccin-mocha";
    colors = {
      bg = "#1e1e2e";
      fg = "#cdd6f4";
      accent = "#cba6f7";
      border = "#45475a";
      userFg = "#89b4fa";
      agentFg = "#a6e3a1";
      addFg = "#a6e3a1";
      removeFg = "#f38ba8";
      lineNumFg = "#6c7086";
      toolFg = "#fab387";
      taskFg = "#b4befe";
      errorFg = "#f38ba8";
      warningFg = "#f9e2af";
      linkFg = "#74c7ec";
      mutedFg = "#a6adc8";
      dimFg = "#6c7086";
      hoverBg = "#313244";
      searchBg = "#45475a";
      searchActiveBg = "#585b70";
    };
    code = {
      keyword = "#cba6f7";
      string = "#a6e3a1";
      comment = "#6c7086";
      number = "#fab387";
      type = "#f9e2af";
      func = "#89b4fa";
      atom = "#fab387";
      variable = "#cdd6f4";
      builtin = "#f38ba8";
      operator = "#89dceb";
      meta = "#f5c2e7";
      property = "#b4befe";
      tag = "#89b4fa";
    };
  };

  catppuccinLatteTheme = {
    name = "Catppuccin Latte";
    base = "light";
    light = true;
    paintScreen = false;
    chromaStyle = "catppuccin-latte";
    colors = {
      bg = "#eff1f5";
      fg = "#4c4f69";
      accent = "#8839ef";
      border = "#bcc0cc";
      userFg = "#1e66f5";
      agentFg = "#40a02b";
      addFg = "#40a02b";
      removeFg = "#d20f39";
      lineNumFg = "#9ca0b0";
      toolFg = "#fe640b";
      taskFg = "#7287fd";
      errorFg = "#d20f39";
      warningFg = "#df8e1d";
      linkFg = "#209fb5";
      mutedFg = "#6c6f85";
      dimFg = "#9ca0b0";
      hoverBg = "#ccd0da";
      searchBg = "#bcc0cc";
      searchActiveBg = "#acb0be";
    };
    code = {
      keyword = "#8839ef";
      string = "#40a02b";
      comment = "#9ca0b0";
      number = "#fe640b";
      type = "#df8e1d";
      func = "#1e66f5";
      atom = "#fe640b";
      variable = "#4c4f69";
      builtin = "#d20f39";
      operator = "#04a5e5";
      meta = "#ea76cb";
      property = "#7287fd";
      tag = "#1e66f5";
    };
  };

  # Antigravity App built-in "Catppuccin" preset seeds (dark: Macchiato,
  # light: Latte), matching what the desktop app writes to ~/.gemini/config/config.json.
  appDarkSeeds = builtins.toJSON {
    background = "#24273A";
    foregroundOverride = "#CAD3F5";
    preset = "Catppuccin";
    primary = "#C6A0F6";
  };

  appLightSeeds = builtins.toJSON {
    background = "#EFF1F5";
    foregroundOverride = "#4C4F69";
    preset = "Catppuccin";
    primary = "#8839EF";
  };
in
{
  home.file.".gemini/antigravity-cli/themes/catppuccin-mocha.json".source =
    jsonFormat.generate "catppuccin-mocha.json" catppuccinMochaTheme;

  home.file.".gemini/antigravity-cli/themes/catppuccin-latte.json".source =
    jsonFormat.generate "catppuccin-latte.json" catppuccinLatteTheme;

  home.activation.antigravityTheme = lib.hm.dag.entryAfter [ "linkGeneration" ] ''
    _agy_merge_json() {
      local target="$1"
      local file_mode="$2"
      local dir_mode="$3"
      local jq_filter="$4"
      local dir merged

      dir="$(${pkgs.coreutils}/bin/dirname "$target")"
      merged="$(${pkgs.coreutils}/bin/mktemp)"

      if [ -f "$target" ] && [ ! -L "$target" ] && [ -s "$target" ]; then
        if ! ${lib.getExe pkgs.jq} -e 'type == "object"' "$target" >/dev/null 2>&1; then
          echo "antigravity: $target is not a valid JSON object; skipping" >&2
          rm -f "$merged"
          return 0
        fi
        ${lib.getExe pkgs.jq} "$jq_filter" "$target" >"$merged"
        if ${lib.getExe pkgs.jq} -e -n --slurpfile cur "$target" --slurpfile next "$merged" '$cur == $next' >/dev/null 2>&1; then
          rm -f "$merged"
          return 0
        fi
      else
        printf '{}\n' | ${lib.getExe pkgs.jq} "$jq_filter" >"$merged"
      fi

      [ -d "$dir" ] || run ${pkgs.coreutils}/bin/install -d -m "$dir_mode" "$dir"
      run ${pkgs.coreutils}/bin/install -m "$file_mode" "$merged" "$target.tmp"
      run ${pkgs.coreutils}/bin/mv -f "$target.tmp" "$target"
      rm -f "$merged"
    }

    # Antigravity CLI (~/.gemini/antigravity-cli/settings.json)
    _agy_merge_json \
      ${lib.escapeShellArg cliSettingsPath} \
      600 \
      755 \
      '.colorScheme = "Catppuccin Mocha" | .darkColorScheme = "Catppuccin Mocha" | .lightColorScheme = "Catppuccin Latte"'

    # Antigravity App shared user settings (~/.gemini/config/config.json)
    _agy_merge_json \
      ${lib.escapeShellArg appConfigPath} \
      600 \
      755 \
      ${lib.escapeShellArg ".userSettings = ((.userSettings // {}) | .customThemeSeedsDark = ${appDarkSeeds} | .customThemeSeedsLight = ${appLightSeeds})"}

    # Antigravity App Electron UI storage (app_storage.json)
    _agy_merge_json \
      ${lib.escapeShellArg appStoragePath} \
      600 \
      700 \
      '."theme-preset-dark" = "Catppuccin" | ."theme-preset-light" = "Catppuccin" | .hubSurfaceBackgroundColor = "#24273A"'

    unset -f _agy_merge_json
  '';
}
