# libfprint `elanpress` Backport for ELAN `04f3:0c4d` (Ubuntu 24.04 / Linux Mint 22)

Native **`FP_SCAN_TYPE_PRESS`** support for the **Elan Microelectronics `04f3:0c4d`** (`150x52` capacitive press sensor, firmware `0x0187`, found on Lenovo IdeaPad 5 14ITL05 and similar laptops) on **Ubuntu 24.04 (Noble)** / **Linux Mint 22 (Wilma/Zena)** (`libfprint 1:1.94.7+tod1`).

> **Credits & License**
> The `elanpress` driver (`elanpress.[ch]`, `elanpress-match.[ch]`, `elanpress-sift.[ch]`) was authored by **Filip Spanne** in [`filip-rs/libfprint`](https://github.com/filip-rs/libfprint/tree/elanpress) (upstream libfprint MR `!654`; `04f3:0c4d` PR: [#16](https://github.com/filip-rs/libfprint/pull/16)), licensed under **LGPL-2.1+** (see [`COPYING`](./COPYING)).
> This repository provides:
> 1. Support for USB ID **`04f3:0c4d`** (moved from `elan` to `elanpress`).
> 2. An early `g_cancellable_is_cancelled()` guard in `capture_run_state()` so delayed SSM poll timers abort cleanly on cancellation.
> 3. A clean quilt patch & reproducible `.deb` packaging overlay for Ubuntu 24.04 / Linux Mint 22 (`libfprint 1:1.94.7+tod1-0ubuntu5~24.04.9`).

---

## Why Stock `libfprint` Fails on `04f3:0c4d`

1. **Wrong scan model (`SWIPE` vs `PRESS`) & calibration wedge**: Stock `elan` treats `04f3:0c4d` as a swipe sensor and uses `cmd_pre_scan (0x40, 0x3f)` + hardware calibration (`0x40, 0x23`), causing `Calibration failed!` or waiting-for-lift hangs when a finger rests on the sensor.
2. **NBIS (`mindtct` + `bozorth3`) cannot match `150x52` (~2.6 mm)**: A `150x52` px capture only yields ~3–4 minutiae, where `bozorth3` drops to score `0` on `>1 px` translation or `>8 deg` rotation.
3. **Why `elanpress` works**: It runs in native `FP_SCAN_TYPE_PRESS`, tracks finger touch/lift by comparing frames against a tracked background frame (no `cmd_pre_scan` wedge), enrolls 12 stages in `FPI_PRINT_RAW`, and matches using **SIFT local ridge keypoints + rigid 2D placement fitting**.

---

## Quick Start (Ubuntu 24.04 / Linux Mint 22)

### Option A: Install Prebuilt `.deb` Packages (from GitHub Releases)
Download `libfprint-2-2_*_amd64.deb` and `libfprint-2-tod1_*_amd64.deb` from [Releases](https://github.com/joel374/libfprint-elanpress-04f3-0c4d/releases/latest) into `dist/`, then run:

```bash
./scripts/install_hold.sh
```

Then delete any old NBIS prints and re-enroll:

```bash
fprintd-delete "$USER"
fprintd-enroll
```

### Option B: Build `.deb` Packages from Source & Install

```bash
./scripts/build_deb.sh --install
fprintd-delete "$USER" && fprintd-enroll
```

Verify genuine & impostor fingers:

```bash
fprintd-verify   # test enrolled finger, then test a different finger (must say verify-no-match)
```

---

## Reverting to Stock Ubuntu Packages

```bash
sudo apt-mark unhold libfprint-2-2 libfprint-2-tod1
sudo apt-get update
sudo apt-get install --reinstall libfprint-2-2 libfprint-2-tod1
sudo systemctl restart fprintd
```

---

## Repository Contents

- `patches/ubuntu-24.04-1.94.7+tod1/elanpress-04f3-0c4d.patch` — DEP-3 quilt patch for Ubuntu 24.04 `1:1.94.7+tod1-0ubuntu5~24.04.9`.
- `patches/upstream-filip-rs/0001-elanpress-add-04f3-0c4d-and-cancel-guard.patch` — Minimal patch against `filip-rs/libfprint` (`elanpress` branch).
- `scripts/build_deb.sh` — Reproducible `.deb` package builder.
- `scripts/install_hold.sh` — Package installer + `apt-mark hold` + udev/hwdb reload.
- `UPSTREAM_PR_DRAFT.md` — Draft PR / MR report for upstream `filip-rs/libfprint` / MR `!654`.
