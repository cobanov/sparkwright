#!/usr/bin/env bash
# Builds the release archives into dist/ from the committed tree (git archive), so
# only tracked files ship.
#   tools/release/package.sh 0.1.0
# dist/sparkwright-addon-<v>.zip   addons/sparkwright/ (unzip into a Godot project)
# dist/sparkwright-skill-<v>.zip   skills/sparkwright-vfx/ (agent skill folder)
# dist/sparkwright-examples-<v>.zip  the demo project with the addon inside
# dist/sparkwright-godot-<v>.tgz, dist/sparkwright-godot-mcp-<v>.tgz  CLI and MCP server
#   (npm i -g <both .tgz URLs>; they are not on the npm registry yet)
set -euo pipefail
v="${1:?usage: package.sh VERSION}"
cd "$(git rev-parse --show-toplevel)"
grep -q "version=\"$v\"" addons/sparkwright/plugin.cfg || { echo "plugin.cfg is not at version $v" >&2; exit 2; }
rm -rf dist && mkdir -p dist
git archive --format=zip -o "dist/sparkwright-addon-$v.zip" HEAD addons/sparkwright LICENSE
git archive --format=zip -o "dist/sparkwright-skill-$v.zip" HEAD skills/sparkwright-vfx LICENSE
# The examples project links the addon with a symlink; ship a real copy instead.
tmp="$(mktemp -d)"
git archive HEAD examples | tar -x -C "$tmp"
rm -f "$tmp/examples/addons/sparkwright"
git archive HEAD addons/sparkwright | tar -x -C "$tmp/examples"
(cd "$tmp" && zip -qr "$OLDPWD/dist/sparkwright-examples-$v.zip" examples)
rm -rf "$tmp"
(cd tools/cli && npm pack --silent --pack-destination ../../dist >/dev/null)
(cd tools/mcp && npm pack --silent --pack-destination ../../dist >/dev/null)
(cd dist && shasum -a 256 *.zip *.tgz > SHA256SUMS)
ls -l dist
