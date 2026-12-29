# 0cto tester set

Test builds of the landscape and seasonal art I made for Skyrim SE.

![octopus in a gear](octo-gear.png)

## Current builds

1. `0ctoRim Landscape AIO` -> full package `0P0.29.0`, in five parts (`0ctoRim.Landscape.AIO.0P0.29.0.FOMOD.7z.001` to `.005`) in the `0P0.29.0` release.
2. `Octos Volcanic Tundra and Crags` -> `0P0.29.0` full set (`Octos.Volcanic.Tundra.and.Crags.0P0.29.0.7z`) and update (`Octos.Volcanic.Tundra.and.Crags.update-0P0.29.0.7z`) in the `0P0.29.0` release.
3. `0ctosSurvey Dirt and Mud` -> `0P0.18.0`.
4. Older AIO installs: the `0P0.27.0` package with `0ctoRim.Landscape.AIO.update-0P0.28.0.7z` and then `0ctoRim.Landscape.AIO.update-0P0.29.0.7z` on top.
5. `0P0.0.0` and `testers-2026-11-19` are older builds. They are kept for reference and are superseded.

The newest builds are marked **Pre-release**, which is why GitHub shows an older build under "Latest". Go by this list, not by that badge.

## The quickest way: Get-AIO-Set.ps1

1. Download `Get-AIO-Set.ps1` from this repository into a folder of your choice.
2. Open PowerShell in that folder and run:
   `powershell -NoProfile -ExecutionPolicy Bypass -File Get-AIO-Set.ps1`
3. The script reads `current-builds.json` in this repository. That file lists the newest full set of every mod the AIO needs, with each part and its size.
4. It downloads every part, joins each set into one `.7z` and checks each archive with 7-Zip. The files are `Octos Mountains.7z`, `Octos Volcanic Tundra and Crags <version>.7z`, `0ctoRim Landscape AIO <version> FOMOD.7z`, and the newest AIO update when the full set is older than the latest build.
5. It prints the install order. Install the three `.7z` files in Vortex in that order, and answer the installer page.
6. Then extract the update `.7z` into the installed AIO mod folder, overwriting the files it carries.
7. Run `Get-AIO-Set.ps1 -List` to see what the script would download without downloading anything.

It needs 7-Zip from https://www.7-zip.org/ and about 36 GB of free disk space.

## The easy way: the Get-*.ps1 scripts

1. Download the scripts you need from this repository into a folder of your choice: `Get-AIO.ps1` for the AIO package, `Get-OctosMountains.ps1` for Octo's Mountains and `Get-VolcanicCrags.ps1` for Octos Volcanic Tundra and Crags.
2. Open PowerShell in that folder and run one of them, for example:
   `powershell -NoProfile -ExecutionPolicy Bypass -File Get-AIO.ps1`
3. The script asks GitHub for the newest build of that mod, downloads every part, joins them into one `.7z` and checks the archive with 7-Zip.
4. Drag the finished `.7z` onto the Vortex Mods pane (or use Mods -> Install from file) and answer the installer page when one appears.

Each script needs 7-Zip from https://www.7-zip.org/ and free disk space for the download plus room for the joined archive.

## By hand

1. Open the release for the build you want.
2. Download every part of the set into one folder, for example `0ctoRim.Landscape.AIO.0P0.29.0.FOMOD.7z.001` to `.005`.
3. GitHub stores asset names with dots instead of spaces. Keep the parts named as they arrive; only the order matters.
4. Join the parts into one file, from `001` upward:
   `copy /b "0ctoRim.Landscape.AIO.0P0.29.0.FOMOD.7z.001"+"...002"+"...003"+"...004"+"...005" "0ctoRim Landscape AIO 0P0.29.0 FOMOD.7z"`
5. Drag the joined `.7z` into Vortex, or open it with 7-Zip.
6. `SHA256SUMS-0P0.29.0.txt` in this repository holds the sha256 of every part, the joined FOMOD, both AIO updates and the Crags archives, if you want to check the download.

Windows' built-in zip cannot read a split set; use 7-Zip.

## Updating an existing AIO install

1. `0ctoRim.Landscape.AIO.update-0P0.29.0.7z` applies over `0P0.1.0` plus `update-0P0.1.0`, then `update-0P0.27.0` and `update-0P0.28.0`.
2. An install of the `0P0.27.0` FOMOD takes `0ctoRim.Landscape.AIO.update-0P0.28.0.7z` from the `0P0.28.0` release, then `0ctoRim.Landscape.AIO.update-0P0.29.0.7z` from the `0P0.29.0` release.
3. Extract each into the same folder as the existing AIO mod, and let it overwrite the files it carries.
4. The updates do not carry the 93 Discover meshes that are new in `0P0.27.0`. Those come in the FOMOD package.
5. The updates do not delete anything. `0ctoRim-Landscape-AIO-0P0.27.0-delete-list.txt` in this repository lists the 202 paths that are no longer part of the AIO.
6. The simplest way remains a fresh install from the `0P0.29.0` FOMOD package.

## What the AIO needs

1. `Octo's Mountains` - provides `Octos Mountains.esp`. The archive is in the `testers-2026-11-19` release (`Octos.Mountains.7z.001` to `.005`).
2. `Octos Volcanic Tundra and Crags` - provides `OctosVolcanicCrags.esm`. The newest full set is `Octos.Volcanic.Tundra.and.Crags.0P0.29.0.7z` in the `0P0.29.0` release.
3. Both plugins are masters of the AIO plugin. The AIO will not load without them.
4. `Get-OctosMountains.ps1` and `Get-VolcanicCrags.ps1` in this repository fetch these two mods for you.

## What this is

1. Landscape and seasonal art I made for Skyrim SE, packaged for testing.
2. Each archive holds one mod, including its plugin or plugins.
3. The AIO package also carries its optional patches and an installer page.
4. Windows' built-in zip cannot read a split set; use 7-Zip.

## Textures

1. The textures in these archives are mine, and are not licensed for reuse.
2. **Do not change or convert them, and do not upload them anywhere else, without my explicit
   permission.** Ask me first.
3. Some textures are not mine and carry their own terms; those terms apply to them, not to this note.
4. If you believe something here is yours and should not be, tell me and I will remove it.

## Testing only

1. These are beta builds, not a release. No support and no update promises.
2. Please do not mirror or reupload the archives -- keep everyone on the same build by getting
   them from here.
