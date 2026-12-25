#!/bin/sh
# Stage a Vortex FOMOD for Horizon Ship Builder alone.
# The installer places one folder into the Data folder of the game root.
# It installs the builder DLL, both editor movies, the default ini, and the
# shipped maker list. It does not install makers_user.json, and it never
# writes that file. It does not install HUD files. There is no component picker.
#
# Usage:
#   shipbuilder/package_vortex.sh [--private-test] <dll> <spaceshipeditormenu.swf> <spaceshipeditormenu_lrg.swf> <out.zip>
#
# The public command leaves FontStrip=0 in the installed default. --private-test is the
# only switch that rewrites that staged copy to FontStrip=1. The repo file stays 0.
#
# The two movies must already be the spliced movies from the desktop builder.
# This script refuses a stock hash. The splice marker is read from the inflated
# movie, because a compressed SWF hides that text from a raw grep.
# Run shipbuilder/font_marker_gate.py on each spliced movie before this script.

set -eu

private=0
if [ "${1-}" = "--private-test" ]; then
	private=1
	shift
fi
if [ "$#" -ne 4 ]; then
	echo "usage: shipbuilder/package_vortex.sh [--private-test] <dll> <normal.swf> <large.swf> <out.zip>" >&2
	exit 2
fi

dll=$1
normal=$2
large=$3
out=$4
case "$out" in
	/*) ;;
	*) out="$(pwd)/$out" ;;
esac

for f in "$dll" "$normal" "$large"; do
	if [ ! -f "$f" ]; then
		echo "missing file: $f" >&2
		exit 1
	fi
done

# Stock spaceshipeditormenu.swf and spaceshipeditormenu_lrg.swf for game 1.16.244.
# A match means the desktop builder did not splice the movie.
stock_normal=6A66089EE9410ECB126B4BEDE8BED81551E5661555AA1F50FA217C495404C2EC
stock_large=3457A49CF9B79A346C4B3FCFA7EF360B10CCC86D41899B6D8004DF12E90F2C67

require_spliced() {
	file=$1
	stock=$2
	label=$3
	if ! command -v sha256sum >/dev/null 2>&1; then
		echo "sha256sum is required to check that the movies are spliced" >&2
		exit 1
	fi
	sum=$(sha256sum "$file" | awk '{print $1}' | tr 'a-f' 'A-F')
	if [ "$sum" = "$stock" ]; then
		echo "$label matches the stock movie hash, not a spliced builder movie" >&2
		exit 1
	fi
	# CWS stores the ABC under zlib. Inflate that body, then search it.
	# Bytes outside the zlib stream are dropped, so a marker pasted onto a
	# compressed stock movie does not count. FWS is searched as stored.
	plain=$(mktemp)
	if ! python3 - "$file" "$plain" << 'PY'
import sys, zlib
src, dst = sys.argv[1], sys.argv[2]
data = open(src, "rb").read()
if len(data) >= 8 and data[:3] == b"CWS":
    dec = zlib.decompressobj()
    try:
        body = dec.decompress(data[8:]) + dec.flush()
    except zlib.error:
        sys.exit(2)
    data = data[:8] + body
elif len(data) >= 3 and data[:3] == b"ZWS":
    sys.exit(3)
open(dst, "wb").write(data)
PY
	then
		rm -f "$plain"
		echo "$label could not be decompressed to check the splice marker" >&2
		exit 1
	fi
	if ! grep -a -q -F 'HorizonShipBuilder' "$plain"; then
		rm -f "$plain"
		echo "$label has no HorizonShipBuilder splice marker" >&2
		exit 1
	fi
	rm -f "$plain"
}

require_spliced "$normal" "$stock_normal" "spaceshipeditormenu.swf"
require_spliced "$large" "$stock_large" "spaceshipeditormenu_lrg.swf"

root=$(CDPATH= cd -- "$(dirname "$0")/.." && pwd)
ini="$root/shipbuilder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini"
info="$root/shipbuilder/fomod/info.xml"
module="$root/shipbuilder/fomod/ModuleConfig.xml"
makers="$root/shipbuilder/SFSE/Plugins/HorizonShipBuilder/makers.json"
license="$root/LICENSE"
exceptions="$root/EXCEPTIONS"
ver=$(sed -n 's/^#define HSB_FILE_VERSION_STR "\([^"]*\)".*/\1/p' "$root/shipbuilder/src/hsb_version.h")
if [ ! -f "$ini" ]; then
	echo "missing default ini: $ini" >&2
	exit 1
fi
if [ ! -f "$makers" ]; then
	echo "missing maker list: $makers" >&2
	exit 1
fi
if [ ! -f "$license" ] || [ ! -f "$exceptions" ]; then
	echo "missing LICENSE or EXCEPTIONS at the repo root" >&2
	exit 1
fi
if [ ! -f "$info" ] || [ ! -f "$module" ]; then
	echo "missing fomod/info.xml or fomod/ModuleConfig.xml" >&2
	exit 1
fi
if [ -z "$ver" ]; then
	echo "missing plugin version" >&2
	exit 1
fi

stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT

payload="$stage/00 Ship Builder"
mkdir -p "$payload/SFSE/Plugins/HorizonShipBuilder" \
	"$payload/Interface/HorizonUI/shipbuilder" \
	"$stage/fomod"
cp "$dll" "$payload/SFSE/Plugins/HorizonShipBuilder.dll"
cp "$makers" "$payload/SFSE/Plugins/HorizonShipBuilder/makers.json"
# Same place the Horizon FOMOD puts the notices: beside the plugin.
cp "$license" "$payload/SFSE/Plugins/HorizonShipBuilder/LICENSE"
cp "$exceptions" "$payload/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS"
if ! cmp -s "$license" "$payload/SFSE/Plugins/HorizonShipBuilder/LICENSE" || ! cmp -s "$exceptions" "$payload/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS"; then
	echo "packaged LICENSE or EXCEPTIONS does not match the repo root" >&2
	exit 1
fi
cp "$normal" "$payload/Interface/spaceshipeditormenu.swf"
cp "$large" "$payload/Interface/spaceshipeditormenu_lrg.swf"
cp "$ini" "$payload/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini"
staged_ini="$payload/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini"
if [ "$private" -eq 1 ]; then
	# Private test only. A public package leaves FontStrip=0.
	python3 - "$staged_ini" << 'PY'
import sys
path = sys.argv[1]
text = open(path, encoding="utf-8").read()
old = "FontStrip=0"
if old not in text:
    sys.exit("private test ini is missing FontStrip=0")
open(path, "w", encoding="utf-8", newline="\n").write(text.replace(old, "FontStrip=1", 1))
PY
	if grep -E -q '^FontStrip=0([[:space:]]|$)' "$staged_ini" || ! grep -E -q '^FontStrip=1([[:space:]]|$)' "$staged_ini"; then
		echo "private test package did not enable FontStrip" >&2
		exit 1
	fi
else
	# Match the setting line. A comment may mention FontStrip=1 without turning it on.
	if ! grep -E -q '^FontStrip=0([[:space:]]|$)' "$staged_ini" || grep -E -q '^FontStrip=1([[:space:]]|$)' "$staged_ini"; then
		echo "public package must leave FontStrip=0" >&2
		exit 1
	fi
fi
cp "$info" "$stage/fomod/info.xml"
cp "$module" "$stage/fomod/ModuleConfig.xml"

# Installed paths, relative to the Data folder of the game root:
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/LICENSE
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS
# 00 Ship Builder/Interface/spaceshipeditormenu.swf
# 00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf
# 00 Ship Builder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini
# fomod/info.xml
# fomod/ModuleConfig.xml
expected="00 Ship Builder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini
00 Ship Builder/Interface/spaceshipeditormenu.swf
00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/LICENSE
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json
fomod/ModuleConfig.xml
fomod/info.xml"
files=$(find "$stage" -type f | sed "s|^$stage/||" | LC_ALL=C sort)
if [ "$files" != "$expected" ]; then
	echo "FOMOD file list does not match the builder-only package" >&2
	printf '%s\n' "$files" >&2
	exit 1
fi
# makers_user.json is the player's override. An install must not ship it,
# replace it, or remove it. The exact list above already excludes it.
if printf '%s\n' "$files" | grep -F -q 'makers_user.json'; then
	echo "makers_user.json must not be packaged" >&2
	exit 1
fi
if printf '%s\n' "$files" | grep -E -q '\.pdb$'; then
	echo "a .pdb must not be packaged" >&2
	exit 1
fi

author='<Author>Moragar</Author>'
if ! grep -F -q "$author" "$stage/fomod/info.xml"; then
	echo "fomod/info.xml author is not Moragar" >&2
	exit 1
fi
if ! grep -F -q "<Version>${ver}</Version>" "$stage/fomod/info.xml"; then
	echo "fomod/info.xml version is not ${ver}" >&2
	exit 1
fi
if ! grep -F -q 'source="00 Ship Builder"' "$stage/fomod/ModuleConfig.xml"; then
	echo "fomod/ModuleConfig.xml does not install the builder folder" >&2
	exit 1
fi
if ! grep -F -q '<requiredInstallFiles>' "$stage/fomod/ModuleConfig.xml"; then
	echo "fomod/ModuleConfig.xml has no required install" >&2
	exit 1
fi

mkdir -p "$(dirname "$out")"
rm -f "$out"
(
	cd "$stage"
	zip -r -X "$out" "00 Ship Builder" fomod
)
echo "wrote $out"
