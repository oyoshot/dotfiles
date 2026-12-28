{
  description = "Pinned CLI tools for these dotfiles";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    brew-api = {
      url = "github:BatteredBunny/brew-api";
      flake = false;
    };
    brew-nix = {
      url = "github:BatteredBunny/brew-nix";
      inputs.nixpkgs.follows = "nixpkgs";
      inputs.brew-api.follows = "brew-api";
    };
    # This cask has no upstream hash. Let the standard file fetcher pin its
    # installer in flake.lock and refresh it with nix flake update.
    steam-installer = {
      url = "file+https://cdn.cloudflare.steamstatic.com/client/installer/steam.dmg";
      flake = false;
    };
    # Reuse maintained release URLs and checksums; Scoop itself is not installed.
    scoop-main = {
      url = "github:ScoopInstaller/Main";
      flake = false;
    };
    home-manager = {
      url = "github:nix-community/home-manager/master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    zacrs-src = {
      url = "git+https://github.com/oyoshot/zsh-autocomplete-rs-proto.git";
      flake = false;
    };
    herdr-auto-title-src = {
      url = "github:kryptamine/herdr-auto-title";
      flake = false;
    };
    man-pages-ja-src = {
      url = "github:linux-jm/manual";
      flake = false;
    };

    tpm = {
      url = "github:tmux-plugins/tpm";
      flake = false;
    };
    zsh-defer = {
      url = "github:romkatv/zsh-defer";
      flake = false;
    };
    zsh-completions = {
      url = "github:zsh-users/zsh-completions";
      flake = false;
    };
    anyframe = {
      url = "github:mollifier/anyframe";
      flake = false;
    };
    autosuggestions = {
      url = "github:zsh-users/zsh-autosuggestions";
      flake = false;
    };
    syntax-highlighting = {
      url = "github:zdharma-continuum/fast-syntax-highlighting";
      flake = false;
    };
    zsh-history = {
      url = "github:zsh-users/zsh-history-substring-search";
      flake = false;
    };
    ni-zsh = {
      url = "github:azu/ni.zsh";
      flake = false;
    };
    prh-rules = {
      url = "github:prh/rules";
      flake = false;
    };
    alacritty-theme = {
      url = "github:alacritty/alacritty-theme";
      flake = false;
    };
    pstack-claude = {
      url = "github:michael-denyer/pstack-claude";
      flake = false;
    };

  };
  outputs =
    inputs@{
      self,
      nixpkgs,
      home-manager,
      zacrs-src,
      ...
    }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-darwin"
      ];
      forAllSystems =
        f:
        nixpkgs.lib.genAttrs systems (
          system:
          f (
            import nixpkgs {
              inherit system;
              config.allowUnfreePredicate =
                pkg:
                builtins.elem (nixpkgs.lib.getName pkg) [
                  "antigravity-cli"
                  "claude-code"
                  "chatgpt"
                  "firefox-bin"
                  "firefox-bin-unwrapped"
                  "google-chrome"
                  "obsidian"
                  "notion-app"
                  "notion-calendar"
                  "1password"
                  "1password-cli"
                  "zoom"
                ];
            }
          )
        );
      mkHome =
        {
          system,
          username,
          homeDirectory,
          wsl ? false,
          modules ? [ ],
        }:
        home-manager.lib.homeManagerConfiguration {
          pkgs = (forAllSystems (pkgs: pkgs)).${system};
          modules = [
            self.homeModules.default
            {
              home.username = username;
              home.homeDirectory = homeDirectory;
              dotfiles.wsl = wsl;
            }
          ]
          ++ modules;
        };
      # Runtime/toolchain exceptions are documented in config/mise/config.toml.
      cargoCompetePackage = pkgs: pkgs.callPackage ./packages/cargo-compete.nix { };
      zacrsPackage = pkgs: pkgs.callPackage (zacrs-src + "/package.nix") { };
      # Fixed-output dependencies that nix-update can rehash, of packages built from a
      # locked source: nix flake update moves the source but not these hashes.
      inputSourcedDeps =
        system:
        let
          deps = [
            "cargoDeps"
            "composerVendor"
            "fetchedMavenDeps"
            "goModules"
            "mixFodDeps"
            "npmDeps"
            "offlineCache"
            "pnpmDeps"
            "yarnOfflineCache"
            "zigDeps"
          ];
        in
        nixpkgs.lib.concatLists (
          nixpkgs.lib.mapAttrsToList (
            name: p:
            nixpkgs.lib.optionals (p ? src && p.src ? narHash) (
              map (dep: "${name}.${dep}") (builtins.filter (dep: p ? ${dep}) deps)
            )
          ) self.packages.${system}
        );
      # On Darwin, keep the default compiler/linker with the host SDK.
      # home.nix exposes Darwin's Nix GCC only through versioned commands.
      cliPackages =
        pkgs:
        [
          (zacrsPackage pkgs)
          pkgs.ansible
          pkgs.antigravity-cli
          pkgs.astro-language-server
          pkgs.autoconf
          pkgs.automake
          pkgs.aws-vault
          pkgs.awscli2
          pkgs.azure-cli
          pkgs.bash-language-server
          pkgs.bat
          pkgs.bind
          pkgs.cargo-audit
          pkgs.cargo-chef
          (cargoCompetePackage pkgs)
          pkgs.cargo-crev
          pkgs.cargo-deny
          pkgs.cargo-expand
          pkgs.cargo-features-manager
          pkgs.cargo-flamegraph
          pkgs.cargo-generate
          pkgs.cargo-lambda
          pkgs.cargo-llvm-cov
          pkgs.cargo-machete
          pkgs.cargo-make
          pkgs.cargo-mutants
          pkgs.cargo-nextest
          pkgs.cargo-sort
          pkgs.cargo-udeps
          pkgs.cargo-update
          pkgs.claude-code
          pkgs.cloudflared
          pkgs.codex
          pkgs.coreutils
          pkgs.cspell
          pkgs.delta
          pkgs.deadnix
          pkgs.diffutils
          pkgs.difftastic
          pkgs.eva
          pkgs.eza
          # Cargo 1.100 moved test binaries to build/<pkg>/<hash>/out
          # (rust-lang/cargo#17354), so fcp's integration tests look for the fcp binary in
          # the wrong directory. Only the tests are affected. Drop this override once
          # nixpkgs' fcp builds with its tests enabled again.
          (pkgs.fcp.overrideAttrs { doCheck = false; })
          pkgs.fd
          pkgs.findutils
          pkgs.fish
          pkgs.fzf
          pkgs.gawk
          pkgs.getopt
          pkgs.gh
          pkgs.ghq
          pkgs.git
          pkgs.git-wt
          pkgs.glab
          pkgs.gnugrep
          pkgs.gnumake
          pkgs.gnupg
          pkgs.gnutar
          pkgs.graphviz
          pkgs.gwq
          pkgs.gzip
          pkgs.herdr
          pkgs.htop
          pkgs.hyperfine
          pkgs.jq
          pkgs.kubectl
          pkgs.kubernetes-helm
          pkgs.litellm
          pkgs.lua-language-server
          pkgs.markdown-oxide
          pkgs.marp-cli
          pkgs.marksman
          pkgs.moreutils
          pkgs.ncurses
          # Initialize sqlite.lua's library path before lazy.nvim loads plugins.
          (pkgs.neovim.override {
            wrapperArgs = [
              "--add-flags"
              "--cmd ${pkgs.lib.escapeShellArg "lua vim.g.sqlite_clib_path = '${pkgs.sqlite.out}/lib/libsqlite3${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}'"}"
            ];
          })
          pkgs.ni
          pkgs.nixd
          pkgs.nixfmt
          pkgs.odo
          pkgs.openshift
          pkgs.opentofu
          pkgs.pass
          pkgs.podman-compose
          pkgs.poetry
          pkgs.prettier
          pkgs.prettierd
          pkgs.pulumi
          pkgs.pyright
          pkgs.rclone
          pkgs.ripgrep
          pkgs.ruff
          pkgs.shellcheck
          pkgs.shfmt
          pkgs.skopeo
          pkgs.ssm-session-manager-plugin
          pkgs.starship
          pkgs.statix
          pkgs.stylua
          pkgs.terraform-ls
          pkgs.tflint
          pkgs.tfsec
          pkgs.time
          pkgs.tlafmt
          pkgs.tlaplus
          pkgs.tmux
          pkgs.trash-cli
          pkgs.tree-sitter
          pkgs.typos
          pkgs.typos-lsp
          pkgs.unzip
          pkgs.usage
          pkgs.uv
          pkgs.vim-startuptime
          pkgs.vtsls
          pkgs.wget
          pkgs.whois
          pkgs.yazi
          pkgs.zoxide
          pkgs.zsh
        ]
        ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
          pkgs.gnused
        ]
        ++ pkgs.lib.optionals pkgs.stdenv.hostPlatform.isDarwin [
          # macOS scripts expect BSD sed; preserve Homebrew's gsed spelling.
          (pkgs.gnused.overrideAttrs { configureFlags = [ "--program-prefix=g" ]; })
          pkgs.pinentry_mac
          pkgs.podman
        ];
    in
    {
      lib.mkHome = mkHome;
      formatter = forAllSystems (pkgs: pkgs.nixfmt-tree);
      checks = forAllSystems (
        pkgs:
        let
          src = pkgs.lib.fileset.toSource {
            root = ./.;
            fileset = pkgs.lib.fileset.fileFilter (file: file.hasExt "nix") ./.;
          };
        in
        {
          formatting = self.formatter.${pkgs.stdenv.hostPlatform.system}.check src;
          lint =
            pkgs.runCommand "nix-lint"
              {
                inherit src;
                nativeBuildInputs = [
                  pkgs.statix
                  pkgs.deadnix
                ];
              }
              ''
                cd "$src"
                statix check .
                deadnix --fail .
                touch "$out"
              '';
        }
      );
      homeModules.default = { pkgs, ... }: {
        imports = [ ./home.nix ];
        _module.args.inputs = inputs;
        home.packages = [ self.packages.${pkgs.stdenv.hostPlatform.system}.default ];
      };
      templates.init = {
        path = ./templates/init;
        description = "Automatic standalone Home Manager initialization";
      };
      om.templates.home = {
        template = self.templates.init;
        params = [
          {
            name = "username";
            description = "username";
            placeholder = "@USERNAME@";
          }
          {
            name = "home";
            description = "home";
            placeholder = "@HOME@";
          }
          {
            name = "system";
            description = "system";
            placeholder = "@SYSTEM@";
          }
          {
            name = "wsl";
            description = "wsl";
            placeholder = "@WSL@";
          }
          {
            name = "dotfiles";
            description = "dotfiles flake URL";
            placeholder = "@DOTFILES@";
          }
        ];
      };
      apps = forAllSystems (pkgs: {
        init = {
          type = "app";
          program = "${self.packages.${pkgs.stdenv.hostPlatform.system}.init}/bin/dotfiles-init";
        };
        update-hashes = {
          type = "app";
          program = nixpkgs.lib.getExe (
            pkgs.writeShellApplication {
              name = "update-hashes";
              runtimeInputs = [ pkgs.nix-update ];
              # Exits 0 only when it rewrote a stale dependency hash.
              text = ''
                status=1
                deps=(${nixpkgs.lib.escapeShellArgs (inputSourcedDeps pkgs.stdenv.hostPlatform.system)})
                for dep in "''${deps[@]}"; do
                  nix path-info ".#$dep" >/dev/null 2>&1 && continue
                  before=$(nix eval --raw ".#$dep.outPath")
                  nix-update --flake --version=skip "''${dep%%.*}"
                  [[ $(nix eval --raw ".#$dep.outPath") == "$before" ]] || status=0
                done
                if ((status)); then
                  echo "update-hashes: no stale dependency hash found" >&2
                fi
                exit "$status"
              '';
            }
          );
        };
      });

      packages = forAllSystems (pkgs: {
        init = pkgs.writeShellApplication {
          name = "dotfiles-init";
          runtimeInputs = [
            pkgs.coreutils
            pkgs.git
            pkgs.jq
            pkgs.nix
            pkgs.omnix
            pkgs.zsh
            home-manager.packages.${pkgs.stdenv.hostPlatform.system}.home-manager
          ];
          runtimeEnv = {
            DOTFILES_TEMPLATE = "${self}";
            DOTFILES_SYSTEM = pkgs.stdenv.hostPlatform.system;
          };
          text = builtins.readFile ./scripts/init-home.sh;
        };
        inherit (pkgs) podman;
        home-manager = home-manager.packages.${pkgs.stdenv.hostPlatform.system}.home-manager;
        cargo-compete = cargoCompetePackage pkgs;
        zsh-autocomplete-rs = zacrsPackage pkgs;
        herdr-auto-title = pkgs.callPackage ./packages/herdr-auto-title.nix {
          src = inputs.herdr-auto-title-src;
        };
        default = pkgs.buildEnv {
          name = "dotfiles-cli";
          paths = cliPackages pkgs;
          pathsToLink = [
            "/bin"
            "/share/man"
            "/share/zsh/site-functions"
          ];
        };
      });

      devShells = forAllSystems (
        pkgs:
        {
          default =
            (pkgs.mkShell.override {
              stdenv = if pkgs.stdenv.hostPlatform.isLinux then pkgs.clangStdenv else pkgs.stdenvNoCC;
            })
              {
                name = "dotfiles-cli";
                packages = cliPackages pkgs;
                inputsFrom = pkgs.lib.optionals pkgs.stdenv.hostPlatform.isLinux [
                  self.devShells.${pkgs.stdenv.hostPlatform.system}.native
                ];
              };
        }
        // pkgs.lib.optionalAttrs pkgs.stdenv.hostPlatform.isLinux {
          native = (pkgs.mkShell.override { stdenv = pkgs.clangStdenv; }) {
            name = "dotfiles-native";
            nativeBuildInputs = [
              pkgs.mold
              pkgs.pkg-config
              pkgs.mise
            ];
            buildInputs = [ pkgs.openssl ];
          };
        }
      );

      homeConfigurations = {
        ci-linux = mkHome {
          system = "x86_64-linux";
          username = "builder";
          homeDirectory = "/home/builder";
        };
        ci-wsl = mkHome {
          system = "x86_64-linux";
          username = "builder";
          homeDirectory = "/home/builder";
          wsl = true;
        };
        ci-darwin = mkHome {
          system = "aarch64-darwin";
          username = "runner";
          homeDirectory = "/Users/runner";
        };
      };
    };
}
