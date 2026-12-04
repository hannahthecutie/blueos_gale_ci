# BlueOS 0.9.0 CI for Redmi 13C (`gale`)

GitHub Actions build setup for **BlueOS 0.9.0** (LineageOS 24.0 / Android 17) targeting **Redmi 13C / POCO C65 (`gale`)**, using:
- Device tree: `hannahthecutie/android_device_xiaomi_gale` (`lineage-24.0`)
- Prebuilt kernel/dtbo/modules: `hannahthecutie/android_device_xiaomi_gale-kernels` (`lineage-24.0`)
- Proprietary blobs: `hannahthecutie/proprietary_vendor_xiaomi_gale` (`lineage-24.0`)
- BlueOS source & patches: `m89wppy/BlueOS` (`0.9.0`)

## Usage
1. Go to **Actions → Build BlueOS 0.9.0 (gale) → Run workflow**.
2. Suggested `build_target` sequence:
   - `bootimage vendorbootimage dtboimage` — fast bring-up check (~25–40 min) and verifies source sync + BlueOS patches + disk margin.
   - `vendorimage vendordlkmimage odmdlkmimage` — builds MediaTek/Xiaomi vendor partitions.
   - `systemimage systemextimage productimage systemdlkmimage` — builds framework & BlueOS UI partitions (keep `with_dexpreopt: false` on GitHub-hosted runners).
   - `bacon` — full flashable OTA zip (recommended on a self-hosted / larger runner if free runner disk runs tight).

Outputs are published as prereleases under **Releases**, and `out/error.log` is uploaded as an artifact on failure.
