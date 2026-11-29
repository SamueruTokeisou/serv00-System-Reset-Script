#!/usr/bin/env bash
entry=${BASH_SOURCE[0]}
if [[ $entry == */* ]]; then
    directory=${entry%/*}
else
    directory=.
fi
main=$directory/system-cleanup-script.sh
if [[ ! -f $main ]]; then
    printf '%s\n' 'Please download system-cleanup-script.sh into the same directory.' >&2
    exit 1
fi
exec bash "$main" "$@"
