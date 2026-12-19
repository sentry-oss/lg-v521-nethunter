# Phase 0: build host and flashing tools

Phases 1 and 2 need only `adb` and `fastboot`. Phases 3 to 5 compile Android and a kernel, so
they need an **x86-64 Linux** environment.

## Which machine does what

| Host | Flash (Phases 1, 2, 5) | Build LineageOS (Phase 3) | Build kernel (Phase 4) |
|---|---|---|---|
| Windows + platform-tools | Yes | No | No |
| WSL2 on Windows (x86-64) | Possible, but USB needs `usbipd-win`; flash from Windows instead | Yes | Yes |
| Linux PC (x86-64) | Yes | Yes | Yes |
| Raspberry Pi running Kali (arm64) | Yes | No: Android's prebuilt toolchains are x86-64 only | Not recommended: the 3.10 kernel wants the old x86-64 GCC 4.9 cross-compiler |

A sensible split for a Windows PC: **flash from Windows** with platform-tools, and **build in
WSL2** with the distro stored on a large drive. A Raspberry Pi with Kali works as a second
flashing station (`sudo apt install adb fastboot`).

### Resources for Phases 3 and 4

| Resource | Minimum | Comfortable |
|---|---|---|
| CPU | 4 cores | 8+ cores |
| RAM | 16 GB | 32 GB |
| Free disk (SSD) | 250 GB | 400 GB with ccache |

## Flashing tools

**Windows:** no installer, nothing on C:.

```powershell
Set-ExecutionPolicy -Scope Process Bypass                # allow the unsigned scripts, this window only
.\scripts\get-platform-tools.ps1
$env:Path = "$PWD\downloads\platform-tools;$env:Path"   # this window only
adb version
```

If PowerShell says a script "is not digitally signed" or "running scripts is disabled", run the
`Set-ExecutionPolicy -Scope Process Bypass` line first. It changes nothing outside that window.

If `adb devices` lists nothing although USB debugging is on, switch the tablet's USB mode
from its notification (for example to *Charging only*); see the
[LG USB quirk](device.md#checking-a-tablets-state).

The script checks that `adb.exe` and `fastboot.exe` carry a valid Google signature. If
`fastboot devices` shows nothing while the tablet is in bootloader mode, install a USB driver
for the bootloader interface (the Google USB driver or LG's mobile driver).

**Linux / Kali / Raspberry Pi:**

```bash
sudo apt update && sudo apt install -y adb fastboot
```

If `fastboot devices` reports `no permissions`, add a udev rule for LG (USB vendor ID `1004`).

## WSL2 build distro on another drive

WSL stores each distro as a virtual disk (`ext4.vhdx`). Putting that disk on a large drive keeps
the 250 GB or more of source and build output off C:. LineageOS 14.1 expects OpenJDK 8 and
Python 2, which Ubuntu 18.04 still provides, so import an Ubuntu 18.04 image directly.

1. **Give WSL enough memory and move its swap file off C:.** Create `%UserProfile%\.wslconfig`
   (adjust sizes to your machine; with 32 GB of RAM, 24 GB for WSL is reasonable):

   ```ini
   [wsl2]
   memory=24GB
   swap=16GB
   swapFile=D:\\WSL\\swap.vhdx
   ```

   If any WSL distro is running, apply the file with `wsl --shutdown` (this stops all of them,
   including Docker Desktop's).

2. **Create the build distro** on the big drive with one script:

   ```powershell
   Set-ExecutionPolicy -Scope Process Bypass
   .\scripts\new-build-distro.ps1 -Location D:\WSL\lineage-build
   ```

   It downloads the Ubuntu 18.04 WSL image (SHA-256 checked), imports it as `lineage-build`,
   and runs [`build-distro-setup.sh`](../scripts/build-distro-setup.sh) inside it, which:

   - installs the packages from the
     [LineageOS v521 build page](https://wiki.lineageos.org/devices/v521/build/), plus OpenJDK 8
     and Python 2 for 14.1, and re-enables TLSv1/1.1 in Java as the wiki requires for 14.1
   - installs `repo`, sets up ccache (50 GB) and `~/android`
   - creates the user `builder` (passwordless sudo, since `wsl -u root` is always available anyway)
   - writes `/etc/wsl.conf`, then restarts the distro and runs a health check

   If setup stops partway (a network error, for example), finish it without re-importing:
   `.\scripts\new-build-distro.ps1 -Reuse`.

3. **Open it** with `wsl -d lineage-build` and keep all sources in `~/android`, never under
   `/mnt/c` or `/mnt/d`. Windows-drive mounts are slow and case-insensitive, and the Android
   build breaks on them. To re-run the health check:

   ```bash
   bash -l /mnt/d/LGXPAD/scripts/build-distro-setup.sh --check   # adjust to where you cloned the repo
   ```

### Privacy settings in the build distro

By default WSL names a distro after your PC and appends your Windows `PATH`, which contains
your Windows user name. Android and kernel builds embed the build host and user in
`ro.build.host`, `ro.build.user` and `/proc/version`, so the setup script makes sure that
anything you build here, and might later publish, carries neutral values:

| Setting | Where | Value |
|---|---|---|
| Hostname | `/etc/wsl.conf` `[network] hostname` | `lineage-build` |
| Windows `PATH` | `/etc/wsl.conf` `[interop] appendWindowsPath` | `false` (also avoids build failures) |
| Android build identity | `BUILD_USERNAME`, `BUILD_HOSTNAME` | `builder`, `lineage-build` |
| Kernel build identity | `KBUILD_BUILD_USER`, `KBUILD_BUILD_HOST` | `builder`, `lineage-build` |
| Git identity (local commits) | `~/.gitconfig` | `builder <builder@example.com>` |

The environment variables live in `/etc/profile.d/lg-x-pad-build.sh`. To push from inside the
distro, use your GitHub no-reply address (see [CONTRIBUTING](../CONTRIBUTING.md)).

## Checkpoint

- [ ] `adb version` and `fastboot --version` run on the flashing host
- [ ] `adb devices` lists the tablet after you accept the prompt on its screen
- [ ] (Phases 3 to 5) the health check shows hostname `lineage-build`, Java 1.8, Python 2.7,
      a working `repo`, "Linux only" for PATH, and the free space you expect
