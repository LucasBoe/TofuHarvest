#!/usr/bin/env bash
# Builds Godot's macOS, Windows and Linux release templates with debug symbols on a Mac, linked against the libraries
# the official 4.5 builds use, into ~/.godot-kit/engine_templates/<version>/ (or $KIT_ENGINE_TEMPLATES/<version>/), then
# raise the checksums in addons/kit/core/engine_templates.gd and publish them (tools/release.sh).
#   addons/kit/pipeline/engine_templates/build.sh <work-dir> [macos|windows|linux]
# Needs Xcode, python3, for Linux a running Docker (with 6 GB of memory free, and about 10 GB of disk), and about 12 GB free in <work-dir>, which can be deleted afterwards.
# Upload the symbols afterwards, or Sentry can't name the engine's functions (see the kit's README).
set -euo pipefail

VERSION="4.5.stable"
TAG="4.5-stable"
REVISION="876b290332ec6f2e6d173d08162a02aa7e6ca46d"  # `Godot --version` of the editor must name it
LINUX_SDK="x86_64-godot-linux-gnu_sdk-buildroot"
LINUX_SDK_SHA256="b89f173b1f2f2f35f3090bc4efad732f1c0c1c1206e5480cfcb141977010bc94"
LLVM_MINGW="llvm-mingw-20250709-ucrt-macos-universal"
LLVM_MINGW_SHA256="e0707a0a91a363e9adc896475b4915cd68fe70bb4391eec1860343b2b58846f0"
GH="https://github.com/godotengine"
ANGLE="$GH/godot-angle-static/releases/download/chromium%2F7219/godot-angle-static"

out="${KIT_ENGINE_TEMPLATES:-$HOME/.godot-kit/engine_templates}/$VERSION"
work="${1:?Usage: build.sh <work-dir> [macos|windows|linux]}"
only="${2:-all}"
mkdir -p "$work/dl" "$work/deps" "$out"
work="$(cd "$work" && pwd)"
export BUILD_NAME=symbols

fetch() { [ -f "$work/dl/$1" ] || { curl -sSfL -o "$work/dl/$1.part" "$2" && mv "$work/dl/$1.part" "$work/dl/$1"; }; }
unpack() { [ -d "$work/deps/$2" ] || { mkdir -p "$work/deps/$2" && tar -xf "$work/dl/$1" -C "$work/deps/$2"; }; }

[ -d "$work/venv" ] || python3 -m venv "$work/venv"
"$work/venv/bin/pip" install -q scons
scons() { nice -n 10 "$work/venv/bin/scons" -j"${JOBS:-8}" target=template_release production=yes debug_symbols=yes debug_paths_relative=yes accesskit_sdk_path="$work/deps/accesskit/accesskit-c-0.17.0" progress=no "$@"; }
[ -d "$work/godot" ] || git clone --depth 1 -b "$TAG" "$GH/godot.git" "$work/godot"
[ "$(git -C "$work/godot" rev-parse HEAD)" = "$REVISION" ] || { echo "Godot source is not $REVISION." >&2; exit 1; }
fetch accesskit.zip "$GH/godot-accesskit-c-static/releases/download/0.17.0/accesskit-c-0.17.0.zip"
unpack accesskit.zip accesskit
cd "$work/godot"

if [ "$only" = all ] || [ "$only" = macos ]; then
    fetch angle_arm64.zip "$ANGLE-arm64-macos-release.zip"
    fetch angle_x86_64.zip "$ANGLE-x86_64-macos-release.zip"
    fetch moltenvk.tar "$GH/moltenvk-osxcross/releases/download/vulkan-sdk-1.3.283.0-2/MoltenVK-all.tar"
    unpack angle_arm64.zip angle_arm64
    unpack angle_x86_64.zip angle_x86_64
    unpack moltenvk.tar moltenvk
    for arch in arm64 x86_64; do
        bundle=no; [ "$arch" = x86_64 ] && bundle=yes
        scons platform=macos arch="$arch" separate_debug_symbols=yes use_volk=no generate_bundle="$bundle" \
            vulkan_sdk_path="$work/deps/moltenvk/MoltenVK/MoltenVK/static/MoltenVK.xcframework" angle_libs="$work/deps/angle_$arch"
        rm -rf bin/obj
        rm -rf "$out/godot.macos.template_release.$arch.dSYM"
        cp -R "bin/godot.macos.template_release.$arch.dSYM" "$out/"
    done
    cp bin/godot_macos.zip "$out/macos.zip"
fi

if [ "$only" = all ] || [ "$only" = windows ]; then
    fetch llvm-mingw.tar.xz "https://github.com/mstorsjo/llvm-mingw/releases/download/20250709/$LLVM_MINGW.tar.xz"
    echo "$LLVM_MINGW_SHA256  $work/dl/llvm-mingw.tar.xz" | shasum -a 256 -c -
    fetch angle_windows.zip "$ANGLE-x86_64-llvm-release.zip"
    fetch nir_windows.zip "$GH/godot-nir-static/releases/download/23.1.9-2/godot-nir-static-x86_64-llvm-release.zip"
    unpack llvm-mingw.tar.xz llvm-mingw
    unpack angle_windows.zip angle_windows
    unpack nir_windows.zip nir_windows
    mingw="$work/deps/llvm-mingw/$LLVM_MINGW"
    # CodeView instead of DWARF makes the linker write a PDB, which Sentry, WinDbg and the crash dumps match by ID.
    sed -i '' 's/CCFLAGS=\["-gdwarf-4"\])  # clang dwarf-5 symbols are broken on Windows\./CCFLAGS=["-gcodeview"])/' SConstruct
    grep -q -- '-gcodeview' SConstruct || { echo "Could not switch the Windows build to CodeView." >&2; exit 1; }
    PATH="$mingw/bin:$PATH" scons platform=windows arch=x86_64 use_mingw=yes use_llvm=yes mingw_prefix="$mingw" \
        separate_debug_symbols=no d3d12=yes mesa_libs="$work/deps/nir_windows" angle_libs="$work/deps/angle_windows" linkflags=-Wl,--pdb=
    git checkout -q SConstruct
    rm -rf bin/obj
    "$mingw/bin/x86_64-w64-mingw32-strip" bin/godot.windows.template_release.x86_64.llvm.exe -o "$out/windows_release_x86_64.exe"
    cp bin/godot.windows.template_release.x86_64.llvm.pdb "$out/"
fi
if [ "$only" = all ] || [ "$only" = linux ]; then
    # The official builds' own GCC, which runs on x86_64 Linux only; its old glibc keeps the game running on older systems.
    fetch linux-sdk.tar.bz2 "$GH/buildroot/releases/download/godot-2023.08.x-4/$LINUX_SDK.tar.bz2"
    echo "$LINUX_SDK_SHA256  $work/dl/linux-sdk.tar.bz2" | shasum -a 256 -c -
    # The official template has no build ID, by which Sentry matches the symbols.
    docker run --rm -i --platform linux/amd64 -e BUILD_NAME -e JOBS="${JOBS:-8}" -e SDK="$LINUX_SDK" \
        -v "$work":/in:ro -v "$out":/out debian:12-slim bash -s <<'LINUX'
set -euo pipefail
apt-get update -qq
# Without make GCC links on a single core.
apt-get install -y -qq --no-install-recommends python3-venv bzip2 libwayland-bin make pkg-config gettext </dev/null >/dev/null
mkdir /build && cd /build
tar xf /in/dl/linux-sdk.tar.bz2
"$SDK/relocate-sdk.sh"
python3 -m venv venv && venv/bin/pip install -q scons
cp -r /in/godot godot && cd godot && rm -rf bin
# Each link job takes several hundred MB on top of the linker's own; one per core runs out of memory.
sed -i 's/str(env.GetOption("num_jobs"))/"3"/' platform/linuxbsd/detect.py
grep -q -- '"-flto=" + "3"' platform/linuxbsd/detect.py
export PATH="/build/$SDK/bin:$PATH"
nice -n 10 /build/venv/bin/scons -j"$JOBS" platform=linuxbsd arch=x86_64 target=template_release production=yes \
    debug_symbols=yes separate_debug_symbols=yes debug_paths_relative=yes linkflags=-Wl,--build-id \
    accesskit_sdk_path=/in/deps/accesskit/accesskit-c-0.17.0 progress=no redirect_build_objects=no
cp bin/godot.linuxbsd.template_release.x86_64 /out/linux_release.x86_64
cp bin/godot.linuxbsd.template_release.x86_64.debugsymbols /out/
LINUX
fi
echo "Templates and symbols are in $out"
