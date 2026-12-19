# Stopgap: Kali NetHunter Rootless on stock Android

Until a custom recovery can be installed (see
[recovery install research](recovery-install-research.md)), the tablet can still run Kali through
[NetHunter Rootless](https://www.kali.org/docs/nethunter/nethunter-rootless/): no root, no
unlocking, no flashing. You get the Kali command line, the NetHunter app's KeX desktop and most
tools. HID attacks, packet injection and monitor mode need root or the custom kernel, so they are
not available here.

Tested on a V521 on stock Android 7.0 (V52120n). A later **Format Data** (Phase 1) removes it.

## What is different on the V521

| Problem | Cause | Fix |
|---|---|---|
| Installer picks the **armhf** image | Stock firmware runs a 32-bit userspace on the 64-bit chip | Expected; choose *ARMhf minimal* |
| `pkg`: "No address associated with hostname" | The tablet itself was not on Wi-Fi | Connect the tablet to Wi-Fi first |
| `wget`: `library "libssl.so.4" not found` | Termux's bootstrap packages are older than its repository | `pkg upgrade -y` before anything else |
| `nethunter`: `cannot touch 'kali-armhf/root/.version'` | Extraction failed, but the installer hides errors (`2> /dev/null \|\| :`) | See *extraction* below |
| Extraction: `assertion "IS_IN_SYSENTER(tracee)" failed` | `proot`'s seccomp mode crashes on this 3.10 kernel | `export PROOT_NO_SECCOMP=1`, also in `~/.bashrc` |
| Kali: `Temporary failure resolving 'http.kali.org'` | The rootfs ships no `/etc/resolv.conf` | Write one with public DNS servers |
| `sudo`: `/usr/bin/sudo must be owned by uid 0` | The installer's post-setup steps never ran on a hand-extracted rootfs | Apply them by hand (see *sudo fix* below), or just use `nethunter -r` |

## Install

1. **Apps.** Install Termux, NetHunter KeX and Hacker's Keyboard from
   [store.nethunter.com](https://store.nethunter.com/), or sideload them with
   `adb install` after checking each APK's SHA-256 against the store's `repo/index-v1.json`.
2. **Wi-Fi** on the tablet, then in Termux:

   ```sh
   termux-setup-storage
   pkg upgrade -y
   pkg install -y wget
   echo 'export PROOT_NO_SECCOMP=1' >> ~/.bashrc
   export PROOT_NO_SECCOMP=1
   termux-wake-lock
   wget -O install-nethunter-termux https://offs.ec/2MceZWr
   chmod +x install-nethunter-termux
   ./install-nethunter-termux
   ```

   Choose **ARMhf (minimal)**, and answer **N** to "Delete downloaded rootfs file?".
3. **Check the extraction.** `du -sh ~/kali-armhf` should show several hundred MB. If it shows
   a few KB, extract by hand so errors are visible:

   ```sh
   rm -rf ~/kali-armhf
   proot --link2symlink tar -xf kali-nethunter-rootfs-minimal-armhf.tar.xz 2> extract.log
   tail -n 15 extract.log      # "Cannot mknod" lines for /dev/* are harmless
   ```

   Then re-run `./install-nethunter-termux`, answer **N** to deleting the existing rootfs and
   the existing image, and **y** to deleting the download at the end. This applies the
   installer's post-setup steps (`sudo`, user ID, KeX launcher) to the hand-extracted rootfs.
4. **DNS inside Kali:**

   ```sh
   nethunter -r 'rm -f /etc/resolv.conf; printf "nameserver 8.8.8.8\nnameserver 1.1.1.1\n" > /etc/resolv.conf'
   ```

5. **Update Kali** (slow with seccomp off; 20 to 40 minutes):

   ```sh
   nethunter -r 'apt update && apt full-upgrade -y'
   ```

### sudo fix

Only needed if the rootfs was extracted by hand (step 3), so the installer's post-setup never
ran and `sudo` complains. Replace `10016` with your Termux id from `id -u`:

```sh
nethunter -r 'chmod +s /usr/bin/sudo /usr/bin/su; \
  printf "kali ALL=(ALL:ALL) NOPASSWD: ALL\n" > /etc/sudoers.d/kali; chmod 440 /etc/sudoers.d/kali; \
  usermod -u 10016 kali; groupmod -g 10016 kali'
```

`NOPASSWD` is standard for rootless Kali: the chroot's "root" is simulated by `proot` inside the
Termux sandbox, so there is no real privilege boundary to guard. Matching the Kali user's id to
Termux's keeps file ownership consistent between the two. Verified on Kali 2026.4
(`sudo whoami` returns `root`).

## Use

| Command | Does |
|---|---|
| `nethunter` (or `nh`) | Kali shell as the `kali` user |
| `nethunter -r` | Kali shell as root; use it instead of `sudo` if `sudo` complains |
| `nethunter kex passwd` | Set the KeX password once |
| `nethunter kex &` | Start the desktop; connect with the NetHunter KeX app |
| `nethunter kex stop` | Stop the desktop |

## Optional: drive it from a PC over USB

Termux's SSH server can listen on the tablet only, and `adb` can forward it over the cable, so
nothing is exposed on the network. With a key generated on the PC and its public half copied
to the tablet's `Download` folder:

```sh
# in Termux
pkg install -y openssh
mkdir -p ~/.ssh && cat ~/storage/downloads/<key>.pub >> ~/.ssh/authorized_keys && chmod 600 ~/.ssh/authorized_keys
sshd -o ListenAddress=127.0.0.1 -o PasswordAuthentication=no
```

```sh
# on the PC
adb forward tcp:8022 tcp:8022
ssh -p 8022 -i <private key> localhost
```

Non-interactive SSH sessions do not read `~/.bashrc`, so set `PROOT_NO_SECCOMP=1` in each
command. Stop the server with `pkill sshd`.
