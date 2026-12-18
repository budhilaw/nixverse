# Every app upgrade leaves the old /nix/store copy registered with Launch
# Services, so "Open With" lists one entry per version. Drop them after apps land.
{ lib, pkgs, ... }:

{
  home.activation.forgetStoreApps = lib.mkIf pkgs.stdenv.hostPlatform.isDarwin (
    lib.hm.dag.entryAfter [ "copyApps" "linkApps" ] ''
      lsregister=/System/Library/Frameworks/CoreServices.framework/Frameworks/LaunchServices.framework/Support/lsregister
      if [ -x "$lsregister" ]; then
        "$lsregister" -dump 2>/dev/null \
          | /usr/bin/sed -n 's/^path: *\(\/nix\/store\/.*\.app\) (0x[0-9a-f]*)$/\1/p' \
          | /usr/bin/grep -v '\.app/' | /usr/bin/sort -u \
          | while IFS= read -r app; do
              run "$lsregister" -u "$app" 2>/dev/null || true
            done || true
      fi
    ''
  );
}
