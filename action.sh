#!/system/bin/sh
case "$0" in */*) cd "${0%/*}" || exit 1;; esac
if [ -s ./watch.log ]; then
  echo "近期守护记录"
  tail -n 6 ./watch.log
fi
/system/bin/sh ./service.sh
exec /system/bin/sh "$PWD/run.sh" action
