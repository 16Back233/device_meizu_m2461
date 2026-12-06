#!/system/bin/sh
# Bring-up debug logger. Started at early-init (before vold/mount_all), writes a
# text snapshot to the raw "logdump" partition (unused, zero-filled on stock):
#   block 0: "PXLOG1 <bytes> <iteration>\n" + zero padding, data from offset 4096.
# Read on stock with: su -c 'dd if=/dev/block/by-name/logdump bs=4096 skip=1'.
# Remove before sharing builds.
P=/dev/block/by-name/logdump
T=/dev/pxlog.txt
n=0
while true; do
  {
    echo "=== pxlog n=$n uptime=$(cat /proc/uptime)"
    echo "=== cmdline"; cat /proc/cmdline /proc/bootconfig
    echo "=== getenforce"; cat /sys/fs/selinux/enforce
    echo "=== mounts"; cat /proc/mounts
    echo "=== ps"; ps -AZ -o LABEL,PID,PPID,STAT,WCHAN,TIME,CMDLINE
    echo "=== props"; getprop
    echo "=== dmesg"; dmesg
    echo "=== logcat"; timeout 10 logcat -b all -d
    echo "=== end"
  } > $T 2>&1
  if [ -e $P ]; then
    printf 'PXLOG1 %s %s\n' "$(stat -c %s $T)" $n | dd of=$P bs=4096 count=1 conv=sync,fsync 2>/dev/null
    dd if=$T of=$P bs=4096 seek=1 conv=fsync 2>/dev/null
    sync
  fi
  n=$((n+1))
  if [ $n -lt 300 ]; then sleep 2; else sleep 30; fi
done
