# Shared home-manager profile for budhilaw on every host. Host-specific parts
# (dev-tool toggles, MCP wrappers) are set from the host config via
# home-manager.users.budhilaw; keys and server aliases come from the private
# input.
{
  lib,
  ezModules,
  osConfig,
  ...
}:

{
  imports = lib.attrValues ezModules;

  home = rec {
    username = "budhilaw";
    stateVersion = "25.11";
    homeDirectory = osConfig.users.users.${username}.home;
  };

  within.ssh = {
    enable = true;
    publicKeys.id_ed25519_personal = "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIAVtM3ijBnlhJzKAttdc22AbJzHt0iTqB+A9t5LKrLrv ericsson@budhilaw.com";
  };

  # Everything else (work and business keys, server and homelab aliases)
  # comes from the private input; see the host config.
  programs.ssh.settings."github.com" = {
    User = "git";
    IdentityFile = "~/.ssh/id_ed25519_personal";
    IdentitiesOnly = true;
  };
}
