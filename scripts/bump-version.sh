#!/bin/sh
# Writes a release version into every file that carries it. Run from the repository root:
#
#   scripts/bump-version.sh <version> [patch|minor|major]
#
# It writes VERSION, the podspec's s.version, and README's install snippets (Swift Package Manager's from: takes the
# version, CocoaPods' ~> its major.minor). The monorepo release tooling runs it, then updates CHANGELOG.md and opens
# the release pull request. The bump type is accepted for a common interface and not needed here. Works with GNU and
# BSD sed.
set -eu

usage() {
	echo "usage: $0 <version> [patch|minor|major], where <version> is like 1.2.3" >&2
	exit 2
}

VERSION="${1-}"
# Anything but digits and dots (a newline included) is refused before any file is touched, and so is a number with a
# leading zero, which the release tooling would not read back from VERSION.
case "${VERSION}" in
"" | *[!0-9.]*) usage ;;
*) ;;
esac
printf '%s' "${VERSION}" | grep -Eq '^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$' || usage

case "${2-}" in
"" | patch | minor | major) ;;
*) usage ;;
esac

fail() {
	echo "$0: ${1}" >&2
	exit 1
}

[ -f VERSION ] || fail "run from the repository root (no VERSION file here)"

# Only the quoted version literal after s.version changes; anything after it on the line stays. sed -i differs between
# GNU and BSD sed, so the podspec is rewritten through a temporary copy, removed if sed fails.
PODSPEC=RoktContracts.podspec
tmp="${PODSPEC}.bump.$$"
if ! sed -e "s/^\([[:space:]]*s\.version[[:space:]]*=[[:space:]]*\)'[^']*'/\1'${VERSION}'/" "${PODSPEC}" >"${tmp}"; then
	rm -f "${tmp}"
	exit 1
fi
mv "${tmp}" "${PODSPEC}"
grep -Eq "^[[:space:]]*s\.version[[:space:]]*=[[:space:]]*'${VERSION}'" "${PODSPEC}" ||
	fail "could not set s.version in ${PODSPEC}"

README=README.md
tmp="${README}.bump.$$"
if ! sed -e "s/\(\.package(url: \"https:\/\/github\.com\/ROKT\/rokt-contracts-apple\.git\", from: \"\)[0-9.]*\"/\1${VERSION}\"/" \
	-e "s/^\(pod 'RoktContracts', '~> \)[0-9.]*'/\1${VERSION%.*}'/" "${README}" >"${tmp}"; then
	rm -f "${tmp}"
	exit 1
fi
mv "${tmp}" "${README}"
grep -Fq "rokt-contracts-apple.git\", from: \"${VERSION}\")" "${README}" ||
	fail "could not set the Swift Package Manager version in ${README}"
grep -Fq "pod 'RoktContracts', '~> ${VERSION%.*}'" "${README}" ||
	fail "could not set the CocoaPods version in ${README}"

# VERSION last: it is the file that starts a release, so it changes only once everything else has.
printf '%s\n' "${VERSION}" >VERSION
