#!/bin/bash
set -e

# Check if running as root
if [ "$EUID" -ne 0 ]; then
  echo "Please run as root"
  exit 1
fi

echo "Building MS912x driver..."
# Determine the directory where the script is located
SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"
# Source directory is one level up/src
SRC_DIR="$SCRIPT_DIR/../src"

if [ ! -d "$SRC_DIR" ]; then
    echo "Error: Source directory not found at $SRC_DIR"
    exit 1
fi

cd "$SRC_DIR"
make

echo "Unloading existing module (if any)..."
rmmod ms912x 2>/dev/null || true

echo "Loading new module..."
if [ -f "ms912x.ko" ]; then
    insmod ms912x.ko
else
    echo "Error: ms912x.ko not found. Build might have failed."
    exit 1
fi

echo "Module loaded. Checking dmesg..."
dmesg | tail -n 10 | grep "MS912x"

echo "Done."
