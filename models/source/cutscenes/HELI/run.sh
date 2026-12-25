#!/bin/bash
cd "$(dirname "$0")"; nice -n 10 ../../blender/venv/bin/python -B "$@" 2>&1 | grep -v "^Fra\|^$\|cycles  \|Saved: "; exit 0
