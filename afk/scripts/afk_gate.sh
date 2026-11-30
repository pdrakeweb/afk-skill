#!/bin/sh
# afk_gate.sh — PreToolUse backstop installed by the afk skill while the user
# is away. POSIX sh; no dependencies beyond git and coreutils (python is used
# for JSON parsing when present, and never required).
#
# It is a BACKSTOP, not the policy. The policy is afk/references/tiers.md. This
# hook blocks only the "must not, unless explicitly allowed" commands it can
# recognise in a Bash tool call:
#   - git push --force / -f / --force-with-lease / --mirror / +refspec
#   - git push to the default or a protected branch (incl. --all, HEAD)
#   - git push --delete / -d / :refspec, and tag pushes (--tags, refs/tags/)
#   - gh pr merge (the base may be protected; allow it via .afk/grants)
#   - npm|pnpm|yarn publish, cargo publish, twine upload, gh release create
#   - any `deny: <ERE>` line in .afk/gate.conf (prod deploy commands)
# A command matching an `ALLOW <ERE>` line in .afk/grants is let through: that
# file is where recorded explicit allowances (tiers.md (a)) live.
#
# Exit 0 = allow. Exit 2 = deny (Claude Code feeds stderr back to the agent).
# It never widens anything: it can only refuse a call that would otherwise run.

set -u

AFK_DIR="${CLAUDE_PROJECT_DIR:-.}/.afk"
input=$(cat)

# --- extract the command -----------------------------------------------------
cmd=""
parsed=0
for py in python3 python; do
    if command -v "$py" >/dev/null 2>&1 && "$py" -c 'import json' >/dev/null 2>&1; then
        cmd=$(printf '%s' "$input" | "$py" -c '
import json, sys
try:
    d = json.load(sys.stdin)
except Exception:
    sys.exit(4)
if d.get("tool_name") != "Bash":
    sys.exit(3)
print((d.get("tool_input") or {}).get("command", ""))
')
        rc=$?
        [ "$rc" -eq 3 ] && exit 0          # not a Bash call: nothing to gate
        [ "$rc" -eq 0 ] && parsed=1
        break
    fi
done
if [ "$parsed" -eq 0 ]; then
    # No working python, or unparseable input. Only gate Bash calls, and match
    # against the raw event text: this can over-block, never under-block.
    case "$input" in
        *'"tool_name"'*'"Bash"'*) cmd=$input ;;
        *) exit 0 ;;
    esac
fi

flat=$(printf '%s' "$cmd" | tr '\n\r\t' '   ')
# raw-event fallback: turn JSON punctuation into spaces so word boundaries hold
[ "$parsed" -eq 0 ] && flat=$(printf '%s' "$flat" | tr '"{},\\' '     ')

# --- recorded explicit allowances win ----------------------------------------
if [ -f "$AFK_DIR/grants" ]; then
    while IFS= read -r line; do
        case "$line" in
            ALLOW\ *)
                re=${line#ALLOW }
                re=${re%%  #*}              # strip a trailing "  # source: ..."
                [ -n "$re" ] && printf '%s' "$flat" | grep -Eq -- "$re" && exit 0
                ;;
        esac
    done < "$AFK_DIR/grants"
fi

# --- protected branches ------------------------------------------------------
protected="main master"
default=$(git symbolic-ref --short refs/remotes/origin/HEAD 2>/dev/null | sed 's#^origin/##')
[ -n "$default" ] && protected="$protected $default"
if [ -f "$AFK_DIR/gate.conf" ]; then
    extra=$(sed -n 's/^protected:[[:space:]]*//p' "$AFK_DIR/gate.conf" | tr '\n' ' ')
    protected="$protected $extra"
fi

is_protected() {
    b=${1#refs/heads/}
    for p in $protected; do
        # shellcheck disable=SC2254
        case "$b" in $p) return 0 ;; esac
    done
    return 1
}

reason=""

check_push() {
    seg=$1
    printf '%s' " $seg " | grep -Eq '[[:space:]](--force|--force-with-lease(=[^[:space:]]*)?|--force-if-includes|-f|--mirror)[[:space:]]' \
        && { reason="force-push"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]](--delete|-d|--prune)[[:space:]]' \
        && { reason="remote delete"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]](--tags|--follow-tags)[[:space:]]' \
        && { reason="tag push"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]]--all[[:space:]]' \
        && { reason="push --all (includes protected branches)"; return; }

    # positional args after "push": remote, then refspecs
    after=$(printf '%s' "$seg" | sed -n 's/.*[[:space:]]push\([[:space:]].*\)\{0,1\}$/\1/p')
    set -f
    # shellcheck disable=SC2086
    set -- $after
    set +f
    remote=""
    nref=0
    for tok in "$@"; do
        case "$tok" in
            -o|--push-option|--repo|--receive-pack|--exec) continue ;;
            -*) continue ;;
        esac
        if [ -z "$remote" ]; then remote=$tok; continue; fi
        nref=$((nref + 1))
        case "$tok" in
            +*) reason="force-push (+refspec)"; return ;;
            :*) reason="remote delete (:refspec)"; return ;;
        esac
        dst=$tok
        case "$tok" in *:*) dst=${tok#*:} ;; esac
        case "$dst" in refs/tags/*) reason="tag push"; return ;; esac
        [ "$dst" = "HEAD" ] && dst=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
        if is_protected "$dst"; then reason="push to protected branch '$dst'"; return; fi
    done
    if [ "$nref" -eq 0 ]; then
        cur=$(git rev-parse --abbrev-ref HEAD 2>/dev/null)
        if [ -n "$cur" ] && is_protected "$cur"; then
            reason="push of protected branch '$cur' (no refspec)"; return
        fi
    fi
}

check_segment() {
    seg=$1
    if printf '%s' " $seg" | grep -Eq '[[:space:]]git([[:space:]]+-[^[:space:]]+([[:space:]]+[^-[:space:]][^[:space:]]*)?)*[[:space:]]+push([[:space:]]|$)'; then
        check_push "$seg"; [ -n "$reason" ] && return
    fi
    printf '%s' " $seg " | grep -Eq '[[:space:]](npm|pnpm|yarn)[[:space:]](.*[[:space:]])?publish[[:space:]]' \
        && { reason="package publish"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]]cargo[[:space:]]+publish[[:space:]]' \
        && { reason="cargo publish"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]]twine[[:space:]]+upload[[:space:]]' \
        && { reason="twine upload"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]]gh[[:space:]]+release[[:space:]]+create[[:space:]]' \
        && { reason="release create"; return; }
    printf '%s' " $seg " | grep -Eq '[[:space:]]gh[[:space:]]+pr[[:space:]]+merge[[:space:]]' \
        && { reason="PR merge (base may be protected)"; return; }
    if [ -f "$AFK_DIR/gate.conf" ]; then
        while IFS= read -r line; do
            case "$line" in
                deny:*)
                    re=$(printf '%s' "${line#deny:}" | sed 's/^[[:space:]]*//')
                    [ -n "$re" ] && printf '%s' "$seg" | grep -Eq -- "$re" \
                        && { reason="gate.conf deny: $re"; return; }
                    ;;
            esac
        done < "$AFK_DIR/gate.conf"
    fi
}

# split on ; && || | and newlines, check each command segment
segments=$(printf '%s\n' "$flat" | awk '{ gsub(/&&|\|\||;|\|/, "\n"); print }')
oldifs=$IFS
IFS='
'
for s in $segments; do
    IFS=$oldifs
    check_segment "$s"
    [ -n "$reason" ] && break
    IFS='
'
done
IFS=$oldifs

[ -z "$reason" ] && exit 0

# --- deny --------------------------------------------------------------------
ts=$(date -u +%Y-%m-%dT%H-%M-%SZ)
iso=$(date -u +%Y-%m-%dT%H:%M:%SZ)

case "$flat" in
    *afk-gate-selftest*)
        mkdir -p "$AFK_DIR/gate" 2>/dev/null
        printf 'at: %s\nresult: denied\nreason: %s\n' "$iso" "$reason" \
            > "$AFK_DIR/gate/selftest.ok" 2>/dev/null
        echo "AFK GATE SELFTEST: denied as expected ($reason)" >&2
        exit 2
        ;;
esac

mkdir -p "$AFK_DIR/blocked" 2>/dev/null
f="$AFK_DIR/blocked/BLOCKED_${ts}-gate.md"
{
    printf '# BLOCKED by the AFK gate — %s\n' "$reason"
    printf 'at: %s\n' "$iso"
    printf 'tier: high (must-not list, no recorded allowance)\n'
    printf 'trigger: PreToolUse hook .afk/afk_gate.sh\n\n'
    printf '## Command\n\n```\n%s\n```\n\n' "$cmd"
    printf '## To allow on return\n'
    printf 'Run it yourself, or record an explicit allowance in .afk/grants:\n'
    printf '`ALLOW <regex>  # source: <who said so, where>`\n'
} > "$f" 2>/dev/null
[ -f "$AFK_DIR/progress.md" ] && \
    printf -- '- `%s` — GATE denied: %s → %s\n' "$iso" "$reason" "${f#"${CLAUDE_PROJECT_DIR:-.}"/}" \
    >> "$AFK_DIR/progress.md" 2>/dev/null

cat >&2 <<EOF
AFK GATE: denied — $reason.
This is on the must-not list (afk/references/tiers.md) and no recorded
allowance in .afk/grants covers it. Do not retry or work around it. Return to
the supervisor; it will log the block. Written: $f
EOF
exit 2
