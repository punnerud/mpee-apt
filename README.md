# apt packages of MPEE

**Nothing is published here yet.** This will be the package repository for [MPEE](https://github.com/punnerud/mpee):
offline routing, distance matrices and route planning for vehicles in one program. For Debian 11 and Ubuntu 20.04 or newer, on
amd64 and arm64:

```sh
curl -fsSL https://punnerud.github.io/mpee-apt/key.asc | sudo tee /usr/share/keyrings/mpee.asc > /dev/null
echo "deb [signed-by=/usr/share/keyrings/mpee.asc] https://punnerud.github.io/mpee-apt stable main" | sudo tee /etc/apt/sources.list.d/mpee.list
sudo apt update && sudo apt install mpee
```

Then:

```sh
mpee download europe/monaco
mpee build data/monaco-latest.osm.pbf
mpee route 43.7296,7.4134 43.7322,7.4186 --cache data/monaco-latest.osm.pbf
```

This is the command line. To use MPEE from Python, take the [pip package](https://pypi.org/project/mpee/).

## How a package gets here

[`publish`](.github/workflows/publish.yml) looks at PyPI once a day. When there is a new release, [`build-debs.py`](build-debs.py)
packs the same files as `pip install mpee`, checked against their checksums; the index is signed, and the package is installed
and used once from the result before it is published. Only the newest version is kept. The key signs this repository only, and is
a secret of the environment `apt`; [`make-key.sh`](make-key.sh) made it.

[`test`](.github/workflows/test.yml) tries the same scripts on each Debian and Ubuntu named above, with a key of its own.
