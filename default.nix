{ pkgs ? (let found = builtins.tryEval (import <nixpkgs> { }); in
    if found.success then found.value
    else import (fetchTarball "https://github.com/NixOS/nixpkgs/archive/nixos-unstable.tar.gz") { }) }:
pkgs.callPackage ./package.nix { }
