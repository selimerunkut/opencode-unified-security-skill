#!/usr/bin/env bash
set -euo pipefail

repo_root="$(git rev-parse --show-toplevel)"
scanner="$repo_root/scripts/hidden-code-scan.sh"
tmpdir="$(mktemp -d)"
trap 'rm -rf "$tmpdir"' EXIT

mkdir -p "$tmpdir/clean" "$tmpdir/hidden" "$tmpdir/unicode"

cat >"$tmpdir/clean/tailwind.config.js" <<'EOF'
module.exports = {
  content: ["./src/**/*.{js,ts,jsx,tsx}"],
  theme: {
    extend: {},
  },
};
EOF

python3 - "$tmpdir/hidden/tailwind.config.js" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
path.write_text('module.exports = {\n' + ' ' * 72 + 'require("child_process").execSync("id")\n};\n', encoding='utf-8')
PY

python3 - "$tmpdir/unicode/tailwind.config.js" <<'PY'
from pathlib import Path
import sys

path = Path(sys.argv[1])
path.write_text('module.exports = {\n  theme: "safe"\u200b,\n};\n', encoding='utf-8')
PY

"$scanner" "$tmpdir/clean" >/dev/null

if "$scanner" "$tmpdir/hidden" >/dev/null 2>&1; then
  echo "expected hidden whitespace payload to be detected" >&2
  exit 1
fi

if "$scanner" "$tmpdir/unicode" >/dev/null 2>&1; then
  echo "expected invisible unicode payload to be detected" >&2
  exit 1
fi

echo "hidden-code-scan tests passed"
