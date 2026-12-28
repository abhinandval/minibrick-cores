# minibrick-cores

Builds the libretro cores used by MiniBrick into one Android AAR (`dev.abhinandv:minibrick-cores`, arm64-v8a only).

| Core | System | Licence |
|---|---|---|
| [SameBoy](https://github.com/libretro/SameBoy) | GB / GBC | MIT |
| [FCEUmm](https://github.com/libretro/libretro-fceumm) | NES | GPL-2.0 |
| [bsnes](https://github.com/libretro/bsnes-libretro) | SNES | GPL-3.0-or-later |

```sh
git submodule update --init --depth 1
ANDROID_NDK_HOME=~/Library/Android/sdk/ndk/29.0.14206865 ./build.sh   # builds and installs into ~/.m2
```

The build files in this repo are [MIT](LICENSE). Each core, including our changes to it in `patches/`, keeps its own licence; the texts ship inside the AAR under `assets/licenses/`.
