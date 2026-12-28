#!/usr/bin/env bash
# Installs or updates Standard, Standard Bags and Standard Context for World of Warcraft Forever on Linux (a Steam
# Machine or Steam Deck, where the game runs under Proton, perhaps on another drive).
#
#   bash install-standard.sh                       find the game and install the latest release
#   bash install-standard.sh Standard.zip          install from a zip you already have
#   bash install-standard.sh "/path/to/_forever_"  say where the game is (can go with a zip)
#
# Only the addon folders that are in the zip, all named Standard..., are replaced. Your settings are kept: the game saves
# them elsewhere.

set -euo pipefail

URL="https://github.com/boydbuchanan/Standard/releases/latest/download/Standard.zip"

fail() {
    echo "$*" >&2
    exit 1
}

# The folder of that name inside another, however it is spelled: the drive under Proton tells
# capitals apart, and the game does not.
child() {
    local hit
    hit=$(find "$1" -mindepth 1 -maxdepth 1 -iname "$2" -print -quit 2>/dev/null || true)
    echo "${hit:-$1/$2}"
}

zip="" game=""
for arg in "$@"; do
    if [[ -f $arg && $arg == *.zip ]]; then
        zip=$arg
    elif [[ -d $arg ]]; then
        game=${arg%/}
    else
        fail "Not a zip file or a folder: $arg"
    fi
done

# Where the game is ------------------------------------------------------------

if [[ -z $game ]]; then
    echo "Looking for the game in your home folder and on other drives..."
    found=()
    while IFS= read -r -d '' dir; do
        if [[ -n $(find "$dir" -maxdepth 1 -iname 'wow*.exe' -print -quit) ]]; then
            found+=("$dir")
        fi
    done < <(find -H "$HOME" /run/media /media /mnt -maxdepth 16 -type d -name _forever_ -prune -print0 2>/dev/null)

    case ${#found[@]} in
        0) fail "World of Warcraft Forever was not found. Run this again with its folder:
  bash $0 \"/path/to/World of Warcraft/_forever_\"" ;;
        1) game=${found[0]} ;;
        *)
            echo "More than one was found. Type the number of the one to use:"
            dir=""
            select dir in "${found[@]}"; do
                [[ -n $dir ]] && break
            done || true
            [[ -n $dir ]] || fail "Nothing was picked."
            game=$dir
            ;;
    esac
fi
addons=$(child "$(child "$game" Interface)" AddOns)

# The addons -------------------------------------------------------------------

tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT

if [[ -z $zip ]]; then
    echo "Downloading the latest release..."
    curl -fsSL -o "$tmp/Standard.zip" "$URL" || fail "Could not download it. Get Standard.zip from the releases page, then run:
  bash $0 /path/to/Standard.zip"
    zip=$tmp/Standard.zip
fi

mkdir "$tmp/new"
if command -v unzip >/dev/null; then
    unzip -q "$zip" -d "$tmp/new"
else
    bsdtar -xf "$zip" -C "$tmp/new"
fi
[[ -f $tmp/new/Standard/Standard.toc ]] || fail "That zip does not hold Standard. Nothing was changed."
# Every addon of ours in the zip, so that a new one needs no new script.
names=()
for dir in "$tmp"/new/Standard*/; do
    name=$(basename "$dir")
    [[ ! -f $dir$name.toc ]] || names+=("$name")
done

mkdir -p "$addons"
for name in "${names[@]}"; do
    target=$addons/$name
    [[ ! -L $target ]] || fail "$target is a link, so it is left alone."
    rm -rf -- "$target"
    cp -r "$tmp/new/$name" "$target"
    echo "Installed $name $(sed -n 's/^## Version: *//p' "$target/$name.toc" | tr -d '\r')"
done
echo "In: $addons"
echo "Restart the game if it is running."
