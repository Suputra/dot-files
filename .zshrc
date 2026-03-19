
. "$HOME/.local/bin/env"

# ==========================================
# Prompt (Tokyo Night style)
# ==========================================

autoload -U colors && colors
autoload -Uz vcs_info
precmd() { vcs_info }
setopt prompt_subst

zstyle ':vcs_info:git:*' formats ' %F{5}%f %F{13}%b%f'
zstyle ':vcs_info:*' enable git

PROMPT='%F{2}%m%f %F{4}%~%f${vcs_info_msg_0_} %F{6}❯%f '
RPROMPT='%F{8}%T%f'

# ==========================================
# Completion & History
# ==========================================

autoload -Uz compinit && compinit
zstyle ':completion:*' menu select
zstyle ':completion:*' matcher-list 'm:{a-z}={A-Z}'

HISTSIZE=10000
SAVEHIST=10000
HISTFILE=~/.zsh_history
setopt SHARE_HISTORY HIST_IGNORE_DUPS

# ==========================================
# Aliases & Functions
# ==========================================

export CLICOLOR=1
export LSCOLORS=ExGxBxDxCxEgEdxbxgxcxd

# Load API keys
[ -f ~/.env ] && source ~/.env

alias resrc='source ~/.zshrc'
alias gco='git checkout'

# ==========================================
# ai - unified coding agent launcher
# ==========================================

_AI_STATE="$HOME/.ai_last"
_AI_MODELS_DIR="$HOME/models"
_AI_LLAMA_PORT=8080
_AI_LLAMA_URL="http://localhost:$_AI_LLAMA_PORT/v1"

# Local model GGUF files
typeset -A _AI_GGUF=(
    [qwen3.5-35b]="Qwen3.5-35B-A3B-UD-Q5_K_XL.gguf"
    [qwen3.5-27b]="Qwen3.5-27B-Q8_0.gguf"
    [qwen3-coder]="Qwen3-Coder-Next-UD-Q4_K_M.gguf"
)

_llama_ensure() {
    local model_path="$_AI_MODELS_DIR/$1"
    if [ ! -f "$model_path" ]; then
        echo "Model not found: $model_path" && return 1
    fi
    if curl -s "http://localhost:$_AI_LLAMA_PORT/health" >/dev/null 2>&1; then
        return 0
    fi
    echo "Starting llama-server with $1 ..."
    llama-server -m "$model_path" -c 262144 -ngl 99 --port "$_AI_LLAMA_PORT" &>/tmp/llama-server.log &
    disown
    local i=0
    while ! curl -s "http://localhost:$_AI_LLAMA_PORT/health" >/dev/null 2>&1; do
        sleep 1; i=$((i + 1))
        if [ $i -ge 60 ]; then
            echo "llama-server failed to start. Check /tmp/llama-server.log" && return 1
        fi
        printf "\rWaiting for server... %ds" "$i"
    done
    echo "\nllama-server ready."
}

llama-stop() {
    pkill -f "llama-server" && echo "llama-server stopped." || echo "No llama-server running."
}

_ai_pick_model() {
    local pick
    pick=$(printf '%s\n' "qwen3.5-35b" "qwen3.5-27b" "qwen3-coder" | \
        fzf --prompt="model > " --height=30% --reverse --no-info)
    [ -z "$pick" ] && return 1
    echo "$pick"
}

_ai_run_local() {
    local agent="$1" model="$2"
    shift 2
    local gguf="${_AI_GGUF[$model]}"
    if [ -z "$gguf" ]; then
        echo "Unknown model: $model" && return 1
    fi
    _llama_ensure "$gguf" || return 1
    case "$agent" in
        aider)
            OPENAI_API_BASE="$_AI_LLAMA_URL" OPENAI_API_KEY=fake aider --model openai/local-model "$@"
            ;;
        opencode)
            if [ ! -f opencode.json ]; then
                cp ~/.config/opencode/opencode.json opencode.json
                echo "Created opencode.json in $(pwd)"
            fi
            opencode "$@"
            ;;
        pi)
            pi --provider llama --model local-model "$@"
            ;;
    esac
}

ai() {
    local agent="" model=""

    # Load last choice
    [ -f "$_AI_STATE" ] && source "$_AI_STATE"
    local last_agent="${agent:-claude}"
    local last_model="$model"

    # Pick agent (or use last)
    if [ "$1" = "-p" ] || [ -z "$last_agent" ]; then
        shift 2>/dev/null
        agent=$(printf '%s\n' "claude" "codex" "aider" "opencode" "pi" | \
            fzf --prompt="ai > " --height=30% --reverse --no-info)
        [ -z "$agent" ] && return 0
    else
        agent="$last_agent"
    fi

    # Cloud agents - just run
    case "$agent" in
        claude)
            echo "agent=$agent" >| "$_AI_STATE"
            echo "model=" >> "$_AI_STATE"
            claude --dangerously-skip-permissions "$@"
            return
            ;;
        codex)
            echo "agent=$agent" >| "$_AI_STATE"
            echo "model=" >> "$_AI_STATE"
            codex --yolo "$@"
            return
            ;;
    esac

    # Local agents - pick model if needed
    if [ -z "$last_model" ] || [ "$agent" != "$last_agent" ]; then
        model=$(_ai_pick_model) || return 0
    else
        model="$last_model"
    fi

    # Save state
    echo "agent=$agent" >| "$_AI_STATE"
    echo "model=$model" >> "$_AI_STATE"

    # Check if we need to swap models
    local wanted_gguf="${_AI_GGUF[$model]}"
    local running_gguf=""
    if curl -s "http://localhost:$_AI_LLAMA_PORT/health" >/dev/null 2>&1; then
        running_gguf=$(ps aux | grep "llama-server" | grep -v grep | sed -n 's/.*-m [^ ]*\/\([^ ]*\).*/\1/p')
    fi
    if [ -n "$running_gguf" ] && [ "$running_gguf" != "$wanted_gguf" ]; then
        echo "Swapping model: $running_gguf -> $wanted_gguf"
        llama-stop
        sleep 1
    fi

    _ai_run_local "$agent" "$model" "$@"
}

# ai -p to re-pick, ai alone uses last choice
# llama-stop to kill the server

sy() {
    cd ~/saah.as/
    git add .
    git commit -m "$*"
    git push
}

gac() {
    if [ -z "$1" ]; then
        echo "Please provide a commit message"
        return 1
    fi
    git add .
    git commit -m "$1"
}

# dev - tmux session manager for ai workflows
dev() {
    if [ -n "$1" ]; then
        if ! tmux has-session -t "$1" 2>/dev/null; then
            tmux new-session -d -s "$1"
            tmux send-keys -t "$1" 'ai' Enter
        fi
        tmux attach-session -t "$1"
    else
        local new_label="+ new session"
        local sessions
        sessions=$(tmux list-sessions -F "#{session_name}" 2>/dev/null)
        local pick
        if [ -n "$sessions" ]; then
            pick=$(printf '%s\n%s' "$sessions" "$new_label" | fzf --prompt="dev > " --height=40% --reverse --no-sort --bind='j:down,k:up,/:toggle-search' --no-info --disabled)
        else
            pick=$(echo "$new_label" | fzf --prompt="dev > " --height=40% --reverse --no-sort --bind='j:down,k:up,/:toggle-search' --no-info --disabled)
        fi
        [ -z "$pick" ] && return 0
        if [ "$pick" = "$new_label" ]; then
            read -r "name?Session name: "
            [ -z "$name" ] && return 0
            dev "$name"
        else
            tmux attach-session -t "$pick"
        fi
    fi
}
