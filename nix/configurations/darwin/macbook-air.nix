# MacBook Air M4 — the daily driver.
{
  config,
  inputs,
  lib,
  pkgs,
  ezModules,
  ...
}:

{
  imports = lib.attrValues ezModules;

  # Keep the existing machine name (ez-configs would default it to the
  # attribute name "macbook-air").
  networking.hostName = "budhilaw";
  networking.computerName = "budhilaw";

  system.stateVersion = 4;
  nixpkgs.hostPlatform = "aarch64-darwin";

  # nix-darwin's manual build trips on nixos-render-docs flags; we never read it.
  documentation.enable = false;
  # Builds a separate darwin-system just for the uninstaller; not needed with
  # Determinate Nix. Run `nix run nix-darwin#darwin-uninstaller` ad hoc if ever.
  system.tools.darwin-uninstaller.enable = false;

  environment.variables = {
    LANG = "en_US.UTF-8";
    LC_ALL = "en_US.UTF-8";
  };

  # Personal apps, on top of the base set in modules/darwin/homebrew.nix.
  homebrew = {
    # NetBird comes from its own tap, not nixpkgs: netbird-ui there is a GTK
    # build that doesn't run on macOS. The cask installs the daemon itself
    # (/Library/LaunchDaemons/netbird.plist), so services.netbird stays off.
    taps = [
      "netbirdio/tap"
      "stablyai/orca"
    ];
    brews = [
      "netbirdio/tap/netbird"
      # opencode 2.x — nixpkgs only ships v1 (no provider `body`/extra-body
      # support), so take it from Homebrew where the formula tracks 2.x.
      "opencode"
    ];

    casks = [
      # networking
      "netbirdio/tap/netbird-ui"

      # productivity
      "protonvpn"
      "cap"

      # dev
      # Orca (orca.dev) runs several coding agents in parallel worktrees.
      # Full tap name on purpose: the bare `orca` cask is plotly's renderer.
      "stablyai/orca/orca"

      # chat
      "discord"
      "telegram"

      # media
      "iina"
      "moonlight"
      "mounty"
      "obs"

      # android
      "android-file-transfer"
    ];
  };

  home-manager.users.budhilaw = {
    # Keys, work identity and server aliases: the private half of this flake.
    imports = [ "${inputs.private}/home.nix" ];
    within.host = "macbook-air";

    # Secrets for the wrappers below come from Bitwarden through rbw, which
    # asks for the master password (pinentry) when the vault is locked.
    # Set up once: `rbw config set email <address>`,
    # `rbw config set pinentry pinentry-mac`, `rbw login`.
    programs.rbw.enable = true;

    # Official Lark OpenAPI MCP for Claude Code. App ID/secret live in the
    # Bitwarden item "lark-mcp" (username = app ID, password = app secret),
    # never in the store. Register once:
    #   claude mcp add lark-mcp --scope user -- lark-mcp mcp --oauth --token-mode user_access_token
    # The `mcp` subcommand only exposes the read-only tools below; the app's
    # scopes are read-only anyway, so write tools would just fail.
    home.packages = [
      (pkgs.writeShellApplication {
        name = "lark-mcp";
        runtimeInputs = [
          pkgs.stable.nodejs_24
          pkgs.rbw
        ];
        text = ''
          # Credentials go through the environment, not argv, so they don't
          # show up in `ps`. The npm release is pinned; bump it here.
          APP_ID=$(rbw get lark-mcp --field username)
          APP_SECRET=$(rbw get lark-mcp)
          export APP_ID APP_SECRET LARK_DOMAIN=https://open.larksuite.com
          tools="bitable.v1.appTable.list,bitable.v1.appTableField.list,bitable.v1.appTableRecord.search"
          tools+=",docx.builtin.search,docx.v1.document.rawContent,docx.v1.documentBlock.list"
          tools+=",wiki.v2.space.list,wiki.v2.space.getNode,wiki.v2.spaceNode.list,drive.v1.file.list"
          tools+=",drive.v1.fileComment.list,drive.v1.fileCommentReply.list"
          tools+=",im.v1.chat.list,im.v1.message.list"
          if [ "''${1:-}" = mcp ]; then set -- "$@" -t "$tools"; fi
          exec npx -y @larksuiteoapi/lark-mcp@0.5.1 "$@"
        '';
      })
      # Grafana MCP (grafana/mcp-grafana). The service-account token is the
      # password of the Bitwarden item "mcp-grafana", the URL its custom
      # field "url". Registered per project with `claude mcp add --scope local`.
      (pkgs.writeShellApplication {
        name = "mcp-grafana";
        runtimeInputs = [
          pkgs.mcp-grafana
          pkgs.rbw
        ];
        text = ''
          GRAFANA_URL=$(rbw get mcp-grafana --field url)
          GRAFANA_SERVICE_ACCOUNT_TOKEN=$(rbw get mcp-grafana)
          export GRAFANA_URL GRAFANA_SERVICE_ACCOUNT_TOKEN
          exec mcp-grafana "$@"
        '';
      })
      # Official Bitwarden MCP (bitwarden/mcp-server), pinned. It drives the
      # Homebrew `bw` CLI. No session token is configured: the vault starts
      # locked and the `unlock` tool opens a native macOS password dialog, so
      # the master password never passes through the model. Run `bw login`
      # once, then register per project rather than for every session:
      #   claude mcp add bitwarden --scope local -- bitwarden-mcp
      (pkgs.writeShellApplication {
        name = "bitwarden-mcp";
        runtimeInputs = [ pkgs.stable.nodejs_24 ];
        text = ''
          export BW_CLI_PATH=${config.homebrew.prefix}/bin/bw
          exec npx -y @bitwarden/mcp-server@2026.7.0 "$@"
        '';
      })
      # CodeGraph: local code graph + MCP server for Claude Code. Pinned npm
      # release, telemetry off; bump the version here instead of
      # `codegraph upgrade`. Index a repo with `codegraph init`. Register once:
      #   claude mcp add-json codegraph --scope user \
      #     '{"type":"stdio","command":"codegraph","args":["serve","--mcp"],"alwaysLoad":true}'
      (pkgs.writeShellApplication {
        name = "codegraph";
        runtimeInputs = [ pkgs.stable.nodejs_24 ];
        text = ''
          export CODEGRAPH_TELEMETRY=0 DO_NOT_TRACK=1
          exec npx -y @colbymchenry/codegraph@1.6.2 "$@"
        '';
      })
    ];
  };

  # iTerm2 default profile ("New Bookmarks:0"). These are nested array
  # entries, which `defaults write` cannot address, so PlistBuddy it is.
  # Runs as root against the user's plist; in-place edits keep ownership.
  system.activationScripts.postActivation.text = ''
    itermPlist="/Users/budhilaw/Library/Preferences/com.googlecode.iterm2.plist"
    if [ -f "$itermPlist" ]; then
      /usr/libexec/PlistBuddy \
        -c "Set ':New Bookmarks:0:Columns' 110" \
        -c "Set ':New Bookmarks:0:Rows' 35" \
        -c "Set ':New Bookmarks:0:Character Encoding' 4" \
        -c "Set ':New Bookmarks:0:Normal Font' 'CaskaydiaMonoNF-Regular 14'" \
        -c "Set ':New Bookmarks:0:Non Ascii Font' 'CaskaydiaMonoNF-Regular 14'" \
        -c "Set ':New Bookmarks:0:Window Type' 12" \
        -c "Set ':New Bookmarks:0:Transparency' 0.15" \
        -c "Set ':New Bookmarks:0:Blur' 1" \
        -c "Set ':New Bookmarks:0:Blur Radius' 5" \
        "$itermPlist" 2>/dev/null || true
      for kv in "Set Local Environment Vars|integer|2" "Custom Locale|string|en_US.UTF-8" "Show Mark Indicators|bool|false"; do
        IFS='|' read -r key type value <<< "$kv"
        /usr/libexec/PlistBuddy -c "Delete ':New Bookmarks:0:$key'" "$itermPlist" 2>/dev/null || true
        /usr/libexec/PlistBuddy -c "Add ':New Bookmarks:0:$key' $type '$value'" "$itermPlist" 2>/dev/null || true
      done
      # Natural Text Editing keybindings. PlistBuddy on macOS 26 aborts when
      # given more than ~14 -c commands at once, so one binding per call.
      /usr/libexec/PlistBuddy -c "Delete ':New Bookmarks:0:Keyboard Map'" "$itermPlist" 2>/dev/null || true
      /usr/libexec/PlistBuddy -c "Add ':New Bookmarks:0:Keyboard Map' dict" "$itermPlist" 2>/dev/null || true
      printf '%s\n' \
        '0x7f-0x80000|11|0x1b 0x7f' \
        '0x7f-0x100000|11|0x15' \
        '0xf702-0x280000|10|b' \
        '0xf702-0x300000|11|0x1' \
        '0xf703-0x280000|10|f' \
        '0xf703-0x300000|11|0x5' \
        '0xf728-0x0|11|0x4' \
        '0xf728-0x80000|10|d' \
      | while IFS='|' read -r key action text; do
        /usr/libexec/PlistBuddy \
          -c "Add ':New Bookmarks:0:Keyboard Map:$key' dict" \
          -c "Add ':New Bookmarks:0:Keyboard Map:$key:Action' integer $action" \
          -c "Add ':New Bookmarks:0:Keyboard Map:$key:Text' string '$text'" \
          "$itermPlist" 2>/dev/null || true
      done
    fi
  '';
}
