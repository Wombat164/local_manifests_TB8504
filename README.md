# Lenovo Tab 4 8 (TB-8504F): LineageOS 21 user build

A local manifest that builds LineageOS 21 (Android 14) for the Lenovo Tab 4 8 Wi-Fi (TB-8504F, MSM8917) as a
**user** build, on top of [LineageOS-UL](https://github.com/LineageOS-UL) lineage-21.0.

[![Check](https://github.com/Wombat164/local_manifests_TB8504/actions/workflows/check.yml/badge.svg)](https://github.com/Wombat164/local_manifests_TB8504/actions/workflows/check.yml)
[![OpenSSF Scorecard](https://api.scorecard.dev/projects/github.com/Wombat164/local_manifests_TB8504/badge)](https://scorecard.dev/viewer/?uri=github.com/Wombat164/local_manifests_TB8504)
[![Licence: Apache-2.0](https://img.shields.io/badge/licence-Apache--2.0-blue.svg)](LICENSE)

## What differs from LineageOS-UL
- **LineageOS lineage-21.0 merged in.** Fifteen LineageOS-UL projects were behind LineageOS lineage-21.0 (art,
  bionic, frameworks/av, base, native, opt/telephony, hardware/interfaces, Nfc, adb, Bluetooth, Connectivity,
  Telephony, wpa_supplicant_8, vendor/lineage, prebuilts/build-tools). Each merged without conflicts; the merges are on
  branch `lineage-21.0-merged` of the forks listed in [`tb8504.xml`](tb8504.xml). prebuilts/build-tools needs no fork:
  the merged tree equals LineageOS-UL's.
- **No su in user builds.** system/sepolicy reverts LineageOS-UL commit ae2585ef11, so a user build keeps su out and
  fails on permissive domains, as in AOSP and LineageOS.
- **Device tree passes the platform neverallow rules in user builds** (branch `fixes/2026-12-pre-build`): debug-only
  rules stay on userdebug and eng, vendor_init no longer writes core /data directories, vendor daemons use vendor
  properties, and the legacy camera stack is marked as sharing data across the core/vendor line.

## Build
```
repo init -u https://github.com/LineageOS-UL/android.git -b lineage-21.0 --git-lfs
mkdir -p .repo/local_manifests
curl -fsSL -o .repo/local_manifests/tb8504.xml \
  https://raw.githubusercontent.com/Wombat164/local_manifests_TB8504/main/tb8504.xml
repo sync -c -j8
export ALLOW_MISSING_DEPENDENCIES=true
source build/envsetup.sh
lunch lineage_TB8504-ap2a-user
m target-files-package otatools-package
```
`ALLOW_MISSING_DEPENDENCIES` is needed because the device's product packages name a few modules this tree no longer
has. Sign the target files with your own release keys before flashing (`sign_target_files_apks`, then
`ota_from_target_files`).

## Status
- 2026-12-19: the user build completes (target files and otatools).
- Not yet tested on a device. To check after flashing: Wi-Fi on and scan, camera preview and photo, Bluetooth, and
  `dmesg | grep avc` for new SELinux denials.

## Credits and AI use
Built on the work of LineageOS, LineageOS-UL and the TB8504 device, kernel and vendor maintainers. The changes here are
human-designed and AI-coded: commits carry an `Assisted-by:` trailer.

## Licence
Apache-2.0, see [LICENSE](LICENSE). The projects the manifest points to keep their own licences.
