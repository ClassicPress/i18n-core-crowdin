#!/usr/bin/env bash
#
# Build the language pack zip for every locale, then update
# translations-hr.json and translations.json.
#
# Usage: bin/build_all.sh CP_VERSION (the release, for example 2.8.2)
#
# Use the same version for every release: patch, minor or major.
# Core asks the API for translations by major and minor version only,
# for example core/2.8/translations.json. The packages use the same path,
# so all 2.8.x releases share the 2.8 packages.

set -e

if [[ "$OSTYPE" == "linux-gnu"* ]]; then
	SED_COMMAND="sed"
elif [[ "$OSTYPE" == "darwin"* ]]; then
	SED_COMMAND="gsed"
else
	echo "Sorry, this script hasn't been tested on your OS platform"
	exit 1
fi

REPO_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TRANSLATIONS_DIR="$REPO_DIR/translations"
ZIPS_DIR="$REPO_DIR/zips"
HR_JSON="$REPO_DIR/translations-hr.json"
MIN_JSON="$REPO_DIR/translations.json"
PACKAGE_BASE_URL="https://api-v1.classicpress.net/translations/core"
CORE_REPO_URL="https://github.com/ClassicPress/ClassicPress.git"

__main() {
	CP_VERSION="$1"
	__check_arguments
	__check_release_tag
	__find_minor_version
	__check_pot_version
	__find_locales
	__remove_old_zips
	__build_zips
	__update_hr_json
	__write_min_json
}

# Stop unless a version like 2.8.2 is given
__check_arguments() {
	if ! [[ "$CP_VERSION" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
		echo "Usage: $0 CP_VERSION (for example 2.8.2)" >&2
		exit 1
	fi
}

# Stop unless the release exists. Releases are tagged <version>+dev.
__check_release_tag() {
	if ! git ls-remote --exit-code --tags "$CORE_REPO_URL" "refs/tags/$CP_VERSION+dev" > /dev/null; then
		echo "Tag '$CP_VERSION+dev' does not exist in $CORE_REPO_URL" >&2
		exit 1
	fi
}

# 2.8.2 becomes 2.8
__find_minor_version() {
	CP_MINOR_VERSION="${CP_VERSION%.*}"
	echo "Building packages for $CP_MINOR_VERSION (release $CP_VERSION)"
}

# Stop if this branch has the text of a different minor version.
# en_US.pot has a line like "Project-Id-Version: ClassicPress 2.8.0".
__check_pot_version() {
	if ! grep -q "Project-Id-Version: ClassicPress $CP_MINOR_VERSION\." "$REPO_DIR/en_US.pot"; then
		echo "en_US.pot is not for ClassicPress $CP_MINOR_VERSION. Use the v$CP_MINOR_VERSION branch." >&2
		exit 1
	fi
}

# Each locale has one main PO file with no prefix, for example de_DE.po
__find_locales() {
	LOCALES=()
	for po_file in "$TRANSLATIONS_DIR"/*.po; do
		name="$(basename "$po_file" .po)"
		if [[ "$name" != *-* ]]; then
			LOCALES+=("$name")
		fi
	done
	echo "Found ${#LOCALES[@]} locales: ${LOCALES[*]}"
}

# build_zip.sh adds files to an existing zip, so start with no zips.
# A failed build_zip.sh leaves its work folder, for example translations/de_DE/,
# and the next run fails on mkdir. Remove those folders too.
__remove_old_zips() {
	rm -rf "$ZIPS_DIR"
	for locale in "${LOCALES[@]}"; do
		rm -rf "$TRANSLATIONS_DIR/$locale"
	done
}

__build_zips() {
	for locale in "${LOCALES[@]}"; do
		echo "== Building $locale"
		"$REPO_DIR/bin/build_zip.sh" "$locale"
	done
}

# Set "updated" and "package" for each locale in translations-hr.json.
# Names, ISO codes and strings stay as people wrote them.
__update_hr_json() {
	for locale in "${LOCALES[@]}"; do
		if ! __locale_in_hr_json "$locale"; then
			echo "Warning: $locale is not in translations-hr.json, skipped" >&2
			continue
		fi

		updated="$(__latest_po_date "$locale")"
		package="$PACKAGE_BASE_URL/$CP_MINOR_VERSION/$locale.zip"

		jq --tab \
			--arg locale "$locale" \
			--arg updated "$updated" \
			--arg package "$package" \
			'(.translations[] | select(.language == $locale)) |= (.updated = $updated | .package = $package)' \
			"$HR_JSON" > "$HR_JSON.tmp"
		mv "$HR_JSON.tmp" "$HR_JSON"
		$SED_COMMAND -i 's#/#\\/#g' "$HR_JSON"
	done
}

# translations.json is the minified copy of translations-hr.json
__write_min_json() {
	jq -c . "$HR_JSON" > "$MIN_JSON"
	$SED_COMMAND -i 's#/#\\/#g' "$MIN_JSON"
	echo "Updated translations-hr.json and translations.json"
}

__locale_in_hr_json() {
	jq -e --arg locale "$1" \
		'.translations[] | select(.language == $locale)' \
		"$HR_JSON" > /dev/null
}

# The newest PO-Revision-Date in the PO files of a locale, for example
# "2026-11-20 00:52". This date format sorts correctly as plain text.
__latest_po_date() {
	grep -h '"PO-Revision-Date: ' "$TRANSLATIONS_DIR"/*"$1".po \
		| cut -c 20-35 \
		| sort \
		| tail -n 1
}

__main "$@"
