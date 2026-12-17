# multi-v2ray（自包含安装脚本）

V2Ray/Xray 多用户管理脚本的**自包含版本**：原版运行时会从已失效的 `multi.netlify.com` 动态拉取辅助脚本，本版本已将全部依赖脚本内嵌到单个 `v2ray.sh` 中，安装时不再访问该域名。

其余联网点均为官方/公共/主流第三方来源（GitHub Releases、PyPI、系统包管理器、bootstrap.pypa.io、pool.ntp.org、EPEL/IUS、ipify），详见脚本内注释。

## 服务器上一键执行（root 用户）

### 大陆服务器（连不上 GitHub raw，推荐）

走 jsdelivr CDN，用**固定 commit hash** 而非 `@main`——`@main` 会被 CDN 长时间缓存，导致更新后拉到的还是旧脚本。当前脚本版本的 hash 为 `6b7b506178bd`：

```bash
# 全新安装（中文版）
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@e2c75f24f119/v2ray.sh) --zh

# 升级（保留现有配置）
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@e2c75f24f119/v2ray.sh) -k

# 卸载
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@e2c75f24f119/v2ray.sh) --remove
```

备用 CDN（jsdelivr 主域不可用时，同样用 hash）：

```bash
bash <(curl -sL https://fastly.jsdelivr.net/gh/hanbiuk/multi-v2ray@e2c75f24f119/v2ray.sh) --zh
```

### 能访问 GitHub 的服务器

```bash
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) --zh
```

## 脚本更新后如何取新的 hash

本仓库每次更新脚本，README 里的 hash 会同步更新。你也可以自行获取最新的 12 位 hash：

```bash
# 在能访问 GitHub API 的机器上执行
curl -s https://api.github.com/repos/hanbiuk/multi-v2ray/commits/main | grep -m1 '"sha"' | cut -d'"' -f4 | cut -c1-12
```

然后把上面命令里 `@6b7b506178bd` 换成新 hash 即可。

## 前置依赖

脚本需要 `curl`。若服务器未安装，请先执行：

```bash
# CentOS / RHEL
yum install -y curl

# Debian / Ubuntu
apt install -y curl
```

安装过程中脚本会通过系统包管理器安装 socat、cron、bash-completion 等依赖，并调用 GitHub Releases 下载 V2Ray/Xray 核心、通过 PyPI 安装 `v2ray_util`。这些步骤需要服务器能访问公网。

**兼容说明（Ubuntu 24.04+/Debian 12+ 等 PEP 668 环境）**：脚本已自动处理 `externally-managed-environment` 限制（`pip install` 加 `--break-system-packages` 并用清华源兜底），并会可靠建立 `v2ray` / `xray` 命令软链。

**注意**：脚本内的核心下载（go.sh → GitHub Releases）和 pip 安装（PyPI）仍走官方地址。若服务器对这些地址也有访问问题，需要先解决网络出口（配置代理或使用可达的网络环境），否则核心二进制和 Python 包会下载失败。

## 先下载到本地再执行（推荐用于排查问题）

```bash
curl -L --max-time 30 -o /tmp/v2ray.sh https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@e2c75f24f119/v2ray.sh
wc -c /tmp/v2ray.sh        # 应为 43759
grep -c break-system-packages /tmp/v2ray.sh   # 应为 2
bash -n /tmp/v2ray.sh      # 语法检查，无输出即为通过
bash /tmp/v2ray.sh --zh    # 安装
```

## 安装后管理

安装完成后，输入 `v2ray` 或 `xray` 进入管理菜单。常用命令：

```bash
v2ray info        # 查看配置（端口、UUID、分享链接）
v2ray add         # 新增端口组
v2ray del         # 删除端口组
v2ray status      # 查看运行状态
v2ray update      # 更新核心到最新版本
v2ray log         # 查看日志
v2ray --help      # 查看全部命令
```

## 说明

- 本脚本仅保留一个文件 `v2ray.sh`，所有辅助脚本以 heredoc 形式内嵌，运行时释放到临时目录并在退出时自动清理。
- 原始项目：https://github.com/Jrohy/multi-v2ray
