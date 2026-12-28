#!/usr/bin/env bash
# Updates Standard and its companion addons: runs install-standard.sh, kept in the same folder, which fetches
# the latest release. Anything you give this is passed on to it.

here=$(dirname "$(readlink -f "$0")")
status=0
bash "$here/install-standard.sh" "$@" || status=$?
# Started by clicking it, the window would shut before any of this could be read.
[[ -t 0 ]] && read -r -p "Press Enter to close. " _
exit "$status"
