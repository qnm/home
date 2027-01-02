{ pkgs, lib, ... }:
let
  collectGarbage = {
    ProgramArguments = [
      "/nix/var/nix/profiles/default/bin/nix-collect-garbage"
      "--delete-older-than"
      "14d"
    ];
    StartCalendarInterval = [
      {
        Weekday = 0;
        Hour = 12;
        Minute = 0;
      }
    ];
  };
in
{
  launchd.daemons.nix-gc.serviceConfig = collectGarbage;
  launchd.user.agents.nix-gc.serviceConfig = collectGarbage;

  # set version
  system.stateVersion = 4;
  system.primaryUser = "qnm";

  programs.zsh.enable = true;
  programs.fish.enable = true;
  environment.shells = [ pkgs.fish ];

  # System Apps
  environment.systemPackages = with pkgs; [
    unnaturalscrollwheels
  ];

  nix = {
    enable = false;
  };

  environment.etc."nix/nix.custom.conf" = {
    # the stock file the determinate installer leaves behind. without this
    # nix-darwin refuses to take the file over.
    knownSha256Hashes = [ "3bd68ef979a42070a44f8d82c205cfd8e8cca425d91253ec2c10a88179bb34aa" ];
    text = ''
      extra-substituters = https://cache.numtide.com https://pi.cachix.org https://nix-community.cachix.org
      extra-trusted-public-keys = niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g= pi.cachix.org-1:lGeoGJaZ5ZDabuRzkcD5EBTNnDM4HJ1vqeOxlWk1Flk= nix-community.cachix.org-1:mB9FSh9qf2dCimDSUo8Zy7bkq5CX+/rkCWyvRCYg3Fs=
    '';
  };

  # Setup Keyboard
  system.keyboard = {
    enableKeyMapping = true;
    remapCapsLockToControl = true;
  };

  system.defaults = {
    NSGlobalDomain = {
      AppleInterfaceStyle = "Dark";
      ApplePressAndHoldEnabled = false;
    };
    dock.autohide = true;
    finder.FXPreferredViewStyle = "clmv";
    WindowManager.EnableTiledWindowMargins = false;
    ".GlobalPreferences"."com.apple.mouse.scaling" = 3.0;
  };

  networking.applicationFirewall.enable = true;

  # hack in the obsidian cli
  programs.fish.shellAliases = {
    obsidian = "/Applications/Obsidian.app/Contents/MacOS/Obsidian";
  };

  # Add ability to used TouchID for sudo authentication
  security.pam.services.sudo_local.touchIdAuth = true;

  # I'd rather not have telemetry on my package manager.
  environment.variables.HOMEBREW_NO_ANALYTICS = "1";

  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      cleanup = "zap";
      upgrade = false;
    };

    brews = [
      "yt-dlp"
      "mole"
      "ampcode/tap/ampcode"
    ];

    # Update these applicatons manually.
    # As brew would update them by unninstalling and installing the newest
    # version, it could lead to data loss.
    casks = [
      "claude-code@latest"
      "firefox"
      "1password"
      "steam"
      "ollama-app"
      "google-chrome"
      "home-assistant"
      "keepingyouawake"
      "zed"
      "openlogi"
      "bysiber/cleardisk/cleardisk"
      "grandperspective"
      "amp-app"
      "antigravity"
      "antigravity-cli"
      "ghostty"
      "handy"
      "helium-browser"
      "ladybird"
      "monitorcontrol"
      "obsidian"
      "openvpn-connect"
      "syncthing-app"
      "vlc"
    ];

    taps = [
      {
        name = "ampcode/tap";
        trusted = true;
      }
      {
        name = "bysiber/cleardisk";
        trusted = true;
      }
    ];

    # Install manually from App Store: Kagi
    masApps = {
      "1Password for Safari" = 1569813296;
      LocalSend = 1661733229;
    };
  };
}
