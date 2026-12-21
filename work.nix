{ pkgs, ... }:

let
  workOrg = import ./workorg.nix;
  androidPath = "$HOME/Library/Android/sdk";
in
{
  home.packages = with pkgs; [
    slack
    # watchman: install via Homebrew (folly fails to build on aarch64-darwin
    # in the pinned nixpkgs; missing memset-benchmark-darwin.patch)
    # android-studio won't run on m3
    # cypress won't install on aarch64-darwin

    # for commits
    # husky  # removed: conflicts with husky bundled inside pi-coding-agent

    # for k8s
    # tilt broken build
    yarn

    fnm

    awscli2
    ssm-session-manager-plugin
    aws-vault
    aws-sam-cli

    # Migrated from Homebrew
    csvkit
    duckdb
    go_1_25
    snowflake-cli

    poetry
    sqlfluff
    aws-cdk-cli

    # Data Build Tool with adapters
    (dbt.withAdapters (adapters: [
      adapters.dbt-snowflake
    ]))
    libpq

    _1password-cli

    eas-cli

    openvpn
  ];

  home.sessionPath = [
    (androidPath + "/emulator")
    (androidPath + "/platform-tools")
  ];

  home.shellAliases = {
    # this is the profile I created in Android Studio
    "droid" = "~/Library/Android/sdk/emulator/emulator -avd \"Pixel_4a_API_35\"";
  };

  programs.git.includes = [
    {
      condition = "gitdir:~/Developer/${workOrg}/";
      contents = {
        url."git@github.com:${workOrg}/".insteadOf = "https://github.com/${workOrg}/";
        core.sshCommand = "ssh -o IdentitiesOnly=yes -i ~/.ssh/github-amber.pub";
      };
    }
  ];

  programs.java = {
    enable = true;
    package = pkgs.zulu17;
  };

  programs.rbenv = {
    enable = true;
    plugins = [
      {
        name = "ruby-build";
        src = pkgs.fetchFromGitHub {
          owner = "rbenv";
          repo = "ruby-build";
          rev = "v20260327";
          hash = "sha256-7k7GGPUhJcfL6z83bQDvpuFaWz0IpUbw/7OY3xnN5+g=";
        };
      }
    ];
  };

  # programs.awscli = {
  #   enable = true;
  #   settings = {
  #     "default" = {
  #       region = "ap-southeast-2";
  #       output = "json";
  #     };
  #   };
  # };
}
