#!/bin/bash
set -e
T=/root/cos17-build/tree
P=$T/product
SRC=/mnt/d/Xiaomi11/cos17/port

echo "== append sepolicy cil =="
# avoid double-append
if ! grep -q "venus_audio_bindmount" "$P/etc/selinux/product_sepolicy.cil"; then
  cat "$SRC/sepolicy/venus_product_sepolicy.cil" >> "$P/etc/selinux/product_sepolicy.cil"
  echo "cil appended"
else
  echo "cil already present"
fi

if ! grep -q "oplus_dnsproxyd" "$P/etc/selinux/product_file_contexts"; then
  cat "$SRC/sepolicy/venus_product_file_contexts" >> "$P/etc/selinux/product_file_contexts"
  echo "file_contexts appended"
else
  echo "file_contexts already present"
fi

echo "== add init rc =="
cp "$SRC/init/zz_venus_adb.rc" "$P/etc/init/zz_venus_adb.rc"
CTX=$(getfattr -n security.selinux --only-values "$P/etc/init/init.oplus.nandswap.rc")
echo "context from existing rc: $CTX"
setfattr -n security.selinux -v "$CTX" "$P/etc/init/zz_venus_adb.rc"
chmod 644 "$P/etc/init/zz_venus_adb.rc"
getfattr -n security.selinux --only-values "$P/etc/init/zz_venus_adb.rc"
echo "== done product tree mods =="
ls -l "$P/etc/init/zz_venus_adb.rc"
