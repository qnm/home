{
  config,
  pkgs,
  lib,
  ...
}:
{
  programs.direnv.enable = true;
  programs.direnv.nix-direnv.enable = true;
  programs.dircolors.enable = true;
  programs.ripgrep = {
    enable = true;
    arguments = [
      "--type-add=tsx:*.tsx"
    ];
  };
  programs.mergiraf = {
    enable = true;
    enableGitIntegration = true;
  };
  programs.difftastic.enable = true;

  # Shared mise config. On Omarchy, omarchy.nix sets package = null so the
  # system /usr/bin/mise is used instead of pkgs.mise.
  programs.mise = {
    enable = true;
    package = lib.mkDefault pkgs.mise;
    mutableSettings = true;
    enableBashIntegration = lib.mkDefault true;
    enableZshIntegration = lib.mkDefault true;
    enableFishIntegration = lib.mkDefault true;
    enableNushellIntegration = lib.mkDefault false;
    globalConfig = {
      settings = {
        experimental = true;
      };
    };
  };

  # Mirror nix-darwin's homebrew activation: sync declared global mise tools
  # after linkGeneration and miseMutableConfig have placed the config files.
  # Do not prune here — Omarchy sets upgrade.auto_prune = false so running
  # sessions do not lose binaries underneath them.
  home.activation.miseInstall = lib.hm.dag.entryAfter [ "linkGeneration" "miseMutableConfig" ] (
    let
      miseBin =
        if config.programs.mise.package == null then
          "/usr/bin/mise"
        else
          lib.getExe config.programs.mise.package;
    in
    ''
      if [ -x ${lib.escapeShellArg miseBin} ]; then
        PATH="${
          lib.makeBinPath [
            pkgs.nodejs_22
            pkgs.bun
          ]
        }:$PATH" \
          run ${lib.escapeShellArg miseBin} install || echo "mise: install failed, switch again to retry"
      fi
    ''
  );

  programs.ghostty = {
    enable = true;
    package = if pkgs.stdenv.hostPlatform.isDarwin then null else pkgs.ghostty;
    settings = {
      # theme is set by catppuccin/nix (see `catppuccin` in home.nix)
      font-family = "CaskaydiaCove Nerd Font Mono";
      font-size = 15;
      shell-integration-features = "no-cursor,sudo,no-title";
      cursor-style = "block";
      background-opacity = 0.96;
      mouse-hide-while-typing = true;
      mouse-scroll-multiplier = 2;
      window-padding-balance = true;
      window-save-state = "always";
      keybind = [
        "shift+enter=text:\\n"
      ];
    }
    // lib.optionalAttrs pkgs.stdenv.hostPlatform.isDarwin {
      macos-titlebar-style = "transparent";
      window-colorspace = "display-p3";
    };
    installVimSyntax = pkgs.stdenv.hostPlatform.isLinux;
    enableFishIntegration = true;
  };
  # programs.goose-cli.enable = true;
  # Zed binary comes from the `zed` Homebrew cask (see darwin/base.nix).
  # Settings/keymap live as plain JSON in this repo and are symlinked into
  # ~/.config/zed/ via mkOutOfStoreSymlink so Zed can write back to them.
  home.file = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin {
    ".config/zed/settings.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Developer/qnm/home/zed/settings.json";
    ".config/zed/keymap.json".source =
      config.lib.file.mkOutOfStoreSymlink "${config.home.homeDirectory}/Developer/qnm/home/zed/keymap.json";
  };
}
