#!/usr/bin/env bash
# SPDX-License-Identifier: 0BSD
# Copyright (C) 2026 by outis
#
# build.sh - builds and checks the Timeline Explorer plugin for noctuary's
# CSVs, from a clean folder.
#
#   ./build.sh [--help | --version]
#
# Writes, in out/ (removed first):
#   TLEFileNoctuary.dll           the plugin, for Timeline Explorer's Plugins
#   TLEFileNoctuary-LICENSE.txt   its licences: 0BSD, and MIT for the code
#                                 taken from TLEFilePlugins; given out with it
#   SHA256SUMS                    of both
#
# Needs the .NET 10 SDK. NuGet takes the packages from its cache, or from
# nuget.org: the plugin's at the versions and hashes in packages.lock.json,
# the self-test's at the versions its project names.
# Exit status: 0 built and every check passed; 1 a step failed; 2 usage, or
# a needed tool is missing.

set -euo pipefail

# ---- CONFIG -----------------------------------------------------------------

BUILD_SCRIPT_VERSION="1.0.0"
# the real folder (-P): the compiler names source files by it, so a linked path
# would not match Directory.Build.props' PathMap and would end up in the DLL
SCRIPT_FOLDER="$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P)"
PLUGIN_FOLDER="${SCRIPT_FOLDER}/TLEFileNoctuary"
SELF_TEST_FOLDER="${SCRIPT_FOLDER}/SelfTest"
TLE_FILE_PLUGINS_FOLDER="${SCRIPT_FOLDER}/third-party/TLEFilePlugins"
OUT_FOLDER="${SCRIPT_FOLDER}/out"

export DOTNET_CLI_TELEMETRY_OPTOUT=1
export DOTNET_NOLOGO=1

# ---- FUNCTIONS --------------------------------------------------------------

print_usage() {
    printf 'usage: build.sh [--help | --version]\n'
    printf 'Builds and checks out/TLEFileNoctuary.dll.\n'
}

fail() {
    printf 'build.sh: %s\n' "$1" >&2
    exit "${2:-1}"
}

check_tools() {
    local tool
    for tool in dotnet sha256sum; do
        command -v "${tool}" >/dev/null || fail "${tool} not found" 2
    done
}

# :? stops the script rather than remove /bin, were a folder's name ever empty
remove_earlier_build() {
    rm -rf -- "${OUT_FOLDER:?}"
    rm -rf -- "${PLUGIN_FOLDER:?}/bin" "${PLUGIN_FOLDER:?}/obj"
    rm -rf -- "${SELF_TEST_FOLDER:?}/bin" "${SELF_TEST_FOLDER:?}/obj"
    rm -rf -- "${TLE_FILE_PLUGINS_FOLDER:?}/ITLEFileSpec/bin" \
        "${TLE_FILE_PLUGINS_FOLDER:?}/ITLEFileSpec/obj"
}

build_plugin() {
    dotnet restore "${PLUGIN_FOLDER}" --locked-mode ||
        fail "the plugin's packages were not restored as packages.lock.json has them"
    dotnet build "${PLUGIN_FOLDER}" -c Release --no-restore ||
        fail "the plugin did not build"
}

run_self_test() {
    dotnet build "${SELF_TEST_FOLDER}" -c Release ||
        fail "the self-test did not build"
    dotnet "${SELF_TEST_FOLDER}/bin/Release/net10.0/SelfTest.dll" \
        "${PLUGIN_FOLDER}/bin/Release/netstandard2.0/TLEFileNoctuary.dll" \
        "${SCRIPT_FOLDER}" "${work_folder}" ||
        fail "the self-test failed"
}

write_licence_file() {
    printf 'TLEFileNoctuary.dll, the Timeline Explorer plugin for noctuary\n\n'
    cat -- "${SCRIPT_FOLDER}/../LICENSE"
    printf '\n\nIt contains CsvLoader.cs of TLEFilePlugins\n'
    printf '(https://github.com/EricZimmerman/TLEFilePlugins), under this licence:\n\n'
    cat -- "${TLE_FILE_PLUGINS_FOLDER}/LICENSE"
}

write_out_folder() {
    mkdir -- "${OUT_FOLDER}"
    cp -- "${PLUGIN_FOLDER}/bin/Release/netstandard2.0/TLEFileNoctuary.dll" "${OUT_FOLDER}/"
    write_licence_file >"${OUT_FOLDER}/TLEFileNoctuary-LICENSE.txt"
    (cd -- "${OUT_FOLDER}" && sha256sum -- TLEFileNoctuary.dll TLEFileNoctuary-LICENSE.txt >SHA256SUMS)
}

# ---- MAIN -------------------------------------------------------------------

(($# <= 1)) || { print_usage >&2; exit 2; }
case "${1-}" in
    "") ;;
    --help) print_usage; exit 0 ;;
    --version) printf 'build.sh %s\n' "${BUILD_SCRIPT_VERSION}"; exit 0 ;;
    *) print_usage >&2; exit 2 ;;
esac

check_tools
work_folder="$(mktemp -d)"
trap 'rm -rf -- "${work_folder:?}" || true' EXIT

printf 'build.sh %s, .NET SDK %s\n' "${BUILD_SCRIPT_VERSION}" "$(dotnet --version)"
remove_earlier_build
build_plugin
run_self_test
write_out_folder
printf 'build.sh: built and checked, in %s:\n' "${OUT_FOLDER}"
cat -- "${OUT_FOLDER}/SHA256SUMS"
