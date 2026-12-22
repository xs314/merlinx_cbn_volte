#!/system/bin/sh
# All requests share a lock, including manual ones.
set -u
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1;; esac
DIR=$PWD
BB=/data/adb/ksu/bin/busybox
RP=/data/adb/ksu/bin/resetprop
FLAG=persist.vendor.mtk_dynamic_ims_switch
mode=${1:-check}
case "$mode" in watch|action|check) ;; *) exit 1;; esac
[ -x "$BB" ] && [ -x "$RP" ] && [ -r "$DIR/classes.dex" ] || exit 1
if [ "${2:-}" != locked ]; then
  exec "$BB" flock -n "$DIR/.lock" /system/bin/sh "$DIR/run.sh" "$mode" locked
fi
. "$DIR/common.sh"
log() {
  echo "$*"
  if [ "$mode" != watch ]; then echo "$(date '+%m-%d %T') $*" >> "$DIR/last.log"; fi
}
finish() {
  code=$1; shift; log "$*"
  if [ "$mode" = watch ]; then exit "$code"; fi
  case "$code" in 0|20) exit 0;; *) exit 1;; esac
}
if [ "$mode" != watch ]; then : > "$DIR/last.log"; fi
probe() {
  output=$(CLASSPATH="$DIR/classes.dex" /system/bin/timeout 8 /system/bin/app_process /system/bin Cbn "$1" 2>&1)
  rc=$?
  [ -z "$output" ] || log "$output"
  return "$rc"
}
state() {
  /system/bin/timeout 5 /system/bin/dumpsys telephony.registry | "$BB" awk '
    /^ *mCallState=/{if(!c++)call=$1}
    /^ *mDataConnectionState=/{if(!d++)data=$1}
    END{print call,data}'
}
known_sims() {
  case "$(getprop gsm.sim.operator.numeric)" in
    '46015,'|'46015,45400') return 0;;
    *) return 1;;
  esac
}
ready() {
  [ "$(getprop sys.boot_completed)" = 1 ] &&
  known_sims &&
  [ "$(settings get global airplane_mode_on)" = 0 ] &&
  [ "$(getprop gsm.operator.numeric | cut -d, -f1)" = 46015 ] &&
  [ "$(getprop gsm.network.type | cut -d, -f1)" = LTE ] &&
  [ "$(state)" = "mCallState=0 mDataConnectionState=2" ]
}
# Use boot-relative time. Record before enabling so an interrupted attempt is throttled too.
read_rate() {
  now=$(monotime) || return 1
  read -r bootid < /proc/sys/kernel/random/boot_id || return 1
  [ -n "$bootid" ] || return 1
  until_time=0; failures=0; halted=0
  if [ -s "$DIR/.rate" ]; then
    read -r prev limit errors paused < "$DIR/.rate" || return 1
    if [ "$prev" = "$bootid" ]; then
      case "$limit$errors$paused" in *[!0-9]*|'') return 1;; esac
      until_time=$limit; failures=$errors; halted=$paused
    fi
  fi
}
rate() {
  tick=$(monotime) || return 1
  echo "$bootid $((tick+$1)) $2 $3" > "$DIR/.rate.tmp" && mv -f "$DIR/.rate.tmp" "$DIR/.rate"
}
active || finish 12 "模块已停用或正在更新。"
[ "$(getprop ro.product.device)" = merlinx ] && [ "$(getprop ro.build.version.sdk)" = 33 ] || finish 12 "机型或系统不匹配。"
[ "$(getprop gsm.version.baseband | cut -d, -f1)" = MOLY.LR12A.R3.MP.V98.1.P24 ] || finish 12 "基带不匹配。"
read_rate || finish 12 "无法确认冷却状态。"
if [ "$mode" = watch ]; then
  [ "$halted" = 0 ] || finish 22 "本次开机暂停守护。"
  [ "$now" -ge "$until_time" ] || finish 14 "恢复冷却中。"
fi
ready || finish 12 "请确认 LTE 已连接且电话空闲。"
probe check
case $? in
  0) finish 0 "广电 IMS、语音和短信均已就绪，未改设置。";;
  10) ;;
  11) finish 11 "IMS 部分就绪，跳过。";;
  12) finish 12 "请检查卡序、仅 LTE、两卡通话及 Club 数据和漫游开关。";;
  *) finish 13 "读取状态失败，未改设置。";;
esac
[ "$mode" != check ] || finish 10 "当前未注册，仅检查。"
[ "$halted" = 0 ] || finish 22 "上次出现数据或开关异常，本次开机暂停恢复。"
[ "$now" -ge "$until_time" ] || finish 14 "恢复冷却中，请稍后检查。"
event "广电 IMS、语音与短信均不可用，等待自行注册 ($mode)"
if [ "$mode" = watch ]; then sleep 30; else sleep 3; fi
active && ready || finish 12 "网络或模块状态变化，未改设置。"
probe check
case $? in
  0) finish 0 "IMS 已自行恢复。";;
  10) ;;
  11) finish 11 "IMS 部分就绪，跳过。";;
  *) finish 12 "状态变化，已跳过。";;
esac
[ "$(getprop "$FLAG")" = 1 ] || finish 12 "动态 IMS 开关已变化。"
case "$(getprop vendor.ril.imsconfig.force.notify)" in ''|0) ;; *) finish 12 "其他 IMS 操作进行中。";; esac
before=$(getprop persist.vendor.mtk.volte.enable)
case "$before" in 0|1|2|3) ;; *) finish 12 "VoLTE 状态未知。";; esac
active && ready || finish 12 "不满足运行条件。"
restore() { "$RP" -n "$FLAG" 1 && [ "$(getprop "$FLAG")" = 1 ]; }
if [ "$failures" -eq 0 ]; then delay=900; else delay=1800; fi
rate "$delay" 1 0 || finish 12 "无法记录冷却时间，不发请求。"
event "向广电卡 1 请求启用 VoLTE ($mode)"
trap 'restore' EXIT
trap 'exit 1' HUP INT TERM
"$RP" -n "$FLAG" 0 && [ "$(getprop "$FLAG")" = 0 ] || finish 21 "临时设置失败。"
probe enable
request=$?
if ! restore; then
  rate 0 1 1
  event "开关恢复异常，已暂停自动恢复"
  finish 22 "开关恢复异常。"
fi
trap - EXIT HUP INT TERM
[ "$request" = 0 ] || finish 21 "请求未完成，进入冷却。"
lost=0
n=0
while [ "$n" -lt 12 ]; do
  n=$((n+1))
  sleep 2
  current=$(state)
  case "$current" in
    "mCallState=0 mDataConnectionState=2") lost=0;;
    "mCallState=0 mDataConnectionState=0"|"mCallState=0 mDataConnectionState=1") lost=$((lost+1));;
    *) finish 21 "状态变化，停止后续操作。";;
  esac
  if [ "$lost" -ge 4 ]; then
    rate 0 1 1
    event "数据连续中断，暂停自动恢复"
    if [ "$((before & 1))" = 0 ] && active; then
      probe rollback && event "已请求恢复卡 1 原 VoLTE 状态"
    fi
    finish 22 "数据连接中断，停止自动恢复。"
  fi
  if [ "$lost" = 0 ]; then
    probe check
    case $? in
      0) rate 300 0 0
         event "恢复成功，广电 IMS、语音、短信和数据均就绪"
         finish 20 "广电 IMS 已恢复。";;
      10|11) ;;
      *) finish 21 "状态变化，稍后检查。";;
    esac
  fi
done
finish 21 "未确认恢复，进入冷却。"
