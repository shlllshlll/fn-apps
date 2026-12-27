#!/usr/bin/env bash
# 统一构建入口：调度 apps/<app>/build.sh。
#
# 用法：
#   ./build.sh <app> [构建参数...]     # 构建指定应用，例如 ./build.sh dufs-plus
#   ./build.sh --all [构建参数...]     # 依次构建 apps/ 下所有应用
#   ./build.sh --list                 # 列出仓库内所有可构建应用
#
# 常用透传参数（由各应用 build.sh 处理）：
#   --no-bump                         # 不碰版本号（CI 用）
#   --app minor|major                 # 推进应用逻辑版本再构建
#   --fnpack /path/to/fnpack          # 指定 fnpack（或设置环境变量 FNPACK_BIN）
#   --out /path/to/dist               # 自定义产物输出目录
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
APPS_DIR="${ROOT}/apps"

usage() {
  sed -n '2,13p' "$0"
}

list_apps() {
  local dir
  for dir in "${APPS_DIR}"/*; do
    [[ -d "$dir" && -f "${dir}/build.sh" ]] || continue
    basename "$dir"
  done
}

# 支持传目录名（如 dufs-plus）或 manifest 里的 appname（如 dufsplus）
resolve_app() {
  local query="$1"
  if [[ -d "${APPS_DIR}/${query}" && -f "${APPS_DIR}/${query}/build.sh" ]]; then
    echo "$query"
    return 0
  fi
  local dir manifest appname
  for dir in "${APPS_DIR}"/*; do
    manifest="${dir}/package/manifest"
    [[ -f "$manifest" && -f "${dir}/build.sh" ]] || continue
    appname="$(sed -nE 's/^appname[[:space:]]*=[[:space:]]*([^[:space:]]+).*/\1/p' "$manifest" | head -n 1)"
    if [[ "$appname" == "$query" ]]; then
      basename "$dir"
      return 0
    fi
  done
  return 1
}

if [[ $# -eq 0 ]]; then
  usage
  echo
  echo "可用应用："
  list_apps | sed 's/^/  - /'
  exit 2
fi

case "$1" in
  -h|--help)
    usage
    exit 0
    ;;
  --list)
    list_apps
    exit 0
    ;;
  --all)
    shift
    apps=()
    while IFS= read -r app; do
      [[ -n "$app" ]] && apps+=("$app")
    done < <(list_apps)
    if [[ "${#apps[@]}" -eq 0 ]]; then
      echo "apps/ 下没有找到可构建的应用" >&2
      exit 1
    fi
    for app in "${apps[@]}"; do
      echo "============================================================"
      echo "==> 构建应用：${app}"
      echo "============================================================"
      "${APPS_DIR}/${app}/build.sh" "$@"
    done
    ;;
  -*)
    echo "未知参数：$1" >&2
    usage >&2
    exit 2
    ;;
  *)
    query="$1"
    shift
    app="$(resolve_app "$query" || true)"
    if [[ -z "$app" ]]; then
      echo "找不到应用：${query}" >&2
      echo "可用应用：" >&2
      list_apps | sed 's/^/  - /' >&2
      exit 2
    fi
    exec "${APPS_DIR}/${app}/build.sh" "$@"
    ;;
esac
