#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
export PATH="$HOME/.bun/bin:$HOME/.local/bin:$PATH"
trap 'echo "verify: RED. The failing check is printed above. Fix the code, never the check." >&2' ERR

# The Linux half runs on any machine (Antigravity cloud agents, Amp orbs, Linux).
# The app half needs a Mac: Linux skips it when no Swift or app asset files changed, or when VERIFY_SKIP_APP=1.
failures=0
fail() { printf 'verify: %s\n' "$1" >&2; failures=$((failures + 1)); }

# Every shell script parses.
while IFS= read -r f; do
  [ -f "$f" ] || continue
  case $(head -1 "$f") in '#!'*sh*) bash -n "$f" || fail "$f does not parse" ;; esac
done < <(git ls-files --cached --others --exclude-standard .agents .githooks scripts)

# Install: the frozen lockfile, offline.
bun install --frozen-lockfile --offline >/dev/null 2>&1 \
  || fail "bun install --frozen-lockfile --offline failed; run .agents/setup once online"

# Supply settings: Bun pinned, exact versions, a 3-day cooldown, and no install scripts.
grep -qx 'exact = true' bunfig.toml || fail "bunfig.toml must set exact = true under [install]"
grep -qx 'minimumReleaseAge = 259200' bunfig.toml || fail "bunfig.toml must keep the 3-day cooldown, minimumReleaseAge = 259200"
jq -e '.packageManager | test("^bun@[0-9]+\\.[0-9]+\\.[0-9]+$")' package.json >/dev/null \
  || fail "package.json must pin packageManager to bun@<exact version>"
jq -e '.trustedDependencies == []' package.json >/dev/null \
  || fail "package.json trustedDependencies must be [] until a named package needs its install script"

# Agent files: CLAUDE.md holds only @AGENTS.md, every cloud harness runs .agents/setup, and scripts/where reports the machine.
[ -f CLAUDE.md ] && [ ! -L CLAUDE.md ] && [ "$(cat CLAUDE.md)" = "@AGENTS.md" ] \
  || fail "CLAUDE.md must be a regular file holding only the line @AGENTS.md"
grep -q 'bash .agents/setup' .agents/environment.json || fail ".agents/environment.json must run bash .agents/setup"
grep -q 'bash .agents/setup' .cursor/environment.json || fail ".cursor/environment.json must run bash .agents/setup"
grep -q '.agents/setup' .claude/settings.json || fail ".claude/settings.json must run .agents/setup on a remote session start"
[ -x scripts/where ] || fail "scripts/where must exist and be executable"

# Swift: the maker's Swift rules, held by a lint that needs no toolchain.
scripts/swift-lint >/dev/null || fail "scripts/swift-lint found code that breaks the Swift rules; its findings are above"

# Strings: every localized("...") key in the app's Swift has a translation in each language, and no translation is orphaned.
python3 -I - apps/app <<'CHECK' || fail "Localizable.strings and the app's localized() keys disagree; the findings are above"
import pathlib, re, sys

root = pathlib.Path(sys.argv[1])
quoted = r'"((?:[^"\\]|\\.)*)"'
keys = set()
for source in (root / "Sources").rglob("*.swift"):
    keys |= set(re.findall(r"localized\(" + quoted + r"\)", source.read_text(encoding="utf-8")))
bad = 0
for lang in sorted((root / "assets/Localizations").glob("*.lproj")):
    text = (lang / "Localizable.strings").read_text(encoding="utf-8")
    table = set(re.findall(r"^" + quoted + r" = ", text, re.M))
    for key in sorted(keys - table):
        print(f"{lang.name}: missing {key!r}", file=sys.stderr)
        bad += 1
    for key in sorted(table - keys):
        print(f"{lang.name}: unused {key!r}", file=sys.stderr)
        bad += 1
sys.exit(1 if bad else 0)
CHECK

# Dependencies: none. A third-party package needs a dependency audit rung in scripts/score first.
if grep -q '\.package(' apps/app/Package.swift; then
  fail "apps/app/Package.swift adds a third-party package; add an audit rung to scripts/score before it lands"
fi

# Ship: every folder below the root with its own package manifest is named in scripts/ or root package.json,
# and Swift code is built by the gate. On Linux, skip the macOS build only when no Swift or app asset file changed
# or when VERIFY_SKIP_APP=1 is explicitly set for a Linux-only pass.
gate_text=$(cat scripts/* package.json 2>/dev/null | grep -vE '^[[:space:]]*#' || true)
for manifest in $(git ls-files -- ':(glob)*/**/package.json' ':(glob)*/**/Cargo.toml' ':(glob)*/**/go.mod' \
  ':(glob)*/**/pyproject.toml' ':(glob)*/**/Package.swift' ':(glob)*/**/settings.gradle*'); do
  dir=$(dirname "$manifest") named=0
  while [ "$dir" != . ]; do
    if grep -qF -- "$dir" <<<"$gate_text"; then named=1 && break; fi
    dir=$(dirname "$dir")
  done
  [ "$named" = 1 ] || fail "$manifest is a package the gate never names; check $(dirname "$manifest") in scripts/verify.sh"
done
if upstream=$(git rev-parse -q --verify '@{u}' 2>/dev/null); then ahead=("$upstream..HEAD"); else ahead=(HEAD --not --remotes); fi
changed=$(git log --name-only --format= "${ahead[@]}"; git diff --name-only HEAD; git ls-files --others --exclude-standard)
if [ "${VERIFY_SKIP_APP:-}" = 1 ]; then
  echo "verify: app not built (needs Mac)"
elif [ "$(uname)" != Darwin ]; then
  if grep -qE '\.swift$|^apps/app/assets/' <<<"$changed"; then
    fail "Swift or app asset files changed and this machine is not macOS; build and test on a Mac before landing (or pass VERIFY_SKIP_APP=1 for a Linux-only check)"
  else
    echo "verify: app not built (needs Mac; no Swift changes)"
  fi
else
  swift test --package-path apps/app 2>&1 | tail -1 || fail "swift test --package-path apps/app failed"
  swift build --package-path apps/app -c release --arch arm64 >/dev/null || fail "the arm64 release build failed"
fi

# Supply: no download piped into a shell, no download from a moving latest URL, a SHA-256 check in each setup file
# that downloads, no checkout that leaves its token on disk, and no workflow that reads a secret outside an environment.
setup=(.agents scripts ':(glob)**/Dockerfile*' ':(glob)**/*.sh' ':!scripts/verify.sh')
[ -d .github ] && setup+=(.github)
piped='(curl|wget)[^|#]*\|[[:space:]]*(sudo[[:space:]]+)?(ba|z)?sh([[:space:]]|$)'
substituted='(ba|z)?sh[[:space:]]+(-c[[:space:]]+)?["'\'']?(<\(|\$\()[[:space:]]*(curl|wget)'
if git grep --untracked -nIE -e "$piped" -e "$substituted" -- "${setup[@]}" >&2; then
  fail "a download is piped into a shell; save it, check its SHA-256, then run it"
fi
if git grep --untracked -nIE 'https?://[^[:space:]"'\'']*latest' -- "${setup[@]}" >&2; then
  fail "a download comes from a moving latest URL; pin the release"
fi
for file in $(git grep --untracked -lIE '(curl[^|#]*(-[A-Za-z]*[oO][[:space:]]|--output)|wget[[:space:]])' -- .agents ':(glob)**/Dockerfile*' || true); do
  grep -qE 'sha256sum|shasum -a 256' "$file" || fail "$file downloads a file with no SHA-256 check"
done
for wf in $(git ls-files '.github/workflows/*.yml' '.github/workflows/*.yaml'); do
  [ "$(grep -cE 'uses:[[:space:]]*actions/checkout@' "$wf" || true)" -le "$(grep -cE 'persist-credentials:[[:space:]]*false' "$wf" || true)" ] \
    || fail "$wf: add persist-credentials: false to each actions/checkout"
  if grep -oE 'secrets\.[A-Za-z0-9_]+' "$wf" | grep -qvx 'secrets.GITHUB_TOKEN' && ! grep -qE '^[[:space:]]*environment:' "$wf"; then
    fail "$wf reads a secret outside an environment; put the job in environment: production"
  fi
done

# Advisories: no lockfile this push changes locks a package with a known advisory in OSV. A lockfile counts when it, or
# the osv-scanner.toml beside it, differs from where the branch left origin/main. ADVISORIES=all, or no origin/main,
# scans every one. The owner's daily run finds a warning published later against an unchanged lockfile.
landed=
[ "${ADVISORIES:-}" = all ] || landed=$(git merge-base HEAD refs/remotes/origin/main 2>/dev/null) || landed=
lockfiles=()
while IFS= read -r -d '' lockfile; do
  if [ -z "$landed" ] || ! git --literal-pathspecs diff --quiet "$landed" -- "$lockfile" "$(dirname "$lockfile")/osv-scanner.toml"; then
    lockfiles+=(-L "$lockfile")
  fi
done < <(git ls-files -z -- ':(glob)**/bun.lock' ':(glob)**/package-lock.json' \
  ':(glob)**/pnpm-lock.yaml' ':(glob)**/yarn.lock' ':(glob)**/Cargo.lock' ':(glob)**/go.mod' ':(glob)**/uv.lock' \
  ':(glob)**/poetry.lock' ':(glob)**/Package.resolved' ':(glob)**/Gemfile.lock' ':(glob)**/pubspec.lock')
if [ "${#lockfiles[@]}" -gt 0 ]; then
  if ! command -v osv-scanner >/dev/null; then
    fail "install osv-scanner (https://github.com/google/osv-scanner); run bash .agents/setup"
  else
    osv_exit=0
    osv=$(osv-scanner scan source "${lockfiles[@]}" 2>&1) || osv_exit=$?
    case $osv_exit in
      0) ;;
      1) printf '%s\n' "$osv" >&2; fail "a locked package has a known advisory in OSV; bump it, or accept it in an osv-scanner.toml next to its lockfile" ;;
      *) printf '%s\n' "$osv" | grep -i error >&2 || true; fail "osv-scanner could not check lockfiles; it needs api.osv.dev" ;;
    esac
  fi
fi

if [ "$failures" -gt 0 ]; then
  echo "verify: $failures check(s) failed" >&2
  false
fi

# Privacy: no tracked file names this computer or its home folder.
privacy=(-e "$HOME/")
if [ "$(uname)" = Darwin ]; then privacy+=(-e "$(scutil --get LocalHostName)"); fi
if git grep -nIF "${privacy[@]}" -- . >&2; then
  echo "verify: a tracked file names this computer or its home folder" >&2
  exit 1
fi

# Agents: no commit missing from the upstream names an agent as author, committer or Co-authored-by trailer.
# Matches commit-as-owner.sh and .githooks/commit-msg, plus antigravity and gemini. An Amp-Thread-ID trailer is fine.
agent='(^|[^a-z])(amp|antigravity|claude|anthropic|codex|copilot|cursor|devin|gemini|chatgpt|opencode|aider|codeium|windsurf|agent|bot)([^a-z]|$)|ampcode\.com|anthropic\.com|openai\.com|\[bot\]'
if upstream=$(git rev-parse -q --verify '@{u}' 2>/dev/null); then unpushed=("$upstream..HEAD"); else unpushed=(HEAD --not --remotes); fi
who=$(git log --format='%h %an <%ae> | %cn <%ce> | %(trailers:key=Co-authored-by,valueonly,separator=%x20)' "${unpushed[@]}")
if printf '%s\n' "$who" | grep -iE "$agent" >&2; then
  echo "verify: an unpushed commit names an agent; recommit it as the owner with the goal guide's scripts/commit-as-owner.sh" >&2
  exit 1
fi

# Secrets: none in any commit or in the changes not yet committed.
# A secret found in history stays a leak after the line is gone: rotate it,
# then add its fingerprint to .gitleaksignore.
if ! command -v gitleaks >/dev/null; then
  echo "verify: install gitleaks (https://github.com/gitleaks/gitleaks) to scan for secrets" >&2
  exit 1
fi
gitleaks git --no-banner --redact .
git diff HEAD | gitleaks stdin --no-banner --redact
# git diff skips new files until they are added, so scan each untracked, unignored file too.
git ls-files -z --others --exclude-standard | xargs -0 -r -n1 gitleaks dir --no-banner --redact --log-level warn

echo "verify: green"
