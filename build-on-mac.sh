#!/usr/bin/env bash
# Runs on Linux: builds a project on a Mac, real or virtual, and brings the result back.
#
# Usage: build-on-mac.sh PROJECT_DIR ARTIFACT COMMAND [ARGUMENT...]
#   PROJECT_DIR  Git repository on this computer. Only committed files are sent.
#   ARTIFACT     file the command creates, relative to the project
#   COMMAND      runs on the Mac, inside the copy of the project
#
# Settings (environment):
#   MAC_HOST       SSH name of the Mac, for example me@my-mac (required)
#   MAC_VM         libvirt name, if the Mac is a virtual machine that should be started
#   LIBVIRT_URI    where the virtual machine runs (default qemu:///system)
#   MAC_WORK       folder for builds on the Mac (default "builds" in the home folder)
#   XCODE          path of Xcode.app on the Mac, if it is not the default one
#   NEEDS_DESKTOP  1: wait until somebody has signed in on the Mac's desktop
#   BOOT_TIMEOUT   seconds to wait for SSH (default 300)
#   OUT            folder for the result (default ./out)
set -euo pipefail

if [[ $# -lt 3 ]]; then
    echo "Usage: $0 PROJECT_DIR ARTIFACT COMMAND [ARGUMENT...]" >&2
    exit 2
fi
: "${MAC_HOST:?Set MAC_HOST, for example me@my-mac}"
project=$(cd -- "$1" && pwd)
artifact=$2
shift 2
out=${OUT:-$PWD/out}
name=$(basename -- "$project")
commit=$(git -C "$project" rev-parse HEAD)
remote="${MAC_WORK:-builds}/$name-${commit:0:10}"

on_mac() { ssh -o BatchMode=yes -o ConnectTimeout=5 "$MAC_HOST" "$1"; }
quote() { printf '%q ' "$@"; }

if [[ -n $(git -C "$project" status --porcelain) ]]; then
    echo "Note: uncommitted changes are not part of this build." >&2
fi

if [[ -n ${MAC_VM:-} ]]; then
    uri=${LIBVIRT_URI:-qemu:///system}
    state=$(LC_ALL=C virsh -c "$uri" domstate "$MAC_VM")   # on its own line, so that an error stops the script
    if [[ $state != running ]]; then
        virsh -c "$uri" start "$MAC_VM" >&2
    fi
fi

echo "Waiting for SSH on $MAC_HOST" >&2
deadline=$((SECONDS + ${BOOT_TIMEOUT:-300}))
until on_mac true </dev/null 2>/dev/null; do
    if ((SECONDS >= deadline)); then
        echo "The Mac does not answer." >&2
        exit 1
    fi
    sleep 3
done

if [[ ${NEEDS_DESKTOP:-0} == 1 ]]; then
    # The Unreal cook stops without any message when nobody is signed in on the desktop.
    echo "Waiting for a sign-in on the Mac's desktop" >&2
    # shellcheck disable=SC2016  # expanded on the Mac
    on_mac 'until user=$(stat -f %Su /dev/console) && [ "$user" = "$(id -un)" ]; do sleep 2; done' </dev/null
fi

echo "Sending ${commit:0:10}" >&2
target=$(quote "$remote")
git -C "$project" archive --format=tar "$commit" |
    on_mac "rm -rf -- $target && mkdir -p -- $target && tar -xf - -C $target"

echo "Building" >&2
setup="cd -- $target && export BUILD_COMMIT=$commit"
if [[ -n ${XCODE:-} ]]; then
    setup+=" && export DEVELOPER_DIR=$(quote "$XCODE/Contents/Developer")"
fi
on_mac "$setup && $(quote "$@")" </dev/null

mkdir -p "$out"
result="$out/$(basename -- "$artifact")"
on_mac "cat -- $(quote "$remote/$artifact")" </dev/null > "$result.part"
expected=$(on_mac "shasum -a 256 < $(quote "$remote/$artifact")" </dev/null | cut -d' ' -f1)
if [[ $(sha256sum < "$result.part" | cut -d' ' -f1) != "$expected" ]]; then
    echo "The file was damaged on the way." >&2
    exit 1
fi
mv -- "$result.part" "$result"
echo "$expected  $result"
