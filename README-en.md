# Serv00 account maintenance

Run the script as a regular FreeBSD hosting account in the Serv00 web terminal or through SSH. Bash and standard system utilities are required.

```sh
curl -fsSLo system-cleanup-script.sh https://raw.githubusercontent.com/SamueruTokeisou/serv00-System-Reset-Script/268c336889346901832c3b8e4d44cd1852da9e78/system-cleanup-script.sh
bash system-cleanup-script.sh status
bash system-cleanup-script.sh plan
bash system-cleanup-script.sh cron list
```

Use `plan NAME` to preview a selected top-level home entry. Run `reset NAME` and enter `RESET` to move that entry to a batch under `~/.serv00-reset/`. Use `restore --list` to find file and cron backups. The script prints the recovery command after a change. Run `restore BATCH` with the printed batch name to move it back. Existing entries take precedence, and the backup remains available if a name conflicts. Quarantined files still count toward your quota.

Use `cron clear` to preview the current user crontab and confirm its backup and removal by entering `CRON`. Use `cron restore BATCH` while the current crontab is empty. Avoid editing cron through DevilWEB concurrently.

SSH and shell configuration, Serv00 service directories, and account-managed services are preserved. Process inspection is read-only. The legacy beta entry points invoke the main script in the same directory.

[完整中文说明](README.md)
