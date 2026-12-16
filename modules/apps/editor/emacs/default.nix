{ inputs, ... }:
{
  flake.homeManagerModules.emacs =
    {
      config,
      lib,
      pkgs,
      unstablePkgs,
      ...
    }:
    let
      cfg = config.custom.emacs;

      # Build the native module from the same source Doom uses for the Lisp.
      ghostelSource = inputs.ghostel;
      ghostelModule =
        (unstablePkgs.emacsPackages.ghostel.overrideAttrs {
          src = ghostelSource;
        }).module;

      # Wrapper script to launch ghostel terminal via emacsclient
      emacs-terminal = pkgs.writeShellScriptBin "emacs-terminal" (builtins.readFile ./emacs-terminal.sh);

      # Wrapper script to run doom CLI
      doom-cli = pkgs.writeShellScriptBin "doom" ''
        exec "$HOME/.config/emacs/bin/doom" "$@"
      '';

      # Script to install Doom Emacs (clones from git if not present)
      doom-install = pkgs.writeShellScriptBin "doom-install" ''
        set -e
        DOOM_DIR="$HOME/.config/emacs"

        if [ ! -d "$DOOM_DIR" ]; then
          echo "Installing Doom Emacs..."
          ${pkgs.git}/bin/git clone --depth 1 https://github.com/doomemacs/doomemacs "$DOOM_DIR"
          echo "Doom Emacs installed. Run 'doom install' or 'doom sync' to complete setup."
        else
          echo "Doom Emacs is already installed at $DOOM_DIR"
        fi
      '';
    in
    {
      options.custom.emacs = {
        enable = lib.mkEnableOption "Doom Emacs with Ghostel terminal";
      };

      config = lib.mkIf cfg.enable {
        custom.niri.binds."Mod+Return" = [ "emacs-terminal" ];
        custom.niri.binds."Mod+I" = [
          "emacsclient"
          "-e"
          "(+notes/capture-frame)"
        ];
        custom.niri.extraConfig = ''
          window-rule {
              match app-id="emacs" title="^doom-capture$"
              open-floating true
              default-column-width { fixed 600; }
              default-window-height { fixed 200; }
          }
        '';

        # Emacs package with native compilation
        programs.emacs = {
          enable = true;
          package = pkgs.emacs-pgtk;
          extraPackages = epkgs: [
            (epkgs.treesit-grammars.with-grammars (
              g: with g; [
                tree-sitter-bash
                tree-sitter-c
                tree-sitter-c-sharp
                tree-sitter-cmake
                tree-sitter-cpp
                tree-sitter-css
                tree-sitter-go
                tree-sitter-gomod
                tree-sitter-gowork
                tree-sitter-haskell
                tree-sitter-html
                tree-sitter-javascript
                tree-sitter-jsdoc
                tree-sitter-json
                tree-sitter-lua
                tree-sitter-nix
                tree-sitter-python
                tree-sitter-rust
                tree-sitter-tsx
                tree-sitter-typescript
                tree-sitter-typst
                tree-sitter-yaml
                tree-sitter-zig
              ]
            ))
          ];
        };

        # System dependencies for Doom Emacs
        home.packages = with pkgs; [
          # Core dependencies
          git
          ripgrep
          fd
          coreutils

          # Optional but recommended
          sqlite # For org-roam
          graphviz # For org-roam graph
          pandoc # For markdown export

          # LSP Servers (global - always available)
          # Nix
          nil # Nix LSP
          nixfmt # Nix formatting

          # Shell
          shellcheck # Shell script linting
          bash-language-server

          # Web (HTML/CSS/JS/TS)
          typescript-language-server # JS/TS LSP
          vscode-langservers-extracted # HTML/CSS/JSON LSP
          tailwindcss-language-server # Tailwind CSS
          emmet-ls # Emmet for HTML/JSX

          # C/C++
          clang-tools # clangd LSP + clang-format

          # Python
          pyright # Python LSP (fast, type-focused)
          ruff # Python linter/formatter

          # Rust (rust-analyzer typically via rustup/devenv, but can have fallback)
          # rust-analyzer # Uncomment for global install

          # Haskell (HLS is large, better via devenv per-project)
          # haskell-language-server # Uncomment for global install

          # YAML/TOML
          yaml-language-server
          taplo # TOML LSP

          # Go
          gopls # Go LSP
          gotools # goimports, etc.

          # Zig
          zls # Zig LSP

          # Lua
          lua-language-server # Lua LSP

          # LaTeX (LSP only - full texlive via devenv per-project)
          texlab # LaTeX LSP

          # Typst
          typst # Typst compiler
          tinymist # Typst LSP

          # GraphQL
          graphql-language-service-cli # GraphQL LSP

          # Markdown
          marksman # Markdown LSP (wiki links, references)

          # Docker/Containers
          dockerfile-language-server # Dockerfile LSP
          hadolint # Dockerfile linter
          docker-compose-language-service # docker-compose LSP

          # Helper scripts
          emacs-terminal
          doom-install
          doom-cli
        ];

        # Activation script to install Doom Emacs (clones from git if not present)
        home.activation.installDoomEmacs = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
          run ${doom-install}/bin/doom-install
        '';

        # Create Doom configuration directory (these are managed by Nix)
        xdg.configFile."doom" = {
          source = ./doom;
          recursive = true;
        };
        xdg.configFile."doom/+roslyn.el".text = ''
          (after! lsp-mode
            (setq lsp-disabled-clients
                  (append '(csharp-roslyn omnisharp csharp-ls) lsp-disabled-clients))
            (lsp-register-client
             (make-lsp-client
              :new-connection (lsp-stdio-connection
                               '("${pkgs.roslyn-ls}/bin/Microsoft.CodeAnalysis.LanguageServer"
                                 "--stdio" "--autoLoadProjects" "--logLevel=Information"
                                 "--extensionLogDirectory=/tmp/lsp-roslyn"))
              :activation-fn (lsp-activate-on "csharp")
              :priority 1
              :notification-handlers (ht ("workspace/projectInitializationComplete" #'ignore))
              :server-id 'roslyn-ls)))
        '';

        # Symlink ghostel source for Doom to find
        xdg.dataFile."ghostel".source = ghostelSource;
        xdg.dataFile."ghostel-module".source = ghostelModule;

        # Add doom binary to PATH
        home.sessionPath = [ "$HOME/.config/emacs/bin" ];

        # Emacs daemon service
        services.emacs = {
          enable = true;
          startWithUserSession = "graphical";
          defaultEditor = true;
        };

        # Shell aliases
        programs.bash.shellAliases = {
          ec = "emacsclient -c";
          et = "emacsclient -t";
          doom = "~/.config/emacs/bin/doom";
        };

        programs.zsh.shellAliases = {
          ec = "emacsclient -c";
          et = "emacsclient -t";
          doom = "~/.config/emacs/bin/doom";
        };

        # Session variables
        home.sessionVariables = {
          TERMINAL = "emacs-terminal";
          DOOMDIR = "$HOME/.config/doom";
        };

        # Desktop entry for Emacs client
        xdg.desktopEntries.emacsclient = {
          name = "Emacs Client";
          genericName = "Text Editor";
          comment = "Edit text with Doom Emacs";
          exec = "emacsclient -c %F";
          icon = "emacs";
          terminal = false;
          type = "Application";
          categories = [
            "Development"
            "TextEditor"
            "Utility"
          ];
          mimeType = [
            "text/plain"
            "text/x-chdr"
            "text/x-csrc"
          ];
        };
      };
    };
}
