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

# Same font library and fontconfig Horizon UI 0.44.4.0 installs. Each family
# keeps its own license file. The zip always carries them; the installer can
# skip the font step. HSB_FONT_ROOT is the Horizon UI tree that holds the
# 0.44.4.0 font library. HSB_FONTCONFIG is that release's fontconfig_en.txt.
# The pack command sets these. A user folder is never written into this script.
font_root=${HSB_FONT_ROOT:-}
font_cfg=${HSB_FONTCONFIG:-}
font_mark=${HSB_FONT_MARKER:-}
if [ -z "$font_root" ] || [ -z "$font_cfg" ] || [ -z "$font_mark" ]; then
	echo "set HSB_FONT_ROOT, HSB_FONTCONFIG, and HSB_FONT_MARKER before packing" >&2
	exit 1
fi
font_swf="$font_root/Interface/HorizonUI/fonts/fonts_horizon.swf"
for f in "$font_swf" "$font_cfg" "$font_mark" \
	"$font_root/Interface/HorizonUI/fonts/exo2/OFL.txt" \
	"$font_root/packaging/notices/OFL-Roboto.txt" \
	"$font_root/Interface/HorizonUI/fonts/saira/OFL.txt" \
	"$font_root/packaging/notices/OFL-HorizonStellar.txt" \
	"$font_root/Interface/HorizonUI/fonts/titilliumweb/OFL.txt" \
	"$font_root/packaging/notices/CC0-HorizonAerospace.txt" \
	"$font_root/Interface/HorizonUI/fonts/horizon-stellar/README.md" \
	"$font_root/Interface/HorizonUI/fonts/horizon-aerospace/README.md" \
	"$font_root/Interface/HorizonUI/fonts/nasal/README.md" \
	"$font_root/packaging/notices/THIRD-PARTY-NOTICES.txt"; do
	if [ ! -f "$f" ]; then
		echo "missing font pack file: $f" >&2
		exit 1
	fi
done
font_dir="$stage/01 Horizon Font"
mkdir -p "$font_dir/Interface/HorizonUI/modules"
cp "$font_swf" "$font_dir/Interface/fonts_horizon.swf"
cp "$font_cfg" "$font_dir/Interface/fontconfig_en.txt"
cp "$font_mark" "$font_dir/Interface/HorizonUI/modules/font.marker"
cp "$font_root/Interface/HorizonUI/fonts/exo2/OFL.txt" "$font_dir/Interface/HorizonUI/OFL-Exo2.txt"
cp "$font_root/packaging/notices/OFL-Roboto.txt" "$font_dir/Interface/HorizonUI/OFL-Roboto.txt"
cp "$font_root/Interface/HorizonUI/fonts/saira/OFL.txt" "$font_dir/Interface/HorizonUI/OFL-Saira.txt"
cp "$font_root/packaging/notices/OFL-HorizonStellar.txt" "$font_dir/Interface/HorizonUI/OFL-HorizonStellar.txt"
cp "$font_root/Interface/HorizonUI/fonts/titilliumweb/OFL.txt" "$font_dir/Interface/HorizonUI/OFL-TitilliumWeb.txt"
cp "$font_root/packaging/notices/CC0-HorizonAerospace.txt" "$font_dir/Interface/HorizonUI/CC0-HorizonAerospace.txt"
cp "$font_root/packaging/notices/THIRD-PARTY-NOTICES.txt" "$font_dir/Interface/HorizonUI/THIRD-PARTY-NOTICES.txt"
cp "$font_root/Interface/HorizonUI/fonts/horizon-stellar/README.md" "$font_dir/Interface/HorizonUI/README-HorizonStellar.md"
cp "$font_root/Interface/HorizonUI/fonts/horizon-aerospace/README.md" "$font_dir/Interface/HorizonUI/README-HorizonAerospace.md"
cp "$font_root/Interface/HorizonUI/fonts/nasal/README.md" "$font_dir/Interface/HorizonUI/README-Nasal.md"
# Exo 2, Saira, Titillium Web and Roboto have no separate upstream README in
# the 0.44.4 tree. Their OFL file is the attribution. These short notes name
# that license so every face in fonts_horizon.swf has a README beside it.
printf '%s\n' "Exo 2" "Copyright 2013 The Exo 2 Project Authors (https://github.com/googlefonts/Exo-2.0)" "License: SIL Open Font License 1.1. See OFL-Exo2.txt." "This face is not under the GNU GPL." > "$font_dir/Interface/HorizonUI/README-Exo2.md"
printf '%s\n' "Saira" "Copyright 2020 The Saira Project Authors (https://github.com/Omnibus-Type/Saira)" "License: SIL Open Font License 1.1. See OFL-Saira.txt." "This face is not under the GNU GPL." > "$font_dir/Interface/HorizonUI/README-Saira.md"
printf '%s\n' "Titillium Web" "Copyright (c) 2009-2011 by Accademia di Belle Arti di Urbino and students of MA course of Visual design." "License: SIL Open Font License 1.1. See OFL-TitilliumWeb.txt." "This face is not under the GNU GPL." > "$font_dir/Interface/HorizonUI/README-TitilliumWeb.md"
printf '%s\n' "Roboto" "Copyright 2011 The Roboto Project Authors (https://github.com/googlefonts/roboto-classic)" "License: SIL Open Font License 1.1. See OFL-Roboto.txt." "The 0.44.4 tree has no unmodified Roboto source directory. The notice is the attribution." "This face is not under the GNU GPL." > "$font_dir/Interface/HorizonUI/README-Roboto.md"
if ! grep -F -q 'map "$Horizon_Font" = "Exo 2 SemiBold"' "$font_dir/Interface/fontconfig_en.txt"; then
	echo "fontconfig does not map the Horizon font to Exo 2" >&2
	exit 1
fi
if ! grep -F -q "SIL OPEN FONT LICENSE" "$font_dir/Interface/HorizonUI/OFL-Exo2.txt"; then
	echo "OFL-Exo2.txt is not the Exo 2 license" >&2
	exit 1
fi
# Each family keeps the license file Horizon UI ships. A missing or rewritten
# notice would put that family under the wrong license.
for pair in \
	"OFL-Exo2.txt|$font_root/Interface/HorizonUI/fonts/exo2/OFL.txt" \
	"OFL-Roboto.txt|$font_root/packaging/notices/OFL-Roboto.txt" \
	"OFL-Saira.txt|$font_root/Interface/HorizonUI/fonts/saira/OFL.txt" \
	"OFL-HorizonStellar.txt|$font_root/packaging/notices/OFL-HorizonStellar.txt" \
	"OFL-TitilliumWeb.txt|$font_root/Interface/HorizonUI/fonts/titilliumweb/OFL.txt" \
	"CC0-HorizonAerospace.txt|$font_root/packaging/notices/CC0-HorizonAerospace.txt"; do
	name=${pair%%|*}
	src=${pair#*|}
	if ! cmp -s "$src" "$font_dir/Interface/HorizonUI/$name"; then
		echo "$name does not match the Horizon UI notice" >&2
		exit 1
	fi
done
if ! grep -F -q "Third-party fonts" "$payload/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS"; then
	echo "EXCEPTIONS is missing the third-party font section" >&2
	exit 1
fi
if ! grep -F -q "SIL OPEN FONT LICENSE" "$font_dir/Interface/HorizonUI/OFL-Saira.txt" \
	|| ! grep -F -q "SIL OPEN FONT LICENSE" "$font_dir/Interface/HorizonUI/OFL-Roboto.txt" \
	|| ! grep -F -q "SIL OPEN FONT LICENSE" "$font_dir/Interface/HorizonUI/OFL-HorizonStellar.txt" \
	|| ! grep -F -q "SIL OPEN FONT LICENSE" "$font_dir/Interface/HorizonUI/OFL-TitilliumWeb.txt"; then
	echo "a font license file is not an OFL notice" >&2
	exit 1
fi
if ! grep -F -q "CC0 1.0 Universal" "$font_dir/Interface/HorizonUI/CC0-HorizonAerospace.txt"; then
	echo "CC0-HorizonAerospace.txt is not the Aerospace notice" >&2
	exit 1
fi

# Installed paths, relative to the Data folder of the game root:
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/LICENSE
# 00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS
# 00 Ship Builder/Interface/spaceshipeditormenu.swf
# 00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf
# 00 Ship Builder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini
# 01 Horizon Font/Interface/fontconfig_en.txt
# 01 Horizon Font/Interface/fonts_horizon.swf
# 01 Horizon Font license files, one per family
# fomod/info.xml
# fomod/ModuleConfig.xml
expected="00 Ship Builder/Interface/HorizonUI/shipbuilder/HorizonShipBuilder.default.ini
00 Ship Builder/Interface/spaceshipeditormenu.swf
00 Ship Builder/Interface/spaceshipeditormenu_lrg.swf
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder.dll
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/EXCEPTIONS
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/LICENSE
00 Ship Builder/SFSE/Plugins/HorizonShipBuilder/makers.json
01 Horizon Font/Interface/HorizonUI/CC0-HorizonAerospace.txt
01 Horizon Font/Interface/HorizonUI/OFL-Exo2.txt
01 Horizon Font/Interface/HorizonUI/OFL-HorizonStellar.txt
01 Horizon Font/Interface/HorizonUI/OFL-Roboto.txt
01 Horizon Font/Interface/HorizonUI/OFL-Saira.txt
01 Horizon Font/Interface/HorizonUI/OFL-TitilliumWeb.txt
01 Horizon Font/Interface/HorizonUI/README-Exo2.md
01 Horizon Font/Interface/HorizonUI/README-HorizonAerospace.md
01 Horizon Font/Interface/HorizonUI/README-HorizonStellar.md
01 Horizon Font/Interface/HorizonUI/README-Nasal.md
01 Horizon Font/Interface/HorizonUI/README-Roboto.md
01 Horizon Font/Interface/HorizonUI/README-Saira.md
01 Horizon Font/Interface/HorizonUI/README-TitilliumWeb.md
01 Horizon Font/Interface/HorizonUI/THIRD-PARTY-NOTICES.txt
01 Horizon Font/Interface/HorizonUI/modules/font.marker
01 Horizon Font/Interface/fontconfig_en.txt
01 Horizon Font/Interface/fonts_horizon.swf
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
if ! grep -F -q 'source="01 Horizon Font"' "$stage/fomod/ModuleConfig.xml"; then
	echo "fomod/ModuleConfig.xml does not offer the font folder" >&2
	exit 1
fi

mkdir -p "$(dirname "$out")"
rm -f "$out"
(
	cd "$stage"
	zip -r -X "$out" "00 Ship Builder" "01 Horizon Font" fomod
)
echo "wrote $out"
