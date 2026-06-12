# Vocord (versão Impera)

Transcreve os **áudios (mensagens de voz) do Discord** igual o WhatsApp: você clica, carrega uns segundos e o texto aparece embaixo da mensagem.

Tudo roda **na sua própria máquina**. Nenhum áudio vai pra internet, nada de servidor externo, sem chave de API, sem custo. E a transcrição **some sozinha depois de 10 minutos**, então nada fica acumulando no seu computador.

> Esta é uma versão adaptada do [Vocord original](https://github.com/jolehuit/vocord) (de jolehuit). As mudanças estão lá embaixo, em [Créditos](#créditos-e-licença).

---

## O que você precisa antes

- **Discord** instalado no computador (o app normal).
- **Node.js** instalado. No Mac: `brew install node`. No Windows/Linux: [nodejs.org](https://nodejs.org).
- No Mac, ter o **Homebrew** ajuda (pra instalar o resto que faltar).

O resto (Vencord, motor de transcrição, modelo) o instalador baixa e configura sozinho. **Você não precisa instalar o Vencord à parte.**

---

## Como instalar (Mac e Linux)

1. Abra o **Terminal**.
2. Cole estes comandos, um de cada vez:

   ```bash
   git clone https://github.com/Eliasbrazlu00/vocord-impera.git
   cd vocord-impera
   ./install.sh
   ```

3. O instalador vai rodar sozinho por alguns minutos (baixa e compila as coisas).
4. **No finalzinho ele vai pedir a SENHA do seu computador.** Isso é normal: o sistema exige a senha pra autorizar a conexão com o Discord. Digite e dê Enter (não aparece nada na tela enquanto você digita, é assim mesmo).
5. Se aparecer uma listinha pra escolher qual Discord, deixe no **Discord** normal e confirme.

> **Importante:** feche o Discord antes de rodar, ou pelo menos quando ele pedir. O instalador precisa do Discord fechado pra conectar.

### Windows

No Windows o caminho é parecido, mas use o `install.ps1` pelo PowerShell. Veja o arquivo `install.ps1` e o aviso dentro dele. (O caminho testado por nós foi o do Mac; no Windows ele segue a base do projeto original.)

---

## Como usar (depois de instalar)

1. Abra o **Discord**.
2. Vá em **Configurações** (engrenagem) > role até **Vencord** > **Plugins**.
3. Ache o **Vocord** na lista e **ligue**.
4. Vá numa conversa que tenha uma **mensagem de voz**. Vai aparecer um **ícone de microfone** logo embaixo dela.
5. Clique no microfone. Carrega uns segundos e a transcrição aparece ali.

Tem um botãozinho de **copiar** do lado da transcrição também.

> Na **primeiríssima** transcrição, pode demorar um pouco mais porque ele baixa o modelo de voz (uma vez só). Depois fica rápido.

---

## Como funciona (resumo)

- A transcrição usa o **Whisper** rodando local (no Mac Apple Silicon usa a GPU, fica bem rápido).
- O áudio é baixado pra uma pasta temporária só pra transcrever e **é apagado na hora**.
- O texto fica guardado só na memória e **some 10 minutos depois**. Passou disso, o botão de microfone volta e é só clicar pra transcrever de novo.
- **Nada** disso é gravado no disco de forma permanente, nem o texto nem o áudio.

Quer mudar esse tempo de 10 minutos? É uma linha no arquivo `plugin/index.tsx` (a constante `TRANSCRIPTION_TTL_MS`). Depois de mudar, rode o `install.sh` de novo.

---

## Deu algum problema?

- **"command not found: node" ou "pnpm"** → falta o Node.js. Instale (`brew install node` no Mac) e rode de novo.
- **Pediu senha e eu não sei qual é** → é a senha do seu usuário do computador (a mesma de desbloquear/instalar programas).
- **O Discord não abre ou dá erro depois** → feche tudo, abra o Terminal e rode: `cd ~/Vencord && pnpm inject`. Escolha o Discord e confirme.
- **Liguei o plugin mas o microfone não aparece** → confirme que ligou o **Vocord** nos plugins e reinicie o Discord (Cmd+R dentro dele, ou feche e abra).
- **Quero desinstalar o Vencord do Discord** → `cd ~/Vencord && pnpm uninject`.

Se travar em qualquer ponto, copie o que apareceu no Terminal e mande pro responsável (Elias) que a gente resolve.

---

## Sobre privacidade e o Vencord

O Vocord roda em cima do **Vencord**, que é um "client mod" do Discord (modifica o app pra adicionar funções). Mexer no cliente do Discord vai contra os termos de uso deles na teoria, mas na prática o risco é baixíssimo: roda só do seu lado e não automatiza nada (não é robô, é só uma função a mais na interface). O Vencord é um dos mods mais usados e confiáveis que existem, de código aberto.

A transcrição em si é **100% local**: o áudio nunca sai do seu computador.

---

## Créditos e licença

Este projeto é uma versão modificada do **[Vocord](https://github.com/jolehuit/vocord)**, criado por **jolehuit**, sob licença **GPL-3.0**.

O que mudou nesta versão:

- **Auto-limpeza por tempo:** a transcrição some sozinha 10 minutos depois (no original ela só era esquecida ao reiniciar o Discord). Útil pra quem deixa o Discord aberto o tempo todo.
- **Correção do instalador:** o instalador original travava em quem usa o Discord normal (sem Vesktop). Aqui está corrigido.

Como manda a GPL-3.0, o código continua aberto e com os créditos preservados. A licença completa está no arquivo `LICENSE`.
