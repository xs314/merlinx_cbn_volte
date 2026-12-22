#!/system/bin/sh
set -u
umask 077
case "$0" in */*) cd "${0%/*}" || exit 1;; esac
DIR=$PWD
BB=/data/adb/ksu/bin/busybox
if [ "${1:-}" != locked ]; then
  exec "$BB" flock -n "$DIR/.watch.lock" /system/bin/sh "$DIR/watch.sh" locked
fi
. "$DIR/common.sh"
active || exit 0
[ "$(getprop ro.product.device)" = merlinx ] && [ "$(getprop ro.build.version.sdk)" = 33 ] || exit 1
echo $$ > "$DIR/watch.pid"
trap 'rm -f "$DIR/watch.pid"' EXIT
trap 'exit 0' HUP INT TERM
event "守护启动 v1.2.0"
next=0
last_ril=
last_result=
while active; do
  if [ "$(getprop sys.boot_completed)" = 1 ]; then
    now=$(monotime) || exit 1
    ril=$("$BB" pidof mtkfusionrild 2>/dev/null)
    if [ -n "$ril" ] && [ "$ril" != "$last_ril" ]; then
      if [ -n "$last_ril" ]; then event "检测到联发科无线服务进程更换"; fi
      last_ril=$ril
      next=0
    fi
    flag=$(getprop persist.vendor.mtk.volte.enable)
    case "$flag" in 0|2) need=1;; *) need=0;; esac
    if [ "$now" -ge "$next" ] || [ "$need" = 1 ]; then
      case "$(getprop gsm.sim.operator.numeric)" in
        '46015,'|'46015,45400')
          if [ -n "$ril" ] && [ "$(getprop gsm.operator.numeric | cut -d, -f1)" = 46015 ]; then
            /system/bin/sh "$DIR/run.sh" watch >/dev/null 2>&1
            rc=$?
            case "$rc" in
              0) result="广电 IMS、语音及短信就绪";;
              11) result="部分能力就绪，等待系统处理";;
              12) result="未满足保护条件，等待下一轮";;
              14) result="恢复冷却中";;
              20) result="广电 IMS、语音及短信已恢复";;
              21) result="恢复未确认，已延长重试间隔";;
              22) result="发生数据中断或还原异常，本次开机暂停自动恢复";;
              *) result="检查暂不可用，本轮跳过";;
            esac
            if [ "$last_result" != "$result" ]; then event "$result"; last_result=$result; fi
            if [ "$rc" = 22 ]; then exit 1; fi
            next=$(( $(monotime) + 120 ))
          fi;;
      esac
    fi
  fi
  sleep 30
done
if [ -d "$DIR" ]; then event "已停用、移除或更新，守护退出"; fi
