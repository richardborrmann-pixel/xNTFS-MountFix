# xNTFS MountFix 1.0.3 — developer review

Independent, native Swift/AppKit menu bar prototype for recovering NTFS write access when macOS has selected its read-only NTFS driver rather than xNTFS. This is a proposed contribution for review, not an official xNTFS release, filesystem driver or supported general-purpose recovery tool.

The original 1.0.2 logic is retained; English UI/log strings and explanatory comments have been added. Build packaging is separate from the author's installed app. There are no hard-coded user paths, volume names, device numbers, network calls or downloaded code in the Swift program.

## How it works

- Polls the mount table every 15 seconds and displays the count of xNTFS mounts without the read-only flag.
- A manual menu action sequentially unmounts and mounts affected partitions using diskutil, without forcing an unmount.
- Rechecks the current device and mount path before each unmount, checks command exit status and checks the new mount flags.
- Skips volumes that fail normal unmount.
- Restores the Finder custom-icon flag using SetFile when .VolumeIcon.icns exists on a writable xNTFS mount and GetFileInfo does not already report the custom-icon flag.
- Offers a separate icon-only action and local diagnostic log.
- No automatic remount on application launch. A user may add the application to Login Items for status monitoring.

## Build and review on macOS

Requirements: a Mac, compatible macOS with xNTFS installed and its FSKit extension enabled, Xcode or Apple's Command Line Tools, and SetFile/GetFileInfo (for icon restoration). The original was built with Swift 6.4.4 on macOS 27.3. No compatibility guarantee for other systems.

Run `./build.sh` in Terminal. It creates a new, ad-hoc-signed app inside a unique build directory; it does not install or launch anything. Open that app manually only after reading the safety notes. The review bundle has a separate identifier. Do not run it alongside the original app or xNTFS's automatic mounting service.

## Operational safety and limitations

This prototype is for developer review and supervised tests on backed-up external media. Stop any transfers, media servers, backups and other workloads before remounting. Start with one disposable test volume attached. Never force-unmount or use this application to repair a damaged filesystem. A normal unmount failure is left as a failure. A successful mount command does not establish that file writes actually succeed.

The existing prototype scans all matching mounted disk devices; it does not distinguish internal volumes, disk images, intentionally read-only xNTFS mounts, or stale mounts. Do not operate it when any of these are present. It may also modify the custom-icon flag on other writable xNTFS volumes with existing icons. Mount table parsing is text-based. Device/path checks reduce but cannot eliminate races during hotplug. If remount fails, a volume may remain unmounted. Subprocesses have no timeout, so a stalled system mount can delay completion. Local logs may contain volume names and diskutil output; review/redact before sharing. Neither filesystem integrity nor icon image validity is independently verified.

Before production integration, prefer structured Disk Arbitration/FSKit APIs, stable volume identities, an explicit allowlist of external physical volumes, respect deliberate read-only settings, confirm eligibility again immediately before each operation, handle cancellation and timeout safely without forced unmount, and verify recovery status. Consider event-driven monitoring and native Finder metadata APIs instead of development-tool dependencies.

## Licensing

GPL-2.0-only; see LICENSE. This package is intended for review and possible integration with the upstream GPL-2.0 xNTFS project. No upstream source or assets are included.

Upstream: https://github.com/HuanchuanTech/xntfs

See TESTING.md for observed results and the remaining validation plan.


## Version 1.0.3 – Appearance Update

- Native Light and Dark Mode menu bar rendering.
- System-managed foreground colors for icon and counter.
- No changes to NTFS remount or volume icon recovery logic.
