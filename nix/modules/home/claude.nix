# One Claude Code subscription per tree: a separate config dir means a
# separate login, settings, MCP servers and history. The first matching path
# wins, so nested trees go before their parents. Anywhere else uses the
# default account in ~/.claude. Only applies when `claude` starts from a fish
# shell, not from the VS Code extension. Log in once inside each tree with
# `/login`.
{ lib, config, ... }:

let
  cfg = config.within.claude;
in
{
  options.within.claude.accounts = lib.mkOption {
    type = lib.types.listOf (
      lib.types.submodule {
        options = {
          path = lib.mkOption {
            type = lib.types.str;
            description = "Directory tree, relative to $HOME.";
          };
          configDir = lib.mkOption {
            type = lib.types.str;
            description = "Claude Code config directory for that tree, relative to $HOME.";
          };
        };
      }
    );
    default = [ ];
    description = "Directory trees that run Claude Code under their own account.";
  };

  config.programs.fish.functions.claude = lib.mkIf (cfg.accounts != [ ]) {
    wraps = "claude";
    body = ''
      for entry in ${lib.concatMapStringsSep " " (a: "${a.path}=${a.configDir}") cfg.accounts}
        set -l kv (string split -m1 = -- $entry)
        if string match -qi -- "$HOME/$kv[1]/*" "$PWD/"
          CLAUDE_CONFIG_DIR=$HOME/$kv[2] command claude $argv
          return $status
        end
      end
      command claude $argv
    '';
  };
}
