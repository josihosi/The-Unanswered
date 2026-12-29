#!/usr/bin/env bash
# Build a committed, allow-listed snapshot. The editor's local state, test
# fixtures and user data are deliberately outside the export root.
set -euo pipefail
cd "$(dirname "$0")/.."
if [ "$#" -ne 1 ]; then
    echo 'Usage: tools/export-linux.sh EMPTY_OUTPUT_DIRECTORY' >&2
    exit 2
fi
umask 022
mkdir -p "$1"
out=$(realpath "$1")
name=The-Unanswered-Linux-x86_64
if [ -e "$out/$name" ] || [ -e "$out/$name.zip" ]; then
    echo 'Use a fresh output directory for each build.' >&2
    exit 2
fi
commit=$(git rev-parse --verify HEAD)
epoch=$(git show -s --format=%ct "$commit")
engine=$(command -v godot)
version=$("$engine" --version)
if [ "$version" != "4.7.2.stable.official.ed1daf0bf" ]; then
    echo "Expected Godot Standard 4.7.2 (official). Found $version." >&2
    exit 2
fi
tmp=$(mktemp -d)
trap 'rm -rf -- "$tmp"' EXIT
game="$tmp/project"
aux="$tmp/aux"
package="$tmp/$name"
mkdir -p "$game" "$aux" "$tmp/inspect" "$package/assets" "$tmp/home"
printf 'config_version=5\n' > "$tmp/inspect/project.godot"
git archive "$commit" project.godot icon.svg icon.svg.import export_presets.cfg scripts scenes themes assets |
    tar -xf - -C "$game"
git archive "$commit" LICENSE notices tools/EngineLicenses.gd tools/InspectPack.gd docs/PLAY.md |
    tar -xf - -C "$aux"
# Retain only the verified, official x86_64 release template in the
# exporter's isolated data directory. Never use local editor plug-ins.
data="$tmp/data/godot/export_templates/4.7.2.stable"
source_data="$(printenv XDG_DATA_HOME || true)"
if [ -z "$source_data" ]; then source_data="$HOME/.local/share"; fi
mkdir -p "$data" "$tmp/cache" "$tmp/config"
cp "$source_data/godot/export_templates/4.7.2.stable/linux_release.x86_64" "$data/"
printf '4.7.2.stable\n' > "$data/version.txt"
printf '%s  %s\n' 08be8a6ab54c9dbadad046ab526f22e351bed43a92b3ad19436f53a9dd44267a8a96338252ebc28f31047dd23d3e27a89a9dd0a7aefede0b3a61fb2ac66fb08c "$data/linux_release.x86_64" |
    sha512sum --check --status || { echo 'Mismatched export template' >&2; exit 2; }
# No environment credentials are forwarded to any build or launch process.
isolated() {
    local label=$1
    shift
    local log="$tmp/$label.log"
    if ! timeout 120 env -i PATH="$PATH" HOME="$tmp/home" LANG=C.UTF-8 TZ=UTC SOURCE_DATE_EPOCH="$epoch" \
            XDG_CACHE_HOME="$tmp/cache" XDG_DATA_HOME="$tmp/data" XDG_CONFIG_HOME="$tmp/config" \
            "$@" > "$log" 2>&1 ||
            grep -Eq '^(ERROR|SCRIPT ERROR|USER ERROR|Missing game resource|Unexpected resource)' "$log"; then
        cat "$log" >&2
        echo "Failed step $label" >&2
        return 1
    fi
    echo "PASS $label"
}
isolated import "$engine" --headless --single-threaded-scene --path "$game" --import
isolated export "$engine" --headless --path "$game" --export-release Linux "$package/TheUnanswered.x86_64"
test -x "$package/TheUnanswered.x86_64"
test -s "$package/TheUnanswered.pck"
cp -r "$aux/notices" "$aux/LICENSE" "$aux/docs/PLAY.md" "$package/"
cp "$game/assets/CREDITS.md" "$game/assets/FIDELITY_ART.md" "$package/assets/"
isolated notices "$engine" --headless --path "$tmp/inspect" --script "$aux/tools/EngineLicenses.gd" -- "$package/notices/Godot.txt"
isolated inspect "$engine" --headless --path "$tmp/inspect" --script "$aux/tools/InspectPack.gd" -- "$package/TheUnanswered.pck" "$tmp/entries.txt"
grep '^Checked ' "$tmp/inspect.log"
test -s "$package/notices/Godot.txt"
isolated launch "$package/TheUnanswered.x86_64" --headless --quit-after 12
printf 'The Unanswered\nRevision %s\nGodot %s\nLinux x86_64 GL Compatibility\n' "$commit" "$version" > "$package/BUILD.txt"
(
    cd "$package"
    find . -type f -print0 | LC_ALL=C sort -z | xargs -0 sha256sum > ../SHA256SUMS
    mv ../SHA256SUMS .
    sha256sum --check --status SHA256SUMS
)
(
    cd "$tmp"
    export TZ=UTC
    find "$name" -exec touch -d "@$epoch" {} +
    find "$name" -type f | LC_ALL=C sort | zip -q -X "$name.zip" -@
    unzip -qt "$name.zip"
)
cp "$tmp/entries.txt" "$out/pack-entries.txt"
mv "$package" "$tmp/$name.zip" "$out/"
echo "Exported $commit"
(cd "$out" && sha256sum "$name.zip" | tee "$name.zip.sha256")
