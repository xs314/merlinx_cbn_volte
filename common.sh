#!/system/bin/sh
# Used both in the live module and when started from KernelSU's staging folder.
LIVE=/data/adb/modules/merlinx_cbn_volte
active() {
  [ -d "$LIVE" ] && [ -e "$DIR/module.prop" ] &&
  [ ! -e "$LIVE/disable" ] && [ ! -e "$LIVE/remove" ] &&
  [ ! -e "$DIR/disable" ] && [ ! -e "$DIR/remove" ] &&
  [ -z "$(getprop sys.powerctl)" ] || return 1
  if [ "$DIR" = "$LIVE" ]; then [ ! -e "$LIVE/update" ] || return 1; fi
  return 0
}
monotime() {
  read -r up rest < /proc/uptime || return 1
  echo "${up%%.*}"
}
event() {
  if [ -f "$DIR/watch.log" ] && [ "$(wc -c < "$DIR/watch.log")" -gt 16384 ]; then
    mv -f "$DIR/watch.log" "$DIR/watch.old.log"
  fi
  echo "$(date '+%m-%d %T') $*" >> "$DIR/watch.log"
}
