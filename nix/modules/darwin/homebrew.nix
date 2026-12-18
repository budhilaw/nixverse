# GUI apps and a few CLIs that are better served by Homebrew than by nixpkgs.
# This is the base set every Mac gets. Personal extras are added in
# configurations/darwin/macbook-air.nix; the lists merge. `zap` uninstalls
# any cask a host doesn't list, data and all.
{ config, lib, ... }:

{
  homebrew = {
    enable = true;
    global.brewfile = true;
    # nix-darwin passes --zap --force-cleanup, which needs Homebrew 5+.
    onActivation.cleanup = "zap";
    # Every switch refreshes Homebrew and upgrades what is outdated, so the
    # CLIs it installs do not sit on the version they were first installed at.
    # Casks that update themselves are left to do so.
    onActivation.autoUpdate = true;
    onActivation.upgrade = true;

    brews = [
      "protobuf"
      "kcat"
      "bitwarden-cli"
      "glab"
    ];

    # WhatsApp and Bitwarden are pinned in the dock (system-defaults.nix);
    # Passepartout holds the OpenVPN profiles.
    masApps = {
      # "Passepartout" = 1433648537;
      "WhatsApp Messenger" = 310633997;
      "Bitwarden" = 1352778147;
    };

    casks = [
      # browsers
      "brave-browser"
      # "search-browser"
      # "google-chrome"

      # productivity
      "vorssaint"
      "raycast"
      "rectangle"
      "hiddenbar"
      "shottr"

      # chat
      "zoom"
      "lark"
      "microsoft-teams"

      # developer tools
      "dbeaver-community"
      "iterm2"
      "orbstack"
      "postman"
      "claude"
      # "codex"

      "streetpea/streetpea/chiaki-ng"

      # fonts
      "font-caskaydia-mono-nerd-font"
    ];
  };

  environment.shellInit = lib.mkIf config.homebrew.enable ''
    eval "$(${config.homebrew.prefix}/bin/brew shellenv)"
  '';
}
