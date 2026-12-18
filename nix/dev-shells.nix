# `nix develop ~/.config/nixverse#<name>` (or the `nd <name>` fish function).
{ inputs, ... }:

{
  perSystem =
    { pkgs, config, ... }:
    let
      # Fails when a file or commit message names something that belongs in
      # the private half. The list itself lives there, so it stays private.
      noPrivateNames = pkgs.writeShellScript "no-private-names" ''
        if ${pkgs.gnugrep}/bin/grep -n -i -I -E \
          -f <(${pkgs.gnugrep}/bin/grep -vE '^(#|$)' ${inputs.private}/deny-list.txt) \
          -- "$@"; then
          echo "A private name or address was found: it belongs in nixverse-private." >&2
          exit 1
        fi
      '';

      goShell =
        {
          go,
          extra ? [ ],
          hook ? "",
        }:
        pkgs.mkShell {
          nativeBuildInputs = [
            go
            pkgs.gopls
            pkgs.go-tools
            pkgs.delve
            pkgs.golangci-lint
          ]
          ++ extra;
          shellHook = ''
            export GOPATH="$(${go}/bin/go env GOPATH)"
            export PATH="$GOPATH/bin:$PATH"
            ${hook}
          '';
        };

      # Node from the stable release so binaries always come from the cache.
      # pnpm is the only package manager here. Its content-addressable store
      # hardlinks every dependency, so a node_modules costs close to nothing
      # on disk; keeping yarn/npm around would just reintroduce duplicate
      # per-project trees.
      nodeShell =
        node:
        pkgs.mkShell {
          nativeBuildInputs = [
            node
            pkgs.stable.pnpm
            # node-gyp needs distutils, gone from Python 3.12+
            (pkgs.python3.withPackages (ps: [ ps.setuptools ]))
            pkgs.pkg-config
          ];
        };

      pythonShell =
        py:
        pkgs.mkShell {
          nativeBuildInputs = [
            py
            pkgs.uv
            pkgs.ruff
          ]
          ++ (with py.pkgs; [
            pip
            virtualenv
            pytest
            ipython
            mypy
          ]);
        };

      grpc = with pkgs; [
        protobuf
        protoc-gen-go
        protoc-gen-go-grpc
      ];
    in
    {
      pre-commit.check.enable = true;
      pre-commit.settings.hooks = {
        nixfmt.enable = true;
        deadnix.enable = true;
        # Keys, tokens and other generic secrets in staged changes.
        gitleaks.enable = true;
        no-private-names = {
          enable = true;
          name = "no private names";
          entry = "${noPrivateNames}";
          language = "system";
        };
        no-private-names-in-message = {
          enable = true;
          name = "no private names in the commit message";
          entry = "${noPrivateNames}";
          language = "system";
          stages = [ "commit-msg" ];
        };
      };

      devShells = {
        # Working on nixverse itself.
        default = pkgs.mkShell {
          shellHook = config.pre-commit.installationScript;
          packages = with pkgs; [
            nixfmt
            deadnix
            sops
            age
          ];
        };

        ## Go
        go = goShell {
          go = pkgs.go;
          extra =
            with pkgs;
            [
              go-migrate
              go-mockery
            ]
            ++ grpc;
        };
        # budhilaw.com API
        budhilaw = goShell {
          go = pkgs.go_1_27;
          extra = with pkgs; [
            sqlc
            goose
            postgresql_16
          ];
        };
        # hydra-osint: identifier OSINT CLI
        hydra = goShell {
          go = pkgs.go;
          extra = with pkgs; [
            jq
            curl
          ];
        };

        ## Node
        nodejs = nodeShell pkgs.stable.nodejs_24;
        nodejs24 = nodeShell pkgs.stable.nodejs_24;
        nodejs22 = nodeShell pkgs.stable.nodejs_22;
        nodejs20 = nodeShell pkgs.stable.nodejs_20;
        webApp = nodeShell pkgs.stable.nodejs_24;
        budhilawWeb = nodeShell pkgs.stable.nodejs_24;

        ## Browser E2E (Playwright). Browsers come from nixpkgs, so the npm
        ## `playwright` package must be pinned to the same version.
        playwright = pkgs.mkShell {
          nativeBuildInputs = [
            pkgs.stable.nodejs_24
            pkgs.stable.pnpm
          ];
          PLAYWRIGHT_BROWSERS_PATH = "${pkgs.playwright-driver.browsers-chromium}";
          PLAYWRIGHT_SKIP_BROWSER_DOWNLOAD = "1";
          PLAYWRIGHT_SKIP_VALIDATE_HOST_REQUIREMENTS = "true";
          shellHook = ''
            echo "playwright ${pkgs.playwright-driver.version}: pnpm add -D playwright@${pkgs.playwright-driver.version}"
          '';
        };

        ## Python
        python = pythonShell pkgs.python3;
        python313 = pythonShell pkgs.python313;
        python312 = pythonShell pkgs.python312;

        ## Rust
        # No rustup: its shims shadow rustc/cargo on PATH and then fail, because
        # nothing installs a toolchain under ~/.rustup.
        rust = pkgs.mkShell {
          RUST_SRC_PATH = "${pkgs.rust.packages.stable.rustPlatform.rustLibSrc}";
          nativeBuildInputs = with pkgs; [
            rustc
            cargo
            rustfmt
            clippy
            cargo-audit
            pkg-config
          ];
          shellHook = ''export PATH="$PATH:$HOME/.cargo/bin"'';
        };

        ## Java (Flink jobs)
        java = pkgs.mkShell {
          nativeBuildInputs = with pkgs; [
            jdk17
            maven
          ];
          JAVA_HOME = pkgs.jdk17.home;
        };

        ## PHP (Laravel / WordPress)
        php = pkgs.mkShell {
          nativeBuildInputs = with pkgs; [
            php
            php84Packages.composer
            stable.nodejs_24
            wp-cli
          ];
          shellHook = ''export PATH="$PATH:$HOME/.composer/vendor/bin"'';
        };
      };
    };
}
