#!/bin/bash
set -e
mkdir -p /work/donor/img /work/base/img /work/refs /work/tools /work/out
cp -r /mnt/d/Xiaomi11/cos17/port/tools/. /work/tools/
cd /work
echo "== unzip OP13 payload =="
unzip -p "/mnt/d/Xiaomi11/incoming/PJZ110_17.0.0.103_CN.zip" payload.bin > /work/donor/payload.bin
ls -l /work/donor/payload.bin
echo "== extract OP13 parts =="
python3 -I /work/tools/payload_extract.py /work/donor/payload.bin /work/donor/img \
  system system_ext product my_product my_manifest my_stock my_region my_heytap \
  my_bigball my_carrier my_engineering my_company my_preload
ls -l /work/donor/img
echo "== unzip LOS payload =="
unzip -p "/mnt/d/Xiaomi11/cos17/los/lineage-23.2-20261209-venus.zip" payload.bin > /work/base/payload.bin
python3 -I /work/tools/payload_extract.py /work/base/payload.bin /work/base/img vendor odm
ls -l /work/base/img
echo SETUP_DONE
