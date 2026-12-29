#!/bin/bash
# build-repo.sh OUT KEY DEB...: an apt repository in OUT with these packages, signed with the key KEY of gpg's keyring.
# GPG_PASSPHRASE is the key's passphrase, if it has one.
set -euo pipefail
[ $# -ge 3 ] || { echo "usage: build-repo.sh OUT KEY DEB..." >&2; exit 2; }
out=$1 key=$2; shift 2
rm -rf "$out"; mkdir -p "$out/pool/main/m/mpee"
for deb in "$@"; do
  [ "$(dpkg-deb --field "$deb" Package)" = mpee ] || { echo "$deb doesn't belong here" >&2; exit 1; }
  cp "$deb" "$out/pool/main/m/mpee/"
done
cd "$out"
for architecture in amd64 arm64; do
  index=dists/stable/main/binary-$architecture; mkdir -p "$index"
  apt-ftparchive --arch "$architecture" packages pool > "$index/Packages"
  grep -q "^Architecture: $architecture$" "$index/Packages" || { echo "no package for $architecture" >&2; exit 1; }
  gzip -9nk "$index/Packages"
done
apt-ftparchive -o APT::FTPArchive::Release::Origin=MPEE -o APT::FTPArchive::Release::Label=MPEE \
  -o APT::FTPArchive::Release::Suite=stable -o APT::FTPArchive::Release::Codename=stable \
  -o APT::FTPArchive::Release::Architectures="amd64 arm64" -o APT::FTPArchive::Release::Components=main release dists/stable > Release
mv Release dists/stable/Release
sign() { gpg --batch --yes --pinentry-mode loopback --passphrase-fd 0 --local-user "$key" "$@" <<< "${GPG_PASSPHRASE:-}"; }
sign --clearsign --output dists/stable/InRelease dists/stable/Release
sign --armor --detach-sign --output dists/stable/Release.gpg dists/stable/Release
gpg --armor --export "$key" > key.asc
touch .nojekyll
echo '<!doctype html><title>MPEE for apt</title><a href="https://github.com/punnerud/mpee-apt">How to install MPEE with apt</a>' > index.html
