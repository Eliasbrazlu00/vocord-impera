#!/bin/bash

# ============================================================================
#  Vocord (versao Impera) - Transcricao de audios do Discord, 100% local
# ============================================================================
#  Adiciona um botao de transcrever nas mensagens de voz do Discord. A
#  transcricao roda na PROPRIA maquina (nada vai pra internet) e some sozinha
#  10 minutos depois - nada fica guardado em disco.
#
#  Uso:   git clone <repo> && cd vocord-impera && ./install.sh
#
#  Backend (escolhido sozinho; force com VOCORD_BACKEND=mlx-whisper|transcribe-rs):
#    - Mac Apple Silicon -> mlx-whisper  (rapido, usa a GPU)
#    - Mac Intel / Linux -> transcribe-rs (Whisper em Rust)
#
#  Baseado no Vocord de jolehuit (https://github.com/jolehuit/vocord), GPL-3.0.
#  Modificacoes: auto-limpeza por tempo (10 min) + correcao do instalador pra
#  quem usa o Discord normal (sem Vesktop).
# ============================================================================

set -eo pipefail

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
CYAN='\033[0;36m'
BOLD='\033[1m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLUGIN_SRC="$SCRIPT_DIR/plugin"

echo ""
echo -e "${CYAN}${BOLD}  Vocord (Impera)${NC}"
echo -e "${CYAN}  Transcricao local de audios do Discord${NC}"
echo ""

# O script precisa rodar de dentro do repo (pra achar a pasta plugin/).
if [[ ! -f "$PLUGIN_SRC/index.tsx" || ! -f "$PLUGIN_SRC/native.ts" ]]; then
    echo -e "${RED}  Erro: nao achei a pasta 'plugin/' ao lado do script.${NC}"
    echo -e "  Rode assim:  git clone <repo> && cd vocord-impera && ./install.sh"
    exit 1
fi

REPO="https://github.com/jolehuit/vocord.git"   # so usado pra pegar o transcribe-cli (backend transcribe-rs)
OS="$(uname -s)"
ARCH="$(uname -m)"
TMPDIR_VOCORD="$(mktemp -d)"
VOCORD_DATA="$HOME/.local/share/vocord"

cleanup() { rm -rf "$TMPDIR_VOCORD"; }
trap cleanup EXIT

# ── Plataforma e backend ──────────────────────────────────────────
mkdir -p "$VOCORD_DATA"

if [[ -n "$VOCORD_BACKEND" ]]; then
    BACKEND="$VOCORD_BACKEND"
    echo -e "  ${GREEN}Plataforma:${NC} $OS ($ARCH)"
elif [[ "$OS" == "Darwin" && "$ARCH" == "arm64" ]]; then
    echo -e "  ${GREEN}Plataforma:${NC} macOS Apple Silicon"
    BACKEND="mlx-whisper"
elif [[ "$OS" == "Darwin" ]]; then
    echo -e "  ${GREEN}Plataforma:${NC} macOS Intel"
    BACKEND="transcribe-rs"
else
    echo -e "  ${GREEN}Plataforma:${NC} $OS ($ARCH)"
    BACKEND="transcribe-rs"
fi

echo -e "  ${GREEN}Backend:${NC}    $BACKEND"
echo "$BACKEND" > "$VOCORD_DATA/backend"
echo ""

VESKTOP_DATA=""
DISCORD_APP=""

# ── Helper: detectar pasta de dados do Vesktop ────────────────────
detect_vesktop() {
    if [[ "$OS" == "Darwin" ]]; then
        for d in "$HOME/Library/Application Support/vesktop" "$HOME/Library/Application Support/Vesktop"; do
            [[ -d "$d" ]] && VESKTOP_DATA="$d" && return 0
        done
    elif [[ "$OS" == "Linux" ]]; then
        local xdg="${XDG_CONFIG_HOME:-$HOME/.config}"
        for d in "$xdg/vesktop" "$xdg/Vesktop"; do
            [[ -d "$d" ]] && VESKTOP_DATA="$d" && return 0
        done
    fi
    return 1
}

# ── Helper: apontar o Vesktop pra build local do Vencord ──────────
configure_vesktop() {
    local dist_dir="$1"
    [[ -z "$VESKTOP_DATA" ]] && return 1
    echo -e "  ${GREEN}Vesktop detectado:${NC} $VESKTOP_DATA"
    local target_file="$VESKTOP_DATA/state.json"
    if [[ -f "$VESKTOP_DATA/settings.json" && ! -f "$VESKTOP_DATA/state.json" ]]; then
        target_file="$VESKTOP_DATA/settings.json"
    elif [[ ! -f "$target_file" ]]; then
        echo '{}' > "$target_file"
    fi
    if command -v python3 &> /dev/null; then
        python3 -c "
import json, sys
path, dist = sys.argv[1], sys.argv[2]
try:
    with open(path) as f:
        data = json.load(f)
except (json.JSONDecodeError, ValueError):
    data = {}
data['vencordDir'] = dist
with open(path, 'w') as f:
    json.dump(data, f, indent=4)
    f.write('\n')
" "$target_file" "$dist_dir"
        echo -e "  ${GREEN}Vesktop configurado:${NC} vencordDir -> $dist_dir"
        return 0
    else
        echo -e "  ${YELLOW}python3 nao encontrado -- configure manualmente no Vesktop:${NC}"
        echo "    Settings > Developer Options > Vencord Location -> $dist_dir"
        return 1
    fi
}

# ── Helper: detectar Discord Desktop ──────────────────────────────
check_discord_desktop() {
    if [[ "$OS" == "Darwin" ]]; then
        for app in "/Applications/Discord.app" "/Applications/Discord Canary.app" "$HOME/Applications/Discord.app"; do
            if [[ -d "$app" ]]; then
                DISCORD_APP="$app"
                echo ""
                echo -e "  ${CYAN}Discord Desktop detectado:${NC} $app"
                break
            fi
        done
    elif [[ "$OS" == "Linux" ]]; then
        if command -v discord &> /dev/null; then
            DISCORD_APP="discord"
            echo ""
            echo -e "  ${CYAN}Discord Desktop detectado.${NC}"
        fi
    fi
}

# ── Achar (ou clonar) o codigo-fonte do Vencord ───────────────────
if [[ -z "$VENCORD_DIR" ]]; then
    for dir in \
        "$HOME/Vencord" "$HOME/VencordDev" "$HOME/vencord" \
        "$HOME/Equicord" "$HOME/equicord" \
        "$HOME/.local/share/Vencord" "$HOME/Documents/Vencord" \
        "$HOME/Projects/Vencord" "$HOME/Dev/Vencord" "$HOME/dev/Vencord" \
        "$HOME/Code/Vencord" "$HOME/code/Vencord" "$HOME/src/Vencord"; do
        if [[ -d "$dir/src/userplugins" ]]; then
            VENCORD_DIR="$dir"
            break
        fi
    done

    if [[ -z "$VENCORD_DIR" ]]; then
        for dir in "$HOME"/*/src/userplugins; do
            if [[ -d "$dir" ]]; then
                VENCORD_DIR="$(dirname "$(dirname "$dir")")"
                break
            fi
        done
    fi
fi

if [[ -n "$VENCORD_DIR" && -d "$VENCORD_DIR/src/userplugins" ]]; then
    echo -e "  ${GREEN}Vencord:${NC} $VENCORD_DIR"
else
    echo -e "  ${YELLOW}Codigo-fonte do Vencord nao encontrado. Vou clonar.${NC}"
    echo ""

    if ! command -v git &> /dev/null; then
        echo -e "${RED}  Erro: git e necessario. Instale o git e tente de novo.${NC}"
        exit 1
    fi
    if ! command -v node &> /dev/null; then
        echo -e "${RED}  Erro: Node.js e necessario pra compilar o Vencord.${NC}"
        if [[ "$OS" == "Darwin" ]]; then
            echo "  Instale:  brew install node"
        else
            echo "  Instale:  https://nodejs.org"
        fi
        exit 1
    fi
    if ! command -v pnpm &> /dev/null; then
        echo "  Instalando pnpm..."
        if command -v corepack &> /dev/null; then
            corepack enable 2>/dev/null || true
            corepack prepare pnpm@latest --activate 2>/dev/null || npm install -g pnpm
        else
            npm install -g pnpm
        fi
    fi
    if ! command -v pnpm &> /dev/null; then
        echo -e "${RED}  Erro: falha ao instalar o pnpm.${NC}"
        exit 1
    fi

    VENCORD_DIR="$HOME/Vencord"
    echo -e "  ${BOLD}Clonando o Vencord em $VENCORD_DIR...${NC}"
    git clone --depth 1 --quiet "https://github.com/Vendicated/Vencord.git" "$VENCORD_DIR"
    echo "  Instalando dependencias do Vencord..."
    (cd "$VENCORD_DIR" && pnpm install --frozen-lockfile 2>&1 | tail -3)
    mkdir -p "$VENCORD_DIR/src/userplugins"
    echo -e "  ${GREEN}Vencord:${NC} $VENCORD_DIR"
fi

DEST="$VENCORD_DIR/src/userplugins/vocord"
echo ""

# ── Limpar instalacao anterior (plugin + venv) ────────────────────
if [[ -d "$DEST" ]]; then
    echo -e "  ${YELLOW}Removendo instalacao anterior do plugin...${NC}"
    rm -rf "$DEST"
fi
if [[ -d "$VOCORD_DATA/venv" ]]; then
    echo -e "  ${YELLOW}Removendo venv anterior...${NC}"
    rm -rf "$VOCORD_DATA/venv"
fi
echo ""

# ── [1/4] Instalar o motor de transcricao ─────────────────────────
if [[ "$BACKEND" == "mlx-whisper" ]]; then
    echo -e "${BOLD}[1/4]${NC} Instalando mlx-whisper..."
    if ! command -v uv &> /dev/null; then
        echo "  Instalando uv..."
        curl -LsSf https://astral.sh/uv/install.sh | sh 2>&1 | tail -1
        source "$HOME/.local/bin/env" 2>/dev/null || export PATH="$HOME/.local/bin:$PATH"
    fi
    VOCORD_VENV="$VOCORD_DATA/venv"
    uv venv "$VOCORD_VENV" --quiet --allow-existing
    echo "  Instalando mlx-whisper (pode demorar um pouco)..."
    uv pip install --python "$VOCORD_VENV/bin/python" mlx-whisper --quiet
    if "$VOCORD_VENV/bin/python" -c "import mlx_whisper" 2>/dev/null; then
        echo -e "  ${GREEN}mlx-whisper instalado${NC}"
    else
        echo -e "${RED}  Erro: falha ao instalar o mlx-whisper${NC}"
        exit 1
    fi
else
    echo -e "${BOLD}[1/4]${NC} Preparando transcribe-rs (Whisper em Rust)..."
    git clone --depth 1 --quiet "$REPO" "$TMPDIR_VOCORD/vocord"

    if ! command -v cargo &> /dev/null; then
        echo -e "${YELLOW}  Rust nao encontrado. Instalando via rustup...${NC}"
        curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --quiet
        source "$HOME/.cargo/env"
    fi
    if ! command -v ffmpeg &> /dev/null; then
        echo -e "${YELLOW}  Aviso: ffmpeg nao encontrado.${NC}"
        if [[ "$OS" == "Darwin" ]]; then
            echo "  Instale:  brew install ffmpeg"
        else
            echo "  Instale:  sudo apt install ffmpeg"
        fi
    fi

    echo "  Compilando transcribe-cli (pode levar alguns minutos)..."
    (cd "$TMPDIR_VOCORD/vocord/transcribe-cli" && cargo build --release)
    if [[ -f "$TMPDIR_VOCORD/vocord/transcribe-cli/target/release/transcribe-cli" ]]; then
        cp "$TMPDIR_VOCORD/vocord/transcribe-cli/target/release/transcribe-cli" "$VOCORD_DATA/transcribe-cli"
        echo -e "  ${GREEN}transcribe-cli compilado${NC}"
    else
        echo -e "${RED}  Erro: falha na compilacao${NC}"
        exit 1
    fi

    MODEL_PATH="$VOCORD_DATA/ggml-large-v3-turbo.bin"
    if [[ ! -f "$MODEL_PATH" ]]; then
        echo "  Baixando modelo Whisper large-v3-turbo (~800 MB)..."
        if ! curl -L --fail --progress-bar -o "$MODEL_PATH" \
            "https://blob.handy.computer/ggml-large-v3-turbo.bin"; then
            rm -f "$MODEL_PATH"
            echo -e "${RED}  Erro: falha ao baixar o modelo.${NC}"
            exit 1
        fi
    fi
fi

# ── Fechar o Vesktop antes de mexer (se existir) ──────────────────
# IMPORTANTE: o '|| true' evita que o 'set -e' mate o script em quem
# NAO usa Vesktop (era o bug do instalador original).
detect_vesktop || true
if [[ -n "$VESKTOP_DATA" ]]; then
    echo ""
    echo -e "${YELLOW}Fechando o Vesktop pra aplicar...${NC}"
    if [[ "$OS" == "Darwin" ]]; then
        osascript -e 'quit app "Vesktop"' 2>/dev/null || pkill -ix vesktop 2>/dev/null || true
    else
        pkill -ix vesktop 2>/dev/null || true
    fi
    sleep 2
fi

# ── [2/4] Copiar o nosso plugin (com a auto-limpeza de 10 min) ────
echo ""
echo -e "${BOLD}[2/4]${NC} Instalando o plugin..."
mkdir -p "$DEST"
cp "$PLUGIN_SRC/index.tsx" "$DEST/"
cp "$PLUGIN_SRC/native.ts" "$DEST/"
echo -e "  ${GREEN}Plugin copiado pra:${NC} $DEST"

# ── [3/4] Compilar o Vencord ──────────────────────────────────────
echo ""
echo -e "${BOLD}[3/4]${NC} Compilando o Vencord..."
if (cd "$VENCORD_DIR" && pnpm build 2>&1); then
    if grep -q "Vocord" "$VENCORD_DIR/dist/renderer.js" 2>/dev/null; then
        echo -e "  ${GREEN}Compilado (Vocord confirmado no resultado)${NC}"
    else
        echo -e "${RED}  Compilou, mas o Vocord nao apareceu no resultado.${NC}"
        echo -e "${RED}  Confira $DEST/index.tsx e rode: cd $VENCORD_DIR && pnpm build${NC}"
        exit 1
    fi
else
    echo -e "${RED}  Falha na compilacao. Tente manual: cd $VENCORD_DIR && pnpm build${NC}"
    exit 1
fi

# ── [4/4] Plugar no Discord ───────────────────────────────────────
echo ""
echo -e "${BOLD}[4/4]${NC} Conectando ao Discord..."

configure_vesktop "$VENCORD_DIR/dist" || true

check_discord_desktop
if [[ -z "$VESKTOP_DATA" && -n "$DISCORD_APP" ]]; then
    echo ""
    echo -e "  ${YELLOW}Vou injetar o Vencord no Discord Desktop.${NC}"
    echo -e "  ${YELLOW}Isso PEDE A SENHA do seu computador e que o Discord esteja FECHADO.${NC}"
    if ! (cd "$VENCORD_DIR" && pnpm inject 2>&1); then
        echo -e "${YELLOW}  Se nao funcionou, rode manualmente: cd $VENCORD_DIR && pnpm inject${NC}"
    fi
fi

# ── Pronto ────────────────────────────────────────────────────────
echo ""
echo -e "${GREEN}${BOLD}  Vocord instalado!${NC}"
echo ""

if [[ -n "$VESKTOP_DATA" ]]; then
    echo -e "  ${GREEN}Reabrindo o Vesktop...${NC}"
    if [[ "$OS" == "Darwin" ]]; then
        open -a "$(ls -d /Applications/[Vv]esktop.app 2>/dev/null | head -1)" 2>/dev/null || open -a Vesktop 2>/dev/null || true
    else
        vesktop &>/dev/null &
    fi
    echo ""
fi

echo "  Proximos passos:"
echo "    1. Abra o Discord"
echo "    2. Configuracoes > Vencord > Plugins > ligue o 'Vocord'"
echo "    3. Clique no microfone que aparece embaixo de uma mensagem de voz"
echo ""
