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

2. **Download the Ubuntu 18.04 WSL image** (SHA-256 checked against Ubuntu's published sum):

   ```powershell
   .\scripts\fetch.ps1 ubuntu-18.04-wsl
   ```

3. **Import it onto the big drive** and open it:

   ```powershell
   wsl --shutdown
   wsl --import lineage-build D:\WSL\lineage-build .\downloads\ubuntu-18.04-server-cloudimg-amd64-wsl.rootfs.tar.gz
   wsl -d lineage-build
   ```

4. **Create a normal user** (inside the distro, as root), then restart the distro:

   ```bash
   adduser builder && usermod -aG sudo builder
   printf '[user]\ndefault=builder\n' > /etc/wsl.conf
   exit
   ```

   ```powershell
   wsl --terminate lineage-build
   ```

5. **Keep the source inside the distro** (`~/android`), never under `/mnt/c` or `/mnt/d`.
   Windows-drive mounts are slow and case-insensitive, and the Android build breaks on them.

6. **Install the build tools.** Follow the package list on the
   [LineageOS v521 build page](https://wiki.lineageos.org/devices/v521/build/) (OpenJDK 8 for
   14.1), then install `repo`:

   ```bash
   mkdir -p ~/bin && curl https://storage.googleapis.com/git-repo-downloads/repo > ~/bin/repo && chmod a+x ~/bin/repo
   echo 'export PATH=$HOME/bin:$PATH' >> ~/.bashrc
   ```

   Ubuntu 18.04 ships Python 3.6. If the current `repo` refuses to run, install a newer
   Python 3 alongside it; the old Python 2 is still needed for the 14.1 build itself.

7. **Set a git identity and enable ccache:**

   ```bash
   git config --global user.name "builder"
   git config --global user.email "builder@example.com"
   echo 'export USE_CCACHE=1' >> ~/.bashrc
   ccache -M 50G
   ```

   This identity only labels local build commits and is never pushed. To contribute
   upstream, use your GitHub no-reply address instead (see [CONTRIBUTING](../CONTRIBUTING.md)).

## Checkpoint

- [ ] `adb version` and `fastboot --version` run on the flashing host
- [ ] `adb devices` lists the tablet after you accept the prompt on its screen
- [ ] (Phases 3 to 5) `wsl -d lineage-build` opens, and `df -h ~` shows the space you expect
