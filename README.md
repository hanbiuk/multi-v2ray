# multi-v2ray（自包含安装脚本）

V2Ray/Xray 多用户管理脚本的**自包含版本**：原版运行时会从已失效的 `multi.netlify.com` 动态拉取辅助脚本，本版本已将全部依赖脚本内嵌到单个 `v2ray.sh` 中，安装时不再访问该域名。

其余联网点均为官方/公共/主流第三方来源（GitHub Releases、PyPI、系统包管理器、bootstrap.pypa.io、pool.ntp.org、EPEL/IUS、ipify），详见脚本内注释。

## 服务器上一键执行（root 用户）

如果你的服务器**能访问 GitHub**，用 GitHub 原地址：

```bash
# 全新安装（中文版）
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) --zh

# 升级（保留现有配置）
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) -k

# 卸载
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) --remove
```

如果你的服务器**在中国大陆、连不上 GitHub raw**（TLS 连接被重置），改用下面的 **jsdelivr CDN 镜像**（实测可用，脚本内容与 GitHub 完全一致）：

```bash
# 全新安装（中文版）
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@main/v2ray.sh) --zh

# 升级（保留现有配置）
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@main/v2ray.sh) -k

# 卸载
bash <(curl -sL https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@main/v2ray.sh) --remove
```

备用镜像（jsdelivr 不可用时可试）：

```bash
bash <(curl -sL https://fastly.jsdelivr.net/gh/hanbiuk/multi-v2ray@main/v2ray.sh) --zh
```

## 前置依赖

脚本需要 `curl`。若服务器未安装，请先执行：

```bash
# CentOS / RHEL
yum install -y curl

# Debian / Ubuntu
apt install -y curl
```

安装过程中脚本会通过系统包管理器安装 socat、cron、bash-completion 等依赖，并调用 GitHub Releases 下载 V2Ray/Xray 核心、通过 PyPI 安装 `v2ray_util`。这些步骤需要服务器能访问公网。

**注意**：脚本内的核心下载（go.sh → GitHub Releases）和 pip 安装（PyPI）仍走 GitHub/PyPI 官方地址。若你的服务器对这些地址也有访问问题，需要先解决网络出口（配置代理或使用可达的网络环境），否则核心二进制和 Python 包会下载失败。

## 先下载到本地再执行（推荐用于排查问题）

这样可以看到完整下载和执行过程，便于定位失败原因：

```bash
curl -L --max-time 30 -o /tmp/v2ray.sh https://cdn.jsdelivr.net/gh/hanbiuk/multi-v2ray@main/v2ray.sh
wc -c /tmp/v2ray.sh        # 应为 32253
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
