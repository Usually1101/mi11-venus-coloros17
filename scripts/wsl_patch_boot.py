#!/usr/bin/env python3
"""Patch venus boot.img: init_uts_ns.name.release 5.4.302 -> 5.10.30 (same length)."""
import struct, sys

src = '/work/base/img/boot.img'
dst = '/work/base/img/boot-510.img'
d = bytearray(open(src, 'rb').read())
ps = 4096
ksize = struct.unpack_from('<I', d, 8)[0]
kernel_off = ps
img = d[ps:ps+ksize]

OLD = b'5.4.302-qgki-g7ede20c8692e'
NEW = b'5.10.30-qgki-g7ede20c8692e'
assert len(OLD) == len(NEW)

pos = 0x23fc226
print('context before:', bytes(img[pos-140:pos]))
print('string at pos:', bytes(img[pos:pos+len(OLD)]))
assert img[pos:pos+len(OLD)] == OLD
# check that preceding region looks like init_uts_ns (Linux\0 ... localhost ...)
ctx = bytes(img[pos-140:pos])
print('has Linux:', b'Linux' in ctx, 'has localhost:', b'localhost' in ctx)

img[pos:pos+len(OLD)] = NEW
d[ps:ps+ksize] = img
open(dst, 'wb').write(bytes(d))
print('wrote', dst, len(d))
