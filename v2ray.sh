#!/bin/bash
# Author: Jrohy
# github: https://github.com/Jrohy/multi-v2ray
# 自包含版本：go.sh / python3-install / clean_iptables / util.cfg / completion 已全部内嵌
# 安装时不再访问 netlify 域名；v2ray 核心仍从 GitHub Releases、v2ray_util 仍从 PyPI 下载

#记录最开始运行脚本的路径
begin_path=$(pwd)

#安装方式, 0为全新安装, 1为保留v2ray配置更新
install_way=0

#定义操作变量, 0为否, 1为是
help=0

remove=0

chinese=0

util_path="/etc/v2ray_util/util.cfg"

# ---- 内嵌依赖释放目录：全程不访问 netlify 域名 ----
embed_dir="/tmp/.v2ray_embed_$$"
go_sh="$embed_dir/go.sh"
py3_sh="$embed_dir/python3_install.sh"
clean_iptables_sh="$embed_dir/clean_iptables.sh"
xray_shim="$embed_dir/xray"

#Centos 临时取消别名
[[ -f /etc/redhat-release && -z $(echo $SHELL|grep zsh) ]] && unalias -a

[[ -z $(echo $SHELL|grep zsh) ]] && env_file=".bashrc" || env_file=".zshrc"

#######color code########
red="31m"
green="32m"
yellow="33m"
blue="36m"
fuchsia="35m"

colorEcho(){
    color=$1
    echo -e "\033[${color}${@:2}\033[0m"
}

write_embedded_files(){
    mkdir -p "$embed_dir"
    cat > "$go_sh" <<'_V2_GO_EOF_'
#!/bin/bash

# This file is accessible as https://multi.netlify.app/go.sh

# If not specify, default meaning of return value:
# 0: Success
# 1: System error
# 2: Application error
# 3: Network error

# CLI arguments
proxy=''
help=''
force=''
check=''
remove=''
version=''
vsrc_root='/tmp/v2ray'
extract_only=''
local=''
local_install=''
error_if_uptodate=''

cur_ver=""
new_ver=""
zipfile="/tmp/v2ray/v2ray.zip"
v2ray_running=0

cmd_install=""
cmd_update=""
software_updated=0
key="V2Ray"
key_lower="v2ray"
repos="v2fly/v2ray-core"

systemctl_cmd=$(command -v systemctl 2>/dev/null)

#######color code########
red="31m"      # Error message
green="32m"    # Success message
yellow="33m"   # Warning message
blue="36m"     # Info message

xray_set(){
    key="Xray"
    key_lower="xray"
    repos="XTLS/Xray-core"
    vsrc_root='/tmp/xray'
    zipfile="/tmp/xray/xray.zip"
}

#########################
while [[ $# > 0 ]]; do
    case "$1" in
        -p|--proxy)
        proxy="-x ${2}"
        shift # past argument
        ;;
        -h|--help)
        help="1"
        ;;
        -f|--force)
        force="1"
        ;;
        -c|--check)
        check="1"
        ;;
        -x|--xray)
        xray_set
        ;;
        --remove)
        remove="1"
        ;;
        --version)
        version="$2"
        shift
        ;;
        --extract)
        vsrc_root="$2"
        shift
        ;;
        --extractonly)
        extract_only="1"
        ;;
        -l|--local)
        local="$2"
        local_install="1"
        shift
        ;;
        --errifuptodate)
        error_if_uptodate="1"
        ;;
        *)
                # unknown option
        ;;
    esac
    shift # past argument or value
done

###############################
colorEcho(){
    echo -e "\033[${1}${@:2}\033[0m" 1>& 2
}

archAffix(){
    case "$(uname -m)" in
      'i386' | 'i686')
        machine='32'
        ;;
      'amd64' | 'x86_64')
        machine='64'
        ;;
      'armv5tel')
        machine='arm32-v5'
        ;;
      'armv6l')
        machine='arm32-v6'
        grep Features /proc/cpuinfo | grep -qw 'vfp' || machine='arm32-v5'
        ;;
      'armv7' | 'armv7l')
        machine='arm32-v7a'
        grep Features /proc/cpuinfo | grep -qw 'vfp' || machine='arm32-v5'
        ;;
      'armv8' | 'aarch64')
        machine='arm64-v8a'
        ;;
      'mips')
        machine='mips32'
        ;;
      'mipsle')
        machine='mips32le'
        ;;
      'mips64')
        machine='mips64'
        ;;
      'mips64le')
        machine='mips64le'
        ;;
      'ppc64')
        machine='ppc64'
        ;;
      'ppc64le')
        machine='ppc64le'
        ;;
      'riscv64')
        machine='riscv64'
        ;;
      's390x')
        machine='s390x'
        ;;
        *)
        echo "error: The architecture is not supported."
        exit 1
        ;;
    esac

	return 0
}

zipRoot() {
    unzip -lqq "$1" | awk -e '
        NR == 1 {
            prefix = $4;
        }
        NR != 1 {
            prefix_len = length(prefix);
            cur_len = length($4);

            for (len = prefix_len < cur_len ? prefix_len : cur_len; len >= 1; len -= 1) {
                sub_prefix = substr(prefix, 1, len);
                sub_cur = substr($4, 1, len);

                if (sub_prefix == sub_cur) {
                    prefix = sub_prefix;
                    break;
                }
            }

            if (len == 0) {
                prefix = "";
                nextfile;
            }
        }
        END {
            print prefix;
        }
    '
}

downloadV2Ray(){
    rm -rf /tmp/$key_lower
    mkdir -p /tmp/$key_lower
    local pack_name=$key_lower
    [[ $key == "Xray" ]] && pack_name=$key
    download_link="https://github.com/$repos/releases/download/${new_ver}/${pack_name}-linux-${machine}.zip"
    colorEcho ${blue} "Downloading $key: ${download_link}"
    curl ${proxy} -L -H "Cache-Control: no-cache" -o ${zipfile} ${download_link}
    if [ $? != 0 ];then
        colorEcho ${red} "Failed to download! Please check your network or try again."
        return 3
    fi
    return 0
}

installSoftware(){
    component=$1
    if [[ -n `command -v $component` ]]; then
        return 0
    fi

    getPMT
    if [[ $? -eq 1 ]]; then
        colorEcho ${red} "The system package manager tool isn't APT or YUM, please install ${component} manually."
        return 1
    fi
    if [[ $software_updated -eq 0 ]]; then
        colorEcho ${blue} "Updating software repo"
        $cmd_update
        software_updated=1
    fi

    colorEcho ${blue} "Installing ${component}"
    $cmd_install $component
    if [[ $? -ne 0 ]]; then
        colorEcho ${red} "Failed to install ${component}. Please install it manually."
        return 1
    fi
    return 0
}

# return 1: not apt, yum, or zypper
getPMT(){
    if [[ -n `command -v apt-get` ]];then
        cmd_install="apt-get -y -qq install"
        cmd_update="apt-get -qq update"
    elif [[ -n `command -v yum` ]]; then
        cmd_install="yum -y -q install"
        cmd_update="yum -q makecache"
    elif [[ -n `command -v zypper` ]]; then
        cmd_install="zypper -y install"
        cmd_update="zypper ref"
    else
        return 1
    fi
    return 0
}

normalizeVersion() {
    if [ -n "$1" ]; then
        case "$1" in
            v*)
                echo "$1"
            ;;
            *)
                echo "v$1"
            ;;
        esac
    else
        echo ""
    fi
}

# 1: new V2Ray. 0: no. 2: not installed. 3: check failed. 4: don't check.
getVersion(){
    if [[ -n "$version" ]]; then
        new_ver="$(normalizeVersion "$version")"
        return 4
    else
        ver="$(/usr/bin/$key_lower/$key_lower -version 2>/dev/null)"
        [[ -z $ver ]] && ver="$(/usr/bin/$key_lower/$key_lower version 2>/dev/null)"
        retval=$?
        cur_ver="$(normalizeVersion "$(echo "$ver" | head -n 1 | cut -d " " -f2)")"
        tag_url="https://api.github.com/repos/$repos/releases/latest"
        new_ver="$(normalizeVersion "$(curl ${proxy} -H "Accept: application/json" -H "User-Agent: Mozilla/5.0 (X11; Linux x86_64; rv:74.0) Gecko/20100101 Firefox/74.0" -s "${tag_url}" --connect-timeout 10| grep 'tag_name' | cut -d\" -f4)")"

        if [[ $? -ne 0 ]] || [[ $new_ver == "" ]]; then
            colorEcho ${red} "Failed to fetch release information. Please check your network or try again."
            return 3
        elif [[ $retval -ne 0 ]];then
            return 2
        elif [[ $new_ver != $cur_ver ]];then
            return 1
        fi
        return 0
    fi
}

stopV2ray(){
    colorEcho ${blue} "Shutting down $key service."
    if [[ -n "${systemctl_cmd}" ]] || [[ -f "/lib/systemd/system/$key_lower.service" ]] || [[ -f "/etc/systemd/system/$key_lower.service" ]]; then
        ${systemctl_cmd} stop $key_lower
    fi
    if [[ $? -ne 0 ]]; then
        colorEcho ${yellow} "Failed to shutdown $key service."
        return 2
    fi
    return 0
}

startV2ray(){
    if [ -n "${systemctl_cmd}" ] && [[ -f "/lib/systemd/system/$key_lower.service" || -f "/etc/systemd/system/$key_lower.service" ]]; then
        ${systemctl_cmd} start $key_lower
    fi
    if [[ $? -ne 0 ]]; then
        colorEcho ${yellow} "Failed to start $key service."
        return 2
    fi
    return 0
}

installV2Ray(){
    # Install $key binary to /usr/bin/$key_lower
    if [[ $key == "V2Ray" && `unzip -l $1|grep v2ctl` ]];then
        unzip_param="$2v2ctl"
        chmod_param="/usr/bin/$key_lower/v2ctl"
    fi
    mkdir -p /etc/$key_lower /var/log/$key_lower && \
    unzip -oj "$1" "$2${key_lower}" "$2geoip.dat" "$2geosite.dat" $unzip_param -d /usr/bin/$key_lower && \
    chmod +x /usr/bin/$key_lower/$key_lower $chmod_param || {
        colorEcho ${red} "Failed to copy $key binary and resources."
        return 1
    }

    # Install V2Ray server config to /etc/v2ray
    if [ ! -f /etc/$key_lower/config.json ]; then
        local port="$(($RANDOM + 10000))"
        local uuid="$(cat '/proc/sys/kernel/random/uuid')"

        if [[ $key == "Xray" ]];then
            cat > /etc/$key_lower/config.json <<EOF
{
  "inbounds": [{
    "port": 10086,
    "protocol": "vmess",
    "settings": {
      "clients": [
        {
          "id": "23ad6b10-8d1a-40f7-8ad0-e3e35cd38297",
          "level": 1,
          "alterId": 64
        }
      ]
    }
  }],
  "outbounds": [{
    "protocol": "freedom",
    "settings": {}
  },{
    "protocol": "blackhole",
    "settings": {},
    "tag": "blocked"
  }],
  "routing": {
    "rules": [
      {
        "type": "field",
        "ip": ["geoip:private"],
        "outboundTag": "blocked"
      }
    ]
  }
}
EOF
            sed -i "s/10086/${port}/g; s/23ad6b10-8d1a-40f7-8ad0-e3e35cd38297/${uuid}/g;" /etc/$key_lower/config.json
        else
            unzip -pq "$1" "$2vpoint_vmess_freedom.json" | \
            sed -e "s/10086/${port}/g; s/23ad6b10-8d1a-40f7-8ad0-e3e35cd38297/${uuid}/g;" - > \
            /etc/$key_lower/config.json || {
                colorEcho ${yellow} "Failed to create $key configuration file. Please create it manually."
                return 1
            }
        fi

        colorEcho ${blue} "port:${port}"
        colorEcho ${blue} "uuid:${uuid}"
    fi
}


installInitScript(){
    if [[ -e /.dockerenv ]]; then
        if [[ $key_lower == "v2ray" ]];then
            if [[ ${new_ver} =~ "v4" ]];then
                sed -i "s/run -c/-config/g" /root/run.sh
            else
                sed -i "s/-config/run -c/g" /root/run.sh
            fi
        fi
        return
    fi
    if [[ ! -f "/etc/systemd/system/$key_lower.service" && ! -f "/lib/systemd/system/$key_lower.service" ]]; then
        cat > /etc/systemd/system/$key_lower.service <<EOF
[Unit]
Description=${key} Service
After=network.target nss-lookup.target

[Service]
Type=simple
User=root
CapabilityBoundingSet=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE
NoNewPrivileges=true
ExecStart=/usr/bin/$key_lower/$key_lower run -c /etc/$key_lower/config.json
Restart=on-failure

[Install]
WantedBy=multi-user.target
EOF
        systemctl enable $key_lower.service
    fi
    if [[ $key_lower == "v2ray" ]];then
        local modify_service=0
        local check_run="`cat /etc/systemd/system/$key_lower.service|grep ExecStart|grep run`"
        if [[ ${new_ver} =~ "v4" ]];then
            if [[ $check_run ]];then
                modify_service=1
                sed -i "s?^ExecStart.*?ExecStart=/usr/bin/$key_lower/$key_lower -config /etc/$key_lower/config.json?g" /etc/systemd/system/$key_lower.service
            fi
        elif [[ -z $check_run ]];then
            modify_service=1
            sed -i "s?^ExecStart.*?ExecStart=/usr/bin/$key_lower/$key_lower run -c /etc/$key_lower/config.json?g" /etc/systemd/system/$key_lower.service
        fi
        if [[ $modify_service == 1 ]];then
            systemctl daemon-reload
            systemctl restart $key_lower
        fi
    fi
}

Help(){
  cat - 1>& 2 << EOF
./go.sh [-h] [-c] [--remove] [-p proxy] [-f] [--version vx.y.z] [-l file] [-x]
  -h, --help            Show help
  -p, --proxy           To download through a proxy server, use -p socks5://127.0.0.1:1080 or -p http://127.0.0.1:3128 etc
  -f, --force           Force install
      --version         Install a particular version, use --version v3.15
  -l, --local           Install from a local file
      --remove          Remove installed V2Ray/Xray
  -x, --xray            Xray mod
  -c, --check           Check for update
EOF
}

remove(){
    if [[ -n "${systemctl_cmd}" ]] && [[ -f "/etc/systemd/system/$key_lower.service" ]];then
        if pgrep "$key_lower" > /dev/null ; then
            stopV2ray
        fi
        systemctl disable $key_lower.service
        rm -rf "/usr/bin/$key_lower" "/etc/systemd/system/$key_lower.service"
        if [[ $? -ne 0 ]]; then
            colorEcho ${red} "Failed to remove $key."
            return 0
        else
            colorEcho ${green} "Removed $key successfully."
            colorEcho ${blue} "If necessary, please remove configuration file and log file manually."
            return 0
        fi
    elif [[ -n "${systemctl_cmd}" ]] && [[ -f "/lib/systemd/system/$key_lower.service" ]];then
        if pgrep "$key_lower" > /dev/null ; then
            stopV2ray
        fi
        systemctl disable $key_lower.service
        rm -rf "/usr/bin/$key_lower" "/lib/systemd/system/$key_lower.service"
        if [[ $? -ne 0 ]]; then
            colorEcho ${red} "Failed to remove $key."
            return 0
        else
            colorEcho ${green} "Removed $key successfully."
            colorEcho ${blue} "If necessary, please remove configuration file and log file manually."
            return 0
        fi
    else
        colorEcho ${yellow} "$key not found."
        return 0
    fi
}

checkUpdate(){
    echo "Checking for update."
    version=""
    getVersion
    retval="$?"
    if [[ $retval -eq 1 ]]; then
        colorEcho ${blue} "Found new version ${new_ver} for $key.(Current version:$cur_ver)"
    elif [[ $retval -eq 0 ]]; then
        colorEcho ${blue} "No new version. Current version is ${new_ver}."
    elif [[ $retval -eq 2 ]]; then
        colorEcho ${yellow} "No $key installed."
        colorEcho ${blue} "The newest version for $key is ${new_ver}."
    fi
    return 0
}

main(){
    #helping information
    [[ "$help" == "1" ]] && Help && return
    [[ "$check" == "1" ]] && checkUpdate && return
    [[ "$remove" == "1" ]] && remove && return

    local arch=$(uname -m)
    archAffix

    # extract local file
    if [[ $local_install -eq 1 ]]; then
        colorEcho ${yellow} "Installing $key via local file. Please make sure the file is a valid $key package, as we are not able to determine that."
        new_ver=local
        rm -rf /tmp/$key_lower
        zipfile="$local"
    else
        # download via network and extract
        installSoftware "curl" || return $?
        getVersion
        retval="$?"
        if [[ $retval == 0 ]] && [[ "$force" != "1" ]]; then
            colorEcho ${blue} "Latest version ${cur_ver} is already installed."
            if [ -n "${error_if_uptodate}" ]; then
              return 10
            fi
            return
        elif [[ $retval == 3 ]]; then
            return 3
        else
            colorEcho ${blue} "Installing $key ${new_ver} on ${arch}"
            downloadV2Ray || return $?
        fi
    fi

    local ziproot="$(zipRoot "${zipfile}")"
    installSoftware unzip || return $?

    if [ -n "${extract_only}" ]; then
        colorEcho ${blue} "Extracting $key package to ${vsrc_root}."

        if unzip -o "${zipfile}" -d ${vsrc_root}; then
            colorEcho ${green} "$key extracted to ${vsrc_root%/}${ziproot:+/${ziproot%/}}, and exiting..."
            return 0
        else
            colorEcho ${red} "Failed to extract $key."
            return 2
        fi
    fi

    if pgrep "$key_lower" > /dev/null ; then
        v2ray_running=1
        stopV2ray
    fi
    installV2Ray "${zipfile}" "${ziproot}" || return $?
    installInitScript "${zipfile}" "${ziproot}" || return $?
    if [[ ${v2ray_running} -eq 1 ]];then
        colorEcho ${blue} "Restarting $key service."
        startV2ray
    fi
    colorEcho ${green} "$key ${new_ver} is installed."
    rm -rf /tmp/$key_lower
    return 0
}

main
_V2_GO_EOF_
    cat > "$py3_sh" <<'_V2_PY3_EOF_'
#!/bin/bash
# Author: Jrohy
# Github: https://github.com/Jrohy/python3-install

latest=0

no_pip=0

config_param=""

install_version=""

origin_path=$(pwd)

openssl_version="1.1.1o"

# cancel centos alias
[[ -f /etc/redhat-release ]] && unalias -a

#######color code########
red="31m"
green="32m"
yellow="33m"
blue="36m"
fuchsia="35m"

color_echo(){
    echo -e "\033[$1${@:2}\033[0m"
}

#######get params#########
while [[ $# > 0 ]];do
    KEY="$1"
    case $KEY in
        --nopip)
        no_pip=1
        color_echo $blue "only install python3..\n"
        ;;
        --latest)
        latest=1
        ;;
        -v|--version)
        install_version="$2"
        echo -e "prepare install python $(color_echo ${blue} $install_version)..\n"
        shift
        ;;
        *)
        config_param=$config_param" $KEY"
        ;;
    esac
    shift # past argument or value
done
if [[ $latest == 1 || $install_version ]];then
    [[ $config_param ]] && echo "python3 compile command: `color_echo $blue ./configure $config_param`"
fi
#############################

check_sys() {
    # check root user
    [ $(id -u) != "0" ] && { color_echo ${red} "Error: You must be root to run this script"; exit 1; }

    if [[ `command -v apt-get` ]];then
        package_manager='apt-get'
    elif [[ `command -v dnf` ]];then
        package_manager='dnf'
    elif [[ `command -v yum` ]];then
        package_manager='yum'
    else
        color_echo $red "Not support OS!"
        exit 1
    fi

    # 缺失/usr/local/bin路径时自动添加
    [[ -z `echo $PATH|grep /usr/local/bin` ]] && { echo 'export PATH=$PATH:/usr/local/bin' >> /etc/bashrc; source /etc/bashrc; }
}

common_dependent(){
    [[ $package_manager == 'apt-get' ]] && ${package_manager} update -y
    ${package_manager} install wget -y
}

compile_dependent(){
    if [[ ${package_manager} == 'yum' || ${package_manager} == 'dnf' ]];then
        ${package_manager} groupinstall -y "Development tools"
        ${package_manager} install -y tk-devel xz-devel gdbm-devel sqlite-devel bzip2-devel readline-devel zlib-devel openssl-devel libffi-devel
    else
        ${package_manager} install -y build-essential
        ${package_manager} install -y uuid-dev tk-dev liblzma-dev libgdbm-dev libsqlite3-dev libbz2-dev libreadline-dev zlib1g-dev libncursesw5-dev libssl-dev libffi-dev
    fi
}

download_package(){
    cd $origin_path
    [[ $latest == 1 ]] && install_version=`curl -s https://www.python.org/|grep "downloads/release/"|egrep -o "Python [[:digit:]]+\.[[:digit:]]+\.[[:digit:]]"|sed s/"Python "//g`
    python_package="Python-$install_version.tgz"
    while :
    do
        if [[ ! -e $python_package ]];then
            wget https://www.python.org/ftp/python/$install_version/$python_package
            if [[ $? != 0 ]];then
                color_echo ${red} "Fail download $python_package version python!"
                exit 1
            fi
        fi
        tar xzvf $python_package
        if [[ $? == 0 ]];then
            break
        else
            rm -rf $python_package Python-$install_version
        fi
    done
    cd Python-$install_version
}

update_openssl(){
    cd $origin_path
    local version=$1
    wget --no-check-certificate https://www.openssl.org/source/openssl-$version.tar.gz
    tar xzvf openssl-$version.tar.gz
    cd openssl-$version
    ./config --prefix=/usr/local/openssl shared zlib
    make && make install
    mv -f /usr/bin/openssl /usr/bin/openssl.old
    mv -f /usr/include/openssl /usr/include/openssl.old
    ln -s /usr/local/openssl/bin/openssl /usr/bin/openssl
    ln -s /usr/local/openssl/include/openssl /usr/include/openssl
    echo "/usr/local/openssl/lib">>/etc/ld.so.conf
    ldconfig

    cd $origin_path && rm -rf openssl-$version*
}

# compile install python3
compileInstall(){
    compile_dependent

    local local_ssl_version=$(openssl version|awk '{print $2}'|tr -cd '[0-9]')

    if [[ $local_ssl_version -le 101 ]] || ([[ $latest == 1 ]] && [[ $local_ssl_version -lt 111 ]]);then
        update_openssl $openssl_version
        echo "export LD_LIBRARY_PATH=$LD_LIBRARY_PATH:/usr/local/openssl/lib" >> $HOME/.bashrc
        source $HOME/.bashrc
        download_package
        ./configure --with-openssl=/usr/local/openssl $config_param
        make && make install
    else
        download_package
        ./configure $config_param
        make && make install
    fi

    cd $origin_path && rm -rf Python-$install_version*
}

#online install python3
web_install(){
    if [[ ${package_manager} == 'yum' || ${package_manager} == 'dnf' ]];then
        if ! type python3 >/dev/null 2>&1;then
            if [[ ${package_manager} == 'yum' ]];then
                ${package_manager} install epel-release -y
                ${package_manager} install https://repo.ius.io/ius-release-el7.rpm -y
                ${package_manager} install python36u -y
                [[ ! -e /bin/python3 ]] && ln -s /bin/python3.6 /bin/python3
            elif [[ ${package_manager} == 'dnf' ]];then
                ${package_manager} install python3 -y
            fi
        fi
    else
        if ! type python3 >/dev/null 2>&1;then
            ${package_manager} install python3 -y
        fi
        ${package_manager} install python3-distutils -y >/dev/null 2>&1
    fi
}

pip_install(){
    [[ $no_pip == 1 ]] && return
    [[ -n `command -v pip` ]] && return
    py3_version=`python3 -V|tr -cd '[0-9.]'|cut -d. -f2`
    if [[ $py3_version > 6 ]];then
        python3 <(curl -sL https://bootstrap.pypa.io/get-pip.py)
    elif [[ $py3_version == 6 ]];then
        python3 <(curl -sL https://bootstrap.pypa.io/pip/3.6/get-pip.py)
    else
        if [[ -z `command -v pip` ]];then
            if [[ ${package_manager} == 'apt-get' ]];then
                apt-get install -y python3-pip
            fi
            [[ -z `command -v pip` && `command -v pip3` ]] && ln -s $(which pip3) /usr/bin/pip
        fi
    fi
}

main(){
    check_sys

    common_dependent
    
    if [[ $latest == 1 || $install_version ]];then
        compileInstall
    else
        web_install
    fi

    pip_install
}

main
_V2_PY3_EOF_
    cat > "$clean_iptables_sh" <<'_V2_CLEAN_EOF_'
#!/bin/bash
clean_iptables(){
    local type=$1
    if [[ $network == 1 ]];then
        result=$(ip6tables -nvL $type --line-number 2>/dev/null|grep :|awk '{printf "%s %s\n",$1,$NF}'|sed 's/dpt://g'|sed 's/spt://g'|sort -n -k1 -r)
    else
        result=$(iptables -nvL $type --line-number 2>/dev/null|grep :|awk -F ':' '{print $2"  " $1}'|awk '{print $2" "$1}'|sort -n -k1 -r)
    fi
    echo "$result" | while read line
    do
        line_array=($line)
        if [[ ${line_array[1]} && -z $(netstat -tunlp|grep -w ${line_array[1]}) ]];then
            [[ $network == 1 ]] && ip6tables -D $type ${line_array[0]} || iptables -D $type ${line_array[0]}
        fi
    done
}

clean_iptables INPUT
clean_iptables OUTPUT
_V2_CLEAN_EOF_
    cat > "$xray_shim" <<'_V2_XRAY_SHIM_EOF_'
#!/bin/bash
# xray 轻量替身：仅实现 v2ray_util 需要的 x25519 子命令
# 当系统装不上真正的 xray 核心时，用 openssl 生成 REALITY 所需的 x25519 密钥对
# 输出格式与真实 xray 一致：Private key: xxx / Public key: xxx

x25519_cmd(){
    local priv_pem pub_pem priv_b64 pub_b64
    priv_pem=$(mktemp)
    # 若第二个参数是已有私钥(base64url)，直接用；否则生成新密钥对
    if [[ -n "$1" ]]; then
        # 把 base64url 私钥还原为 PEM：构造 PKCS8 DER 再转 PEM
        # X25519 私钥的 PKCS8 前缀固定，后接 32 字节原始私钥
        local b64="${1//-/+}"
        b64="${b64//_//}"
        while (( ${#b64} % 4 )); do b64="${b64}="; done
        local raw_hex
        raw_hex=$(echo "$b64" | base64 -d 2>/dev/null | xxd -p -c 32)
        # PKCS8 X25519 私钥前缀: 302e020100300506032b656e04220420 + 32字节私钥
        local der_hex="302e020100300506032b656e04220420${raw_hex}"
        echo "$der_hex" | xxd -r -p > "$priv_pem"
    else
        openssl genpkey -algorithm X25519 -out "$priv_pem" 2>/dev/null
    fi

    priv_b64=$(openssl pkey -in "$priv_pem" -outform DER 2>/dev/null | tail -c 32 | base64 | tr '+/' '-_' | tr -d '=')
    pub_b64=$(openssl pkey -in "$priv_pem" -pubout -outform DER 2>/dev/null | tail -c 32 | base64 | tr '+/' '-_' | tr -d '=')
    rm -f "$priv_pem"

    echo "Private key: $priv_b64"
    echo "Public key: $pub_b64"
}

case "$1" in
    x25519)
        # v2ray_util 调用形如: xray x25519 [-i 私钥]
        if [[ "$2" == "-i" && -n "$3" ]]; then
            x25519_cmd "$3"
        else
            x25519_cmd
        fi
        ;;
    version|-v|--version)
        echo "Xray 1.99.9 (openssl-shim)"
        ;;
    *)
        # 其他子命令（REALITY 生成阶段用不到），给空输出避免报错
        exit 0
        ;;
esac
_V2_XRAY_SHIM_EOF_
    chmod +x "$go_sh" "$py3_sh" "$clean_iptables_sh" "$xray_shim"
}

#######get params#########
while [[ $# > 0 ]];do
    key="$1"
    case $key in
        --remove)
        remove=1
        ;;
        -h|--help)
        help=1
        ;;
        -k|--keep)
        install_way=1
        colorEcho ${blue} "keep config to update\n"
        ;;
        --zh)
        chinese=1
        colorEcho ${blue} "安装中文版..\n"
        ;;
        *)
                # unknown option
        ;;
    esac
    shift # past argument or value
done
#############################

help(){
    echo "bash v2ray.sh [-h|--help] [-k|--keep] [--remove]"
    echo "  -h, --help           Show help"
    echo "  -k, --keep           keep the config.json to update"
    echo "      --remove         remove v2ray,xray && multi-v2ray"
    echo "                       no params to new install"
    return 0
}

removeV2Ray() {
    #卸载V2ray脚本
    bash "$go_sh" --remove >/dev/null 2>&1
    rm -rf /etc/v2ray >/dev/null 2>&1
    rm -rf /var/log/v2ray >/dev/null 2>&1

    #卸载Xray脚本
    bash "$go_sh" --remove -x >/dev/null 2>&1
    rm -rf /etc/xray >/dev/null 2>&1
    rm -rf /var/log/xray >/dev/null 2>&1

    #清理v2ray相关iptable规则
    bash "$clean_iptables_sh"

    #卸载multi-v2ray
    pip uninstall v2ray_util -y
    rm -rf /usr/share/bash-completion/completions/v2ray.bash >/dev/null 2>&1
    rm -rf /usr/share/bash-completion/completions/v2ray >/dev/null 2>&1
    rm -rf /usr/share/bash-completion/completions/xray >/dev/null 2>&1
    rm -rf /etc/bash_completion.d/v2ray.bash >/dev/null 2>&1
    rm -rf /usr/local/bin/v2ray >/dev/null 2>&1
    rm -rf /etc/v2ray_util >/dev/null 2>&1
    rm -rf /etc/profile.d/iptables.sh >/dev/null 2>&1
    rm -rf /root/.iptables >/dev/null 2>&1

    #删除v2ray定时更新任务
    crontab -l|sed '/SHELL=/d;/v2ray/d'|sed '/SHELL=/d;/xray/d' > crontab.txt
    crontab crontab.txt >/dev/null 2>&1
    rm -f crontab.txt >/dev/null 2>&1

    if [[ ${package_manager} == 'dnf' || ${package_manager} == 'yum' ]];then
        systemctl restart crond >/dev/null 2>&1
    else
        systemctl restart cron >/dev/null 2>&1
    fi

    #删除multi-v2ray环境变量
    sed -i '/v2ray/d' ~/$env_file
    sed -i '/xray/d' ~/$env_file
    source ~/$env_file

    rc_service=`systemctl status rc-local|grep loaded|egrep -o "[A-Za-z/]+/rc-local.service"`

    rc_file=`cat $rc_service|grep ExecStart|awk '{print $1}'|cut -d = -f2`

    sed -i '/iptables/d' ~/$rc_file

    colorEcho ${green} "uninstall success!"
}

closeSELinux() {
    #禁用SELinux
    if [ -s /etc/selinux/config ] && grep 'SELINUX=enforcing' /etc/selinux/config; then
        sed -i 's/SELINUX=enforcing/SELINUX=disabled/g' /etc/selinux/config
        setenforce 0
    fi
}

checkSys() {
    #检查是否为Root
    [ $(id -u) != "0" ] && { colorEcho ${red} "Error: You must be root to run this script"; exit 1; }

    if [[ `command -v apt-get` ]];then
        package_manager='apt-get'
    elif [[ `command -v dnf` ]];then
        package_manager='dnf'
    elif [[ `command -v yum` ]];then
        package_manager='yum'
    else
        colorEcho $red "Not support OS!"
        exit 1
    fi
}

#安装依赖
installDependent(){
    if [[ ${package_manager} == 'dnf' || ${package_manager} == 'yum' ]];then
        ${package_manager} install socat crontabs bash-completion which -y
    else
        ${package_manager} update
        ${package_manager} install socat cron bash-completion ntpdate gawk -y
    fi

    #install python3 & pip（已具备则跳过，避免在 PEP668 环境重复拉取 get-pip.py）
    if ! command -v python3 >/dev/null 2>&1 || ! command -v pip >/dev/null 2>&1; then
        source "$py3_sh"
    else
        colorEcho ${blue} "python3 & pip already installed, skip.
"
    fi
}

updateProject() {
    [[ ! $(type pip 2>/dev/null) ]] && colorEcho $red "pip no install!" && exit 1

    [[ -e /etc/profile.d/iptables.sh ]] && rm -f /etc/profile.d/iptables.sh

    rc_service=`systemctl status rc-local|grep loaded|egrep -o "[A-Za-z/]+/rc-local.service"`

    rc_file=`cat $rc_service|grep ExecStart|awk '{print $1}'|cut -d = -f2`

    if [[ ! -e $rc_file || -z `cat $rc_file|grep iptables` ]];then
        local_ip=`curl -s http://api.ipify.org 2>/dev/null`
        [[ `echo $local_ip|grep :` ]] && iptable_way="ip6tables" || iptable_way="iptables" 
        if [[ ! -e $rc_file || -z `cat $rc_file|grep "/bin/bash"` ]];then
            echo "#!/bin/bash" >> $rc_file
        fi
        if [[ -z `cat $rc_service|grep "\[Install\]"` ]];then
            cat >> $rc_service << EOF

[Install]
WantedBy=multi-user.target
EOF
            systemctl daemon-reload
        fi
        echo "[[ -e /root/.iptables ]] && $iptable_way-restore -c < /root/.iptables" >> $rc_file
        chmod +x $rc_file
        systemctl restart rc-local
        systemctl enable rc-local

        $iptable_way-save -c > /root/.iptables
    fi

    # PEP 668 兼容：新版 Debian/Ubuntu 禁止 pip 直装系统包
    local pip_break=""
    if pip install --help 2>/dev/null | grep -q -- '--break-system-packages'; then
        pip_break="--break-system-packages"
    fi
    pip install -U v2ray_util $pip_break
    if ! command -v v2ray-util >/dev/null 2>&1; then
        colorEcho ${yellow} "v2ray_util install failed, retry with mirror.."
        pip install -U v2ray_util $pip_break -i https://pypi.tuna.tsinghua.edu.cn/simple
    fi

    if [[ -e $util_path ]];then
        [[ -z $(cat $util_path|grep lang) ]] && echo "lang=en" >> $util_path
    else
        mkdir -p /etc/v2ray_util
        cat > "$util_path" <<'_V2_UTIL_EOF_'
[path]
config_path=/etc/v2ray/config.json
write_client_path=/root/config.json

[data]
lang=en
_V2_UTIL_EOF_
    fi

    [[ $chinese == 1 ]] && sed -i "s/lang=en/lang=zh/g" $util_path

    local v2util_bin="$(command -v v2ray-util)"
    [[ -z $v2util_bin ]] && v2util_bin="$(find /usr/local/bin /usr/bin /root/.local/bin -name v2ray-util -type f 2>/dev/null | head -1)"
    rm -f /usr/local/bin/v2ray >/dev/null 2>&1
    [[ -n $v2util_bin ]] && ln -s "$v2util_bin" /usr/local/bin/v2ray
    rm -f /usr/local/bin/xray >/dev/null 2>&1
    [[ -n $v2util_bin ]] && ln -s "$v2util_bin" /usr/local/bin/xray
    [[ -z $v2util_bin ]] && colorEcho ${red} "v2ray-util not found, 'v2ray' command unavailable!"

    #移除旧的v2ray bash_completion脚本
    [[ -e /etc/bash_completion.d/v2ray.bash ]] && rm -f /etc/bash_completion.d/v2ray.bash
    [[ -e /usr/share/bash-completion/completions/v2ray.bash ]] && rm -f /usr/share/bash-completion/completions/v2ray.bash

    #更新v2ray bash_completion脚本
    cat > /usr/share/bash-completion/completions/v2ray <<'_V2_COMP_EOF_'
# bash completion for v2ray/xray
function _auto_tab() {
	local options_array=("start" "stop" "restart" "status" "update" "update.sh" "add" "del" "info" "port" "tls" "tfo" "stream" "iptables" "cdn" "stats" "clean" "log" "new" "rm" "-h" "-v" "help" "version")
	local add_array=("wechat" "utp" "srtp" "dtls" "grpc" "wireguard" "socks" "mtproto" "ss" "vless_tcp" "vless_tls" "vless_ws" "vless_reality" "trojan" "ss" "quic" "h2" "tcp" "tcp_host" "ws" "vless_kcp" "vless_utp" "vless_srtp" "vless_dtls" "vless_wechat" "vless_wireguard" "vless_grpc")
	local log_array=("access" "a" "error" "e")
	local cur prev

	compreply=()
	cur="${COMP_WORDS[COMP_CWORD]}"
	prev="${COMP_WORDS[COMP_CWORD-1]}"

	case $prev in
		'v2ray')
			compreply=( $(compgen -W "${options_array[*]}" -- $cur) ) ;;
		'xray')
			compreply=( $(compgen -W "${options_array[*]}" -- $cur) ) ;;
		'add')
			compreply=( $(compgen -W "${add_array[*]}" -- $cur) );;
		'log')
			compreply=( $(compgen -W "${log_array[*]}" -- $cur) );;
		'stats')
			compreply=( $(compgen -W "group user" -- $cur) );;
		'iptables')
			compreply=( $(compgen -W "show" -- $cur) );;
		'*')
			compreply=( $(compgen -d -f ${cur}) ) ;;
	esac

	return 0
}
complete -F _auto_tab v2ray xray
_V2_COMP_EOF_
    cp -f /usr/share/bash-completion/completions/v2ray /usr/share/bash-completion/completions/xray
    if [[ -z $(echo $SHELL|grep zsh) ]];then
        source /usr/share/bash-completion/completions/v2ray
        source /usr/share/bash-completion/completions/xray
    fi
    
    #安装V2ray主程序
    [[ ${install_way} == 0 ]] && bash "$go_sh"

    #安装Xray核心（REALITY 协议只有 Xray 核心支持，V2Fly 核心不支持）
    installXrayCore

    #把服务切换到 Xray 核心运行（支持 REALITY）
    switchServiceToXray
}

#判断是否为真 Xray 核心（排除 openssl-shim 替身）
is_real_xray(){
    [[ -x /usr/bin/xray/xray ]] || return 1
    local ver="$(/usr/bin/xray/xray version 2>/dev/null | head -1)"
    echo "$ver" | grep -qi '^Xray' || return 1
    echo "$ver" | grep -qi 'shim' && return 1
    return 0
}

#下载并安装 Xray 核心二进制；失败则回退到 openssl 替身
installXrayCore(){
    #已是真 Xray 核心则跳过（排除 openssl-shim 替身）
    if is_real_xray; then
        colorEcho ${blue} "Xray core already installed, skip."
        return 0
    fi

    colorEcho ${blue} "Installing Xray core for REALITY support.."

    #确保 unzip 可用（升级模式跳过 go.sh 时可能没有）
    if ! command -v unzip >/dev/null 2>&1; then
        colorEcho ${blue} "Installing unzip.."
        if command -v apt-get >/dev/null 2>&1; then
            apt-get install -y unzip >/dev/null 2>&1
        elif command -v yum >/dev/null 2>&1; then
            yum install -y unzip >/dev/null 2>&1
        elif command -v dnf >/dev/null 2>&1; then
            dnf install -y unzip >/dev/null 2>&1
        fi
    fi

    local xray_ver="v25.10.15"
    local machine=""
    case "$(uname -m)" in
        'x86_64'|'amd64')      machine='64' ;;
        'aarch64'|'arm64')     machine='arm64-v8a' ;;
        'armv7'|'armv7l')      machine='arm32-v7a' ;;
        'i386'|'i686')         machine='32' ;;
        *)                     machine='64' ;;
    esac
    local xray_zip="Xray-linux-${machine}.zip"
    local tmp_zip="$embed_dir/${xray_zip}"
    local base_url="https://github.com/XTLS/Xray-core/releases/download/${xray_ver}/${xray_zip}"
    #多源：GitHub 原站 -> gh-proxy 镜像
    local urls=(
        "$base_url"
        "https://gh-proxy.com/${base_url}"
        "https://ghfast.top/${base_url}"
    )

    local got_zip=0
    for url in "${urls[@]}"; do
        colorEcho ${blue} "Trying: ${url%%/releases*}.."
        rm -f "$tmp_zip"
        #带 3 次断点续传重试
        for attempt in 1 2 3; do
            curl -L -C - --max-time 180 --retry 2 --retry-delay 2 -o "$tmp_zip" "$url" >/dev/null 2>&1
            if [[ -s "$tmp_zip" ]] && command -v unzip >/dev/null 2>&1 && unzip -tqq "$tmp_zip" >/dev/null 2>&1; then
                got_zip=1
                break
            fi
        done
        [[ $got_zip == 1 ]] && break
    done

    if [[ $got_zip == 1 ]]; then
        colorEcho ${blue} "Extracting Xray core ($(wc -c < "$tmp_zip") bytes).."
        mkdir -p /usr/bin/xray
        unzip -oqq "$tmp_zip" -d /usr/bin/xray >/dev/null 2>&1
        chmod +x /usr/bin/xray/xray 2>/dev/null
    fi

    if is_real_xray; then
        colorEcho ${green} "Xray core installed: $(/usr/bin/xray/xray version | head -1)"
        return 0
    fi

    #下载失败：回退到 openssl 替身（仅供 x25519 密钥生成，无法运行 REALITY 服务）
    colorEcho ${yellow} "Xray core download failed, falling back to openssl shim.."
    mkdir -p /usr/bin/xray
    cp "$xray_shim" /usr/bin/xray/xray
    chmod +x /usr/bin/xray/xray
    colorEcho ${yellow} "WARNING: real Xray core unavailable, REALITY service may not work."
}

#把 v2ray 服务的 ExecStart 切换到 Xray 核心
switchServiceToXray(){
    [[ ! -x /usr/bin/xray/xray ]] && return 0
    #仅当是真正的 Xray 核心时才切换服务（替身不能跑服务）
    is_real_xray || {
        colorEcho ${yellow} "Xray is shim only, keep V2Fly service (REALITY unavailable)."
        return 0
    }

    local svc="/etc/systemd/system/v2ray.service"
    [[ ! -f "$svc" ]] && svc="/lib/systemd/system/v2ray.service"
    [[ ! -f "$svc" ]] && return 0

    if grep -q '/usr/bin/xray/xray' "$svc" 2>/dev/null; then
        colorEcho ${blue} "Service already uses Xray core."
    else
        cp -f "$svc" "${svc}.bak" 2>/dev/null
        sed -i 's#/usr/bin/v2ray/v2ray run -c /etc/v2ray/config.json#/usr/bin/xray/xray run -c /etc/v2ray/config.json#' "$svc"
        sed -i 's#/usr/bin/v2ray/v2ray -c /etc/v2ray/config.json#/usr/bin/xray/xray run -c /etc/v2ray/config.json#' "$svc"
        systemctl daemon-reload >/dev/null 2>&1
        colorEcho ${green} "Service switched to Xray core."
    fi
    #重启使新核心生效
    systemctl restart v2ray >/dev/null 2>&1
}

#时间同步
timeSync() {
    if [[ ${install_way} == 0 ]];then
        echo -e "Time Synchronizing.. "
        if [[ `command -v ntpdate` ]];then
            ntpdate pool.ntp.org
        elif [[ `command -v chronyc` ]];then
            chronyc -a makestep
        fi

        if [[ $? -eq 0 ]];then 
            colorEcho $green "Time Sync Success"
            colorEcho $blue "now: `date -R`"
        fi
    fi
}

#全新安装时生成单组 VLESS+REALITY 配置（与 v2ray_util 格式兼容），并打印分享链接
gen_reality_profile(){
    local cfg="/etc/v2ray/config.json"
    #全新安装：备份 go.sh 生成的默认 vmess 配置，强制写入 REALITY 配置
    if [[ -s "$cfg" ]]; then
        cp -f "$cfg" "${cfg}.vmess.bak" 2>/dev/null
    fi

    colorEcho ${blue} "Generating VLESS+REALITY config.."
    mkdir -p /etc/v2ray /var/log/v2ray

    #默认固定端口 24214（安全组放行一次即可），被占用或指定 V2RAY_PORT 时用对应值
    local port="${V2RAY_PORT:-24214}"
    if ! [[ "$port" =~ ^[0-9]+$ ]]; then port=24214; fi
    if ss -tlnp 2>/dev/null | grep -q ":${port} "; then
        port=$((RANDOM % 50000 + 10000))
    fi
    local uuid="$(cat /proc/sys/kernel/random/uuid 2>/dev/null)"
    [[ -z $uuid ]] && uuid="$(python3 -c 'import uuid;print(uuid.uuid4())' 2>/dev/null)"
    local shortid="$(python3 -c 'import random;print("".join(random.sample("0123456789abcdef",16)))' 2>/dev/null)"
    [[ -z $shortid ]] && shortid="0123456789abcdef"

    local priv="" pub=""
    if [[ -x /usr/bin/xray/xray ]]; then
        local kp="$(/usr/bin/xray/xray x25519 2>/dev/null)"
        priv="$(echo "$kp" | awk -F: '/Private/{gsub(/ /,"",$2);print $2}')"
        pub="$(echo "$kp" | awk -F: '/Public/{gsub(/ /,"",$2);print $2}')"
    fi
    if [[ -z $priv ]]; then
        priv="$(openssl genpkey -algorithm X25519 2>/dev/null | openssl pkey -outform DER 2>/dev/null | tail -c 32 | base64 | tr '+/' '-_' | tr -d '=')"
    fi
    [[ -z $priv ]] && priv="$(python3 -c 'import os,base64;print(base64.urlsafe_b64encode(os.urandom(32)).decode().rstrip("="))')"

    cat > "$cfg" <<EOF
{
  "log": {"access": "/var/log/v2ray/access.log", "error": "/var/log/v2ray/error.log", "loglevel": "warning"},
  "inbounds": [{
    "port": ${port},
    "protocol": "vless",
    "settings": {"clients": [{"id": "${uuid}", "flow": "xtls-rprx-vision"}], "decryption": "none"},
    "streamSettings": {
      "network": "tcp",
      "security": "reality",
      "tcpSettings": {}, "kcpSettings": {}, "wsSettings": {},
      "httpSettings": {}, "quicSettings": {}, "grpcSettings": {},
      "realitySettings": {
        "show": false,
        "dest": "www.qq.com:443",
        "serverNames": ["www.qq.com"],
        "privateKey": "${priv}",
        "shortIds": ["${shortid}"]
      }
    }
  }],
  "outbounds": [
    {"protocol": "freedom", "settings": {}},
    {"protocol": "blackhole", "settings": {}, "tag": "block"}
  ],
  "routing": {
    "rules": [{
      "type": "field",
      "ip": ["0.0.0.0/8","10.0.0.0/8","100.64.0.0/10","169.254.0.0/16","172.16.0.0/12","192.0.0.0/24","192.0.2.0/24","192.168.0.0/16","198.18.0.0/15","198.51.100.0/24","203.0.113.0/24","::1/128","fc00::/7","fe80::/10"],
      "outboundTag": "block"
    }]
  }
}
EOF

    if [[ -z $pub ]]; then
        pub="$(python3 -c '
import sys,base64,subprocess,tempfile,os
p=sys.argv[1]
b=p.replace("-","+").replace("_","/");b+="="*((4-len(b)%4)%4)
raw=base64.b64decode(b)
der=bytes.fromhex("302e020100300506032b656e04220420")+raw
f=tempfile.NamedTemporaryFile(delete=False);f.write(der);f.close()
out=subprocess.run(["openssl","pkey","-inform","DER","-in",f.name,"-pubout","-outform","DER"],capture_output=True).stdout
os.unlink(f.name)
print(base64.b64encode(out[-32:]).decode().replace("+","-").replace("/","_").rstrip("="))
' "$priv" 2>/dev/null)"
    fi

    #云厂商元数据优先（阿里云 eipv4 最快最准），带格式校验
    local ip="$(curl -s --max-time 5 http://100.100.100.200/latest/meta-data/eipv4 2>/dev/null)"
    [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && ip=""
    [[ -z $ip ]] && ip="$(curl -s --max-time 5 http://100.100.100.200/latest/meta-data/public-ipv4 2>/dev/null)"
    [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && ip=""
    [[ -z $ip ]] && ip="$(curl -s --max-time 5 http://metadata.tencentyun.com/latest/meta-data/public-ipv4 2>/dev/null)"
    [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && ip=""
    [[ -z $ip ]] && ip="$(curl -s --max-time 5 http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null)"
    [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && ip=""
    [[ -z $ip ]] && ip="$(curl -s --max-time 6 https://api.ipify.org 2>/dev/null)"
    [[ ! $ip =~ ^[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+$ ]] && ip=""
    [[ -z $ip ]] && ip="<YOUR_SERVER_IP>"

    echo "vless://${uuid}@${ip}:${port}?encryption=none&security=reality&fp=chrome&flow=xtls-rprx-vision&sni=www.qq.com&pbk=${pub}&sid=${shortid}&type=tcp#${ip}:${port}" > /tmp/.v2ray_share_link
    #清除 v2ray_util 的 profile 缓存，避免读到旧的默认配置
    rm -f /usr/local/lib/python*/dist-packages/v2ray_util/util.dat 2>/dev/null
    rm -f /usr/lib/python*/dist-packages/v2ray_util/util.dat 2>/dev/null
    colorEcho ${green} "VLESS+REALITY config generated (port ${port})."
    #让新配置生效：服务此时已指向 xray 核心
    systemctl restart v2ray >/dev/null 2>&1
}

profileInit() {

    #清理v2ray模块环境变量
    [[ $(grep v2ray ~/$env_file) ]] && sed -i '/v2ray/d' ~/$env_file && source ~/$env_file

    #解决Python3中文显示问题
    [[ -z $(grep PYTHONIOENCODING=utf-8 ~/$env_file) ]] && echo "export PYTHONIOENCODING=utf-8" >> ~/$env_file && source ~/$env_file

    #全新安装的新配置
    [[ ${install_way} == 0 ]] && gen_reality_profile

    echo ""
}

installFinish() {
    #回到原点
    cd ${begin_path}

    [[ ${install_way} == 0 ]] && WAY="install" || WAY="update"
    colorEcho  ${green} "multi-v2ray ${WAY} success!\n"

    if [[ ${install_way} == 0 ]]; then
        clear

        if [[ -s /tmp/.v2ray_share_link ]]; then
            colorEcho ${fuchsia} "========== Your VLESS+REALITY share link =========="
            cat /tmp/.v2ray_share_link
            echo ""
            colorEcho ${fuchsia} "==================================================="
            colorEcho ${green} "Copy the link above and import it into your client."
            rm -f /tmp/.v2ray_share_link
        else
            v2ray info
        fi

        echo -e "please input 'v2ray' command to manage v2ray\n"
    fi
}


main() {

    write_embedded_files
    trap 'rm -rf "$embed_dir"' EXIT

    [[ ${help} == 1 ]] && help && return

    [[ ${remove} == 1 ]] && removeV2Ray && return

    [[ ${install_way} == 0 ]] && colorEcho ${blue} "new install\n"

    checkSys

    installDependent

    closeSELinux

    timeSync

    updateProject

    profileInit

    installFinish
}

main
