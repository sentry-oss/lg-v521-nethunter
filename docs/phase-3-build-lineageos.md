# Phase 3: build LineageOS 14.1 from source (optional)

**Result:** your own `lineage-14.1-<date>-UNOFFICIAL-v521.zip`, with no dependence on the
archived build, plus the exact kernel tree that matches the ROM.
**Needs:** the x86-64 build host from [Phase 0](build-host.md) (250 GB+ free), and the tablet
running LineageOS with USB debugging on (for proprietary blobs).
**Status:** draft, not yet tested.

Skip this phase if the archived zip works. Phase 4 can use the kernel repository directly.

## Steps

Run everything inside the build distro or container, in a directory on its Linux filesystem.

1. **Fetch the source:**

   ```bash
   mkdir -p ~/android/lineage && cd ~/android/lineage
   repo init -u https://github.com/LineageOS/android.git -b cm-14.1 --git-lfs --no-clone-bundle
   repo sync -c -j8
   source build/envsetup.sh
   breakfast v521
   ```

2. **Extract proprietary blobs** from the tablet while it runs LineageOS:

   ```bash
   cd device/lge/v521 && ./extract-files.sh && cd ../../..
   ```

   The blobs land in `vendor/lge/`. They are LG's property, so this repository never includes
   them (`vendor/` is git-ignored).

3. **Build:**

   ```bash
   croot
   brunch v521
   ```

   The output is `out/target/product/v521/lineage-14.1-<date>-UNOFFICIAL-v521.zip`.

## Expect build fixes

A 2018-era tree on a newer toolchain usually needs small fixes. Record each one in
`patches/` (as a `.patch` file with a short note on why) so Phase 4 and other people can reuse it.

## Checkpoint

- [ ] `brunch v521` finishes
- [ ] The unofficial zip installs and boots like the archived one
