{ buildNpmPackage }:

buildNpmPackage {
  pname = "local-qwen-loader";
  version = "1.0.0";
  src = ./.;
  npmDepsHash = "sha256-mO7Qnb5c74jENdMoTWCIYi9QMEtpVkupZw1ARssN5Us=";
  dontNpmBuild = true;
}
