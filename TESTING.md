# Observations and validation plan

## Observed on the author's Mac (December 2026)

- Apple silicon MacBook Pro (M5 Max), macOS 27.3 (26C62), xNTFS 1.1.4 and 1.1.5 (build 23).
- 11 external NTFS volumes mounted with the native read-only driver after restarting.
- With xNTFS 1.1.4, ordinary remounts transitioned all 11 volumes to xntfs without a read-only flag. A create/remove test file succeeded on one volume.
- Setting the existing custom-icon flag using SetFile restored an individual volume icon.
- Original MountFix 1.0.2 ran as a login item; recovery is manually initiated.
- During the 1.1.5 update/setup, 11 NTFS volumes temporarily appeared as Untitled. FSKit logs reported dead mount entries, missing entries and connection failures (POSIX code 61). The root cause is not established.
- After disabling upstream automatic mounting and restarting, all 11 original names returned, mounted as native read-only NTFS.
- A manual normal unmount/mount of one partition then restored an xntfs mount without the read-only flag. Actual write access on 1.1.5 and a full 11-volume test with that version have not yet been confirmed in the supplied results.

## Minimal anonymous reproduction (device identifier is illustrative)

Before: `/dev/disk20s1 on /Volumes/TestVolume (ntfs, local, nodev, nosuid, read-only, noowners, noatime, fskit)`

After selecting a backed-up external test volume and verifying its current device identifier:
```sh
diskutil unmount disk20s1 && diskutil mount disk20s1
```
After: `/dev/disk20s1 on /Volumes/TestVolume (xntfs, local, nodev, nosuid, noowners, noatime, fskit)`

## Review package status

This English review copy was prepared and inspected in a Linux environment; no macOS SDK, AppKit runtime or NTFS device was available there. The build script and plist can be statically checked, but the translated source has not been compiled or run on macOS. No test claim is made for this exact review build.

## Suggested acceptance tests (not yet run on the review build)

1. Build on a Mac; launch with no NTFS drives. Check the empty status and quit.
2. Attach one backed-up external test NTFS volume, originally mounted read-only. Verify the count, then initiate manual recovery. Check mount flags and create/remove a uniquely named temporary test file.
3. Verify a busy volume is skipped without forced unmount and that no mount is attempted after an unmount failure.
4. Verify already writable mounts are not unnecessarily unmounted.
5. Test custom icon restoration with a known valid .VolumeIcon.icns and missing custom-icon flag. Confirm absence of the icon file does not create one.
6. Verify behavior when SetFile/GetFileInfo are unavailable; verify the log.
7. With no excluded volumes connected, repeat with multiple backed-up volumes and confirm names, status, actual read/write access and Finder icons. Avoid hotplug during recovery.
8. Test startup monitoring independently of automatic mounting services. It must not remount until instructed.
9. Before wider release, add and verify the external-only/intentional-read-only protections and failure recovery described in README.

## Build verification — 2026-12-22

Successfully compiled and ad-hoc signed on macOS 27.3 with Swift 6.4.4. Runtime validation of this review build is still pending.
