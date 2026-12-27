# fn-apps — 飞牛 fnOS 第三方应用集合

本仓库用于集中维护多个飞牛 fnOS 原生应用（`.fpk`），共用一套自包含打包、校验与 CI 发布基础设施。

## 应用列表

| 应用 | 目录 | 应用 ID (`appname`) | 架构 | 简介 |
| --- | --- | --- | --- | --- |
| **DUFS Plus** | [`apps/dufs-plus`](apps/dufs-plus/README.md) | `dufsplus` | `x86` / `arm` | 基于 dufs 的文件服务，默认开启 `--render-try-index`，带设置界面、统一网关与可选局域网直连 |

## 仓库结构

```
fn-apps/
├── apps/                       # 各个独立应用，每个子目录自成一体
│   └── dufs-plus/
│       ├── package/            # FPK 包骨架（manifest / app / cmd / config / wizard / 图标）
│       ├── tools/              # 应用专属脚本（如 bump.py / fetch-dufs.sh / versions.json）
│       ├── tests/              # 应用单元测试
│       ├── docs/               # 应用相关文档与验证清单
│       ├── build.sh            # 应用构建脚本（调用根目录 tools/package.py）
│       └── README.md           # 应用说明文档
├── tools/                      # 仓库共享构建工具
│   ├── package.py              # 通用 FPK 打包与审计器（支持 amd64 / arm64 / both / all）
│   └── common.sh               # 公共 shell 辅助函数（fnpack 路径解析）
├── .github/workflows/
│   └── fpk.yml                 # 多应用矩阵构建、单元测试与按标签发布 Release
├── build.sh                    # 根目录统一构建入口
├── build/                      # 构建缓存（gitignored，按 build/<app>/ 隔离）
└── dist/                       # 产物输出（gitignored，按 dist/<app>/ 隔离）
```

## 快速构建

```bash
# 查看所有可构建应用
./build.sh --list

# 构建指定应用（同时支持目录名 dufs-plus 或 manifest 中的 appname dufsplus）
./build.sh dufs-plus

# 透传参数给应用构建脚本
./build.sh dufs-plus --no-bump
./build.sh dufs-plus --app minor
./build.sh dufs-plus --fnpack /path/to/fnpack

# 构建全部应用
./build.sh --all
```

产物默认输出至 `dist/<app>/`（包含 `.fpk` 与 `.sha256`）。

## 运行测试

```bash
python3 -m unittest discover -s apps/dufs-plus/tests -v
```

## 发布流程（CI & Release）

推送符合 `<app>-v<version>` 格式的 Git 标签即可触发对应应用的自动构建、审计校验与 GitHub Release 发布（版本号必须与 `apps/<app>/package/manifest` 一致）：

```bash
git tag dufs-plus-v1.4.0
git push origin dufs-plus-v1.4.0
```

向 `main` 分支推送或提交 PR 时，CI 会自动扫描 `apps/*` 并对全部应用执行版本检查、单元测试、打包审计和产物上传。

## 新增应用规范

在 `apps/<new-app>/` 下创建新目录并遵循以下约定，即可自动接入根目录 `./build.sh` 与 CI 流水线：

1. `apps/<new-app>/package/`：标准 fnOS FPK 骨架（含 `manifest`、`ICON.PNG`、`ICON_256.PNG`、`cmd/`、`config/`、`app/`、`wizard/`）。
2. `apps/<new-app>/build.sh`（可执行）：
   - 引入仓库共享的 `tools/common.sh` 解析 `fnpack`；
   - 支持 `--no-bump` 与 `--fnpack` 参数；
   - 调用 `python3 "${REPO_ROOT}/tools/package.py"` 打包并将产物输出到 `${REPO_ROOT}/dist/<new-app>`；
   - 若应用包含原生二进制，按架构传入 `--arch both --overlay-amd64 ... --overlay-arm64 ...`；若为纯脚本/架构无关应用，可直接传入 `--arch all`。
3. `apps/<new-app>/README.md`：应用自身的功能说明、配置项与使用文档，并在本 README 的「应用列表」中登记。
4. `apps/<new-app>/tests/`（可选）：放入 `unittest` 测试文件，CI 会自动发现并执行。
5. `apps/<new-app>/tools/bump.py`（可选）：若需要版本联动校验，提供 `--show` 与 `--check` 子命令，CI 会自动执行。
