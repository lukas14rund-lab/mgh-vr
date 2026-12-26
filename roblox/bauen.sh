#!/bin/sh
# Baut Wackelhausen.rbxl. Braucht rojo (https://rojo.space) und lune (https://lune-org.github.io/docs).
set -e
cd "$(dirname "$0")"
rojo build -o Wackelhausen.rbxl
lune run werkzeuge/backen.luau Wackelhausen.rbxl
