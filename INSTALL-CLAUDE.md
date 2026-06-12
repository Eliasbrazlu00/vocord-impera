# Guia pro Claude Code instalar o Vocord

> Este arquivo é pra quem prefere deixar o **Claude Code** fazer a instalação.
> Abra o Claude Code dentro desta pasta e diga: **"instala o Vocord seguindo o INSTALL-CLAUDE.md"**.

Claude, siga os passos abaixo nesta máquina. O objetivo é deixar o usuário transcrevendo áudios do Discord no final.

## Contexto

O Vocord é um plugin de Vencord que transcreve mensagens de voz do Discord localmente (Whisper). Userplugins do Vencord só funcionam em uma **build a partir do código-fonte**, então o `install.sh` clona o Vencord, coloca o plugin, compila e injeta no Discord. O plugin desta pasta (`plugin/index.tsx`) já vem com auto-limpeza da transcrição em 10 minutos.

## Passos

1. **Confira os pré-requisitos** e instale o que faltar:
   - `git`, `node`, `ffmpeg`. No Mac, use `brew install` pro que faltar.
   - Não precisa instalar o Vencord à parte. O `install.sh` cuida disso.

2. **Rode o instalador a partir desta pasta:**
   ```bash
   ./install.sh
   ```
   Ele detecta a plataforma sozinho (Mac Apple Silicon usa `mlx-whisper`; Intel/Linux usa `transcribe-rs`). Deixe rodar. Pode levar alguns minutos (clona o Vencord, instala dependências, compila).

3. **O passo de injetar no Discord (`pnpm inject`) é interativo e precisa de `sudo`.** Você (Claude) NÃO consegue digitar a senha do usuário. Quando chegar nessa parte:
   - Peça pro usuário **fechar o Discord**.
   - Peça pro usuário rodar no terminal dele:
     ```bash
     cd ~/Vencord && pnpm inject
     ```
   - Oriente: vai pedir a **senha do computador** (sudo) e talvez uma escolha de qual Discord (escolher o Discord normal).
   - Se o `install.sh` já tiver tentado injetar e falhado por causa disso, é só o usuário rodar o comando acima manualmente.

4. **Confirme que a compilação incluiu o plugin** (não depende de senha):
   ```bash
   grep -c "Vocord" ~/Vencord/dist/renderer.js
   ```
   Tem que retornar um número maior que zero. Se quiser confirmar a auto-limpeza dos 10 min, procure por `savedAt` e `6e5` no mesmo arquivo.

5. **Oriente o usuário a ativar e testar:**
   - Discord > Configurações > Vencord > Plugins > ligar o **Vocord**.
   - Clicar no ícone de microfone embaixo de uma mensagem de voz.
   - Na primeira vez pode baixar o modelo (uma vez só).

## Regras

- Não tente contornar o `sudo` do `pnpm inject`. Sempre devolva esse passo pro usuário.
- Se algum comando falhar, mostre a saída real do erro pro usuário e sugira a correção (geralmente falta `node`, `ffmpeg` ou o Discord estava aberto).
- Não invente caminhos: o Vencord fica em `~/Vencord` e os dados do Vocord em `~/.local/share/vocord`.
