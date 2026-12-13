{ ... }:

{
  # immurok IK-1 BLE fingerprint key: daemon, session agent, PAM for sudo and polkit
  flake.nixosModules.immurok =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      immurok = pkgs.callPackage ./_package.nix { };
      pamRule = service: {
        control = "sufficient";
        modulePath = "${immurok}/lib/security/pam_immurok.so";
        order = config.security.pam.services.${service}.rules.auth.unix.order - 10;
      };
    in
    {
      users.users.immurok = {
        isSystemUser = true;
        group = "immurok";
        description = "immurok fingerprint daemon";
        extraGroups = lib.optional (config.users.groups ? bluetooth) "bluetooth";
      };
      users.groups.immurok = { };

      environment.systemPackages = [ immurok ];
      services.dbus.packages = [ immurok ];

      security.polkit.extraConfig = builtins.readFile "${immurok}/share/polkit-1/rules.d/49-immurok.rules";

      security.pam.services.sudo.rules.auth.immurok = pamRule "sudo";
      security.pam.services.polkit-1.rules.auth.immurok = pamRule "polkit-1";

      systemd.tmpfiles.rules = [ "d /run/immurok 0755 immurok immurok -" ];

      systemd.services.immurok-daemon = {
        description = "immurok BLE fingerprint authentication daemon";
        after = [
          "bluetooth.target"
          "dbus.service"
        ];
        wants = [ "bluetooth.target" ];
        wantedBy = [ "multi-user.target" ];
        path = [ config.systemd.package ];
        serviceConfig = {
          Type = "simple";
          EnvironmentFile = "-/etc/immurok/daemon.env";
          ExecStart = "${immurok}/bin/immurok-daemon $IMMUROK_DAEMON_ARGS";
          User = "immurok";
          Group = "immurok";
          RuntimeDirectory = "immurok";
          RuntimeDirectoryMode = "0755";
          RuntimeDirectoryPreserve = "yes";
          StateDirectory = "immurok";
          StateDirectoryMode = "0700";
          LogsDirectory = "immurok";
          LogsDirectoryMode = "0750";
          Restart = "on-failure";
          RestartSec = 5;
          NoNewPrivileges = true;
          ProtectHome = true;
          ProtectSystem = "strict";
          PrivateTmp = true;
          ProtectControlGroups = true;
          ProtectKernelModules = true;
          ProtectKernelTunables = true;
          RestrictNamespaces = true;
          RestrictRealtime = true;
          RestrictSUIDSGID = true;
          LockPersonality = true;
          RestrictAddressFamilies = [
            "AF_UNIX"
            "AF_NETLINK"
          ];
        };
      };

      # graphical-session.target instead of upstream's default.target: the agent spawns
      # GTK dialogs, and with greetd autologin default.target starts before niri exports WAYLAND_DISPLAY
      systemd.user.services.immurok-session-agent = {
        description = "immurok session agent (dialogs, notifications, ~/.ssh/config)";
        wantedBy = [ "graphical-session.target" ];
        partOf = [ "graphical-session.target" ];
        after = [ "graphical-session.target" ];
        serviceConfig = {
          Type = "simple";
          ExecStart = "${immurok}/bin/immurok-session-agent";
          Restart = "always";
          RestartSec = 2;
        };
      };
    };
}
