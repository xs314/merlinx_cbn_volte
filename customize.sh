#!/system/bin/sh
[ "$(getprop ro.product.device)" = merlinx ] && [ "$(getprop ro.build.version.sdk)" = 33 ] || abort "仅支持 merlinx Android 13"
[ "$(getprop gsm.version.baseband | cut -d, -f1)" = MOLY.LR12A.R3.MP.V98.1.P24 ] || abort "基带版本不匹配"
[ -x /data/adb/ksu/bin/resetprop ] && [ -x /data/adb/ksu/bin/busybox ] || abort "未找到 KernelSU Next 工具"
ui_print "安装广电 VoLTE 恢复模块。安装过程不改网络。"
ui_print "运行期间仅在广电单卡或原广电 + Club 双卡符合保护条件时尝试。"
set_perm_recursive "$MODPATH" 0 0 0755 0644
for script in service.sh action.sh run.sh watch.sh common.sh; do
  set_perm "$MODPATH/$script" 0 0 0755
done
set_perm "$MODPATH/classes.dex" 0 0 0400
