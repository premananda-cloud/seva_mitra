#!/usr/bin/env bash
# Run Flyway with the settings from .env.
#   ./migrate.sh            -> flyway info
#   ./migrate.sh migrate    -> apply pending migrations
#   ./migrate.sh validate | repair | clean ...
set -euo pipefail
cd "$(dirname "${BASH_SOURCE[0]}")"

[[ -f .env ]] || { echo "error: .env not found - run: cp .env.example .env" >&2; exit 1; }
command -v flyway >/dev/null 2>&1 || { echo "error: flyway is not installed" >&2; exit 1; }

set -a
# shellcheck disable=SC1091
source .env
set +a

exec flyway "${@:-info}"
