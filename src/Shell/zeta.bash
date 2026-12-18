# zeta.bash - the bash half of Zeta.
#
# Sourced by the rcfile Zeta generates for `zeta shell bash`. Renders the same theme as the
# PowerShell prompt from ~/.zeta/theme.bash (generated), and exposes a `zeta` command so the
# framework is not PowerShell-only.
#
# Hot path rule: the prompt must not fork. Segment functions write to REPLY instead of echoing,
# time comes from EPOCHREALTIME / printf %()T, and only git shells out (cached for 2s).

declare -A __zeta_grad_cache=()

# ---------------------------------------------------------------------------- theme loading

__zeta_theme_load() {
    [ -n "$ZETA_THEME_FILE" ] && [ -f "$ZETA_THEME_FILE" ] || return 1
    # shellcheck disable=SC1090
    . "$ZETA_THEME_FILE"
    __zeta_theme_stamp=$(stat -c %Y "$ZETA_THEME_FILE" 2>/dev/null || printf '0')
    ZETA_PROMPT_READY=1
    __zeta_completion_colors
    __zeta_readline_init
    return 0
}

__zeta_theme_check() {
    [ -n "$ZETA_THEME_FILE" ] || return 0
    local stamp
    stamp=$(stat -c %Y "$ZETA_THEME_FILE" 2>/dev/null || printf '0')
    if [ "$stamp" != "$__zeta_theme_stamp" ]; then
        __zeta_theme_load
    fi
}

# Checking mtime costs a fork, so do it every few prompts rather than every prompt.
__zeta_theme_tick() {
    __zeta_ticks=$(( ${__zeta_ticks:-0} + 1 ))
    if [ $(( __zeta_ticks % 10 )) -eq 0 ]; then
        __zeta_theme_check
    fi
}

# ---------------------------------------------------------------------------- elevation

# Elevation is fixed for the life of this shell, so probe once at boot. ZETA_ELEVATED=0|1
# overrides the probe (used by tests and by callers that already know the token state).
__zeta_detect_elevated() {
    if [ -n "${ZETA_ELEVATED:-}" ]; then
        case "$ZETA_ELEVATED" in
            1|true|yes|on) return 0 ;;
            0|false|no|off) return 1 ;;
        esac
    fi
    case "${OSTYPE:-}" in
        msys*|cygwin*|win32*)
            # MSYS lists the Administrators group only for an elevated token; net session
            # is a fallback when the group numbering differs between releases.
            local groups
            groups=$(id -G 2>/dev/null)
            case " $groups " in
                *" 544 "*|*" 114 "*|*" 405504 "*) return 0 ;;
            esac
            net session >/dev/null 2>&1
            return $?
            ;;
        *)
            [ "${EUID:-$(id -u 2>/dev/null)}" = "0" ]
            ;;
    esac
}

# ---------------------------------------------------------------------------- segments

# Convert a Windows drive path (C:\Users\me) or POSIX path to an MSYS path. Sets REPLY.
__zeta_msys_path() {
    case "$1" in
        [A-Za-z]:[\\/]*)
            local drive=${1:0:1}
            local rest=${1:2}
            rest=${rest//\\//}
            while [ "${rest%/}" != "$rest" ]; do rest=${rest%/}; done
            REPLY="/${drive,,}$rest"
            ;;
        /*)
            if [ "$1" = "/" ]; then REPLY='/'; else REPLY=${1%/}; fi
            ;;
        *)
            REPLY='' ;;
    esac
}

# Physical Windows path behind Git Bash's /tmp mount. Reading /proc/mounts uses
# builtins only, so the prompt does not fork. Sets REPLY.
__zeta_tmp_root() {
    if [ -n "${__zeta_tmp_root_posix:-}" ]; then
        REPLY=$__zeta_tmp_root_posix
        return 0
    fi

    local dev mnt rest
    if [ -r /proc/mounts ]; then
        while read -r dev mnt rest; do
            if [ "$mnt" = "/tmp" ]; then
                # /proc/mounts escapes spaces and backslashes; use the env fallbacks instead.
                case "$dev" in
                    *"\\"*) continue ;;
                esac
                __zeta_msys_path "$dev"
                if [ -n "$REPLY" ]; then
                    __zeta_tmp_root_posix=$REPLY
                    return 0
                fi
            fi
        done < /proc/mounts
    fi

    local base=${LOCALAPPDATA:-}
    if [ -n "$base" ]; then
        __zeta_msys_path "$base"
        if [ -n "$REPLY" ] && [ -d "$REPLY/Temp" ]; then
            __zeta_tmp_root_posix="$REPLY/Temp"
            REPLY=$__zeta_tmp_root_posix
            return 0
        fi
    fi
    base=${USERPROFILE:-}
    if [ -n "$base" ]; then
        __zeta_msys_path "$base"
        if [ -n "$REPLY" ]; then
            __zeta_tmp_root_posix="$REPLY/AppData/Local/Temp"
            REPLY=$__zeta_tmp_root_posix
            return 0
        fi
    fi
    local home=${HOME:-}
    if [ -n "$home" ] && [ "$home" != "/" ]; then home=${home%/}; fi
    if [ -n "$home" ]; then
        __zeta_tmp_root_posix="$home/AppData/Local/Temp"
        REPLY=$__zeta_tmp_root_posix
        return 0
    fi
    return 1
}

__zeta_seg_dir() {
    local p=$PWD
    local win=0

    # Git Bash can inherit a Windows-style PWD from the parent process; normalise it.
    case "$p" in
        [A-Za-z]:[\\/]*)
            __zeta_msys_path "$p"
            p=$REPLY
            win=1
            ;;
    esac

    local home=${HOME:-}
    if [ -n "$home" ] && [ "$home" != "/" ]; then home=${home%/}; fi

    # Git Bash shows the Windows temp folder as /tmp; PowerShell shows its real,
    # usually home-relative path. Resolve /tmp first so the home shortcut and tail
    # truncation match PowerShell.
    if [ "$win" -eq 0 ]; then
        case "${OSTYPE:-}" in
            msys*|cygwin*|win32*)
                case "$p" in
                    /tmp|/tmp/*)
                        if __zeta_tmp_root; then
                            p="$REPLY${p#/tmp}"
                        fi
                        ;;
                esac
                ;;
        esac
    fi

    # In MSYS/Cygwin, /c/... is the C: drive. PowerShell shows it as C:/...,
    # so keep the drive spelling in the prompt to match it.
    if [ "$win" -eq 0 ]; then
        case "${OSTYPE:-}" in
            msys*|cygwin*|win32*)
                case "$p" in
                    /[A-Za-z]|/[A-Za-z]/*) win=1 ;;
                esac
                ;;
        esac
    fi

    local tilde=0
    if [ -n "$home" ]; then
        local cmp_p=$p cmp_home=$home
        case "${OSTYPE:-}" in
            msys*|cygwin*|win32*)
                # Windows paths ignore case; Git Bash can keep the typed case in PWD.
                cmp_p=${p,,}
                cmp_home=${home,,}
                ;;
        esac
        if [ "$cmp_p" = "$cmp_home" ]; then
            # At home the path is already '~'; a home glyph would read '~ ~'.
            REPLY='~'
            return
        elif [[ $cmp_p == "$cmp_home"/* ]]; then
            p=${p:${#home}+1}
            tilde=1
        fi
    fi

    local IFS='/'
    local -a parts=($p)
    local n=${#parts[@]}
    local out

    if [ "$tilde" -eq 1 ]; then
        # PowerShell keeps '~' plus the last two folders.
        if [ "$n" -gt 2 ]; then
            out="${parts[n-2]}/${parts[n-1]}"
        else
            out="${parts[*]}"
        fi
        if [ -n "$ZETA_GLYPH_FOLDER" ]; then REPLY="$ZETA_GLYPH_FOLDER ~/$out"; else REPLY="~/$out"; fi
        return
    fi

    if [ "$win" -eq 1 ]; then
        local letter=${p:1:1}
        case "$letter" in
            a) letter=A;; b) letter=B;; c) letter=C;; d) letter=D;; e) letter=E;; f) letter=F;;
            g) letter=G;; h) letter=H;; i) letter=I;; j) letter=J;; k) letter=K;; l) letter=L;;
            m) letter=M;; n) letter=N;; o) letter=O;; p) letter=P;; q) letter=Q;; r) letter=R;;
            s) letter=S;; t) letter=T;; u) letter=U;; v) letter=V;; w) letter=W;; x) letter=X;;
            y) letter=Y;; z) letter=Z;;
        esac
        rest=${p:2}
        local display="$letter:$rest"
        parts=($display)
        n=${#parts[@]}
        if [ "$n" -gt 3 ]; then
            out="${parts[n-3]}/${parts[n-2]}/${parts[n-1]}"
        else
            out="$display"
        fi
        if [ -n "$ZETA_GLYPH_FOLDER" ]; then REPLY="$ZETA_GLYPH_FOLDER $out"; else REPLY="$out"; fi
        return
    fi

    if [ "$n" -gt 3 ]; then
        out="${parts[n-3]}/${parts[n-2]}/${parts[n-1]}"
    else
        out="${parts[*]}"
    fi
    if [ -n "$ZETA_GLYPH_FOLDER" ]; then REPLY="$ZETA_GLYPH_FOLDER /$out"; else REPLY="/$out"; fi
}

__zeta_seg_git() {
    local now=${EPOCHREALTIME%%.*}
    now=${now//[!0-9]/}

    if [ -n "${__zeta_git_ts:-}" ] && [ $(( now - __zeta_git_ts )) -lt 2 ]; then
        __zeta_git_tone=$__zeta_git_tone_cached
        REPLY=$__zeta_git_text
        return
    fi

    local out=''
    if [ -n "$ZETA_CORE" ] && [ -x "$ZETA_CORE" ]; then
        out=$("$ZETA_CORE" git --path "$PWD" 2>/dev/null)
    fi

    local text='' tone=''
    if [ -n "$out" ] && [[ $out == OK$'\t'* ]]; then
        local status branch ahead behind staged modified untracked conflict stash detached
        IFS=$'\t' read -r status branch ahead behind staged modified untracked conflict stash detached <<< "$out"
        if [ -n "$branch" ]; then
            text="$ZETA_GLYPH_BRANCH $branch"
            [ "${ahead:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_AHEAD$ahead"
            [ "${behind:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_BEHIND$behind"
            [ "${staged:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_PLUS$staged"
            [ "${modified:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_MODIFIED$modified"
            [ "${untracked:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_UNTRACKED$untracked"
            [ "${conflict:-0}" -gt 0 ] 2>/dev/null && text+=" $ZETA_GLYPH_CONFLICT$conflict"
            # Same tones as PowerShell's git segment: conflict err, dirty warn, clean ok.
            if [ "${conflict:-0}" -gt 0 ] 2>/dev/null; then tone=err
            elif [ "${staged:-0}" -gt 0 ] 2>/dev/null || [ "${modified:-0}" -gt 0 ] 2>/dev/null || [ "${untracked:-0}" -gt 0 ] 2>/dev/null; then tone=warn
            else tone=ok
            fi
        fi
    fi

    __zeta_git_text=$text
    __zeta_git_tone_cached=$tone
    __zeta_git_tone=$tone
    __zeta_git_ts=$now
    REPLY=$text
}

__zeta_seg_venv() {
    [ -n "$VIRTUAL_ENV" ] && REPLY=${VIRTUAL_ENV##*/} || REPLY=''
}

__zeta_seg_status() {
    if [ "${__zeta_exit:-0}" -ne 0 ]; then
        REPLY="$ZETA_GLYPH_CONFLICT ${__zeta_exit}"
    else
        REPLY=''
    fi
}

__zeta_seg_clock() {
    printf -v REPLY '%(%H:%M)T' -1
}

__zeta_seg_time() {
    printf -v REPLY '%(%H:%M:%S)T' -1
}

__zeta_seg_date() {
    printf -v REPLY '%(%Y-%m-%d)T' -1
}

__zeta_seg_duration() {
    if [ "${ZETA_BASH_DURATION:-0}" = "1" ] && [ -n "${__zeta_cmd_start:-}" ] && [ -n "${EPOCHREALTIME:-}" ]; then
        local now=${EPOCHREALTIME/./}
        local start=${__zeta_cmd_start/./}
        local ms=$(( (now - start) / 1000 ))
        if [ "$ms" -ge 500 ]; then
            if [ "$ms" -lt 1000 ]; then REPLY="${ms}ms"; else REPLY=$(awk "BEGIN{printf \"%.2fs\", $ms/1000}"); fi
            return
        fi
    fi
    REPLY=''
}

__zeta_seg_context() {
    local user=${USERNAME:-${USER:-user}}
    local arrow=${ZETA_GLYPH_ARROW:-->}
    local lock=${ZETA_GLYPH_LOCK:-#}
    __zeta_context_tone=''
    if [ -n "${SSH_CONNECTION:-}" ] || [ -n "${SSH_CLIENT:-}" ]; then
        REPLY="$arrow $user@${HOSTNAME%%.*}"
        __zeta_context_tone=warn
    elif [ "${__zeta_elevated:-0}" = "1" ]; then
        REPLY="$lock $user"
        __zeta_context_tone=err
    else
        REPLY=''
    fi
}

# Strip leading and trailing whitespace from $1 and put the result in REPLY.
__zeta_trim() {
    local value=$1
    value=${value#"${value%%[![:space:]]*}"}
    value=${value%"${value##*[![:space:]]}"}
    REPLY=$value
}

# Detect project languages from marker files with the same walk and limits as PowerShell's
# Get-ZetaSensorLangs: four directory levels, node/python/rust/dotnet/go order, first three.
__zeta_seg_langs() {
    local -a names=() versions=()
    local probe=$PWD
    local depth kind parent version line file re venv content proj f
    for (( depth=0; depth<4; depth++ )); do
        [ -d "$probe" ] || break
        for kind in node python rust dotnet go; do
            [ ${#names[@]} -lt 3 ] || break
            case " ${names[*]} " in
                *" $kind "*) continue ;;
            esac
            version=''
            case "$kind" in
                node)
                    [ -f "$probe/package.json" ] || continue
                    if [ -f "$probe/.nvmrc" ]; then
                        IFS= read -r line < "$probe/.nvmrc" || true
                        __zeta_trim "$line"
                        version=$REPLY
                        while [[ $version == v* ]]; do version=${version#v}; done
                    fi
                    ;;
                python)
                    [ -f "$probe/pyproject.toml" ] || [ -f "$probe/requirements.txt" ] || [ -n "${VIRTUAL_ENV:-}" ] || continue
                    if [ -f "$probe/.python-version" ]; then
                        IFS= read -r line < "$probe/.python-version" || true
                        __zeta_trim "$line"
                        version=$REPLY
                    fi
                    if [ -z "$version" ] && [ -n "${VIRTUAL_ENV:-}" ]; then
                        venv=${VIRTUAL_ENV%/}
                        while [[ $venv == */ || $venv == *\\ ]]; do
                            venv=${venv%/}
                            venv=${venv%\\}
                        done
                        version=${venv##*/}
                        version=${version##*\\}
                    fi
                    ;;
                rust)
                    [ -f "$probe/Cargo.toml" ] || continue
                    if [ -f "$probe/rust-toolchain.toml" ]; then
                        re='channel[[:space:]]*=[[:space:]]*"([^"]+)"'
                        while IFS= read -r line || [ -n "$line" ]; do
                            line=${line%$'\r'}
                            if [[ $line =~ $re ]]; then version=${BASH_REMATCH[1]}; break; fi
                        done < "$probe/rust-toolchain.toml"
                    fi
                    ;;
                dotnet)
                    proj=0
                    for f in "$probe"/*.csproj "$probe"/*.fsproj "$probe"/*.sln; do
                        if [ -f "$f" ]; then proj=1; break; fi
                    done
                    [ "$proj" -eq 1 ] || continue
                    if [ -r "$probe/global.json" ]; then
                        content=$(<"$probe/global.json")
                        re='"sdk"[[:space:]]*:[[:space:]]*\{[^}]*"version"[[:space:]]*:[[:space:]]*"([^"]+)"'
                        if [[ $content =~ $re ]]; then version=${BASH_REMATCH[1]}; fi
                    fi
                    ;;
                go)
                    [ -f "$probe/go.mod" ] || continue
                    re='^go[[:space:]]+([0-9.]+)'
                    while IFS= read -r line || [ -n "$line" ]; do
                        line=${line%$'\r'}
                        if [[ $line =~ $re ]]; then version=${BASH_REMATCH[1]}; break; fi
                    done < "$probe/go.mod"
                    ;;
            esac
            names+=("$kind")
            versions+=("$version")
        done
        [ ${#names[@]} -lt 3 ] || break
        parent=${probe%/*}
        [ -n "$parent" ] || parent='/'
        [ "$parent" = "$probe" ] && break
        probe=$parent
    done
    local out='' i label glyph glyph_var
    for (( i=0; i<${#names[@]}; i++ )); do
        kind=${names[$i]}
        version=${versions[$i]}
        case "$kind" in
            node) glyph_var=ZETA_GLYPH_NODE ;;
            python) glyph_var=ZETA_GLYPH_PYTHON ;;
            rust) glyph_var=ZETA_GLYPH_RUST ;;
            dotnet) glyph_var=ZETA_GLYPH_DOTNET ;;
            go) glyph_var=ZETA_GLYPH_GO ;;
        esac
        glyph=${!glyph_var:-}
        if [ -n "$version" ]; then label=$version; else label=$kind; fi
        [ -z "$out" ] || out+='  '
        if [ -n "$glyph" ]; then out+="$glyph $label"; else out+=$label; fi
    done
    REPLY=$out
}

__zeta_seg_kube() {
    REPLY=''
    local config=${KUBECONFIG:-}
    if [ -n "$config" ]; then
        case "${OSTYPE:-}" in
            msys*|cygwin*|win32*) config=${config%%;*} ;;
            *) config=${config%%:*} ;;
        esac
    else
        config="${HOME:-}/.kube/config"
    fi
    case "$config" in
        [A-Za-z]:[\\/]*) __zeta_msys_path "$config"; config=$REPLY ;;
    esac
    [ -n "$config" ] && [ -r "$config" ] || return 0
    local line ctx='' dq='"' sq="'"
    while IFS= read -r line || [ -n "$line" ]; do
        line=${line%$'\r'}
        if [[ $line =~ ^current-context:[[:space:]]*(.+)$ ]]; then
            ctx=${BASH_REMATCH[1]}
            __zeta_trim "$ctx"
            ctx=$REPLY
            while [ -n "$ctx" ]; do
                case "$ctx" in
                    "$dq"*|"$sq"*) ctx=${ctx:1} ;;
                    *) break ;;
                esac
            done
            while [ -n "$ctx" ]; do
                case "$ctx" in
                    *"$dq"|*"$sq") ctx=${ctx:0:${#ctx}-1} ;;
                    *) break ;;
                esac
            done
            break
        fi
    done < "$config"
    [ -n "$ctx" ] || return 0
    if [ ${#ctx} -gt 22 ]; then ctx="${ctx:0:21}…"; fi
    local glyph=${ZETA_GLYPH_KUBE:-}
    if [ -n "$glyph" ]; then REPLY="$glyph $ctx"; else REPLY=$ctx; fi
}

__zeta_seg_aws() {
    local profile=${AWS_PROFILE:-}
    if [ -z "$profile" ]; then profile=${AWS_DEFAULT_PROFILE:-}; fi
    REPLY=''
    [ -n "$profile" ] || return 0
    local glyph=${ZETA_GLYPH_CLOUD:-}
    if [ -n "$glyph" ]; then REPLY="$glyph $profile"; else REPLY=$profile; fi
}

__zeta_seg_battery() {
    __zeta_battery_pct=''
    REPLY=''
    [ -z "${ZETA_NO_BATTERY:-}" ] || return 0
    local raw=${ZETA_BATTERY_PERCENT:-}
    __zeta_trim "$raw"
    raw=$REPLY
    case "$raw" in
        ''|*[!0-9]*) return 0 ;;
    esac
    [ ${#raw} -le 3 ] || return 0
    local pct=$(( 10#$raw ))
    if [ "$pct" -gt 100 ]; then return 0; fi
    __zeta_battery_pct=$pct
    if [ "$pct" -lt 100 ]; then REPLY="${pct}%"; fi
}

# Unknown segment ids are skipped rather than breaking the prompt.
__zeta_segment() {
    REPLY=''
    case "$1" in
        dir) __zeta_seg_dir ;;
        git) __zeta_seg_git ;;
        langs) __zeta_seg_langs ;;
        kube) __zeta_seg_kube ;;
        aws) __zeta_seg_aws ;;
        battery) __zeta_seg_battery ;;
        venv) __zeta_seg_venv ;;
        status) __zeta_seg_status ;;
        clock) __zeta_seg_clock ;;
        time) __zeta_seg_time ;;
        date) __zeta_seg_date ;;
        duration) __zeta_seg_duration ;;
        context) __zeta_seg_context ;;
        *) REPLY='' ;;
    esac
}

# ---------------------------------------------------------------------------- rendering

# Round a non-negative rational to the nearest integer, ties to even (.NET Math.Round).
__zeta_round_channel() {
    local num=$1 den=$2 q rem
    q=$(( num / den ))
    rem=$(( num % den ))
    if [ $(( rem * 2 )) -gt "$den" ] || { [ $(( rem * 2 )) -eq "$den" ] && [ $(( q % 2 )) -eq 1 ]; }; then
        q=$(( q + 1 ))
    fi
    __zeta_round_result=$q
}

# Slow full-palette scan kept for theme files generated before the compact lookup tables
# were exported. Current theme files use the O(1) quantiser below.
__zeta_quantise_bg_linear() {
    local r=$1 g=$2 b=$3 mode=$4
    local -a entries=()
    if [ "$mode" = "256" ]; then
        entries=("${ZETA_XTERM256_RGB[@]}")
    else
        entries=("${ZETA_XTERM16_RGB[@]}")
    fi
    local count=${#entries[@]}
    local i=0 best=0 best_dist=2147483647
    local entry er eg eb rest dr dg db dist
    for entry in "${entries[@]}"; do
        er=${entry%%,*}
        rest=${entry#*,}
        eg=${rest%%,*}
        eb=${rest#*,}
        dr=$(( r - er )); dg=$(( g - eg )); db=$(( b - eb ))
        dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db ))
        if [ "$dist" -lt "$best_dist" ]; then
            best_dist=$dist
            best=$i
        fi
        i=$(( i + 1 ))
    done
    local esc=$'\033'
    if [ "$count" -eq 0 ]; then
        printf -v REPLY '%s[48;2;%d;%d;%dm' "$esc" "$r" "$g" "$b"
    elif [ "$mode" = "256" ]; then
        printf -v REPLY '%s[48;5;%dm' "$esc" "$best"
    else
        local code
        if [ "$best" -lt 8 ]; then code=$(( 40 + best )); else code=$(( 100 + best - 8 )); fi
        printf -v REPLY '%s[%dm' "$esc" "$code"
    fi
}

# Emit the closest 256/16-colour background sequence for an interpolated RGB value.
# The weighted distance is separable by channel, so base16, the 6x6x6 cube and the grey
# ramp each resolve in constant time. Ties always keep the lower palette index.
__zeta_quantise_bg() {
    local r=$1 g=$2 b=$3 mode=$4
    if [ -z "${ZETA_XTERM_CUBE_LEVEL:-}" ] || [ "${ZETA_XTERM_GRAY_STEP:-0}" -le 0 ]; then
        __zeta_quantise_bg_linear "$r" "$g" "$b" "$mode"
        return
    fi
    local esc=$'\033'
    local best=0 best_dist=2147483647 er eg eb dr dg db dist idx
    local rb gb bb rh gh bh val ri gi bi

    # Base 16: nearest of the {0,128} cube, {0,255} cube and grey 192.
    rb=$(( r > 64 ? 1 : 0 )); gb=$(( g > 64 ? 1 : 0 )); bb=$(( b > 64 ? 1 : 0 ))
    val=$(( rb + 2 * gb + 4 * bb ))
    if [ "$val" -eq 7 ]; then idx=8; else idx=$val; fi
    er=$(( rb * 128 )); eg=$(( gb * 128 )); eb=$(( bb * 128 ))
    dr=$(( r - er )); dg=$(( g - eg )); db=$(( b - eb ))
    best_dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db )); best=$idx

    rh=$(( r >= 128 ? 1 : 0 )); gh=$(( g >= 128 ? 1 : 0 )); bh=$(( b >= 128 ? 1 : 0 ))
    val=$(( rh + 2 * gh + 4 * bh ))
    if [ "$val" -eq 0 ]; then idx=0; else idx=$(( 8 + val )); fi
    er=$(( rh * 255 )); eg=$(( gh * 255 )); eb=$(( bh * 255 ))
    dr=$(( r - er )); dg=$(( g - eg )); db=$(( b - eb ))
    dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db ))
    if [ "$dist" -lt "$best_dist" ] || { [ "$dist" -eq "$best_dist" ] && [ "$idx" -lt "$best" ]; }; then
        best=$idx; best_dist=$dist
    fi

    dr=$(( r - 192 )); dg=$(( g - 192 )); db=$(( b - 192 ))
    dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db ))
    if [ "$dist" -lt "$best_dist" ] || { [ "$dist" -eq "$best_dist" ] && [ 7 -lt "$best" ]; }; then
        best=7; best_dist=$dist
    fi

    if [ "$mode" != "256" ]; then
        if [ "$best" -lt 8 ]; then idx=$(( 40 + best )); else idx=$(( 100 + best - 8 )); fi
        printf -v REPLY '%s[%dm' "$esc" "$idx"
        return
    fi

    # 6x6x6 cube: exported channel-level map replaces the 216-entry scan.
    ri=${ZETA_XTERM_CUBE_LEVEL:$r:1}
    gi=${ZETA_XTERM_CUBE_LEVEL:$g:1}
    bi=${ZETA_XTERM_CUBE_LEVEL:$b:1}
    er=${ZETA_XTERM_CUBE_VALUES[$ri]}; eg=${ZETA_XTERM_CUBE_VALUES[$gi]}; eb=${ZETA_XTERM_CUBE_VALUES[$bi]}
    dr=$(( r - er )); dg=$(( g - eg )); db=$(( b - eb ))
    dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db ))
    idx=$(( 16 + 36 * ri + 6 * gi + bi ))
    if [ "$dist" -lt "$best_dist" ]; then best=$idx; best_dist=$dist; fi

    # Greyscale ramp: nearest to the weighted mean, ties to the lower index.
    local delta=$(( 2 * r + 4 * g + 3 * b - 9 * ZETA_XTERM_GRAY_BASE ))
    local span=$(( 9 * ZETA_XTERM_GRAY_STEP ))
    local last=$(( ZETA_XTERM_GRAY_COUNT - 1 ))
    if [ "$delta" -le 0 ]; then
        gi=0
    else
        gi=$(( (delta * 2 + span - 1) / (2 * span) ))
        [ "$gi" -le "$last" ] || gi=$last
    fi
    er=$(( ZETA_XTERM_GRAY_BASE + ZETA_XTERM_GRAY_STEP * gi ))
    dr=$(( r - er )); dg=$(( g - er )); db=$(( b - er ))
    dist=$(( 2 * dr * dr + 4 * dg * dg + 3 * db * db ))
    idx=$(( 232 + gi ))
    if [ "$dist" -lt "$best_dist" ]; then best=$idx; best_dist=$dist; fi

    printf -v REPLY '%s[48;5;%dm' "$esc" "$best"
}

# Build a block cell with a per-character background gradient. Returns 1 when the
# segment has no usable gradient, so the caller can use the normal block renderer.
__zeta_render_gradient() {
    local text=$1 fg=$2 bold_part=$3 gradient=$4
    [ -n "$gradient" ] || return 1
    # The rendered pill repeats on every prompt; cache it so repeated renders skip the
    # per-character interpolation and palette lookup. Mode and style inputs are in the key.
    local cache_key="${ZETA_COLOR:-truecolor}|${fg}|${bold_part}|${gradient}|${text}"
    local cached=${__zeta_grad_cache[$cache_key]:-}
    if [ -n "$cached" ]; then REPLY=$cached; return 0; fi
    local o='\[' c='\]'
    local IFS=';'
    local -a raw_stops=()
    read -ra raw_stops <<< "$gradient"
    local -a g_r=() g_g=() g_b=()
    local stop sr sg sb
    for stop in "${raw_stops[@]}"; do
        IFS=',' read -r sr sg sb <<< "$stop"
        g_r+=("$sr")
        g_g+=("$sg")
        g_b+=("$sb")
    done
    local n=${#g_r[@]}
    [ "$n" -ge 2 ] || return 1
    local out="${o}${fg}${c}${bold_part}"
    local padded=" ${text} "
    local segs=$(( n - 1 ))
    local denom=$(( ${#padded} - 1 ))
    if [ "$denom" -lt 1 ]; then denom=1; fi
    local esc=$'\033'
    local i scaled idx local_num next ar ag ab br bgr bgb rr gg bb seq
    for (( i=0; i<${#padded}; i++ )); do
        scaled=$(( i * segs ))
        idx=$(( scaled / denom ))
        if [ "$idx" -ge $(( n - 1 )) ]; then idx=$(( n - 2 )); fi
        local_num=$(( scaled - idx * denom ))
        next=$(( idx + 1 ))
        ar=${g_r[$idx]}; ag=${g_g[$idx]}; ab=${g_b[$idx]}
        br=${g_r[$next]}; bgr=${g_g[$next]}; bgb=${g_b[$next]}
        __zeta_round_channel $(( ar * denom + (br - ar) * local_num )) "$denom"; rr=$__zeta_round_result
        __zeta_round_channel $(( ag * denom + (bgr - ag) * local_num )) "$denom"; gg=$__zeta_round_result
        __zeta_round_channel $(( ab * denom + (bgb - ab) * local_num )) "$denom"; bb=$__zeta_round_result
        case "${ZETA_COLOR:-truecolor}" in
            256|16)
                __zeta_quantise_bg "$rr" "$gg" "$bb" "$ZETA_COLOR"
                seq=$REPLY
                ;;
            *)
                printf -v seq '%s[48;2;%d;%d;%dm' "$esc" "$rr" "$gg" "$bb"
                ;;
        esac
        out="${out}${o}${seq}${c}${padded:$i:1}"
    done
    REPLY="${out}${o}${ZETA_ANSI_RESET}${c}"
    if [ ${#__zeta_grad_cache[@]} -ge 32 ]; then __zeta_grad_cache=(); fi
    __zeta_grad_cache[$cache_key]=$REPLY
    return 0
}

# Wrap a raw ANSI sequence so readline knows it is zero-width.
__zeta_render() {
    local id=$1
    local text=$2
    local style_var="ZETA_SEG_${id}_STYLE"
    local fg_var="ZETA_SEG_${id}_FG"
    local bg_var="ZETA_SEG_${id}_BG"
    local bold_var="ZETA_SEG_${id}_BOLD"
    local dim_var="ZETA_SEG_${id}_DIM"
    local gradient_var="ZETA_SEG_${id}_GRADIENT"
    local style=${!style_var}
    local fg=${!fg_var}
    local bg=${!bg_var}
    local bold=${!bold_var}
    local dim=${!dim_var}
    local gradient=${!gradient_var}
    local fg_set_var="ZETA_SEG_${id}_FG_SET"
    local fg_set=${!fg_set_var:-1}
    [ -z "$style" ] && style=plain

    if [ "${ZETA_COLOR:-truecolor}" = "none" ]; then
        REPLY=$text
        return
    fi

    # PowerShell falls back to the warn/err tone when a theme leaves context fg unset.
    if [ "$id" = "context" ] && [ "${ZETA_SEG_context_FG_SET:-1}" = "0" ]; then
        case "${__zeta_context_tone:-}" in
            warn) fg=${ZETA_ANSI_WARN:-$fg} ;;
            err) fg=${ZETA_ANSI_ERR:-$fg} ;;
        esac
    fi

    # A theme that leaves git fg unset gets the state colour: clean ok, dirty warn, conflict err.
    if [ "$id" = "git" ] && [ "${ZETA_SEG_git_FG_SET:-1}" = "0" ]; then
        case "${__zeta_git_tone:-}" in
            ok) fg=${ZETA_ANSI_OK:-$fg} ;;
            warn) fg=${ZETA_ANSI_WARN:-$fg} ;;
            err) fg=${ZETA_ANSI_ERR:-$fg} ;;
        esac
    fi

    # Sensor segments keep the PowerShell tone when a theme leaves their fg unset.
    if [ "$fg_set" = "0" ]; then
        case "$id" in
            langs|kube) fg=${ZETA_ANSI_INFO:-$fg} ;;
            aws) fg=${ZETA_ANSI_WARN:-$fg} ;;
            battery)
                if [ -n "${__zeta_battery_pct:-}" ]; then
                    if [ "$__zeta_battery_pct" -le 15 ]; then fg=${ZETA_ANSI_ERR:-$fg}; else fg=${ZETA_ANSI_MUTED:-$fg}; fi
                fi
                ;;
        esac
    fi

    local o='\[' c='\]'
    local is_block=0
    if [ "$style" = "pill" ] || [ "$style" = "block" ]; then is_block=1; fi
    local bold_part=''
    if [ "$bold" = "1" ] && [ -n "${ZETA_ANSI_BOLD:-}" ]; then bold_part="${o}${ZETA_ANSI_BOLD}${c}"; fi
    local dim_part=''
    if [ "$dim" = "1" ] && [ -n "${ZETA_ANSI_DIM:-}" ]; then dim_part="${o}${ZETA_ANSI_DIM}${c}"; fi
    if [ "$is_block" -eq 1 ] && [ -n "$bg" ] && __zeta_render_gradient "$text" "$fg" "$bold_part" "$gradient"; then
        return
    fi
    if [ "$is_block" -eq 1 ] && [ -n "$bg" ]; then
        REPLY="${o}${bg}${c}${o}${fg}${c}${bold_part} ${text} ${o}${ZETA_ANSI_RESET}${c}"
    else
        REPLY="${o}${fg}${c}${bold_part}${dim_part}${text}${o}${ZETA_ANSI_RESET}${c}"
    fi
}

__zeta_segment_is_block() {
    local id=$1 style_var seg_style bg_var bg_set_var bg_set
    style_var="ZETA_SEG_${id}_STYLE"
    seg_style=${!style_var}
    bg_var="ZETA_SEG_${id}_BG"
    bg_set_var="ZETA_SEG_${id}_BG_SET"
    bg_set=${!bg_set_var:-0}
    REPLY=0
    case "$seg_style" in
        pill|block)
            if [ -n "${!bg_var:-}" ] || [ "$bg_set" = "1" ]; then REPLY=1; fi
            ;;
    esac
}

# Visible width of the kept left cells. Reads the caller's l_ids/l_texts/l_blocks/l_keep
# arrays and sets left_width in the caller's scope (Bash dynamic scoping), so the prompt
# fit pass stays fork-free.
__zeta_left_width() {
    left_width=0
    local seen=0 prev=0 gap k t b
    for (( k=0; k<${#l_ids[@]}; k++ )); do
        [ "${l_keep[$k]:-0}" = "1" ] || continue
        t=${l_texts[$k]}; b=${l_blocks[$k]}
        gap=0
        if [ "$seen" -eq 0 ]; then
            [ "$b" -eq 0 ] && gap=1
            seen=1
        elif [ "$prev" -eq 0 ]; then
            gap=1
        fi
        left_width=$(( left_width + gap + ${#t} + (b ? 2 : 0) ))
        prev=$b
    done
}

__zeta_build_prompt() {
    local width=${ZETA_WIDTH:-${COLUMNS:-80}}
    local o='\[' c='\]'
    local id text rendered is_block
    local frame_width=$(( ${#ZETA_GLYPH_CORNER} + ${#ZETA_GLYPH_DASH} ))
    # Plain colour mode adds one space after the frame.
    if [ "${ZETA_COLOR:-truecolor}" = "none" ]; then frame_width=$(( frame_width + 1 )); fi

    # Collect right then left. Right is measured first so left fitting reserves the
    # same space as PowerShell's Fit-ZetaCells.
    local -a r_ids=() r_texts=() r_blocks=() l_ids=() l_texts=() l_blocks=() l_keep=()
    for id in $ZETA_RIGHT_SEGMENTS; do
        __zeta_segment "$id"
        text=$REPLY
        [ -z "$text" ] && continue
        __zeta_segment_is_block "$id"
        r_ids+=("$id"); r_texts+=("$text"); r_blocks+=("$REPLY")
    done
    for id in $ZETA_LEFT_SEGMENTS; do
        __zeta_segment "$id"
        text=$REPLY
        [ -z "$text" ] && continue
        __zeta_segment_is_block "$id"
        l_ids+=("$id"); l_texts+=("$text"); l_blocks+=("$REPLY"); l_keep+=(1)
    done

    # Same gap rules as PowerShell's Get-ZetaCellLayout.
    local i j right_plain='' right='' rfirst=1 rprev_space=1
    for (( i=0; i<${#r_ids[@]}; i++ )); do
        text=${r_texts[$i]}; is_block=${r_blocks[$i]}
        if [ "$rfirst" -eq 1 ]; then
            if [ "$is_block" -eq 0 ]; then right_plain+=' '; fi
            rfirst=0
        elif [ "$rprev_space" -eq 0 ]; then
            right_plain+=' '
        fi
        if [ "$is_block" -eq 1 ]; then right_plain+=" $text "; rprev_space=1; else right_plain+=$text; rprev_space=0; fi
    done
    local right_len=${#right_plain}

    # Width of the left cells, ignoring dropped cells.
    local left_width=0 max_left=$(( width - right_len - frame_width ))
    __zeta_left_width
    if [ "$max_left" -lt 0 ]; then
        for (( i=0; i<${#l_keep[@]}; i++ )); do l_keep[$i]=0; done
        left_width=0
    elif [ "$left_width" -gt "$max_left" ]; then
        # Keep context + dir + git; drop right-most extras first, then ellipsise dir.
        for (( j=${#l_ids[@]}-1; j>=0 && left_width>max_left; j-- )); do
            case "${l_ids[$j]}" in
                context|dir|git) continue ;;
            esac
            l_keep[$j]=0
            __zeta_left_width
        done
        if [ "$left_width" -gt "$max_left" ]; then
            local text_width available keep
            for (( i=0; i<${#l_ids[@]}; i++ )); do
                [ "${l_keep[$i]:-0}" = "1" ] || continue
                [ "${l_ids[$i]}" = "dir" ] || continue
                text_width=${#l_texts[$i]}
                available=$(( max_left - (left_width - text_width) ))
                if [ "$available" -lt 1 ]; then break; fi
                if [ "$text_width" -gt "$available" ]; then
                    keep=$(( available - 1 ))
                    if [ "$keep" -lt 0 ]; then keep=0; fi
                    if [ "$keep" -gt "$text_width" ]; then keep=$text_width; fi
                    l_texts[$i]="${l_texts[$i]:0:$keep}…"
                    left_width=$(( left_width - text_width + keep + 1 ))
                fi
                break
            done
        fi
    fi

    local left='' left_plain='' seen=0 prev_space=0
    for (( i=0; i<${#l_ids[@]}; i++ )); do
        [ "${l_keep[$i]:-0}" = "1" ] || continue
        id=${l_ids[$i]}; text=${l_texts[$i]}; is_block=${l_blocks[$i]}
        __zeta_render "$id" "$text"
        rendered=$REPLY
        if [ "$seen" -eq 0 ]; then
            if [ "$is_block" -eq 0 ]; then left+=' '; left_plain+=' '; fi
            seen=1
        elif [ "$prev_space" -eq 0 ]; then
            left+=' '; left_plain+=' '
        fi
        left+=$rendered
        if [ "$is_block" -eq 1 ]; then left_plain+=" $text "; prev_space=1; else left_plain+=$text; prev_space=0; fi
    done

    local rfirst=1 rprev_space=1
    for (( i=0; i<${#r_ids[@]}; i++ )); do
        id=${r_ids[$i]}; text=${r_texts[$i]}; is_block=${r_blocks[$i]}
        __zeta_render "$id" "$text"
        if [ "$rfirst" -eq 1 ]; then
            if [ "$is_block" -eq 0 ]; then right+=' '; fi
            rfirst=0
        elif [ "$rprev_space" -eq 0 ]; then
            right+=' '
        fi
        right+=$REPLY
        if [ "$is_block" -eq 1 ]; then rprev_space=1; else rprev_space=0; fi
    done

    local left_len=$(( ${#left_plain} + frame_width ))
    local pad=''
    local pad_len=$(( width - left_len - right_len ))

    if [ "${ZETA_COLOR:-truecolor}" = "none" ]; then
        PS1="$ZETA_GLYPH_CORNER$ZETA_GLYPH_DASH $left_plain"
        if [ -n "$right_plain" ] && [ "$pad_len" -gt 0 ]; then
            local pad_plain
            printf -v pad_plain '%*s' "$pad_len" ''
            PS1+="$pad_plain$right_plain"
        fi
        PS1+=$'\n'"$ZETA_GLYPH_CORNEREND$ZETA_GLYPH_DASH$ZETA_GLYPH_PROMPT "
        PS2="$ZETA_GLYPH_CORNEREND$ZETA_GLYPH_DASH$ZETA_GLYPH_PROMPT "
        return
    fi

    local muted="${o}${ZETA_ANSI_MUTED}${c}"
    local accent="${o}${ZETA_ANSI_ACCENT}${c}"
    local reset="${o}${ZETA_ANSI_RESET}${c}"

    if [ "$right_len" -gt 0 ] && [ "$pad_len" -gt 0 ]; then
        printf -v pad '%*s' "$pad_len" ''
    fi

    PS1="${muted}${ZETA_GLYPH_CORNER}${ZETA_GLYPH_DASH}${reset}${left}${pad}${right}"
    PS1+=$'\n'"${muted}${ZETA_GLYPH_CORNEREND}${ZETA_GLYPH_DASH}${reset}${accent}${ZETA_GLYPH_PROMPT}${reset} "
    # Theme the bash continuation prompt with the same frame and accent.
    PS2="${muted}${ZETA_GLYPH_CORNEREND}${ZETA_GLYPH_DASH}${reset}${accent}${ZETA_GLYPH_PROMPT}${reset} "
}

__zeta_duration_start() {
    if [ "${ZETA_BASH_DURATION:-0}" = "1" ] && [ -z "${__zeta_in_prompt:-}" ]; then
        __zeta_cmd_start=${EPOCHREALTIME:-}
    fi
}

# ---------------------------------------------------------------------------- frecency jump

__zeta_z_record() {
    [ -n "$ZETA_CORE" ] && [ -x "$ZETA_CORE" ] || return 0
    [ "$PWD" = "${__zeta_last_dir:-}" ] && return 0
    __zeta_last_dir=$PWD
    "$ZETA_CORE" z add --path "$PWD" 2>/dev/null || true
}

z() {
    # Same index as the PowerShell `z`: both shells feed and read one frecency db.
    local arg=${1:-}
    local term=''
    local want_list=0

    case "$arg" in
        '')
            printf 'usage: z <part-of-path> | z -l [term] | z -\n' >&2
            return 2
            ;;
        -l|--list)
            want_list=1
            term=${2:-}
            ;;
        -)
            if [ -n "${OLDPWD:-}" ] && [ -d "$OLDPWD" ]; then cd "$OLDPWD" || return 1; printf '%s\n' "$PWD"; fi
            return 0
            ;;
        *)
            term=$arg
            ;;
    esac

    if [ -z "${ZETA_CORE:-}" ] || [ ! -x "$ZETA_CORE" ]; then
        printf 'z: sensor binary missing (ZETA_CORE)\n' >&2
        return 1
    fi

    if [ "$want_list" = 1 ]; then
        "$ZETA_CORE" z query --term "$term" --limit 10 2>/dev/null |
            while IFS=$'\t' read -r score path; do [ -n "$path" ] && printf '%6.2f  %s\n' "$score" "$path"; done
        return 0
    fi

    local first best
    first=$("$ZETA_CORE" z query --term "$term" --limit 1 2>/dev/null | head -n 1)
    best=${first#*$'\t'}
    if [ -z "$best" ] || [ ! -d "$best" ]; then
        printf 'z: no match for %s\n' "$term" >&2
        return 1
    fi
    cd "$best" || return 1
    printf '%s\n' "$PWD"
}

# ---------------------------------------------------------------------------- prompt hook

__zeta_precmd() {
    local code=$?
    __zeta_in_prompt=1
    __zeta_exit=$code
    __zeta_theme_tick
    __zeta_z_record
    __zeta_build_prompt
    unset __zeta_in_prompt
    __zeta_cmd_start=''
}

__zeta_install_prompt() {
    [ "$ZETA_PROMPT_INSTALLED" = "1" ] && return 0
    case "${PROMPT_COMMAND:-}" in
        *__zeta_precmd*) ;;
        '') PROMPT_COMMAND='__zeta_precmd' ;;
        *) PROMPT_COMMAND="__zeta_precmd; $PROMPT_COMMAND" ;;
    esac
    if [ "${ZETA_BASH_DURATION:-0}" = "1" ]; then
        trap '__zeta_duration_start' DEBUG
    fi
    ZETA_PROMPT_INSTALLED=1
}

# ---------------------------------------------------------------------------- zeta command

__zeta_theme_list() {
    if [ -d "$ZETA_THEMES_DIR" ]; then
        local f
        for f in "$ZETA_THEMES_DIR"/*.json; do
            [ -e "$f" ] || continue
            f=${f##*/}
            printf '  %s\n' "${f%.json}"
        done
    else
        printf '  (themes directory not found: %s)\n' "${ZETA_THEMES_DIR:-unset}"
    fi
}

__zeta_theme_set() {
    local name=$1
    if [ -z "$name" ]; then
        printf 'usage: zeta theme set <name>\n' >&2
        return 2
    fi
    if [ -z "${ZETA_MANIFEST:-}" ]; then
        printf 'zeta: module path unknown (ZETA_MANIFEST unset)\n' >&2
        return 1
    fi
    local ps=${ZETA_POWERSHELL:-powershell.exe}
    "$ps" -NoProfile -Command "Import-Module '$ZETA_MANIFEST' -ErrorAction Stop; Set-ZetaTheme -Name '$name' -Persist | Out-Null" || return $?
    __zeta_theme_load
    printf 'theme: %s\n' "$ZETA_THEME"
}

__zeta_doctor() {
    printf 'zeta %s\n' "${ZETA_VERSION:-?}"
    printf 'bash         : %s\n' "$BASH_VERSION"
    printf 'theme        : %s (%s)\n' "${ZETA_THEME:-unset}" "${ZETA_COLOR:-?}"
    printf 'glyphs       : %s\n' "${ZETA_GLYPHS:-?}"
    printf 'theme file   : %s\n' "$( [ -f "$ZETA_THEME_FILE" ] && printf 'ok' || printf 'MISSING' )"
    printf 'sensor       : %s\n' "$( [ -x "$ZETA_CORE" ] && printf '%s' "$ZETA_CORE" || printf 'not built - git segment will be empty' )"
    printf 'module       : %s\n' "${ZETA_MANIFEST:-unset}"
    printf 'git          : %s\n' "$(command -v git || printf 'missing')"
    printf 'powershell   : %s\n' "${ZETA_POWERSHELL:-missing}"
}

__zeta_shells() {
    printf '%-10s %s\n' 'bash' "(current) $BASH"
    [ -n "${ZETA_POWERSHELL:-}" ] && printf '%-10s %s\n' 'pwsh' "zeta shell ps  (returns to PowerShell in this directory)"
    printf '\nuse: zeta shell ps   |   exit\n'
}

__zeta_inspect() {
    # Dump the real PS1 so a prompt problem can be diagnosed without guessing at a photo.
    local opens closes lines
    opens=$(printf '%s' "$PS1" | grep -o '\\\[' | wc -l)
    closes=$(printf '%s' "$PS1" | grep -o '\\\]' | wc -l)
    lines=$(printf '%s' "$PS1" | wc -l)
    printf 'columns   : %s\n' "${COLUMNS:-unset}"
    printf 'lines     : %s (expect 1 newline)\n' "$lines"
    printf 'chars     : %s\n' "${#PS1}"
    printf 'markers   : %s open / %s close\n' "$opens" "$closes"
    printf 'theme     : %s / %s\n' "${ZETA_THEME:-?}" "${ZETA_COLOR:-?}"
    printf 'segments  : %s | %s\n' "${ZETA_LEFT_SEGMENTS:-}" "${ZETA_RIGHT_SEGMENTS:-}"
    printf 'ps1-escaped:\n%s\n' "$(printf '%s' "$PS1" | cat -v)"
}

__zeta_help() {
    cat <<'EOF'
zeta - bash half of Zeta

  zeta theme list            list themes
  zeta theme set <name>      switch theme (applies to PowerShell and bash)
  zeta theme show            current theme details
  zeta <Tab>                 complete commands, themes, config keys and values
  zeta shell ps              leave bash; PowerShell resumes in this directory
  zeta shell inspect         dump PS1 with escapes visible (for bug reports)
  z <part-of-path>           frecency jump (shared with PowerShell)
  z -l [term]                list matches
  z -                        previous directory
  zeta doctor                diagnose the bash side
  zeta version               versions
  exit                       same as `zeta shell ps`

The prompt is generated from the same theme as PowerShell's; changing the theme in either
shell updates the other within a few prompts.
EOF
}

zeta() {
    local cmd=${1:-help}
    shift 2>/dev/null || true
    case "$cmd" in
        theme)
            case "${1:-list}" in
                list) __zeta_theme_list ;;
                set) __zeta_theme_set "${2:-}" ;;
                show)
                    printf 'theme  : %s\ncolor  : %s\nglyphs : %s\n' "${ZETA_THEME:-unset}" "${ZETA_COLOR:-?}" "${ZETA_GLYPHS:-?}"
                    ;;
                *) printf 'usage: zeta theme list|set <name>|show\n' ;;
            esac
            ;;
        shell)
            case "${1:-list}" in
                ps|powershell|pwsh|ps7) printf 'leaving bash...\n'; exit 0 ;;
                bash) printf 'already in bash\n' ;;
                inspect) __zeta_inspect ;;
                *) __zeta_shells ;;
            esac
            ;;
        ps|powershell|pwsh|ps7) printf 'leaving bash...\n'; exit 0 ;;
        doctor) __zeta_doctor ;;
        version) printf 'zeta %s\nbash %s\ncore %s\n' "${ZETA_VERSION:-?}" "$BASH_VERSION" "${ZETA_CORE:-missing}" ;;
        help|--help|-h) __zeta_help ;;
        *) __zeta_help ;;
    esac
}

# ---------------------------------------------------------------------------- completion

# Merge the active theme's completion colours into LS_COLORS. Readline colours the common
# prefix from the custom suffix and candidate items from fi (falling back to no). Every
# other entry is kept as-is. Zeta remembers the exact entries it wrote (and exports that
# list so nested shells can replace them); any other entry is the user's own and is never
# overwritten. Readline reads LS_COLORS when the shell starts, so a theme change reaches
# the next Bash session (or `zeta shell bash`). Set ZETA_COMP_PREFIX_COLOR or
# ZETA_COMP_ITEM_COLOR (SGR parameters such as 38;2;255;0;0 or 01;35) to keep your own
# completion colours across theme changes.
__zeta_completion_colors() {
    local prefix_sgr='' item_sgr=''
    if [ -n "${ZETA_COMP_PREFIX_COLOR:-}" ]; then
        prefix_sgr=$ZETA_COMP_PREFIX_COLOR
    elif [ "${ZETA_COLOR:-truecolor}" != "none" ]; then
        prefix_sgr=${ZETA_THEME_COMP_PREFIX_SGR:-}
    fi
    if [ -n "${ZETA_COMP_ITEM_COLOR:-}" ]; then
        item_sgr=$ZETA_COMP_ITEM_COLOR
    elif [ "${ZETA_COLOR:-truecolor}" != "none" ]; then
        item_sgr=${ZETA_THEME_COMP_ITEM_SGR:-}
    fi

    local -a managed=() user=() next_managed=()
    local rest=${__zeta_comp_managed:-} entry key value i matched
    while [ -n "$rest" ]; do
        entry=${rest%%:*}
        case "$rest" in
            *:*) rest=${rest#*:} ;;
            *) rest='' ;;
        esac
        [ -n "$entry" ] && managed+=("$entry")
    done

    rest=${LS_COLORS:-}
    while [ -n "$rest" ]; do
        entry=${rest%%:*}
        case "$rest" in
            *:*) rest=${rest#*:} ;;
            *) rest='' ;;
        esac
        [ -n "$entry" ] || continue
        matched=0
        for i in "${!managed[@]}"; do
            if [ "${managed[$i]}" = "$entry" ]; then
                unset 'managed[$i]'
                matched=1
                break
            fi
        done
        [ "$matched" -eq 0 ] && user+=("$entry")
    done

    local prefix_user=0 item_user=0
    for entry in "${user[@]}"; do
        key=${entry%%=*}
        value=${entry#*=}
        case "$key" in
            '*readline-colored-completion-prefix'|'*.readline-colored-completion-prefix')
                prefix_user=1
                ;;
            fi)
                item_user=1
                ;;
            no)
                [ -n "$value" ] && item_user=1
                ;;
        esac
    done

    local -a out=("${user[@]}")
    if [ "$prefix_user" -eq 0 ] && [ -n "$prefix_sgr" ]; then
        out+=("*readline-colored-completion-prefix=$prefix_sgr")
        out+=("*.readline-colored-completion-prefix=$prefix_sgr")
        next_managed+=("*readline-colored-completion-prefix=$prefix_sgr")
        next_managed+=("*.readline-colored-completion-prefix=$prefix_sgr")
    fi
    if [ "$item_user" -eq 0 ] && [ -n "$item_sgr" ]; then
        out+=("fi=$item_sgr")
        next_managed+=("fi=$item_sgr")
    fi
    if [ "${#out[@]}" -gt 0 ]; then
        local IFS=':'
        export LS_COLORS="${out[*]}"
    else
        unset LS_COLORS
    fi
    if [ "${#next_managed[@]}" -gt 0 ]; then
        local IFS=':'
        export __zeta_comp_managed="${next_managed[*]}"
    else
        unset __zeta_comp_managed
    fi
    return 0
}

# Give readline an init file that enables completion colours before the user's own inputrc
# is included, so the user's explicit settings still win. Readline reads INPUTRC when the
# shell starts, which is why this runs during theme load.
__zeta_readline_init() {
    [ -n "${ZETA_THEME_FILE:-}" ] || return 0
    local target="${ZETA_THEME_FILE}.inputrc"
    local user='' first=''
    if [ -n "${INPUTRC:-}" ] && [ "$INPUTRC" != "$target" ] && [ -f "$INPUTRC" ]; then
        IFS= read -r first < "$INPUTRC" 2>/dev/null || true
    fi
    if [ -n "${INPUTRC:-}" ] && [ "$INPUTRC" != "$target" ] && [ "$first" != '# zeta inputrc' ] && [ -f "$INPUTRC" ]; then
        user=$INPUTRC
    elif [ -n "${ZETA_USER_INPUTRC:-}" ] && [ -f "$ZETA_USER_INPUTRC" ]; then
        user=$ZETA_USER_INPUTRC
    elif [ -f "${HOME:-}/.inputrc" ]; then
        user="${HOME}/.inputrc"
    elif [ -f /etc/inputrc ]; then
        user=/etc/inputrc
    fi
    if [ -n "$user" ]; then
        export ZETA_USER_INPUTRC="$user"
    fi
    {
        printf '# zeta inputrc\n'
        if [ "${ZETA_COLOR:-truecolor}" != "none" ] || [ -n "${ZETA_COMP_PREFIX_COLOR:-}" ] || [ -n "${ZETA_COMP_ITEM_COLOR:-}" ]; then
            printf 'set colored-stats on\n'
            printf 'set colored-completion-prefix on\n'
        fi
        if [ -n "$user" ]; then
            printf '$include %s\n' "$user"
        fi
    } > "$target" 2>/dev/null || return 0
    # Keep INPUTRC a shell variable so child readline apps do not inherit Zeta's defaults.
    INPUTRC="$target"
    return 0
}

__zeta_complete_themes() {
    local cur=$1 dir file name existing
    COMPREPLY=()
    for dir in "${ZETA_THEMES_DIR:-}" "${ZETA_USER_THEMES_DIR:-}"; do
        [ -n "$dir" ] && [ -d "$dir" ] || continue
        for file in "$dir"/*.json; do
            [ -e "$file" ] || continue
            name=${file##*/}
            name=${name%.json}
            if [ -n "$cur" ]; then
                case "${name,,}" in
                    "${cur,,}"*) ;;
                    *) continue ;;
                esac
            fi
            for existing in "${COMPREPLY[@]}"; do
                [ "$existing" = "$name" ] && continue 2
            done
            COMPREPLY+=("$name")
        done
    done
}

__zeta_complete_plugins() {
    local cur=$1 dir entry name existing
    COMPREPLY=()
    for dir in "${ZETA_PLUGINS_DIR:-}" "${ZETA_USER_PLUGINS_DIR:-}"; do
        [ -n "$dir" ] && [ -d "$dir" ] || continue
        for entry in "$dir"/*/plugin.json; do
            [ -e "$entry" ] || continue
            name=${entry%/plugin.json}
            name=${name##*/}
            if [ -n "$cur" ]; then
                case "${name,,}" in
                    "${cur,,}"*) ;;
                    *) continue ;;
                esac
            fi
            for existing in "${COMPREPLY[@]}"; do
                [ "$existing" = "$name" ] && continue 2
            done
            COMPREPLY+=("$name")
        done
    done
}

__zeta_complete_words() {
    local words=$1 cur=${2,,} word
    COMPREPLY=()
    for word in $words; do
        if [ -z "$cur" ]; then
            COMPREPLY+=("$word")
        else
            case "${word,,}" in
                "$cur"*) COMPREPLY+=("$word") ;;
            esac
        fi
    done
}

__zeta_config_choices() {
    local key=${1,,} pair pair_key
    local IFS=';'
    for pair in ${ZETA_CONFIG_CHOICES:-}; do
        pair_key=${pair%%=*}
        if [ "${pair_key,,}" = "$key" ]; then
            printf '%s\n' "${pair#*=}"
            return 0
        fi
    done
    return 1
}

__zeta_config_is_boolean() {
    local key=${1,,} item
    for item in ${ZETA_CONFIG_BOOLEANS:-}; do
        [ "${item,,}" = "$key" ] && return 0
    done
    return 1
}

# Plain candidates only: readline inserts COMPREPLY straight into the command line, so
# escape codes must never be part of a match. The theme colours the completion prefix via
# LS_COLORS instead.
__zeta_complete() {
    local cur=${COMP_WORDS[COMP_CWORD]:-}
    local first='' second='' third='' third_raw=''
    if [ "$COMP_CWORD" -ge 1 ]; then first=${COMP_WORDS[1],,}; fi
    if [ "$COMP_CWORD" -ge 2 ]; then second=${COMP_WORDS[2],,}; fi
    if [ "$COMP_CWORD" -ge 3 ]; then
        third_raw=${COMP_WORDS[3]}
        third=${third_raw,,}
    fi
    COMPREPLY=()

    if [ "$COMP_CWORD" -le 1 ]; then
        COMPREPLY=($(compgen -W 'nova dash banner theme plugin config segments completion shell doctor ui studio bench update reload version help' -- "$cur"))
        return 0
    fi

    case "$first" in
        theme)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'list set show preview edit next prev' -- "$cur"))
            elif [ "$COMP_CWORD" -eq 3 ]; then
                case "$second" in
                    set|show|preview|edit) __zeta_complete_themes "$cur" ;;
                esac
            fi
            ;;
        dash)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'watch json plain' -- "$cur"))
            fi
            ;;
        plugin)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'list add remove' -- "$cur"))
            elif [ "$COMP_CWORD" -eq 3 ]; then
                case "$second" in
                    add|remove) __zeta_complete_plugins "$cur" ;;
                esac
            fi
            ;;
        config)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'get set' -- "$cur"))
            elif [ "$COMP_CWORD" -eq 3 ]; then
                case "$second" in
                    get|set) __zeta_complete_words "${ZETA_CONFIG_KEYS:-}" "$cur" ;;
                esac
            elif [ "$COMP_CWORD" -eq 4 ] && [ "$second" = 'set' ]; then
                case "$third" in
                    theme) __zeta_complete_themes "$cur" ;;
                    *)
                        local choices=''
                        choices=$(__zeta_config_choices "$third_raw")
                        if [ -n "$choices" ]; then
                            __zeta_complete_words "$choices" "$cur"
                        elif __zeta_config_is_boolean "$third_raw"; then
                            __zeta_complete_words 'true false' "$cur"
                        fi
                        ;;
                esac
            fi
            ;;
        completion)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'tab menu predictive' -- "$cur"))
            fi
            ;;
        shell)
            if [ "$COMP_CWORD" -eq 2 ]; then
                COMPREPLY=($(compgen -W 'bash pwsh powershell tab split diagnose list' -- "$cur"))
            elif [ "$COMP_CWORD" -eq 3 ]; then
                case "$second" in
                    tab|split) COMPREPLY=($(compgen -W 'bash pwsh' -- "$cur")) ;;
                esac
            fi
            ;;
    esac
    return 0
}

# ---------------------------------------------------------------------------- boot

__zeta_elevated=0
__zeta_detect_elevated && __zeta_elevated=1

if __zeta_theme_load; then
    __zeta_install_prompt
else
    printf 'zeta: theme file missing (%s); run `zeta theme set zeta` in PowerShell\n' "${ZETA_THEME_FILE:-unset}" >&2
fi

complete -F __zeta_complete zeta 2>/dev/null || true
