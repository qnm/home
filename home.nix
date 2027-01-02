{ pkgs, lib, ... }:

let
  isLinux = pkgs.stdenv.hostPlatform.isLinux;
  isDarwin = pkgs.stdenv.hostPlatform.isDarwin;
  unsupported = builtins.abort "Unsupported Platform";
in
{
  imports = [
    ./work.nix
    ./path.nix
    ./shell.nix
    ./user.nix
    ./aliases.nix
    ./programs.nix
    ./claude-code.nix
    ./skills.nix
    ./memwatch.nix
    ./heavylock.nix
    ./pushgate.nix
    ./worktreeguard.nix
    ./globguard.nix
    ./wtclean.nix
    ./overlay.nix
    ./replysign.nix
    ./handoffwrap.nix
    ./ghop.nix
    ./ghtoken.nix
    ./fnox.nix
    ./colima.nix
    ./rex.nix
    ./hunk.nix
    ./agents-status.nix
    ./blood.nix
  ];

  # Single source of truth for theming; per-program modules follow this flavor.
  # Opt individual programs out with `catppuccin.<program>.enable = false;`.
  catppuccin = {
    enable = true;
    autoEnable = true;
    flavor = "mocha";
    sources.vscode = pkgs.vscode-extensions.catppuccin.catppuccin-vsc // {
      override = _: pkgs.vscode-extensions.catppuccin.catppuccin-vsc;
    };
    # Use the nixpkgs build (substitutable from cache.nixos.org) instead of
    # catppuccin/nix's, which forces a VSCode Marketplace download at build time.
    sources.vscode-icons = pkgs.vscode-extensions.catppuccin.catppuccin-vsc-icons;
  };

  manual.manpages.enable = false;

  programs.pi.coding-agent.enable = true;
  programs.pi.coding-agent.settings.shellPath = "${pkgs.fish}/bin/fish";
  programs.pi.coding-agent.settings.defaultProvider = "deepinfra";
  programs.pi.coding-agent.settings.defaultModel = "moonshotai/Kimi-K2.7-Code";
  programs.pi.coding-agent.settings.packages = [
    # shared
    # only one lsp extension: both register `lsp_diagnostics` and pi refuses
    # to load the second. @narumitw ships default server configs; plain
    # pi-lsp needs a hand-written ~/.pi/agent/lsp.json.
    "npm:@narumitw/pi-lsp"
    "npm:@narumitw/pi-github-pr"
    "npm:pi-deepinfra"
  ]
  ++ lib.optionals isDarwin [
    # work
    "npm:pi-linear"
    "npm:pi-pstack"
  ];
  programs.pi.coding-agent.settings.defaultTools = [ "+codemode" ];
  programs.pi.catppuccin.enable = true;

  home.username = "qnm";
  home.homeDirectory =
    if isLinux then
      "/home/qnm"
    else if isDarwin then
      "/Users/qnm"
    else
      unsupported;

  # packages are just installed (no configuration applied)
  # programs are installed and configuration applied to dotfiles
  home.packages =
    with pkgs;
    (
      [
        nil
        nixfmt
        cargo
        pkg-config
        openssl
        curl
        unzip
        # yadm
        jq
        wget
        gnupg
        nodejs_22
        ffmpeg
        dua
        bun
        libffi
        fzf
        just
        codespelunker
        uv
        quint
        (runCommand "timeout" { } "mkdir -p $out/bin && ln -s ${coreutils}/bin/timeout $out/bin/timeout")
      ]
      ++ lib.optionals isLinux [
        # GNU/Linux packages
        yt-dlp
      ]
    );

  home.sessionVariables = lib.mkIf isDarwin {
    NODE_OPTIONS = "--dns-result-order=ipv4first";
  };

  targets.genericLinux.enable = isLinux;

  fonts.fontconfig.enable = true;
  home.stateVersion = "22.11"; # To figure this out (in-case it changes) you can comment out the line and see what version it expected.
  programs.home-manager.enable = true;

  # Darwin-specific settings - link apps instead of copying
  targets.darwin.linkApps.enable = lib.mkIf isDarwin true;
}
