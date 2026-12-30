#!/bin/sh
# shared.sh <folder of build.sh -o>: its static library as so/libvulti_blood.so.
set -eu
mkdir -p "$1/so"; cc -shared -o "$1/so/libvulti_blood.so" -Wl,--whole-archive "$1/libvulti_blood.a" -Wl,--no-whole-archive -lm -lpthread
