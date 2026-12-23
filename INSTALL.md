# INSTALL: Building Plugins generic README

Install build dependencies as described in the
[manual](https://opencpn-manuals.github.io/main/AlternativeWorkflow/Local-Build.html)

After cloning, enter this directory, setup the library submodule and
enter a fresh working directory:

    $ git submodule update --init opencpn-libs
    $ rm -rf build; mkdir build; cd build

A "normal" (not flatpak) tar.gz tarball which can be used by the new plugin
installer available from OpenCPN 5.2.0 is built using:

    $ cmake ..
    $ make tarball

To build the flatpak tarball:

    $ cmake ..
    $ make flatpak

Historically, it has been possible to build legacy packages like
an NSIS installer on Windows and .deb packages on Linux. This ability
has been removed in the 5.6.0 cycle.

## Building for Android

Builds for android requires an ndk installation and an updated cmake,
see manual (above).

To build an android aarch64 tarball:

    $ cmake -DCMAKE_TOOLCHAIN_FILE=cmake/android-aarch64-toolchain.cmake ..
    $ make

To build an android armhf tarball

    $ cmake -DCMAKE_TOOLCHAIN_FILE=cmake/android-armhf-toolchain.cmake ..
    $ make

The NDK is searched for in `/opt/android/ndk`, set `NDK_HOME` to use another
one, for example one installed by Android Studio:

    $ export NDK_HOME=~/Android/Sdk/ndk/<version>

### Testing in an emulator

No Android device is needed to check that OpenCPN is able to load the plugin.
With the emulator and command line tools installed in Android Studio, and
`NDK_HOME` set as for the build:

    $ ci/android-emulator-test.sh <build directory>

The script creates and starts a virtual device able to run ARM code (_nsk_arm64_
or _nsk_armhf_, both visible in the Android Studio Device Manager), loads the
plugin on top of the OpenCPN core library and prints the linker error if it
fails.

To run the plugin in OpenCPN, add the application package as the second
argument. It can be copied from any device or emulator with the application
installed from Google Play, which delivers a package for the architecture of that
device only:

    $ adb pull $(adb shell pm path org.opencpn.opencpn | cut -d: -f2) opencpn.apk
    $ ci/android-emulator-test.sh <build directory> opencpn.apk

Servers running on the host, for example a source of NMEA data, are reachable at
the address 10.0.2.2 from the emulator.

## Building on windows (MSVC)

On Windows, build is performed in the _build_ directory using a CMD shell:

    > set PATH=C:\ProgramData\chocolatey\bin;C:\Windows\system32;C:\Windows
    > set PLATFORM=x64
    > ..\buildwin\win_deps.bat
    > cmake -T v143 -G "Visual Studio 17 2022" ^
            -DCMAKE_GENERATOR_PLATFORM=x64 ^
            -DOCPN_TARGET_TUPLE=msvc-64;10;x86_64 ^
            -DCMAKE_BUILD_TYPE=RelWithDebInfo  ..
    > cmake --build . --target tarball --config RelWithDebInfo

Leave `PLATFORM` unset and use `-DCMAKE_GENERATOR_PLATFORM=Win32` with
`-DOCPN_TARGET_TUPLE=msvc-wx32;10;x86` for a 32-bit build.

_win\_deps.bat_ needs administrative privileges on the first run when it
installs some build dependencies. Subsequent runs can (should) be
done without such privileges.

The initial `set PATH=...` file strips down %PATH% to a very small path,
excluding most if not all otherwise available tools. In many cases this is
neither required nor convenient and can be excluded. However, doing it
represents a tested baseline.
