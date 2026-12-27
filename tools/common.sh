#!/usr/bin/env bash
# 仓库公共辅助函数，供根目录 build.sh 及各 apps/<app>/build.sh 引入。

# 查找可用的 fnpack：显式参数 > FNPACK_BIN > PATH > 本机 skill 缓存
resolve_fnpack() {
  local explicit="${1:-}"
  if [[ -n "$explicit" ]]; then echo "$explicit"; return 0; fi
  if [[ -n "${FNPACK_BIN:-}" ]]; then echo "$FNPACK_BIN"; return 0; fi
  if command -v fnpack >/dev/null 2>&1; then command -v fnpack; return 0; fi
  local cached
  cached="$(ls -1 "${HOME}/.cache/fn-fpk-builder-skill/fnpack/1.2.3"/*/fnpack 2>/dev/null | head -n 1 || true)"
  if [[ -n "$cached" ]]; then echo "$cached"; return 0; fi
  return 1
}

require_fnpack() {
  local fnpack
  fnpack="$(resolve_fnpack "${1:-}" || true)"
  if [[ -z "$fnpack" || ! -x "$fnpack" ]]; then
    cat >&2 <<'MSG'
找不到可用的 fnpack（1.2.3）。三种任选：
  1) 装 fn-fpk-builder-skill 后跑 python3 <skill>/scripts/fpk.py toolchain --install
  2) 下载官方二进制后用 --fnpack 指定
  3) 设置环境变量 FNPACK_BIN
MSG
    return 2
  fi
  echo "$fnpack"
}
