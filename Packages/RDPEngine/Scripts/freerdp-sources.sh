# The pinned sources that both scripts here build. Sourced, not run.

FREERDP_VERSION=3.35.1
FREERDP_SHA256=c9d237918f6ddb0823710ecb9e1e4ff3a4ccf6d0125a444dbf4dac7f0f20fbdb
OPENSSL_VERSION=3.5.10
OPENSSL_SHA256=809c73022dfbda5dc7c6c6908cb838d59cbbace61c02f4e6b5cbf0b3c456ca03
CMAKE_VERSION=4.3.7
CMAKE_SHA256=351682bb60ded768f8668d06d7c4c6fae4178c1d6ebf019a54f9739113c92aff

package=$(cd "$(dirname "$0")/.." && pwd)
work=${FREERDP_BUILD_DIR:-$package/.build/freerdp}
jobs=${JOBS:-$(($(sysctl -n hw.ncpu) / 2))}

# Keeps timestamps out of the result.
export ZERO_AR_DATE=1 SOURCE_DATE_EPOCH=0
mkdir -p "$work/downloads" "$work/sources"
work=$(cd "$work" && pwd -P)

fetch() {
    local url=$1 sha256=$2
    local file=$work/downloads/${url##*/}
    if [[ ! -f $file ]]; then
        curl --fail --silent --show-error --location --proto '=https' --output "$file.part" "$url"
        mv "$file.part" "$file"
    fi
    if ! echo "$sha256  $file" | shasum -a 256 --check --status; then
        echo "error: ${file##*/} doesn't match its pinned checksum" >&2
        exit 1
    fi
    # macOS doesn't allow replacing CMake.app once it has run, so a second build reuses what is there.
    if [[ ! -f $file.unpacked ]]; then
        echo "Unpacking ${file##*/}"
        tar -xzf "$file" -C "$work/sources"
        touch "$file.unpacked"
    fi
}

fetch "https://github.com/Kitware/CMake/releases/download/v$CMAKE_VERSION/cmake-$CMAKE_VERSION-macos-universal.tar.gz" \
    "$CMAKE_SHA256"
fetch "https://github.com/openssl/openssl/releases/download/openssl-$OPENSSL_VERSION/openssl-$OPENSSL_VERSION.tar.gz" \
    "$OPENSSL_SHA256"
fetch "https://github.com/FreeRDP/FreeRDP/releases/download/$FREERDP_VERSION/freerdp-$FREERDP_VERSION.tar.gz" \
    "$FREERDP_SHA256"
cmake=$work/sources/cmake-$CMAKE_VERSION-macos-universal/CMake.app/Contents/bin/cmake
