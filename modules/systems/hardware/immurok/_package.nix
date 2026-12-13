{
  lib,
  rustPlatform,
  fetchFromGitHub,
  pkg-config,
  glib,
  wrapGAppsHook4,
  gobject-introspection,
  gtk4,
  libadwaita,
  dbus,
  pam,
  bash,
  libnotify,
  python3,
}:

let
  bleHelperPython = python3.withPackages (ps: [ ps.dbus-fast ]);
  dialogPython = python3.withPackages (ps: [ ps.pygobject3 ]);
in
rustPlatform.buildRustPackage rec {
  pname = "immurok";
  version = "0.9.4";

  src = fetchFromGitHub {
    owner = "immurok";
    repo = "app-linux-rs";
    rev = "v${version}";
    hash = "sha256-DyPXYTilZvw3XYPZTerdHP2q3uWNXGm2MAXv5BkotNg=";
  };

  cargoLock.lockFile = "${src}/Cargo.lock";

  nativeBuildInputs = [
    pkg-config
    glib
    wrapGAppsHook4
    gobject-introspection
  ];

  buildInputs = [
    gtk4
    libadwaita
    dbus
    pam
    bash
  ];

  # The sandbox build user owns pid 1
  checkFlags = [ "--skip=tty::tests::pid_1_is_not_mine" ];

  # Only the GUI and the auth dialog are GTK; the BLE helper is run as `python3 <script>`
  dontWrapGApps = true;

  postPatch = ''
    substituteInPlace crates/immurok-daemon/src/ble.rs \
      --replace-fail 'Command::new("python3")' 'Command::new("${bleHelperPython}/bin/python3")'
    substituteInPlace crates/immurok-session-agent/src/main.rs \
      --replace-fail 'Command::new("notify-send")' 'Command::new("${libnotify}/bin/notify-send")'
    substituteInPlace crates/immurok-client/src/pam.rs \
      --replace-fail 'Command::new("pkexec")' 'Command::new("/run/wrappers/bin/pkexec")'
    substituteInPlace scripts/ble-notify-helper.py \
      --replace-fail '#!/usr/bin/env python3' '#!${bleHelperPython}/bin/python3'
    substituteInPlace scripts/immurok-auth-dialog \
      --replace-fail '#!/usr/bin/python3' '#!${dialogPython}/bin/python3'
  '';

  postBuild = ''
    make -C pam CC=$CC
  '';

  postInstall = ''
    install -Dm755 scripts/immurok-auth-dialog scripts/immurok-pam-helper scripts/ble-notify-helper.py -t $out/bin

    install -Dm644 pam/pam_immurok.so $out/lib/security/pam_immurok.so

    install -Dm644 packaging/dbus/immurok.conf $out/share/dbus-1/system.d/immurok.conf
    install -Dm644 packaging/com.immurok.Settings.service $out/share/dbus-1/services/com.immurok.Settings.service
    substituteInPlace $out/share/dbus-1/services/com.immurok.Settings.service \
      --replace-fail /usr/bin/immurok-gui $out/bin/immurok-gui

    install -Dm644 packaging/polkit/49-immurok.rules $out/share/polkit-1/rules.d/49-immurok.rules
    mkdir -p $out/share/polkit-1/actions
    sed "s|@HELPER_PATH@|$out/bin/immurok-pam-helper|" scripts/com.immurok.pam-helper.policy.in \
      > $out/share/polkit-1/actions/com.immurok.pam-helper.policy

    install -Dm644 packaging/com.immurok.Settings.desktop -t $out/share/applications
    install -Dm644 packaging/com.immurok.Settings.autostart.desktop $out/etc/xdg/autostart/com.immurok.Settings.desktop
    for d in packaging/icons/hicolor/*/apps; do
      install -Dm644 $d/com.immurok.Settings.png $out/share/icons/hicolor/$(basename $(dirname $d))/apps/com.immurok.Settings.png
    done
  '';

  postFixup = ''
    wrapGApp $out/bin/immurok-gui
    wrapGApp $out/bin/immurok-auth-dialog
  '';

  meta = {
    description = "Companion daemon, PAM module, CLI and GUI for the immurok BLE fingerprint key";
    homepage = "https://github.com/immurok/app-linux-rs";
    license = lib.licenses.asl20;
    platforms = lib.platforms.linux;
    mainProgram = "immurok-cli";
  };
}
