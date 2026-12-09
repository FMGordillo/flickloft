{
  lib,
  flutter,
  grafanaTelemetryPath ? "",
}:
flutter.buildFlutterApplication ((import ./flutter-common.nix {inherit lib;}) // {
  pname = "flickloft-web";
  src = lib.cleanSource ../.;
  targetFlutterPlatform = "web";
  flutterMode = "release";
  flutterBuildFlags = ["--no-pub"]
    ++ lib.optional (grafanaTelemetryPath != "") "--dart-define=GRAFANA_TELEMETRY_URL=${grafanaTelemetryPath}";
})
