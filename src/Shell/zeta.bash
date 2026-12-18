# zeta.bash - the bash half of Zeta.
#
# Sourced by the rcfile Zeta generates for `zeta shell bash`. Renders the same theme as the
# PowerShell prompt from ~/.zeta/theme.bash (generated), and exposes a `zeta` command so the
# framework is not PowerShell-only.
#
# Hot path rule: the prompt must not fork. Segment functions write to REPLY instead of echoing,
# time comes from EPOCHREALTIME / printf %()T, and only git shells out (cached for 2s).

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

# Unknown segment ids are skipped rather than breaking the prompt.
__zeta_segment() {
    REPLY=''
    case "$1" in
        dir) __zeta_seg_dir ;;
        git) __zeta_seg_git ;;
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

# Emit the closest 256/16-colour background sequence for an interpolated RGB value.
__zeta_quantise_bg() {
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

# Build a block cell with a per-character background gradient. Returns 1 when the
# segment has no usable gradient, so the caller can use the normal block renderer.
__zeta_render_gradient() {
    local text=$1 fg=$2 bold_part=$3 gradient=$4
    [ -n "$gradient" ] || return 1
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

__zeta_build_prompt() {
    local width=${ZETA_WIDTH:-${COLUMNS:-80}}
    local o='\[' c='\]'
    local left='' left_plain='' right='' right_plain=''
    local prev_space=1
    local id text rendered
    local style_var seg_style seg_pad bg_var bg_set_var bg_set is_block

    for id in $ZETA_LEFT_SEGMENTS; do
        __zeta_segment "$id"
        text=$REPLY
        [ -z "$text" ] && continue
        __zeta_render "$id" "$text"
        rendered=$REPLY

        # Match PowerShell's Get-ZetaCellLayout: the first cell gets a leading gap
        # unless it is a block; later cells get a gap after a plain (non-block) cell.
        style_var="ZETA_SEG_${id}_STYLE"
        seg_style=${!style_var}
        bg_var="ZETA_SEG_${id}_BG"
        bg_set_var="ZETA_SEG_${id}_BG_SET"
        bg_set=${!bg_set_var:-0}
        is_block=0
        case "$seg_style" in
            pill|block) if [ -n "${!bg_var}" ] || [ "$bg_set" = "1" ]; then is_block=1; fi ;;
        esac

        if [ -z "$left_plain" ]; then
            if [ "$is_block" -eq 0 ]; then
                left+=' '
                left_plain+=' '
            fi
        elif [ "$prev_space" -eq 0 ]; then
            left+=' '
            left_plain+=' '
        fi
        left+=$rendered

        # Pills carry their own padding spaces; count them in the visible width.
        if [ "$is_block" -eq 1 ]; then
            left_plain+=" $text "
            prev_space=1
        else
            left_plain+=$text
            prev_space=0
        fi
    done

    local rprev_space=1 rfirst=1
    for id in $ZETA_RIGHT_SEGMENTS; do
        __zeta_segment "$id"
        text=$REPLY
        [ -z "$text" ] && continue
        __zeta_render "$id" "$text"

        # Same gap rules as the left side and PowerShell's Get-ZetaCellLayout.
        style_var="ZETA_SEG_${id}_STYLE"
        seg_style=${!style_var}
        bg_var="ZETA_SEG_${id}_BG"
        bg_set_var="ZETA_SEG_${id}_BG_SET"
        bg_set=${!bg_set_var:-0}
        is_block=0
        case "$seg_style" in
            pill|block) if [ -n "${!bg_var}" ] || [ "$bg_set" = "1" ]; then is_block=1; fi ;;
        esac

        if [ "$rfirst" -eq 1 ]; then
            if [ "$is_block" -eq 0 ]; then right+=' '; right_plain+=' '; fi
            rfirst=0
        elif [ "$rprev_space" -eq 0 ]; then
            right+=' '; right_plain+=' '
        fi
        right+=$REPLY

        if [ "$is_block" -eq 1 ]; then
            right_plain+=" $text "
            rprev_space=1
        else
            right_plain+=$text
            rprev_space=0
        fi
    done

    local left_len=$(( ${#left_plain} + ${#ZETA_GLYPH_CORNER} + ${#ZETA_GLYPH_DASH} ))
    # Plain colour mode adds one space after the frame.
    if [ "${ZETA_COLOR:-truecolor}" = "none" ]; then left_len=$(( left_len + 1 )); fi
    local right_len=${#right_plain}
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
