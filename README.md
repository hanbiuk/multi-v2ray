# multi-v2ray（自包含安装脚本）

V2Ray/Xray 多用户管理脚本的**自包含版本**：原版运行时会从已失效的 `multi.netlify.com` 动态拉取辅助脚本，本版本已将全部依赖脚本内嵌到单个 `v2ray.sh` 中，安装时不再访问该域名。

其余联网点均为官方/公共/主流第三方来源（GitHub Releases、PyPI、系统包管理器、bootstrap.pypa.io、pool.ntp.org、EPEL/IUS、ipify），详见脚本内注释。

## 服务器上一键执行

在安装服务器的 **root** 用户下执行对应命令即可。

### 全新安装（中文版）

```bash
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) --zh
```

### 升级（保留现有配置）

```bash
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) -k
```

### 卸载

```bash
bash <(curl -sL https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh) --remove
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

## 离线执行（不依赖 GitHub raw）

如果需要先把脚本下载到本地再执行：

```bash
curl -sLO https://raw.githubusercontent.com/hanbiuk/multi-v2ray/main/v2ray.sh
chmod +x v2ray.sh
./v2ray.sh --zh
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
