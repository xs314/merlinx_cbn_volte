#!/system/bin/sh
case "$0" in */*) cd "${0%/*}" || exit 1;; esac
BB=/data/adb/ksu/bin/busybox
"$BB" nohup "$BB" setsid /system/bin/sh "$PWD/watch.sh" </dev/null >/dev/null 2>&1 &
exit 0
