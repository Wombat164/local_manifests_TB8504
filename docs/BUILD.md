# Building and signing, step by step

Everything here was done for the 2026-12-19 build; each workaround says why it is needed.

## 1. Host
- Linux x86-64; AOSP's usual choice is Ubuntu. This build used 16 cores, 64 GB RAM and about 300 GB of disk; less
  RAM makes the Java steps swap.
- `repo`, `git`, `git-lfs` and the usual AOSP build packages.
- Time: the first full build takes several hours on 16 cores.

## 2. Sources
```
mkdir los && cd los
repo init -u https://github.com/LineageOS-UL/android.git -b lineage-21.0 --git-lfs
mkdir -p .repo/local_manifests
curl -fsSL -o .repo/local_manifests/tb8504.xml \
  https://raw.githubusercontent.com/Wombat164/local_manifests_TB8504/main/tb8504.xml
repo sync -c -j8
```

## 3. Build (user variant)
```
export ALLOW_MISSING_DEPENDENCIES=true
source build/envsetup.sh
lunch lineage_TB8504-ap2a-user
m target-files-package
m otatools-package
```
- `ALLOW_MISSING_DEPENDENCIES`: the device's product package list names a few modules this tree no longer has.
- `otatools-package` is a separate target: the full build does not produce `otatools.zip` by itself.
- Results: `out/target/product/TB8504/obj/PACKAGING/target_files_intermediates/lineage_TB8504-target_files.zip`
  and `out/target/product/TB8504/otatools.zip`.
- Why the forks: a plain LineageOS-UL tree fails as a user build. It lags LineageOS lineage-21.0 (IntentResolver,
  Skia and others no longer compile against each other), it lets su into user builds (system/sepolicy), and the
  device tree only passed the platform's SELinux neverallow checks because it switched them off. The manifest points
  at forks that fix all three; see the README.

## 4. Keys (once per device)
```
tools/make-keys.sh lineage_TB8504-target_files.zip ~/tb8504-keys
```
Twelve APK keys plus one key per APEX (31 in this build). Keep the folder safe and backed up: every later update
must be signed with the same keys, or the tablet needs a data wipe. The certificate subject ends up in every signed
APK and in the ROM: the default is neutral; if you set `SUBJECT`, leave out names, places and projects.

## 5. Sign and package
`tools/sign.sh` needs Java 17 and Python 3.11 (the otatools tools are Python 3.11 bytecode). On another host, use a
throwaway Debian 12 container:
```
podman run --rm -it -v "$PWD:/w" docker.io/library/debian:bookworm-slim sh -c '
  apt-get update && apt-get install -y --no-install-recommends openjdk-17-jre-headless python3 zip unzip openssl &&
  sh /w/tools/sign.sh /w/lineage_TB8504-target_files.zip /w/otatools.zip /w/tb8504-keys /w/signed'
```
What `sign.sh` does beyond the stock `sign_target_files_apks` call, and why:
- adds `avb_avbtool=avbtool` to a copy's `META/misc_info.txt`: the device predates Android Verified Boot, so the build
  records no avbtool, but re-signing APEXes needs it;
- removes `extra_recovery_keys`: it names a LineageOS key by source path only; your recovery should accept only your
  release key;
- maps every APEX to its own key, and the APKs certified with source-tree keys (most live inside APEXes) to the
  release key, as LineageOS's signing guide does;
- treats an APK that declares no minSdkVersion as minSdkVersion 1 (what Android assumes); the stock tool stops on
  them (seven Qualcomm prebuilts, PrintSpooler and BluetoothMidiService);
- works on copies of the keys, because the tools change file modes while zipping them.

Output: `signed/lineage-21.0-TB8504-signed.zip` (about 950 MB) and `signed/signed-target_files.zip`.

## 6. Flash
This erases the tablet. Charge it above 50 %.

Before writing anything, from TWRP (`fastboot boot` a TWRP image for this device; the bootloader must be unlocked):
- Back up: a TWRP backup of system, boot and data, copied to the PC, plus raw copies of the small partitions that
  hold calibration and modem state: `persist`, `modemst1`, `modemst2`, `fsg`, `fsc`, `devinfo`
  (`adb exec-out "dd if=/dev/block/bootdevice/by-name/persist" > persist.img`, and so on). Compare hashes.
- Check the firmware: `adb shell "grep -a -o -m1 'TZ\.BF\.[0-9.]*-[0-9]*' /dev/block/bootdevice/by-name/tz"`.
  This build expects `TZ.BF.4.0.5-00086` (latest Lenovo 8.1 stock). On older firmware, flash the latest stock
  first: the package's own check only warns, after it has written system and boot.

Then, in TWRP:
```
adb shell twrp wipe cache
adb shell twrp wipe dalvik
adb shell twrp format data
adb shell twrp sideload
adb wait-for-sideload
adb sideload lineage-21.0-TB8504-signed.zip
adb reboot
```
- Format data is required: stock and older LineageOS use full-disk encryption, this build uses file-based
  encryption.
- `twrp sideload` restarts the USB connection: without `wait-for-sideload` the next command finds no device.
- `adb sideload` can stop at about 47 % with "Total xfer"; that is normal.
- The package does not write recovery. To let a recovery verify your later updates, write `IMAGES/recovery.img`
  from `signed-target_files.zip` to the recovery partition after a good first boot.
- Undo: fastboot, `fastboot boot` TWRP, restore the backup.

## 7. After the first boot
Check Wi-Fi (on and scan), camera (preview and photo), Bluetooth, and `adb shell dmesg | grep avc` for SELinux
denials; please report what you find in an issue.
