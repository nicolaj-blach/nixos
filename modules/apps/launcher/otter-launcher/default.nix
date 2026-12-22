{ inputs, ... }:

{
  flake.homeManagerModules.otter-launcher =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.programs.otter-launcher;
      system = pkgs.stdenv.hostPlatform.system;

      logo = pkgs.runCommand "otter-launcher-logo.png" { } ''
        ${pkgs.librsvg}/bin/rsvg-convert --height 400 --keep-aspect-ratio \
          --output "$out" ${../../../../assets/logo.svg}
      '';

      web-open = pkgs.writeShellScript "otter-web-open" ''
        if [ -n "$3" ]; then url="$2$3"; else url="$1"; fi
        exec niri msg action spawn -- qutebrowser "$url"
      '';

      webModule = description: prefix: home: search: ''
        [[modules]]
        description = "${description}"
        prefix = "${prefix}"
        cmd = "${web-open} '${home}' '${search}' '{}'"
        with_argument = true
        url_encode = true
      '';

      otterConfig = ''
        [general]
        height = 24
        default_module = "gg"
        empty_module = "app"
        exec_cmd = "sh -c"
        vi_mode = true
        esc_to_abort = true
        cheatsheet_entry = "?"
        loop_mode = false
        delay_startup = 30

        [interface]
        prompt_sign = "  > "
        prompt_sign_color = "#61afef"
        placeholder = ""
        suggestion_mode = "list"
        suggestion_position = "top"
        separator = false
        separator_color = "#abb2bf"
        list_prefix = "  "
        selection_prefix = "> "
        selection_prefix_color = "#61afef"
        prefix_padding = 4
        prefix_color = "#61afef"
        description_color = "#abb2bf"
        placeholder_color = "#545862"

        [image]
        format = "kitty"
        path = "${logo}"
        width = 12
        position = "top"
        padding = [1, 0, 1, 11] # Center the 25-column logo in the 47-column popup.

        [[modules]]
        description = "launch apps"
        prefix = "app"
        cmd = "fsel --detach"

        [[modules]]
        description = "clipboard history"
        prefix = "cb"
        cmd = "fsel --cclip"

        [[modules]]
        description = "notifications"
        prefix = "n"
        cmd = "fsel-notifications"

        [[modules]]
        description = "emoji"
        prefix = "e"
        cmd = "fsel-emoji"

        [[modules]]
        description = "system menu"
        prefix = "sys"
        cmd = "fsel-system"

        ${webModule "google search" "gg" "https://www.google.com/" "https://www.google.com/search?q="}

        [[modules]]
        description = "run command"
        prefix = "sh"
        cmd = "kitty-popup-term -e sh -c '{}; echo; read -p \"Press enter to close\"'"
        with_argument = true
        unbind_proc = true

        [[modules]]
        description = "calculator"
        prefix = "c"
        cmd = "kitty-popup-term -e sh -c 'qalc {}; read -p \"Press enter to close\"'"
        with_argument = true
        unbind_proc = true

        [[modules]]
        description = "package search"
        prefix = "pkg"
        cmd = "niri msg action spawn -- kitty-popup-large -e tv nix --input '{}'"
        with_argument = true

        [[modules]]
        description = "browser"
        prefix = "b"
        cmd = "niri msg action spawn -- qutebrowser"

        ${webModule "nix packages" "nix" "https://search.nixos.org/packages"
          "https://search.nixos.org/packages?query="
        }

        ${webModule "github" "gh" "https://github.com/" "https://github.com/search?q="}

        ${webModule "youtube" "yt" "https://www.youtube.com/"
          "https://www.youtube.com/results?search_query="
        }
      '';
    in
    {
      options.programs.otter-launcher = {
        enable = lib.mkEnableOption "Otter Launcher";
        package = lib.mkOption {
          type = lib.types.package;
          default = inputs.otter-launcher.packages.${system}.default.overrideAttrs (old: {
            patches = (old.patches or [ ]) ++ [ ./section-frames.patch ];
          });
        };
      };

      config = lib.mkIf cfg.enable {
        custom.niri.binds."Mod+Space" = [
          "kitty-popup"
          "-e"
          "otter-launcher"
          "-c"
          "${config.xdg.configHome}/otter-launcher/config.toml"
        ];

        home.packages = [ cfg.package ];
        xdg.configFile."otter-launcher/config.toml".text = otterConfig;
      };
    };
}
