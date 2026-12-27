#!/usr/bin/env bash
# DUFS Plus 一键构建：推进版本 → 取 dufs 二进制 → 校验 → 隔离 staging 打包 → 解包复核。
#
# 版本规则（详见 README）：fpk = <app.major>.<app.minor>.<patch>
#   - dufs 版本变了，patch 自动 +1
#   - 我们自己的逻辑变了，用 --app minor|major 推进前两位
#
# 用法（可从仓库根目录通过 ./build.sh dufs-plus 调用，也可直接运行本脚本）：
#   ./apps/dufs-plus/build.sh                    # 正常构建（自动跟随 dufs 版本）
#   ./apps/dufs-plus/build.sh --no-bump          # 不碰版本号（CI 用，避免在流水线里改文件）
#   ./apps/dufs-plus/build.sh --app minor        # 先推进逻辑小版本再构建
#   ./apps/dufs-plus/build.sh --fnpack /path     # 指定 fnpack（CI 用环境变量 FNPACK_BIN）
#   ./apps/dufs-plus/build.sh --out /path        # 自定义输出目录（默认 <repo>/dist/dufs-plus）
set -euo pipefail

APP_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APP_NAME="$(basename "$APP_DIR")"
REPO_ROOT="$(cd "${APP_DIR}/../.." && pwd)"
DIST="${REPO_ROOT}/dist/${APP_NAME}"

# shellcheck source=../../tools/common.sh
source "${REPO_ROOT}/tools/common.sh"

APP_BUMP=""
DO_BUMP=1
FNPACK_ARG=""
while [[ $# -gt 0 ]]; do
  case "$1" in
    --no-bump) DO_BUMP=0; shift ;;
    --app) APP_BUMP="${2:-}"; shift 2 ;;
    --fnpack) FNPACK_ARG="${2:-}"; shift 2 ;;
    --out) DIST="${2:-}"; shift 2 ;;
    -h|--help) sed -n '2,13p' "$0"; exit 0 ;;
    *) echo "未知参数：$1" >&2; exit 2 ;;
  esac
done

FNPACK="$(require_fnpack "$FNPACK_ARG")"

echo "==> 1/4 版本推进（fnpack: ${FNPACK}）"
if [[ "$DO_BUMP" == "1" ]]; then
  if [[ -n "$APP_BUMP" ]]; then
    python3 "${APP_DIR}/tools/bump.py" --app "$APP_BUMP"
  else
    python3 "${APP_DIR}/tools/bump.py" --sync
  fi
else
  echo "    已跳过（--no-bump），使用 manifest 现值"
fi
python3 "${APP_DIR}/tools/bump.py" --check

echo "==> 2/4 获取并校验 dufs 二进制"
"${APP_DIR}/tools/fetch-dufs.sh"

echo "==> 3/4 检查包内容"
for target in amd64 arm64; do
  [[ -x "${APP_DIR}/overlay-${target}/app/bin/dufs" ]] \
    || { echo "缺少 overlay-${target}/app/bin/dufs" >&2; exit 1; }
done
# 管理服务必须是纯脚本：一旦混进编译产物，就等于悄悄换了技术路线。
if find "${APP_DIR}/package/app/server" -type f ! -name '*.py' ! -name '*.html' | grep -q .; then
  echo "package/app/server 里出现了非脚本文件，请确认是否误引入二进制：" >&2
  find "${APP_DIR}/package/app/server" -type f ! -name '*.py' ! -name '*.html' >&2
  exit 1
fi
for f in "${APP_DIR}"/package/app/server/*.py; do
  python3 -c "import ast,sys; ast.parse(open(sys.argv[1]).read(), sys.argv[1])" "$f"
done
echo "    全部 Python 文件语法检查通过"

echo "==> 4/4 打包并审计（隔离 staging）"
python3 "${REPO_ROOT}/tools/package.py" \
  --project "${APP_DIR}/package" \
  --overlay-amd64 "${APP_DIR}/overlay-amd64" \
  --overlay-arm64 "${APP_DIR}/overlay-arm64" \
  --fnpack "$FNPACK" \
  --out "$DIST" \
  --arch both

echo
echo "==> 产物"
ls -lh "${DIST}"/*.fpk "${DIST}"/*.sha256
