#!/usr/bin/env python3
"""Inspect venus boot.img kernel and find uname release strings."""
import struct
import gzip
import io
import sys

src = sys.argv[1] if len(sys.argv) > 1 else '/work/base/img/boot.img'
d = open(src, 'rb').read()
magic = d[:8]
ksize, rsize = struct.unpack_from('<II', d, 8)
hdrver = struct.unpack_from('<I', d, 40)[0]
print('magic', magic, 'hdrver', hdrver, 'kernel', ksize, 'ramdisk', rsize)

ps = 4096
koff = ps
kernel = d[koff:koff + ksize]
print('kernel head', kernel[:16].hex())
comp = 'raw'
if kernel[:2] == b'\x1f\x8b':
    comp = 'gzip'
    img = gzip.decompress(kernel)
elif kernel[:4] == b'\x04\x22\x4d\x18':
    comp = 'lz4'
    import subprocess, tempfile, os
    t = '/tmp/k.lz4'
    open(t, 'wb').write(kernel)
    subprocess.run(['lz4', '-d', '-f', t, '/tmp/k.raw'], check=True)
    img = open('/tmp/k.raw', 'rb').read()
else:
    img = kernel
print('comp', comp, 'image size', len(img))

# find Linux version banner
i = img.find(b'Linux version ')
print('banner at', hex(i) if i >= 0 else 'none')
if i >= 0:
    print('banner:', img[i:i+120])

# find all 5.4. style release strings (lots of noise expected); look for NUL-terminated short strings
import re
hits = [m.start() for m in re.finditer(rb'5\.4\.\d+', img)]
print('5.4.x hits:', len(hits))
for h in hits[:20]:
    s = img[max(0, h - 40):h + 80]
    printable = ''.join(chr(c) if 32 <= c < 127 else '.' for c in s)
    print(hex(h), printable)
