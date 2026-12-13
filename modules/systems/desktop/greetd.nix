{ metaOwner, ... }:

{
  flake.nixosModules.greetd =
    { config, pkgs, lib, ... }:
    let
      tuigreet = "${pkgs.tuigreet}/bin/tuigreet --time --remember --cmd niri-session";

      # Config for the extra greeters on tty2-6 (VT number is passed with --vt)
      ttyGreeterConfig = (pkgs.formats.toml { }).generate "greetd-tty.toml" {
        terminal = {
          vt = 2;
          switch = false;
        };
        general.runfile = "/run/greetd-tty.run";
        default_session = {
          command = tuigreet;
          user = "greeter";
        };
      };

      # Restart niri after logout so tty1 stays logged in
      niri-loop = pkgs.writeShellScript "niri-loop" ''
        while true; do
          ${config.programs.niri.package}/bin/niri-session >/dev/null 2>&1
          sleep 1
        done
      '';

      greetd-tty = pkgs.writeShellScript "greetd-tty" ''
        exec ${pkgs.greetd}/bin/greetd --config ${ttyGreeterConfig} --vt "''${1#tty}"
      '';
    in
    {
      # tty1: auto-login into niri, which locks immediately with hyprlock.
      # initial_session gives a user-class session, so logind lock/unlock works.
      services.greetd = {
        enable = true;
        settings = {
          initial_session = {
            command = "${niri-loop}";
            user = metaOwner.username;
          };
          default_session = {
            command = tuigreet;
            user = "greeter";
          };
        };
      };

      # tty2-6: logind spawns autovt@ttyN on switch; run greetd + tuigreet instead of agetty
      systemd.services."autovt@".serviceConfig.ExecStart = lib.mkForce [
        ""
        "${greetd-tty} %I"
      ];
    };
}
