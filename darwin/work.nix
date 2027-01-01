{ ... }:
{
  programs.ssh.extraConfig = ''
    Host github.com
      IdentityAgent "~/Library/Group Containers/2BUA8C4S2C.com.1password/t/agent.sock"
  '';

  homebrew = {
    enable = true;

    onActivation = {
      autoUpdate = false;
      cleanup = "zap";
      upgrade = false;
    };

    brews = [
      "watchman"
    ];

    # Update these applicatons manually.
    # As brew would update them by unninstalling and installing the newest
    # version, it could lead to data loss.
    casks = [
      "pop-app"
      "android-studio"
      "linear"
      "notion"
      "miniconda"
      "aws-vpn-client"
      "dbeaver-community"
      "claude"
      "docker/tap/sbx"
    ];

    taps = [
      {
        name = "docker/tap";
        trusted = true;
      }
    ];

    # Install manually: Xcode (xcode-select --install or App Store)
    masApps.Slack = 803453959;
  };
}
