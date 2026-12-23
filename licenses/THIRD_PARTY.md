# Third-party content in this image

| Content | License | Source |
| --- | --- | --- |
| Zephyr (Silicon Labs fork), mbedTLS, MCUboot, CMSIS, zcbor | Apache-2.0 (mbedTLS: Apache-2.0 OR GPL-2.0-or-later); some files carry other terms | Unmodified Git checkouts under `/opt/zephyrproject`, with their license files |
| littlefs, FatFs, SEGGER RTT/SystemView, LVGL, picolibc | BSD-style / MIT; some picolibc test and script files are GPL | Same |
| Zephyr SDK 0.17.4 Arm toolchain (GCC, binutils, GDB, newlib, picolibc) | GPL-3.0 with GCC Runtime Library Exception, GPL, LGPL, BSD | License texts in `/opt/zephyr-sdk-0.17.4/arm-zephyr-eabi/share/licenses`; source at <https://github.com/zephyrproject-rtos/sdk-ng/tree/v0.17.4> |
| Silicon Labs radio blobs listed in `/opt/silabs-blobs/blobs.sha256` | Zlib, see `silabs-blobs-Zlib.txt` | Unmodified from `artifacts.silabs.net` |
| Debian and Python packages | Various | `/usr/share/doc/*/copyright`, package metadata; source at <https://sources.debian.org> and <https://pypi.org> |

Not included, because the Silicon Labs Master Software License Agreement or
Secure-IC terms cover some or all of it: the `hal_silabs` and
`zephyr-hal-silabs-extra` repositories and `libbgcommon.a`.
