# Phase 3: build LineageOS 14.1 from source, restyled (Route A)

**Result:** our own `lineage-14.1-<date>-UNOFFICIAL-v521.zip`, built here, with a look we choose
at build time instead of LineageOS's 2016 defaults, and the exact source state of everything in it.
**Needs:** the build distro from [Phase 0](build-host.md) (about 150 GB free for source, output
and ccache), and the tablet running LineageOS with USB debugging on (for the proprietary files).
**Status:** route chosen 2026-12-20; not built yet.

## Why this route

Four directions were compared on 2026-12-20 (mock-ups of each, not screenshots):

| Route | What it is | Verdict |
|---|---|---|
| A | LineageOS 14.1 built here, restyled at build time | **Chosen** |
| B | A Resurrection Remix-style 7.1 fork, many UI switches | Not now: an archived 2017-era tree for little gain over A |
| C | A port to Android 9 to 11 | Not now: no V521 build past 7.1 has ever existed (the [LineageOS wiki](https://wiki.lineageos.org/devices/v521/) lists 14.1 only); weeks of porting with camera, Wi-Fi or mobile data likely broken at first |
| 64-bit | A 64-bit kernel under the same 32-bit Android | **Chosen as a separate experiment**, for agent tooling: [64-bit kernel](64-bit-kernel.md) |

Route A keeps Android 7.1.2, so this project's TWRP, NetHunter kernel and installer keep working
unchanged. The agentic use of the tablet (an AI agent driving the Kali tools in the chroot or over
SSH) depends on the chroot and on 64-bit userspace, not on the Android version; that is the
64-bit track.

## What we change at build time

All of it lives in this repository as overlay files and a local manifest, not as edits to
LineageOS's own repositories, so a resync does not lose it:

- **Colours:** an accent colour of our choice, and darker system colours for quick settings,
  notifications and Settings (Android 7.1 has no system dark mode, so the framework's colour
  resources are overridden).
- **Home screen:** Trebuchet themed to match, or an open-source launcher shipped as the default;
  an icon style; a dark wallpaper.
- **Boot animation and fonts.**
- **The app set:** drop what the tablet does not need. NetHunter itself stays a Magisk module
  (Phase 2) and the kernel stays the Phase 5 installer, so they can be updated without a ROM build.

The exact choices are made and recorded here as they are built.

## Steps

Run everything inside the build distro, on its Linux filesystem (`wsl -d lineage-build`).

1. **Fetch the source** (about 40 GB with `--depth=1`):

   ```bash
   mkdir -p ~/android/lineage && cd ~/android/lineage
   repo init -u https://github.com/LineageOS/android.git -b cm-14.1 --depth=1 --no-clone-bundle
   repo sync -c -j8 --no-tags --optimized-fetch
   source build/envsetup.sh
   breakfast v521
   ```

2. **Extract the proprietary files** from the tablet while it runs LineageOS 14.1:

   ```bash
   cd device/lge/v521 && ./extract-files.sh && cd ../../..
   ```

   They land in `vendor/lge/`. They are LG's property, so this repository never includes them
   (`vendor/` is git-ignored).

3. **Build the unchanged ROM first**, so any later problem is ours, not the tree's:

   ```bash
   croot && brunch v521
   ```

   The output is `out/target/product/v521/lineage-14.1-<date>-UNOFFICIAL-v521.zip`.

4. **Add the restyle** (overlays and manifest from this repository), rebuild, flash with TWRP,
   then flash the Phase 5 installer and Magisk again.

## Expect build fixes

A 2018-era tree on a newer toolchain usually needs small fixes. Record each one in `patches/` (as
a `.patch` file with a short note on why) so other people can reuse it.

## Checkpoint

- [ ] Source synced, proprietary files extracted
- [ ] `brunch v521` finishes with the unchanged tree
- [ ] The unofficial zip installs and boots like the archived one
- [ ] Restyled build boots; colours, launcher, wallpaper and boot animation as chosen
- [ ] Phase 5 installer and Magisk on top: NetHunter works as before
