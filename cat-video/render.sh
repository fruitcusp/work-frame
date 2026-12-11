#!/usr/bin/env bash
# Tam thoi tro sang zombie 60s (workflow cat-video san co, khong tao workflow moi).
# Script goc meo trong lich su git c1e6099, khoi phuc sau khi zombie xong.
exec bash "$(dirname "$0")/../zombie-video/render.sh"
