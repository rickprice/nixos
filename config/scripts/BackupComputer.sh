#! /bin/bash

# Back up /etc, /home and all of Dropbox to the external backup drive.
#
#   BackupComputer             run the backup
#   BackupComputer --dry-run   only show what would be copied and deleted
#
# Run it as yourself, not with sudo: the Dropbox login belongs to your user.
# It's safe to interrupt. Run it again and it skips whatever is already done.
#
# DELETIONS
# By default the drive mirrors the computer and Dropbox: files deleted there
# are deleted from the drive on the next run. To keep them on the drive:
#   - Dropbox:        change DROPBOX_MODE below from "sync" to "copy"
#   - /etc and /home: remove "--delete" from RSYNC_OPTIONS below
# Files that changed are still overwritten either way.

set -euo pipefail

EXPORT_DIRECTORY=/run/media/fprice/Backup

# "sync" deletes files from the drive that are gone from Dropbox.
# "copy" never deletes anything from the drive.
DROPBOX_MODE=sync

# Remove --delete to keep files that are gone from /etc and /home.
RSYNC_OPTIONS=(-aAXv --delete)

# Where Dropbox lives on the drive, relative to EXPORT_DIRECTORY. This is the
# same place it has under /home, so data that's already there gets reused.
DROPBOX_SUBDIRECTORY=home/fprice/Documents/Personal/Dropbox

DROPBOX_DESTINATION=$EXPORT_DIRECTORY/$DROPBOX_SUBDIRECTORY
# Where earlier versions of this script put Dropbox/Pictures
OLD_PICTURES=$EXPORT_DIRECTORY/DropboxPictures

fail() {
  echo "error: $*" >&2
  exit 1
}

DRY_RUN=()
case "${1:-}" in
  "") ;;
  -n | --dry-run) DRY_RUN=(--dry-run) ;;
  *) fail "unknown option '$1' (the only option is --dry-run)" ;;
esac

trap 'echo "Backup FAILED at line $LINENO, see the messages above." >&2' ERR

# Get out of the way
cd /

### Checks, all done before anything is changed

[ "$(id -u)" -ne 0 ] || fail "run this as yourself, it uses sudo where it needs to"

# Must already exist as an actual mounted filesystem — if the backup drive
# isn't plugged in, this directory won't exist at all (or won't be a mount),
# and silently creating it here would write the whole backup into tmpfs
# instead of failing loudly.
mountpoint -q "$EXPORT_DIRECTORY" ||
  fail "$EXPORT_DIRECTORY is not a mounted filesystem — is the backup drive plugged in?"

# Don't create this automatically: if the existing copy is somewhere else on
# the drive, starting in a new folder would download all of Dropbox again.
if [ ! -d "$DROPBOX_DESTINATION" ]; then
  echo "Folders on the drive with Dropbox in their name:" >&2
  find "$EXPORT_DIRECTORY" -maxdepth 6 -type d -iname '*dropbox*' -prune -print >&2 2>/dev/null || true
  fail "$DROPBOX_DESTINATION doesn't exist.
If one of the folders above holds your Dropbox files, set DROPBOX_SUBDIRECTORY
in this script to it. To start a new copy, create the folder first:
  mkdir -p '$DROPBOX_DESTINATION'"
fi
[ -w "$DROPBOX_DESTINATION" ] || fail "$USER can't write to $DROPBOX_DESTINATION"

# An empty Dropbox would mean deleting the whole copy, so treat it as a fault.
DROPBOX_TOP_LEVEL=$(rclone lsf Dropbox: --max-depth 1) ||
  fail "can't reach Dropbox. Check the network, or run: rclone config reconnect Dropbox:"
[ -n "$DROPBOX_TOP_LEVEL" ] || fail "Dropbox looks empty, not touching the backup"

### /etc and /home

# rsync's exit code 24 only means that files disappeared while it was
# running, which is normal for a /home that's in use.
backup_with_rsync() {
  local status=0
  sudo rsync "${RSYNC_OPTIONS[@]}" "${DRY_RUN[@]}" "$@" "$EXPORT_DIRECTORY" || status=$?
  [ "$status" -eq 0 ] || [ "$status" -eq 24 ] || return "$status"
}

echo "=== Backing up /etc to $EXPORT_DIRECTORY"
backup_with_rsync /etc

# - Dropbox is an rclone FUSE mount that root can't read. It's copied below.
# - .cache/rclone is that mount's cache, up to 500 GB of the same files.
# - "protect" stops --delete from removing the Dropbox copy on the drive.
echo "=== Backing up /home to $EXPORT_DIRECTORY"
backup_with_rsync \
  --exclude='fprice/Documents/Personal/Dropbox' \
  --exclude='.cache/rclone' \
  --filter="protect /$DROPBOX_SUBDIRECTORY" \
  /home

### Dropbox

# Reuse the Pictures that earlier versions of this script copied
if [ -d "$OLD_PICTURES" ]; then
  if [ -e "$DROPBOX_DESTINATION/Pictures" ]; then
    echo "note: $OLD_PICTURES is no longer updated, Pictures is now in $DROPBOX_DESTINATION/Pictures"
  elif [ ${#DRY_RUN[@]} -gt 0 ]; then
    echo "Would move $OLD_PICTURES to $DROPBOX_DESTINATION/Pictures (so ignore Pictures being listed as copied below)"
  else
    mv -v "$OLD_PICTURES" "$DROPBOX_DESTINATION/Pictures"
  fi
fi

# This talks to Dropbox directly instead of reading the FUSE mount, which
# would pull every file through the cache on the internal disk first. It's the
# same "Dropbox" login that the mount uses.
#
# Files already on the drive with the same size and date are skipped. If only
# the date differs, rclone compares checksums and downloads nothing when the
# contents match. Deletions happen last, and not at all if there were errors.
DROPBOX_OPTIONS=(--create-empty-src-dirs --transfers 8 --progress)
if [ "$DROPBOX_MODE" = sync ]; then
  # Files that moved within Dropbox are moved on the drive, not downloaded again
  DROPBOX_OPTIONS+=(--track-renames)
fi

echo "=== Backing up Dropbox to $DROPBOX_DESTINATION"
rclone "$DROPBOX_MODE" Dropbox: "$DROPBOX_DESTINATION" "${DROPBOX_OPTIONS[@]}" "${DRY_RUN[@]}"

if [ ${#DRY_RUN[@]} -gt 0 ]; then
  echo "=== Dry run finished, nothing was changed"
else
  echo "=== Flushing to the drive"
  sync -f "$EXPORT_DIRECTORY"
  echo "=== Backup finished. Unmount the drive before unplugging it."
fi
