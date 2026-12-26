#!/usr/bin/env bash
# Copyright Ad Noctem Collective
# SPDX-License-Identifier: MIT
#
# Prepares a release of the collection: writes the version into galaxy.yml
# and builds dist/adnoctem-containers-<version>.tar.gz. The Release workflow
# runs it through semantic-release, which commits galaxy.yml and attaches the
# archive to the GitHub release. It publishes nothing itself, and nothing
# here publishes to Ansible Galaxy.
#
# Usage: scripts/release-create.sh --version <x.y.z>

set -euo pipefail

usage() {
	echo "Usage: ${0##*/} --version <x.y.z>" >&2
	exit 2
}

version=""
while [[ $# -gt 0 ]]; do
	case "$1" in
	--version)
		[[ $# -ge 2 ]] || usage
		version="$2"
		shift 2
		;;
	*) usage ;;
	esac
done

if [[ ! "${version}" =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
	echo "Not a release version: '${version}'" >&2
	exit 2
fi

root="$(git rev-parse --show-toplevel)"
cd "${root}"

# galaxy.yml has exactly one top-level version key.
sed -i -E "s/^version: .*/version: ${version}/" galaxy.yml
grep -qx "version: ${version}" galaxy.yml

make build
test -f "dist/adnoctem-containers-${version}.tar.gz"
echo "Prepared dist/adnoctem-containers-${version}.tar.gz"
