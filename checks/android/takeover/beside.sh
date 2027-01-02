#!/bin/bash
# beside.sh FOLDER     the rounds with what is no plain login in the first vault: a 2FA code, a passkey, a file
EXTRAS=true exec bash "$(dirname "$0")/rounds.sh" "$@"
