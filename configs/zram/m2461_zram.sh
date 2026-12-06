#!/system/bin/sh
# OneMind memory: one zram swap the size of RAM (MemTotal), zstd, no swap on storage.
# The vendor post_boot script sets up an 8 GB lz4 zram first; rebuild it once that is up.

ZRAM=/sys/block/zram0
DEV=/dev/block/zram0

[ -f $ZRAM/disksize ] || exit 0

# Wait (max 60 s) for the vendor setup to finish so the two do not race.
i=0
while [ $i -lt 60 ]; do
    grep -q zram0 /proc/swaps && break
    sleep 1
    i=$((i + 1))
done

mem_kb=$(grep MemTotal /proc/meminfo | tr -s ' ' | cut -d ' ' -f 2)
[ -n "$mem_kb" ] || exit 0
# mksh arithmetic is 32-bit: work in MB and write "<n>M" (the kernel rounds to pages).
mem_mb=$((mem_kb / 1024))
want_mb=$mem_mb
algo=zstd
grep -q zstd $ZRAM/comp_algorithm || algo=lz4

# Already rebuilt (e.g. service restarted): the vendor setup always picks lz4.
if [ "$algo" = zstd ] && grep -q "\[zstd\]" $ZRAM/comp_algorithm && grep -q zram0 /proc/swaps; then
    exit 0
fi

if grep -q zram0 /proc/swaps; then
    # Pages in zram come back to RAM here; give up (keep the vendor zram) if that fails.
    swapoff $DEV || exit 1
fi
echo 1 > $ZRAM/reset
echo $algo > $ZRAM/comp_algorithm
echo ${want_mb}M > $ZRAM/disksize || exit 1
mkswap $DEV
swapon $DEV -p 32758
