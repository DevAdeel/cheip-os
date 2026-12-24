# Samsung Galaxy XCover Pro (SM-G715FN, `samsung-xcoverpro`)

Bootloader bring-up. **This does not start Cheip OS yet, and nothing here has
been tried on a phone.**

lk2nd only supports Qualcomm chips. This phone has a Samsung Exynos 9611, so it
uses [uniLoader](https://github.com/ivoszbg/uniLoader) instead. Samsung's own
bootloader stays in place and starts uniLoader from an Android boot image.

The build contains uniLoader, a mainline 6.18 kernel and a small test system
that runs from RAM. It shows the kernel log on the screen, offers a serial
console over USB, and restarts into download mode after 10 minutes. It has no
storage drivers, so it cannot change anything on the phone.

| File | What it is |
|---|---|
| `board-xcoverpro.c`, `xcoverpro_defconfig` | uniLoader board support |
| `exynos9611-xcoverpro.dts` | Minimal device tree |
| `kernel.config` | Changes to the Galaxy A51 test config |
| `init` | The test system |
| `build.sh` | Builds everything; sources are pinned to commits |

`uniLoader-xcoverpro` cannot be flashed as it is. It replaces the kernel inside
a stock Samsung boot image, which is not in this repository because it contains
Samsung's files.

Based on [linux-a51](https://github.com/baoanh1123/linux-a51) and
[galaxy-a51-mainline](https://github.com/YvesKindelD3v/galaxy-a51-mainline).
