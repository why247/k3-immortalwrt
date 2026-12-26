#!/bin/bash
set -e

# Nikki（mihomo）替代 HomeProxy（2026-12-26）：同速更省内存，配置与主路由 why.yaml 同源
# 官方 feed，跟随 main（nikki + luci-app-nikki + mihomo-meta）
grep -q 'OpenWrt-nikki' feeds.conf.default || \
	echo 'src-git nikki https://github.com/nikkinikki-org/OpenWrt-nikki.git;main' >> feeds.conf.default

# 更新 feeds
./scripts/feeds update -a
rm -rf package/luci-app-homeproxy package/sing-box
./scripts/feeds install -a

# K3 (BCM4709/Cortex-A9) 无 VFP/NEON, Go 必须软浮点, 否则 illegal instruction
# GOARM=7,softfloat：软浮点 + ARMv7 原生原子操作（比默认 GOARM=5 快）
MH_MK=$(ls feeds/nikki/mihomo-meta/Makefile 2>/dev/null)
[ -n "$MH_MK" ] || { echo "ERROR: mihomo-meta Makefile not found" >&2; exit 1; }
sed -i '/golang-package\.mk/a GO_ARM:=7,softfloat' "$MH_MK"
# 只用 redirect/TPROXY，不用 TUN：去掉 gvisor，体积和内存更小
sed -i 's/^GO_PKG_TAGS:=.*/GO_PKG_TAGS:=/' "$MH_MK"
grep -q '^GO_ARM:=7,softfloat' "$MH_MK" && grep -q '^GO_PKG_TAGS:=$' "$MH_MK" \
	&& echo "mihomo-meta: GO_ARM=7,softfloat, no gvisor" \
	|| { echo "ERROR: mihomo-meta Makefile patch failed" >&2; exit 1; }

# 验证中文包在 feeds 里存在
echo "Checking Chinese language packages in feeds..."
for pkg in luci-i18n-base-zh-cn luci-i18n-filemanager-zh-cn luci-i18n-nikki-zh-cn; do
  if ./scripts/feeds list -r luci 2>/dev/null | grep -q "^$pkg"; then
    echo "  ✓ $pkg found"
  else
    echo "  ✗ WARNING: $pkg NOT found in luci feed!" >&2
  fi
done

# K3 专用：移除所有 D-Link 设备（共3个）
BCM53XX_MK="target/linux/bcm53xx/image/Makefile"
if [ -f "$BCM53XX_MK" ]; then
  sed -i 's/^TARGET_DEVICES += dlink_dir-890l/# TARGET_DEVICES += dlink_dir-890l/' "$BCM53XX_MK"
  sed -i 's/^TARGET_DEVICES += dlink_dir-885l/# TARGET_DEVICES += dlink_dir-885l/' "$BCM53XX_MK"
  sed -i 's/^TARGET_DEVICES += dlink_dwl-8610ap/# TARGET_DEVICES += dlink_dwl-8610ap/' "$BCM53XX_MK"
  echo "D-Link devices removed"
fi
