#!/usr/bin/env bash
# Usage: ./build.sh core <name>   patch and build one core into out/jni
#        ./build.sh aar           package out/jni as an AAR, laid out as a Maven repo in out/m2
#        ./build.sh               all cores, the AAR, and install it into ~/.m2
# Needs ANDROID_NDK_HOME.
set -euo pipefail
cd "$(dirname "$0")"

VERSION=0.2.1
ABI=arm64-v8a
CORES=(sameboy fceumm bsnes)
core_dir() { case $1 in
  sameboy) echo "$PWD/cores/sameboy/libretro" ;;
  fceumm) echo "$PWD/cores/fceumm" ;;
  bsnes) echo "$PWD/cores/bsnes/bsnes/target-libretro" ;;
  *) echo "unknown core: $1" >&2; exit 1 ;;
esac; }

core() {
  local dir jobs so=out/jni/$ABI/lib$1_libretro_android.so
  dir=$(core_dir "$1")
  local patch=$PWD/patches/$1.patch
  if [ -f "$patch" ] && ! git -C "cores/$1" apply --reverse --check "$patch" 2>/dev/null; then
    git -C "cores/$1" apply "$patch"
  fi
  jobs=$(getconf _NPROCESSORS_ONLN)
  # HAVE_NO_LANGEXTRA leaves out the translations of the cores' settings menus, which MiniBrick doesn't show.
  # Reproducible across checkouts: no local paths, and no build ID (it hashes debug info that has paths).
  "$ANDROID_NDK_HOME/ndk-build" -C "$dir" -j"$jobs" \
    NDK_PROJECT_PATH="$dir" APP_BUILD_SCRIPT="$dir/jni/Android.mk" NDK_APPLICATION_MK="$dir/jni/Application.mk" \
    NDK_OUT="$PWD/out/obj/$1" NDK_LIBS_OUT="$PWD/out/libs/$1" \
    APP_ABI=$ABI APP_PLATFORM=android-29 \
    APP_CFLAGS="-ffile-prefix-map=$PWD=. -DHAVE_NO_LANGEXTRA" APP_LDFLAGS=-Wl,--build-id=none
  mkdir -p "$(dirname "$so")"
  cp "out/libs/$1/$ABI/libretro.so" "$so"

  local readelf=("$ANDROID_NDK_HOME"/toolchains/llvm/prebuilt/*/bin/llvm-readelf)
  "${readelf[0]}" -lW "$so" | awk '$1=="LOAD" && $NF!="0x4000" {bad=1} END {exit bad}' ||
    { echo "$so is not 16 KB aligned" >&2; exit 1; }
}

aar() {
  local stage=out/aar m2=out/m2/dev/abhinandv/minibrick-cores/$VERSION c
  rm -rf "$stage" "$m2"
  mkdir -p "$stage/assets/licenses" "$m2"
  for c in "${CORES[@]}"; do test -f "out/jni/$ABI/lib${c}_libretro_android.so"; done
  cp -R out/jni "$stage/jni"
  cp cores/sameboy/LICENSE "$stage/assets/licenses/sameboy.txt"
  cp cores/fceumm/Copying "$stage/assets/licenses/fceumm.txt"
  cat cores/bsnes/LICENSE.txt cores/bsnes/GPLv3.txt > "$stage/assets/licenses/bsnes.txt"
  echo '<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="dev.abhinandv.minibrick.cores"><uses-sdk android:minSdkVersion="29"/></manifest>' > "$stage/AndroidManifest.xml"
  : > "$stage/R.txt"
  # An empty zip is just its 22-byte end record; AGP expects classes.jar to exist.
  printf 'PK\005\006\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0\0' > "$stage/classes.jar"
  find "$stage" -exec env TZ=UTC touch -t 198001020000 {} +
  (cd "$stage" && find . -type f | LC_ALL=C sort | TZ=UTC zip -qX "$OLDPWD/$m2/minibrick-cores-$VERSION.aar" -@)
  cat > "$m2/minibrick-cores-$VERSION.pom" <<POM
<project xmlns="http://maven.apache.org/POM/4.0.0">
  <modelVersion>4.0.0</modelVersion>
  <groupId>dev.abhinandv</groupId>
  <artifactId>minibrick-cores</artifactId>
  <version>$VERSION</version>
  <packaging>aar</packaging>
</project>
POM
  ls -l "$m2"
}

case ${1:-all} in
  core) core "$2" ;;
  aar) aar ;;
  all)
    for c in "${CORES[@]}"; do core "$c"; done
    aar
    mkdir -p ~/.m2/repository
    cp -R out/m2/ ~/.m2/repository/
    ;;
  *) echo "unknown command: $1" >&2; exit 1 ;;
esac
