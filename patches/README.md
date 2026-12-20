# Patches

Fixes needed to build LineageOS 14.1 or the NetHunter kernel for the V521 on current toolchains,
and to third-party tools this project uses.

One change per `.patch` file, named after the target tree and what it fixes, for example
`kernel-msm8952-0001-fix-gcc-warning-as-error.patch`. Explain in the patch header (or commit
message) why the patch is needed and which phase uses it.

| Patch | Applies to | Why |
|---|---|---|
| [`kdztools-undz-pad-warning.patch`](kdztools-undz-pad-warning.patch) | [kdztools](https://github.com/ehem/kdztools) `4eaa7f7` | `undz.py` refuses the V52120f KDZ because its DZ file header has 2 non-zero bytes in a reserved field. The patch turns that into a warning; chunk MD5/CRC32 checks are unchanged. `twrp/build-twrp.sh` applies it to unpack the stock recovery image (Phase 1). |
