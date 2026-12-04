#!/bin/sh

device=/sys/bus/i2c/devices/4-0050

fail() {
    printf '%s\n' "$1" >&2
    exit 1
}

driver=$(readlink "$device/driver") || fail 'FAIL: no driver bound to I2C device 4-0050'
[ "${driver##*/}" = at24 ] || fail 'FAIL: I2C device 4-0050 is not bound to at24'

set -- "$device"/*/nvmem
[ "$#" -eq 1 ] && [ -r "$1" ] || fail 'FAIL: expected one readable NVMEM file for 4-0050'

printf '%s' 'ZERO3E-AT24-TEST' | cmp -s -n 16 -- - "$1"
case $? in
    0) printf '%s\n' 'PASS: at24 at 4-0050, first 16 NVMEM bytes match ZERO3E-AT24-TEST' ;;
    1) fail 'FAIL: first 16 NVMEM bytes do not match ZERO3E-AT24-TEST' ;;
    *) fail 'FAIL: could not read or compare NVMEM' ;;
esac
