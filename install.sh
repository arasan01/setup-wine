#!/usr/bin/env bash
set -euo pipefail
source /etc/os-release
if [[ $ID != ubuntu || $VERSION_ID != 24.04 || $(uname -m) != x86_64 ]]; then
  echo 'Expected an Ubuntu 24.04 x86_64 runner' >&2
  exit 1
fi
case $INSTALL_TOOLS in
  true|false) ;;
  *) echo 'tools must be true or false' >&2; exit 1 ;;
esac
work=$(mktemp -d "$RUNNER_TEMP/wine.XXXXXXXX")
cd "$work"
archives="$RUNNER_TEMP/setup-wine-archives-base"
if [[ $INSTALL_TOOLS == true ]]; then archives="$RUNNER_TEMP/setup-wine-archives-tools"; fi
mkdir -p "$archives"
fetch() {
  if [[ ${ARCHIVES_RESTORED:-false} != true ]]; then
    curl -fsSL --retry 3 "$1" -o "$archives/$2"
  fi
  echo "$3  $archives/$2" | sha256sum -c -
}

winehq=https://dl.winehq.org/wine-builds/ubuntu/pool/main/w/wine
fetch "$winehq/wine-devel-amd64_12.0~rc2~noble-1_amd64.deb" wine64.deb c6a96addb258c907026fe8fcc26720e61b79b82939618df7948749d4fab83db0
fetch "$winehq/wine-devel_12.0~rc2~noble-1_amd64.deb" wine.deb 5f3c27e19d98b9a0e7d299086a495ecf70693c45b477b57de0dadb3470340f64
dpkg-deb -x "$archives/wine64.deb" wine
dpkg-deb -x "$archives/wine.deb" wine
echo "$work/wine/opt/wine-devel/bin" >> "$GITHUB_PATH"
echo "WINEPREFIX=$work/prefix" >> "$GITHUB_ENV"
if [[ $INSTALL_TOOLS == false ]]; then exit 0; fi

mingit=https://github.com/git-for-windows/git/releases/download/v2.56.1.windows.2/MinGit-2.56.1.2
fetch "$mingit-64-bit.zip" git.zip e9a9cad9be796c049d2bf709aadb728d85615011675b8e0c67548bda66f30d28
fetch "$mingit-busybox-64-bit.zip" busybox.zip 5384d777e7254568dc79a137e7d04e2b6070076af399d574bff06c3f3ffa53f0
unzip -q "$archives/git.zip" -d mingit
mkdir extras
unzip -p "$archives/busybox.zip" ucrt64/bin/busybox.exe > extras/du.exe
fetch https://nodejs.org/dist/v22.23.2/win-x64/node.exe node.exe 0d0f5e39f9f3d9587bc19f73eab3c2c9c4903fd02d6dbf9c853dd81b3d95fad4
ln "$archives/node.exe" extras/node.exe
fetch https://github.com/PowerShell/PowerShell/releases/download/v7.4.22/PowerShell-7.4.22-win-x64.zip ps.zip 5f89f51860a1a3b07937945663afd7cbd44387361ff9985f5758939cb9bd6359
unzip -q "$archives/ps.zip" -d ps
ln ps/{pwsh,powershell}.exe
root="Z:${work//\//\\}"
{
  printf 'WINEPATH=%s\n' "$root\\mingit\\cmd;$root\\extras;$root\\ps${WINEPATH:+;$WINEPATH}"
  echo "WINEDLLOVERRIDES=powershell.exe=n;mshtml=${WINEDLLOVERRIDES:+;$WINEDLLOVERRIDES}"
} >> "$GITHUB_ENV"
