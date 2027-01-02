{ lib, pkgs, ... }:
{
  # On macOS, Zed comes from the `zed` Homebrew cask (see darwin/base.nix).
  # Theme light/dark comes from catppuccin/nix.
  programs.zed-editor = {
    enable = true;
    package = lib.mkDefault (if pkgs.stdenv.hostPlatform.isDarwin then null else pkgs.zed-editor);
    mutableUserSettings = true;
    mutableUserKeymaps = true;
    extensions = [
      "swift"
      "nix"
      "xy-zed"
      "catppuccin"
      "sql"
    ];
    userSettings = {
      cli_default_open_behavior = "existing_window";
      project_panel = {
        entry_spacing = "standard";
        dock = "right";
      };
      use_system_window_tabs = false;
      edit_predictions = {
        provider = "zed";
      };
      telemetry = {
        diagnostics = false;
        metrics = false;
      };
      agent_servers = {
        claude-acp = {
          type = "registry";
        };
      };
      base_keymap = "VSCode";
      "editor.codeActionsOnSave" = {
        "source.fixAll.eslint" = true;
      };
      "jupyter.enabled" = true;
      vim_mode = true;
      load_direnv = "shell_hook";
      ui_font_size = 16;
      buffer_font_size = 16;
      theme = {
        mode = "system";
      };
      terminal = {
        font_family = "CaskaydiaCove Nerd Font";
      };
      lsp = {
        vtsls = {
          settings = {
            typescript = {
              preferences = {
                importModuleSpecifier = "relative";
              };
            };
          };
        };
      };
    };
    userKeymaps = [
      {
        context = "Editor";
        bindings = {
          ctrl-j = "editor::AcceptInlineCompletion";
        };
      }
    ];
  };
}
