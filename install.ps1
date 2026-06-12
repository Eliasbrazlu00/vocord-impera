# ============================================================================
#  Vocord (versao Impera) - instalador Windows (PowerShell)
# ============================================================================
#  AVISO: o caminho testado por nos foi o do Mac/Linux (install.sh). Este
#  script de Windows e "best-effort": segue a mesma logica, mas pode precisar
#  de ajuste. Se travar, abra o Claude Code nesta pasta e use o INSTALL-CLAUDE.md,
#  que adapta na hora. Baseado no Vocord de jolehuit (GPL-3.0).
#
#  Uso (PowerShell):
#     git clone https://github.com/Eliasbrazlu00/vocord-impera.git
#     cd vocord-impera
#     ./install.ps1
# ============================================================================

$ErrorActionPreference = "Stop"

$ScriptDir  = Split-Path -Parent $MyInvocation.MyCommand.Path
$PluginSrc  = Join-Path $ScriptDir "plugin"
$VocordData = Join-Path $env:USERPROFILE ".local\share\vocord"
$VencordDir = Join-Path $env:USERPROFILE "Vencord"

Write-Host ""
Write-Host "  Vocord (Impera) - Windows" -ForegroundColor Cyan
Write-Host "  Transcricao local de audios do Discord" -ForegroundColor Cyan
Write-Host ""

if (-not (Test-Path (Join-Path $PluginSrc "index.tsx"))) {
    Write-Host "  Erro: rode de dentro do repo (git clone ... ; cd vocord-impera)." -ForegroundColor Red
    exit 1
}

# Pre-requisitos
foreach ($cmd in @("git", "node")) {
    if (-not (Get-Command $cmd -ErrorAction SilentlyContinue)) {
        Write-Host "  Erro: '$cmd' nao encontrado. Instale antes (Node: https://nodejs.org)." -ForegroundColor Red
        exit 1
    }
}
if (-not (Get-Command pnpm -ErrorAction SilentlyContinue)) {
    Write-Host "  Instalando pnpm..."
    npm install -g pnpm
}
if (-not (Get-Command ffmpeg -ErrorAction SilentlyContinue)) {
    Write-Host "  Aviso: ffmpeg nao encontrado. Instale (ex.: winget install Gyan.FFmpeg) ou a transcricao pode falhar." -ForegroundColor Yellow
}

New-Item -ItemType Directory -Force -Path $VocordData | Out-Null
"transcribe-rs" | Out-File -Encoding ascii (Join-Path $VocordData "backend")

# Codigo-fonte do Vencord
if (-not (Test-Path (Join-Path $VencordDir "src\userplugins"))) {
    Write-Host "  Clonando o Vencord..."
    git clone --depth 1 https://github.com/Vendicated/Vencord.git $VencordDir
    Push-Location $VencordDir
    pnpm install --frozen-lockfile
    Pop-Location
}
$Dest = Join-Path $VencordDir "src\userplugins\vocord"
New-Item -ItemType Directory -Force -Path $Dest | Out-Null

# Nosso plugin (com a auto-limpeza de 10 min)
Copy-Item (Join-Path $PluginSrc "index.tsx") $Dest -Force
Copy-Item (Join-Path $PluginSrc "native.ts") $Dest -Force
Write-Host "  Plugin copiado." -ForegroundColor Green

# Motor de transcricao (Windows usa transcribe-rs)
$TmpVocord = Join-Path $env:TEMP ("vocord-" + [System.Guid]::NewGuid().ToString())
git clone --depth 1 https://github.com/jolehuit/vocord.git $TmpVocord
if (-not (Get-Command cargo -ErrorAction SilentlyContinue)) {
    Write-Host "  Rust nao encontrado. Instale (https://rustup.rs) e rode de novo." -ForegroundColor Yellow
    exit 1
}
Push-Location (Join-Path $TmpVocord "transcribe-cli")
cargo build --release
Pop-Location
Copy-Item (Join-Path $TmpVocord "transcribe-cli\target\release\transcribe-cli.exe") (Join-Path $VocordData "transcribe-cli.exe") -Force

$Model = Join-Path $VocordData "ggml-large-v3-turbo.bin"
if (-not (Test-Path $Model)) {
    Write-Host "  Baixando modelo Whisper (~800 MB)..."
    Invoke-WebRequest -Uri "https://blob.handy.computer/ggml-large-v3-turbo.bin" -OutFile $Model
}

# Compilar e injetar
Push-Location $VencordDir
pnpm build
Write-Host "  Vou injetar no Discord (feche o Discord se estiver aberto)." -ForegroundColor Yellow
pnpm inject
Pop-Location

Write-Host ""
Write-Host "  Vocord instalado!" -ForegroundColor Green
Write-Host "  Abra o Discord > Configuracoes > Vencord > Plugins > ligue o 'Vocord'."
Write-Host "  Depois clique no microfone embaixo de uma mensagem de voz."
Write-Host ""
