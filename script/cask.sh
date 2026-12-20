#!/bin/bash
set -euo pipefail

image="${1:?Supply the final stapled DMG path}"
repository="${DISKGLADE_REPOSITORY:-dogaerdemir/DiskGlade}"
[[ "$repository" =~ ^[a-zA-Z0-9_-]+/[a-zA-Z0-9_.-]+$ ]] || exit 2
if [[ ! -f "$image" || ! "${image##*/}" =~ ^DiskGlade-([0-9]+\.[0-9]+\.[0-9]+)\.dmg$ ]]; then
    echo "Expected DiskGlade-X.Y.Z.dmg" >&2
    exit 2
fi
version="${BASH_REMATCH[1]}"
hash="$(shasum -a 256 "$image" | cut -d ' ' -f1)"
cat <<RUBY
cask "diskglade" do
  version "$version"
  sha256 "$hash"

  url "https://github.com/$repository/releases/download/v#{version}/DiskGlade-#{version}.dmg"
  name "DiskGlade"
  desc "Analyze disk usage and review files for cleanup"
  homepage "https://github.com/$repository"

  auto_updates true
  depends_on macos: ">= :tahoe"

  app "DiskGlade.app"

  uninstall quit: "com.dogaerdemir.DiskGlade"

  zap trash: "~/Library/Preferences/com.dogaerdemir.DiskGlade.plist"
end
RUBY
