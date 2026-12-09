# Quicken 2017 offline patcher (R20.5 / R20.6)

Quicken 2017 was the last version sold with a non-subscription license. However, Quicken 2017's Connected Services were shut down on April 30, 2020. After that, a new installation shows a blank/white main window at startup because it tries to sign in to the (now dead) Quicken ID service.

This patcher makes an **already installed** Quicken 2017 usable offline. It **does not contain or distribute any Quicken files** — it modifies the files already on your machine.

## Installation Requirements

You must already have Quicken 2017 installed.

Use your original Quicken 2017 installation media to install Quicken 2017.

Start it and allow its built-in updater to patch it up to the last release 20.6.

If online patching no longer works either because Quicken is no longer running their patch service, or your machine does not have Internet access, obtain and run QW2017R20.5MPatch.EXE to get it up to 20.5 or QW2017R20.6Patch.EXE to get it up to 20.6; both should be available on archive.org; search "Quicken 2017 patch".

## What it changes

Two DLLs in the Quicken program folder, patched byte-for-byte in place:

- `qwmain.dll`
  - `AuthResource::IsSignedUp()` returns true, which satisfies the native
    registration check (`RegistrationRemind` -> `StartFirstUseExpFlow`) so it
    does not launch the first-use registration wizard (`55 8B EC` -> `B0 01 C3`).
  - The call that shows the "Connected Services expired" window is removed
    (`E8 <rel32>` -> `90 90 90 90 90`). The product still behaves as discontinued
    (online features stay off); it just doesn't nag.
- `QuickenServices.dll`
  - `AuthenticationServices.RequestAuthHeaders` returns immediately, so the
    online auth path stops launching the Quicken ID sign-in/sign-up web panel
    (the white screen). Patched IL byte `0x73` -> `0x2A` at a fixed offset.

It also:

- renames `quickenPatch.exe` to `quickenPatch.exe.disabled` so the auto-updater
  can't revert the patch (pass `-KeepUpdater` to leave the updater in place), and
- sets `[Registration] RegisteredVersion=2600` and `SkipQuickenIDReg=TRUE` in
  `%ProgramData%\Intuit\Quicken\Config\QUICKEN.INI`.

## Usage

1. Download `quicken2017-offline.zip` from the [Releases](../../releases) page.
2. Right-click the zip, choose **Extract All**, and extract it to a folder
   (for example your Desktop).
3. **Close Quicken** if it is running. Back up your `.QDF` data files.
4. In the extracted folder, right-click **`patch.cmd`** and choose
   **Run as administrator**. Follow the prompt.

To undo the patch later, right-click **`restore.cmd`** and choose
**Run as administrator**.

### If right-click **Run as administrator** doesn't work

Sometimes the right-click **Run as administrator** doesn't work. In this case go to your search bar or start menu, type in 'cmd'. When Windows finds cmd.exe, right click this and run it as administrator. Use the command line to cd into the directory you extracted the zip, and then run patch.com there.

### Command-line options

Both `.cmd` files just elevate and run `patch.ps1`. You can pass options:

```
patch.cmd                            patch, disable updater, update QUICKEN.INI
patch.cmd -KeepUpdater               same, but leave quickenPatch.exe enabled
patch.cmd -QuickenDir "D:\Quicken"   non-default install location
restore.cmd                          undo everything
```

The script finds the Quicken folder from `QUICKEN.INI` and the usual Program
Files locations. It hashes `qwmain.dll` and `QuickenServices.dll` and refuses to
run on anything other than Quicken 2017 R20.5 or R20.6. Before each file it also
checks the surrounding bytes, backs the file up as `<name>.prepatch`, writes the
bytes, and verifies the result hash (restoring the backup if it's wrong).

## Supported versions

| Release | File | stock MD5 | patched MD5 |
|---|---|---|---|
| R20.5 | qwmain.dll | 797fd628f77f80a55269c7a60b74c681 | 7dee9787f3c38a7f0c0d774e3c997756 |
| R20.5 | QuickenServices.dll | fb00362ff08becb43886e93b0533c608 | d8ededde2f2563908a6d34e1df826ec3 |
| R20.6 | qwmain.dll | 2003bec66c03c18db36cdf03709f069a | ff4b3264ca48fa5ac6831b019ff5abef |
| R20.6 | QuickenServices.dll | 32d82fc8692f072625c29b1a542a3a2b | 13e6bde6d7a67c077b8633addace1e25 |

`qwmain.dll` and `QuickenServices.dll` are shared program files and the R20.5/R20.6
patches are version-wide, so the same hashes are expected across Quicken 2017
installs. If your install reports different hashes, the script stops without
changing anything; please open an issue with the hashes it prints.

## Alternatives to getting your old Quicken 2017 working

- Purchase a subscription to the latest Quicken. Quicken Classic will open and convert your QDF files.
- Quicken makes Quicken 2013 available as a free download here: https://www.quicken.com/support/how-and-when-use-intermediate-version-convert-older-versions-quicken
- GNUCash is a free, powerful, open source accounting software available at https://gnucash.org.

## Notes / disclaimer

- Review your own Quicken licenses, terms and conditions, and other legal agreements before using. Also review your local copyright laws (such as the Copyright Act and the DMCA in the US) for legality of modifying software for preservation and individual usage.
- Online/connected services remain unavailable; this only removes the blocking
  sign-in screen and the popup so you can use Quicken offline.
- Use on software you own, at your own risk. No warranty.
- PowerShell 2.0+ (works on Windows 7). The `.ps1` does the work; the `.cmd`
  files just elevate and launch it.

## License

The patch scripts in this repository (`patch.ps1`, `patch.cmd`, `restore.cmd`) are
licensed under the GNU General Public License v3.0 or later. See the `LICENSE` file.

This license covers only the scripts in this repository. It does not grant any
rights to Quicken or its files, which remain the property of their owner. This
tool ships no Quicken files and only modifies files already installed on your
machine.
