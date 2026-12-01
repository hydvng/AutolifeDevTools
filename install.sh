#!/usr/bin/env bash
set -euo pipefail
src=$(cd -- "$(dirname -- "$0")" && pwd -P)
usage() { echo 'Usage: ./install.sh [--ssh HOST] [--prefix ABSOLUTE_PATH]'; }
host=
prefix=
while (($#)); do
    case $1 in
        --ssh) host=${2:?missing SSH host}; shift 2 ;;
        --prefix) prefix=${2:?missing install directory}; shift 2 ;;
        -h|--help) usage; exit 0 ;;
        *) usage >&2; exit 2 ;;
    esac
done
if [[ -n $prefix && $prefix != /* ]]; then echo 'Use an absolute --prefix' >&2; exit 2; fi
files=(dev env.bash interactive.bash)
if [[ -n $host ]]; then
    # Pass just the tool files, even if the checkout contains an active workspace.
    remote='set -eu; stage=$(mktemp -d); trap '\''rm -rf -- "$stage"'\'' EXIT; tar -xf - -C "$stage"; bash "$stage/install.sh"'
    if [[ -n $prefix ]]; then
        printf -v remote '%s --prefix %q' "$remote" "$prefix"
    fi
    tar -C "$src" -cf - install.sh "${files[@]}" | ssh -- "$host" "$remote"
    exit
fi
prefix=${prefix:-$HOME/robot-dev}
umask 077
if [[ -d $prefix && $(cd "$prefix" && pwd -P) == "$src" ]]; then
    echo "Running from the install directory. Use ./dev directly or choose another --prefix." >&2
    exit 2
fi
mkdir -p -- "$prefix/.devtools/releases" "$prefix/work/.home"
store=$prefix/.devtools
exec 9>>"$store/install.lock"
flock -x 9
version=$(cd "$src" && sha256sum "${files[@]}" | sha256sum | cut -d' ' -f1)
stage=$(mktemp -d -- "$store/stage.XXXXXX")
trap 'rm -rf -- "$stage"' EXIT
if [[ ! -d $store/releases/$version ]]; then
    mkdir "$stage/release"
    install -m 755 "$src/dev" "$stage/release/dev"
    install -m 644 "$src/env.bash" "$src/interactive.bash" "$stage/release/"
    mv -T "$stage/release" "$store/releases/$version"
fi
# A versioned target keeps a running shell paired with its own environment script.
ln -s "releases/$version" "$stage/current"
mv -Tf "$stage/current" "$store/current"
for file in dev env.bash; do
    target=".devtools/current/$file"
    if [[ -L $prefix/$file && $(readlink "$prefix/$file") == "$target" ]]; then continue; fi
    if [[ -e $prefix/$file || -L $prefix/$file ]]; then
        mkdir -p "$store/backups"
        backup=$(mktemp -d -- "$store/backups/$file.XXXXXX")
        cp -a -- "$prefix/$file" "$backup/"
    fi
    ln -s "$target" "$stage/$file"
    mv -Tf "$stage/$file" "$prefix/$file"
done
if [[ ! -e $prefix/work/.home/.bashrc && ! -L $prefix/work/.home/.bashrc ]]; then
    install -m 600 "$src/interactive.bash" "$stage/bashrc"
    mv -T "$stage/bashrc" "$prefix/work/.home/.bashrc"
fi
printf 'Installed %s/dev (%s)\n' "$prefix" "${version:0:12}"
