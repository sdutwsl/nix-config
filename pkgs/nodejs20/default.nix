final: prev:
let
  nodejsDir = final.path + "/pkgs/development/web/nodejs";
in
{
  nodejs-slim_20 =
    (final.callPackage (nodejsDir + "/nodejs.nix") { } {
    version = "20.20.2";
    sha256 = "7aeeacdb858299e09a3e0510d4bb8b266923894a9e3ac0058ba89d4ecf4a4cca";
    patches =
      (
        if final.stdenv.hostPlatform.emulatorAvailable final.buildPackages then
          [ (nodejsDir + "/configure-emulator.patch") ]
        else
          [
            (final.fetchpatch2 {
              url = "https://raw.githubusercontent.com/buildroot/buildroot/2f0c31bffdb59fb224387e35134a6d5e09a81d57/package/nodejs/nodejs-src/0003-include-obj-name-in-shared-intermediate.patch";
              hash = "sha256-3g4aS+NmmUYNOYRNc6UMJKYoaTlpP5Knt9UHegx+o0Y=";
            })
          ]
      )
      ++ [
        (nodejsDir + "/configure-armv6-vfpv2.patch")
        (nodejsDir + "/node-npm-build-npm-package-logic.patch")
        (nodejsDir + "/use-correct-env-in-tests.patch")
        (nodejsDir + "/use-nix-codesign.patch")
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/node/commit/8caa1dcee63b2c6fd7a9edf9b9a6222b38a2cf62.patch?full_index=1";
          hash = "sha256-DtN0bpYfo5twHz2GrLLgq4Bu2gFYTkNPMRKhrgeYRyA=";
          includes = [ "test/parallel/test-setproctitle.js" ];
        })
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/node/commit/499a5c345165f0d4a94b98d08f1ace7268781564.patch?full_index=1";
          hash = "sha256-wF4+CytC1OB5egJGOfLm1USsYY12f9kADymVrxotezE=";
        })
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/gyp-next/commit/8224deef984add7e7afe846cfb82c9d3fa6da1fb.patch?full_index=1";
          hash = "sha256-kvCMpedjrY64BlaC1R0NVjk/vIVivYAGVgWwMEGeP6k=";
          stripLen = 1;
          extraPrefix = "tools/gyp/";
        })
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/gyp-next/commit/8224deef984add7e7afe846cfb82c9d3fa6da1fb.patch?full_index=1";
          hash = "sha256-cXTwmCRHrNhuY1+3cD/EvU0CJ+1Nk4TRh6c3twvfaW8=";
          stripLen = 1;
          extraPrefix = "deps/npm/node_modules/node-gyp/gyp/";
        })
        (nodejsDir + "/gyp-patches-set-fallback-value-for-CLT-darwin.patch")
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/gyp-next/commit/706d04aba5bd18f311dc56f84720e99f64c73466.patch?full_index=1";
          hash = "sha256-iV9qvj0meZkgRzFNur2v1jtLZahbqvSJ237NoM8pPZc=";
          stripLen = 1;
          extraPrefix = "tools/gyp/";
        })
        (final.fetchpatch2 {
          url = "https://github.com/nodejs/gyp-next/commit/706d04aba5bd18f311dc56f84720e99f64c73466.patch?full_index=1";
          hash = "sha256-1iyeeAprmWpmLafvOOXW45iZ4jWFSloWJxQ0reAKBOo=";
          stripLen = 1;
          extraPrefix = "deps/npm/node_modules/node-gyp/gyp/";
        })
        ./gyp-import-sys.patch
      ]
      ++ final.lib.optionals final.stdenv.hostPlatform.isOHOS [
        ./ohos-libuv.patch
        (nodejsDir + "/ohos-umask.patch")
      ];
    }).overrideAttrs
      (old: {
        configureFlags =
          map (flag: if flag == "--dest-os=openharmony" then "--dest-os=linux" else flag) old.configureFlags
          ++ [ "--shared-http-parser-libname=llhttp" ];
        checkFlags = map (
          flag:
          if final.lib.hasPrefix "CI_SKIP_TESTS=" flag then
            flag
            + ","
            + final.lib.concatStringsSep "," [
              "test-crypto-authenticated"
              "test-tls-junk-server"
              "test-http2-client-set-priority"
              "test-http2-priority-event"
              "test-http2-misbehaving-flow-control"
              "test-http2-misbehaving-flow-control-paused"
              "test-module-loading-error"
              "test-fs-cp"
              "test-process-setuid-io-uring"
            ]
          else
            flag
        ) old.checkFlags;
      });
  nodejs_20 = final.callPackage (nodejsDir + "/symlink.nix") { nodejs-slim = final.nodejs-slim_20; };
}
