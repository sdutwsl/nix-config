final: prev:
let
  pythonDir = final.path + "/pkgs/development/interpreters/python";
  passthruFun = import (pythonDir + "/passthrufun.nix") {
    inherit (final)
      lib
      stdenv
      callPackage
      pythonPackagesExtensions
      config
      makeScopeWithSplicing'
      ;
  };
in
{
  python310 =
    (final.callPackage (pythonDir + "/cpython") {
      self = final.__splicedPackages.python310;
      sourceVersion = {
        major = "3";
        minor = "10";
        patch = "19";
        suffix = "";
      };
      hash = "sha256-yPSlllciAdgd19+R9w4XfhmnDx1ImWi1S1+78pqXwHY=";
      noldconfigPatch = ./no-ldconfig.patch;
      inherit passthruFun;
    }).overrideAttrs
      (old: {
        patches = map (
          patch:
          let
            name = baseNameOf (toString patch);
          in
          if name == "mimetypes.patch" then
            ./mimetypes.patch
          else if final.lib.hasSuffix "python-3.x-distutils-C++.patch" name then
            ./distutils-cxx.patch
          else
            patch
        ) old.patches;
      });
}
