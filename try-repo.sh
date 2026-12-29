#!/bin/bash
# try-repo.sh OUT MAP: installs mpee from the repository in OUT with this machine's apt, as root, uses it, and removes it again.
# A changed index has to be refused.
set -euo pipefail
out=$(cd "$1" && pwd); map=$(cd "$(dirname "$2")" && pwd)/$(basename "$2")
key=/usr/share/keyrings/mpee-try.asc list=/etc/apt/sources.list.d/mpee-try.list
install -m 644 "$out/key.asc" $key
chmod -R a+rX "$out"
echo "deb [signed-by=$key] file://$out stable main" > $list
only=(-o Dir::Etc::sourcelist="$list" -o Dir::Etc::sourceparts=- -o APT::Get::List-Cleanup=0 -o APT::Update::Error-Mode=any)
apt-get update "${only[@]}"
apt-get install -y mpee
work=$(mktemp -d); cp "$map" "$work/map.osm.pbf"
mpee build --quiet "$work/map.osm.pbf"
mpee route 43.7311,7.4197 43.7402,7.4270 --cache "$work/map.osm.pbf" | tee "$work/route"
grep -q '^distance: 1\.' "$work/route"
apt-get remove -y mpee
if [ -e /usr/bin/mpee ] || [ -e /usr/lib/mpee ]; then echo "something is left behind" >&2; find /usr/lib/mpee; exit 1; fi
bad=$(mktemp -d); chmod 755 "$bad"; cp -R "$out/." "$bad"; sed -i 's/^Label: .*/Label: Something else/' "$bad/dists/stable/InRelease"
echo "deb [signed-by=$key] file://$bad stable main" > $list
if apt-get update "${only[@]}" > "$work/bad" 2>&1; then echo "a changed index was accepted" >&2; exit 1; fi
grep -qiE 'BADSIG|not valid|invalid|manipulated' "$work/bad" || { cat "$work/bad"; exit 1; }
rm $list $key
echo "installed, used, removed, and a changed index refused"
