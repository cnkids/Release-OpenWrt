#!/bin/bash
#
# Copyright (c) 2019-2020 P3TERX <https://p3terx.com>
#
# 说明：
# 此脚本在 feeds 更新和安装后执行（Load custom configuration 步骤）
# 用于修改源码、升级依赖、调整配置等
#

# ========== 1. 升级 Golang（确保 Xray-core 能编译） ==========
# 配置里是 GOTOOLCHAIN=local + GOENV=off，所以 golang feed 的版本必须
# >= 上游 go.mod 的 go 指令，否则直接报 "requires go >= x"。
# 分支号从 xray 上游 go.mod 自动推导（取 >= 要求的最低可用分支），
# xray bump 之后不用手改这里。
GO_FEED_URL=https://github.com/sbwml/packages_lang_golang
# 实际参与编译的是 feeds.conf 里靠前的同名包（packages feed 自带 xray-core，
# helloworld 的会被同名覆盖，所以优先读 packages 那份）
XRAY_MK=feeds/packages/net/xray-core/Makefile
[ -f "$XRAY_MK" ] || XRAY_MK=feeds/helloworld/xray-core/Makefile
XRAY_VER=$(sed -n 's/^PKG_VERSION:=//p' "$XRAY_MK" 2>/dev/null | head -1)
REQ_GO=$(curl -fsSL --max-time 20 "https://raw.githubusercontent.com/XTLS/Xray-core/v${XRAY_VER}/go.mod" 2>/dev/null \
         | sed -n 's/^go //p' | head -1)
REQ_MINOR=$(printf '%s' "$REQ_GO" | cut -d. -f2)
AVAIL=$(git ls-remote --heads "$GO_FEED_URL" 2>/dev/null \
        | sed -n 's#.*refs/heads/\([0-9][0-9]*\)\.x$#\1#p' | sort -n | uniq)
if [ -n "$REQ_MINOR" ] && [ -n "$AVAIL" ]; then
    PICK=$(printf '%s\n' "$AVAIL" | awk -v r="$REQ_MINOR" '$1+0 >= r+0' | head -1)
fi
if [ -z "${PICK:-}" ]; then
    PICK=$(printf '%s\n' "$AVAIL" | tail -1)
    echo "::warning::没能从上游推导 golang 分支（xray ${XRAY_VER:-未知}，要求 go ${REQ_GO:-未知}），退到可用的最高分支"
fi
PICK=${PICK:-27}
GOLANG_BRANCH="${PICK}.x"
echo "xray ${XRAY_VER:-未知} 要求 go ${REQ_GO:-未知} → golang feed 分支 $GOLANG_BRANCH"
rm -rf feeds/packages/lang/golang
git clone --depth 1 "$GO_FEED_URL" -b "$GOLANG_BRANCH" feeds/packages/lang/golang

# ========== 2. 修复 Samba36 配置（避免无效参数） ==========
sed -i 's/invalid/# invalid/g' package/network/services/samba36/files/smb.conf.template

# ========== 3. 修改固件版本号显示（自定义） ==========
modelmark=R`TZ=UTC-8 date +%Y-%m-%d -d +"0"days`' by JIA'
sed -i "s/DISTRIB_REVISION='R[0-9]*\.[0-9]*\.[0-9]*\.[0-9]*/DISTRIB_REVISION='$modelmark/g" ./package/lean/default-settings/files/zzz-default-settings

# ========== 4. 更换默认主题为 Argon（覆盖多种 LuCI 变体） ==========
sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci-light/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci-nginx/Makefile
sed -i 's/luci-theme-bootstrap/luci-theme-argon/g' feeds/luci/collections/luci-ssl-nginx/Makefile

# ========== 5. 移除不需要的默认应用（保留 helloworld） ==========
sed -i 's/luci-app-zerotier //g' target/linux/x86/Makefile
sed -i 's/luci-app-unblockmusic //g' target/linux/x86/Makefile
sed -i 's/luci-app-xlnetacc //g' target/linux/x86/Makefile
sed -i 's/luci-app-jd-dailybonus //g' target/linux/x86/Makefile
sed -i 's/luci-app-ipsec-vpnd //g' target/linux/x86/Makefile
sed -i 's/luci-app-adbyby-plus //g' target/linux/x86/Makefile
sed -i 's/luci-app-sfe //g' target/linux/x86/Makefile
sed -i 's/luci-app-uugamebooster//g' target/linux/x86/Makefile
sed -i 's/-luci-app-flowoffload//g' target/linux/x86/Makefile
sed -i 's/luci-app-samba4//g' target/linux/x86/Makefile
sed -i 's/autosamba//g' target/linux/x86/Makefile
sed -i 's/luci-i18n-samba4-zh-cn//g' target/linux/x86/Makefile
sed -i 's/samba4-libs//g' target/linux/x86/Makefile
sed -i 's/samba4-server//g' target/linux/x86/Makefile

# ========== 6. （可选）修正 amdgpu 驱动换行（建议注释掉，避免潜在问题） ==========
# sed -i 's/kmod-drm-amdgpu \\/kmod-drm-amdgpu/g' target/linux/x86/Makefile

exit 0
