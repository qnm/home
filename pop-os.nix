# Pop!_OS / COSMIC-only host settings, imported by `qnm@pop-os` in flake.nix.
{ ... }:

{
  systemd.user.services.cosmic-display = {
    Unit.Description = "Set cosmic display settings";
    Unit.After = [ "graphical-session.target" ];
    Unit.ConditionPathExists = [ "/usr/bin/cosmic-randr" ];
    Install.WantedBy = [ "graphical-session.target" ];
    Service = {
      Type = "oneshot";
      ExecStart = "/usr/bin/cosmic-randr mode DP-3 3440 1440 --refresh 144 --adaptive-sync true";
    };
  };

  xdg.configFile."cosmic/com.system76.CosmicComp/v1/xkb_config".text = ''
    (
      rules: "",
      model: "pc105",
      layout: "us",
      variant: "",
      options: Some("ctrl:nocaps"),
      repeat_delay: 600,
      repeat_rate: 25,
    )
  '';

  xdg.configFile."cosmic/com.system76.CosmicComp/v1/input_config".text = ''
    (
      state: Enabled,
      acceleration: Some((
        profile: None,
        speed: -0.3291627775420733,
      )),
      scroll_config: Some((
        method: None,
        natural_scroll: Some(true),
        scroll_button: None,
        scroll_factor: None,
      )),
    )
  '';
}
