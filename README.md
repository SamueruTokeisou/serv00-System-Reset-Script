# Serv00 账号维护工具

适用于 Serv00 FreeBSD 普通账号。通过网页 SSH 终端或其他 SSH 客户端运行，需要 Bash 和系统自带的命令。

[English](README-en.md)

## 快速开始

在 Serv00 网页 SSH 终端粘贴下面这一行即可打开菜单。

```sh
curl -fsSLo system-cleanup-script.sh https://raw.githubusercontent.com/SamueruTokeisou/serv00-System-Reset-Script/77b464e07840bd50f9b1386d819e08910181a880/system-cleanup-script.sh && bash system-cleanup-script.sh
```

- **1** 预览家目录中可清理的文件，输入 `RESET` 后将列表中的文件移到隔离目录。
- **2** 预览定时任务，输入 `CRON` 后先备份再清空。
- **3** 退出。

下次打开直接运行 `bash system-cleanup-script.sh`。

## 按名称清理或恢复

文件子命令以当前账号的家目录为基准。下面的 `my-project` 是示例，请换成 `plan` 列出的实际名称。

```sh
bash system-cleanup-script.sh plan my-project .cache
bash system-cleanup-script.sh reset my-project .cache
bash system-cleanup-script.sh restore --list
bash system-cleanup-script.sh restore files.XXXXXXXX
```

`reset` 在输入 `RESET` 确认后，把指定的家目录一级条目移到 `~/.serv00-reset/`。确认前会显示隔离位置和配额影响，操作后会打印恢复命令。忘记批次名时，用 `restore --list` 查看文件及 Cron 批次。把示例批次换成终端实际打印的名称。恢复时如果原位置已被占用，备份会保留。隔离文件仍占用磁盘配额。SSH、Shell 配置和 Serv00 预留的 `domains`、`mail`、`repo`、`logs`、`tmp` 目录会保留。隐藏目录中仅 `.cache`、`.npm`、`.pip` 可选。

## Cron

```sh
bash system-cleanup-script.sh cron clear
bash system-cleanup-script.sh cron restore cron.XXXXXXXX
```

`cron clear` 会先显示现有内容，输入 `CRON` 确认后备份并清空当前账号的用户 crontab。恢复时请替换成实际批次名，当前 crontab 有内容时脚本会拒绝覆盖。操作期间先暂停在面板编辑 Cron，脚本的锁仅用于协调此工具的写入。

## 账号权限和扩展

`status` 显示系统、账号、家目录所在文件系统的容量和当前账号的进程。Serv00 账号的磁盘配额以面板为准。脚本的进程功能目前是只读查看，网站、数据库、邮件、端口等面板资源继续通过 DevilWEB 或账号可用的 `devil` 子命令管理。

后续工具可以沿用这个命令入口，优先增加只读检查。需要写入的工具各自定义操作范围、确认和恢复方式。旧 Beta 文件现在转到同目录的主脚本。
