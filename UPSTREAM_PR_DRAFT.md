# Upstream PR / MR Draft (`filip-rs/libfprint` / MR `!654`)

**Title**: `elanpress: add 04f3:0c4d and cancel guard in capture_run_state`

**Hardware Tested**:
- Laptop: Lenovo IdeaPad 5 14ITL05
- Sensor: ELAN `04f3:0c4d` (USB endpoints `0x01` out, `0x83` cmd in, `0x82` img in)
- Reported raw dimensions quirk: `(51, 0, 149, 0)` -> `150x52` (column-major, rotated identically to `0c6e`/`0c4f`/`0c63`)
- Firmware version (`0x40, 0x19`): `0x0187`
- OS: Linux Mint Zena / Ubuntu 24.04 (`libfprint 1:1.94.7+tod1`)

**Changes in Patch (`patches/upstream-filip-rs/0001-elanpress-add-04f3-0c4d-and-cancel-guard.patch`)**:
1. Move `04f3:0c4d` from `elan_id_table` ([`elan.h`](libfprint/drivers/elan.h)) to `elanpress_id_table` ([`elanpress.h`](libfprint/drivers/elanpress.h)).
2. Add a `g_cancellable_is_cancelled (fpi_device_get_cancellable (dev))` check at the top of `capture_run_state ()` ([`elanpress.c`](libfprint/drivers/elanpress.c)) so actions cancelled during `fpi_ssm_jump_to_state_delayed ()` complete immediately with `G_IO_ERROR_CANCELLED` on timer wakeup without issuing an extra USB command.
3. (Note for `data/autosuspend.hwdb`): `ninja -C build sync-udev-hwdb` should also be run to move `usb:v04F3p0C4D*` under `elanpress`.

**Test Results**:
- `fprint-list-supported-devices`: `04f3:0c4d | ElanTech press-type fingerprint sensor`
- `fprintd-enroll`: 12 stages complete cleanly without `Calibration failed!` or lift-wait hangs.
- `fprintd-verify`: Matches genuine finger reliably in native `FP_SCAN_TYPE_PRESS` mode.
