#!/bin/bash
#
# Check in an Android Studio emulator that OpenCPN's core can load the plugin.
#
# Usage: ci/android-emulator-test.sh <android build directory> [opencpn.apk]
#
# Loads the plugin library on top of the same Qt and OpenCPN core libraries the
# plugin was linked to, exactly as OpenCPN does, and prints the linker error if
# that fails. The emulator is left running for further use.
#
# With an OpenCPN apk also installs it together with the plugin, starts it and
# prints what it logs about the plugin.
#
# Environment:
#   ANDROID_HOME    Android SDK, default ~/Android/Sdk
#   EMULATOR_FLAGS  Extra emulator flags, for example -no-window

set -euo pipefail

builddir=$(cd "${1:?Usage: $0 <android build directory> [opencpn.apk]}" && pwd)
sdk=${ANDROID_HOME:-$HOME/Android/Sdk}

cached() { sed -n "s/^$1:[A-Z]*=//p" "$builddir/CMakeCache.txt"; }

plugin=$(find "$builddir/app" -path '*/lib/opencpn/*_pi.so')
common=$(cached OCPN_ANDROID_CACHEDIR)/OCPNAndroidCommon-master
# Same lookup as in cmake/android-*-toolchain.cmake
ndk=${NDK_HOME:-/opt/android/ndk}/toolchains/llvm/prebuilt/linux-x86_64

# These x86 images are the ones which also run ARM code: newer ones have no
# 32-bit support, the "default" and "atd" ones have no ARM translation.
case $(cached ARM_ARCH) in
  aarch64)
    avd=nsk_arm64 port=5580 image='system-images;android-31;google_apis;x86_64'
    triple=aarch64-linux-android cc=aarch64-linux-android21-clang
    core=libarm64 qt=build_arm64_O3
    ;;
  armhf)
    avd=nsk_armhf port=5582 image='system-images;android-30;google_apis;x86'
    triple=arm-linux-androideabi cc=armv7a-linux-androideabi21-clang
    core=libarmhf qt=build_arm32_19_O3
    ;;
  *)
    echo "$builddir is not an android build directory" >&2
    exit 1
    ;;
esac

adb() { "$sdk/platform-tools/adb" -s "emulator-$port" "$@"; }

if ! adb get-state >/dev/null 2>&1; then
  tools=$sdk/cmdline-tools/latest/bin
  test -d "$sdk/${image//;//}" || "$tools/sdkmanager" "$image"
  "$sdk/emulator/emulator" -list-avds | grep -qx "$avd" \
    || echo no | "$tools/avdmanager" create avd -n "$avd" -k "$image" -d pixel_tablet
  # Software rendering crashes the emulator where SELinux denies execheap,
  # which is the default on Fedora.
  # shellcheck disable=SC2086
  nohup "$sdk/emulator/emulator" -avd "$avd" -port "$port" -gpu host \
    ${EMULATOR_FLAGS:-} >"$builddir/emulator.log" 2>&1 &
fi
echo "Waiting for emulator $avd, see $builddir/emulator.log on problems"
timeout 300 "$sdk/platform-tools/adb" -s "emulator-$port" wait-for-device shell \
  'until [ "$(getprop sys.boot_completed)" = 1 ]; do sleep 1; done'

"$ndk/bin/$cc" -x c - -o "$builddir/load_plugin" <<'EOF'
#include <dlfcn.h>
#include <stdio.h>
/* Load all arguments in order, the last one is the plugin. */
int main(int argc, char** argv) {
  void* lib = NULL;
  for (int i = 1; i < argc; i++) {
    lib = dlopen(argv[i], RTLD_NOW | RTLD_GLOBAL);
    if (!lib) break;
  }
  if (!lib || !dlsym(lib, "create_pi") || !dlsym(lib, "destroy_pi")) {
    printf("FAILED: %s\n", dlerror());
    return 1;
  }
  puts("OK: plugin loaded");
  return 0;
}
EOF

libs=("$ndk/sysroot/usr/lib/$triple/libc++_shared.so")
for lib in Core Gui Widgets OpenGL AndroidExtras; do
  libs+=("$common/qt5/$qt/qtbase/lib/libQt5$lib.so")
done
libs+=("$common/opencpn/API-118/$core/libgorp.so" "$plugin")

dir=/data/local/tmp/nsk
adb shell "rm -rf $dir && mkdir $dir"
adb push "$builddir/load_plugin" "${libs[@]}" $dir/ >/dev/null
adb shell "cd $dir && ./load_plugin $(printf './%s ' "${libs[@]##*/}")"

test $# -gt 1 || exit 0

app=org.opencpn.opencpn
home=/data/data/$app
files=/sdcard/Android/data/$app/files
start() { adb shell am start -W -n $app/org.opencpn.MyQtActivity >/dev/null; }
wait_log() {
  timeout 60 "$sdk/platform-tools/adb" -s "emulator-$port" shell \
    "until grep -qs 'Finalize Canvases' $files/opencpn.log; do sleep 1; done"
}

adb root >/dev/null
adb wait-for-device
if ! adb shell pm path $app >/dev/null; then
  adb install -g "$2"
  start # The first start creates the configuration
  wait_log
fi
adb shell am force-stop $app

# Same layout as created by the OpenCPN plugin installer. Files need the owner
# and SELinux label of the application, load stamps blacklist plugins which failed to load before.
data=$files/plugins/$(basename "$plugin" .so | sed 's/^lib//')
adb shell "mkdir -p $home/manPlug && rm -rf $files/load_stamps/* $data/data \
  && mkdir -p $data"
adb push "$plugin" $home/manPlug/ >/dev/null
adb push "$(find "$builddir/app" -path '*/share/opencpn/plugins/*/data')" \
  "$data/" >/dev/null
section="[PlugIns/${plugin##*/}]"
adb shell "uid=\$(stat -c %u $home)
  chown -R \$uid:\$uid $home/manPlug && restorecon -R $home/manPlug
  chown -R \$uid:ext_data_rw $data && chcon -R \$(stat -c %C $files) $data
  grep -qF '$section' $files/opencpn.conf \
    || printf '\n$section\nbEnabled=1\n' >>$files/opencpn.conf
  rm -f $files/opencpn.log"
start
wait_log
adb shell "grep -F ${plugin##*/} $files/opencpn.log; grep ERROR $files/opencpn.log" || :
adb shell pidof $app >/dev/null || { echo "FAILED: OpenCPN crashed"; exit 1; }
if adb shell grep -q "'Cannot load library: .*${plugin##*/}'" $files/opencpn.log; then
  echo "FAILED: OpenCPN refused the plugin"
  exit 1
fi
echo "OK: OpenCPN runs with the plugin"
