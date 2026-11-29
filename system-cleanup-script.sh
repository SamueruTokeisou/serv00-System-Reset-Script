#!/usr/bin/env bash
set -u
umask 077

fail() {
    printf '错误：%s\n' "$*" >&2
    exit 1
}

usage() {
    cat <<'HELP'
Serv00 账号维护工具
  status                   查看账号、磁盘和进程
  plan [名称 ...]          预览家目录中的清理候选项或指定项
  reset 名称 [名称 ...]    确认后移入隔离目录
  restore --list           列出可恢复的文件和 Cron 批次
  restore 批次             将文件移回原位置，遇同名文件则保留备份
  cron list                查看当前账号的 Cron
  cron clear               确认后备份并清空 Cron
  cron restore 批次        当前 Cron 为空时恢复备份
HELP
}

eligible() {
    case $1 in
        ''|.|..|*/*|domains|mail|repo|logs|tmp|system-cleanup-script*.sh) return 1 ;;
        .cache|.npm|.pip) return 0 ;;
        .*) return 1 ;;
        *) return 0 ;;
    esac
}

exists() {
    [[ -e $1 || -L $1 ]]
}

confirm() {
    local answer
    [[ -t 0 ]] || fail '需要在交互式终端确认'
    printf '输入 %s 确认：' "$1" >&2
    IFS= read -r answer && [[ $answer == "$1" ]] || fail '操作已取消'
}

check_store() {
    [[ -d $store && ! -L $store && -O $store ]] || fail '隔离目录无效'
}

lock_changes() {
    if ! exists "$store"; then
        mkdir -m 700 "$store" 2>/dev/null || exists "$store" || fail '无法创建隔离目录'
    fi
    check_store
    lock=$store/.lock
    mkdir -m 700 "$lock" 2>/dev/null || fail '已有维护操作正在进行'
    trap 'rmdir -- "$lock"' EXIT
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap 'exit 129' HUP
}

new_batch() {
    batch=$(mktemp -d "$store/$1.XXXXXXXX") || fail '无法创建批次'
    printf '备份批次 %s\n' "${batch##*/}"
}

get_batch() {
    check_store
    [[ $2 =~ ^[a-z]+\.[[:alnum:]]{8}$ && $2 == "$1."* ]] || fail '批次名称无效'
    batch=$store/$2
    [[ -d $batch && ! -L $batch && -O $batch ]] || fail '找不到该批次'
}

list_batches() {
    local dir entry name shown=0
    local -a entries
    if exists "$store"; then
        check_store
        for dir in "$store"/files.* "$store"/cron.*; do
            name=${dir##*/}
            [[ $name =~ ^(files|cron)\.[[:alnum:]]{8}$ &&
                -d $dir && ! -L $dir && -O $dir ]] || continue
            if [[ $name == files.* ]]; then
                entries=("$dir"/*)
                (( ${#entries[@]} > 0 )) || continue
                printf '%s（文件）\n' "$name"
                for entry in "${entries[@]}"; do printf '  %q\n' "${entry##*/}"; done
            elif [[ -f $dir/crontab && ! -L $dir/crontab && -s $dir/crontab ]]; then
                printf '%s（Cron）\n' "$name"
            else
                continue
            fi
            shown=1
        done
    fi
    if (( ! shown )); then printf '暂无可恢复的批次\n'; fi
}

list_targets() {
    local name
    if (( $# == 0 )); then
        for name in *; do
            if eligible "$name" && exists "$name"; then printf '  %q\n' "$name"; fi
        done
    else
        for name; do
            eligible "$name" && exists "$name" || fail "路径不存在或受保护：$name"
            printf '  %q\n' "$name"
        done
    fi
}

read_cron() {
    if cron_text=$(LC_ALL=C crontab -l 2>&1); then
        return 0
    fi
    case $cron_text in
        'no crontab for '*) cron_text= ;;
        *) fail "无法读取 Cron：$cron_text" ;;
    esac
}

case ${1:-} in
    help|-h|--help) usage; exit 0 ;;
    '') if [[ ! -t 0 ]]; then usage; exit 0; fi ;;
esac

uid=$(id -u) || fail '无法读取账号 UID'
[[ $uid != 0 ]] || fail '请使用普通账号运行'
[[ ${HOME:-} == /* ]] || fail 'HOME 必须是有效的绝对路径'
invocation=${BASH_SOURCE[0]}
[[ $invocation == /* ]] || invocation=$PWD/$invocation
cd -P -- "$HOME" || fail '无法进入家目录'
[[ $PWD != / && -O . ]] || fail '家目录必须属于当前账号'
store=$PWD/.serv00-reset
shopt -s nullglob dotglob
if (( $# == 0 )); then
    while :; do
        printf '\nServ00 系统重置\n'
        printf '1) 清理家目录文件（可恢复）\n2) 备份并清空 Cron\n3) 退出\n'
        printf '请选择 [1-3]：'
        IFS= read -r choice || exit 0
        case $choice in
            1)
                targets=()
                for name in *; do
                    if eligible "$name"; then targets+=("$name"); fi
                done
                if (( ${#targets[@]} == 0 )); then
                    printf '没有可清理的文件。\n'
                else
                    bash "$invocation" reset "${targets[@]}"
                fi
                ;;
            2) bash "$invocation" cron clear ;;
            3) exit 0 ;;
            *) printf '请输入 1、2 或 3。\n' ;;
        esac
    done
fi

action=$1
shift

case $action in
    status)
        (( $# == 0 )) || fail 'status 不接收参数'
        printf '系统 %s · 账号 %s · 家目录 %s\n' "$(uname -s)" "$(id -un)" "$PWD"
        df -h . || exit 1
        ps -U "$uid" -o pid= -o ppid= -o tty= -o comm=
        ;;
    plan)
        printf '家目录 %s\n' "$PWD"
        list_targets "$@"
        ;;
    reset)
        (( $# > 0 )) || fail '请先用 plan 查看候选项并指定名称'
        list_targets "$@"
        printf '将移入 %s 下的新批次。隔离后仍占用磁盘配额。\n' "$store"
        confirm RESET
        lock_changes
        new_batch files
        result=0
        for name; do
            if ! mv -n -- "./$name" "$batch/" || exists "./$name"; then
                printf '未移动 %q\n' "$name" >&2
                result=1
            fi
        done
        printf '恢复命令：bash %q restore %q\n' "$invocation" "${batch##*/}"
        exit "$result"
        ;;
    restore)
        (( $# == 1 )) || fail '请指定一个备份批次'
        if [[ $1 == --list ]]; then
            list_batches
            exit
        fi
        get_batch files "$1"
        lock_changes
        result=0
        for entry in "$batch"/*; do
            name=${entry##*/}
            if ! eligible "$name" || ! mv -n -- "$entry" . || exists "$entry"; then
                printf '未恢复 %q，备份已保留\n' "$name" >&2
                result=1
            fi
        done
        exit "$result"
        ;;
    cron)
        case ${1:-} in
            list)
                (( $# == 1 )) || fail 'cron list 不接收参数'
                read_cron
                if [[ -n $cron_text ]]; then printf '%s\n' "$cron_text"; fi
                ;;
            clear)
                (( $# == 1 )) || fail 'cron clear 不接收参数'
                read_cron
                [[ -n $cron_text ]] || { printf '当前没有 Cron 内容\n'; exit 0; }
                snapshot=$cron_text
                printf '%s\n' "$snapshot"
                confirm CRON
                lock_changes
                new_batch cron
                LC_ALL=C crontab -l > "$batch/crontab" || fail 'Cron 备份失败'
                [[ $(cat "$batch/crontab") == "$snapshot" ]] || fail 'Cron 已变化，请重新预览'
                crontab /dev/null || fail '清空失败，备份已保留'
                printf '恢复命令：bash %q cron restore %q\n' "$invocation" "${batch##*/}"
                ;;
            restore)
                (( $# == 2 )) || fail '请指定一个 Cron 备份批次'
                get_batch cron "$2"
                [[ -f $batch/crontab && ! -L $batch/crontab && -s $batch/crontab ]] ||
                    fail 'Cron 备份无效'
                lock_changes
                read_cron
                [[ -z $cron_text ]] || fail '当前已有 Cron 内容，请先备份'
                crontab "$batch/crontab"
                ;;
            *) usage; exit 2 ;;
        esac
        ;;
    *) usage; exit 2 ;;
esac
