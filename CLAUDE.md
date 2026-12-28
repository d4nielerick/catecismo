# Catecismo — Guia do Projeto

Plataforma de busca e leitura para dois catecismos católicos em português, 100% client-side, sem framework nem bundler.

## O que é este projeto

Dois mini-sites independentes num mesmo repositório:

| URL | Catecismo | Dados |
|-----|-----------|-------|
| `/` | Catecismo da Igreja Católica (CIC) — 2.865 parágrafos | `data/catecismo.json` |
| `/saopiox/` | Catecismo Maior de São Pio X — 994 perguntas/respostas | `data/saopiox.json` |

Funcionalidades: busca client-side, modo leitura, índice analítico temático, resumos via IA (Grok), coletor de trechos, referências bíblicas em hover, cross-links entre os dois catecismos, doação via PIX.

Hospedagem: **VPS Contabo + Caddy** (produção real). A Vercel existe como espelho/preview,
mas não é o que serve `santadoutrina.com` — ver seção Deploy.

---

## Estrutura de arquivos

```
catecismo/
├── index.html              # App principal (CIC)
├── saopiox/
│   ├── index.html          # App do São Pio X
│   ├── saopiox.js          # Lógica de busca/UI do Pio X
│   ├── saopiox.css
│   └── leitorpiox.js       # Modo leitura do Pio X
│
├── assets/
│   ├── css/
│   │   ├── main.css        # Estilos globais
│   │   ├── search.css      # Painel de busca
│   │   ├── panels.css      # Layout dois painéis
│   │   └── leitor.css      # Modo leitura
│   └── js/
│       ├── ui.js           # Controlador principal — orquestra tudo
│       ├── search.js       # Motor de busca client-side
│       ├── data.js         # Carregamento e cache dos dados JSON
│       ├── leitor.js       # Modo leitura (CIC)
│       ├── coletor.js      # Coleção e exportação de trechos
│       ├── biblia.js       # Lookup de versículos bíblicos
│       ├── variantes.js    # Variações de termos de busca
│       ├── router.js       # Roteamento por URL hash
│       ├── nav.js          # Navegação entre seções
│       └── theme.js        # Gerenciamento de tema claro/escuro
│
├── data/
│   ├── catecismo.json      # 2.865 parágrafos (1,7 MB)
│   ├── saopiox.json        # 994 Q&As (420 KB)
│   ├── indice_analitico.json  # Índice temático (968 KB)
│   ├── notas.json          # Notas de rodapé
│   ├── biblia.json         # Versículos bíblicos (4,5 MB)
│   └── relacoes.json       # Mapeamento Pio X ↔ CIC
│
├── scripts/                # Utilitários Python (processamento offline)
│   ├── gerar_relacoes.py   # Gera relacoes.json via TF-IDF
│   ├── gerar_relacoes_ai.py
│   ├── normalizar_portugues.py
│   └── scrape_indice.py
│
├── api/                    # Edge Functions Vercel
│   ├── resumo.js           # resumos de busca/coleção via Grok
│   └── correcao.js         # encaminha correções de erro para o Telegram
│
├── vercel.json             # Config de deploy
└── test-search.mjs         # Testes do motor de busca
```

---

## Stack e convenções

- **Vanilla JS (ES6 modules)** — sem npm, sem bundler, sem framework
- Cada arquivo JS é um módulo com responsabilidade única
- Importações via `type="module"` no HTML
- CSS organizado por contexto (global / busca / painéis / leitura)
- Dados em JSON carregados com `fetch()` e cacheados em memória
- O app do São Pio X (`saopiox/`) reutiliza os CSS de `assets/css/` mas tem seu próprio JS independente

### Módulo principal: `assets/js/ui.js`

É o controlador central do CIC. Ele:
1. Carrega os dados via `data.js`
2. Conecta a busca via `search.js`
3. Gerencia os estados da UI: hero → busca → leitura
4. Coordena coletor, leitor, roteamento e tema

### Motor de busca: `assets/js/search.js`

- 100% client-side, zero chamadas de rede
- Normaliza texto (remove acentos, lowercase)
- Matching por fronteira de palavra (evita substring falsas)
- Retorna máx. 200 resultados, agrupados por estrutura do CIC

---

## Desenvolvimento local

Abrir direto no browser não funciona por causa dos módulos ES6 e `fetch()`. Use um servidor local:

```bash
# Python
python3 -m http.server 8000

# Node (se tiver npx)
npx serve .
```

Acesse `http://localhost:8000` para o CIC e `http://localhost:8000/saopiox/` para o Pio X.

Não há build step, lint, nem testes automatizados no CI. O único teste é `test-search.mjs`:

```bash
node test-search.mjs
```

---

## Deploy

**A produção é a VPS Contabo, NÃO a Vercel.** O domínio `santadoutrina.com` é servido
por **Caddy** a partir de `/opt/mediaserver/catecismo`, que é uma cópia rsync — não um
`git clone` no servidor. A Vercel recebe os mesmos pushes e funciona como espelho/preview,
mas não é o que o público acessa. O domínio continua registrado na Hostinger, mas desde
25/11/2026 o **DNS é gerenciado no Cloudflare** (plano grátis;
nameservers `dane`/`phoenix.ns.cloudflare.com`). Todos os registros ficam em **"Somente DNS"
(nuvem cinza)**: o Caddy emite os próprios certificados (Let's Encrypt, desafio HTTP), e ligar o
proxy laranja sem ajustar SSL/TLS pode quebrar o HTTPS. Zona: A `@` → 13.140.147.16, CNAME `www`
e `liturgia` → `santadoutrina.com`, TXT do Google Search Console. E-mails do projeto
(`liturgia@santadoutrina.com` e outros) saem pelo **Cloudflare Email Routing**, que repassa para o
Gmail do Daniel. Só recebe, não envia, e os registros MX/SPF/DKIM são criados pelo próprio
Email Routing. A outra VPS, a KVM 2 da Hostinger, **não** hospeda este projeto.

Deploy a partir de um clone local com a `main` atualizada:

```bash
rsync -az --delete \
  --exclude={.git,.gitignore,api-server.mjs,'api-server.mjs.bak*','.env*',/.claude/,/.vercel/,/catecismo/,/instagram-posts/,'*.bak','*.bak.*',.DS_Store,/liturgiadiaria/hoje.html,/liturgiadiaria/instagram/reels/,/ios/,/ios-catecismo/,/liturgiadiaria/missa/,/data/liturgia-oracoes/,'*.bak-*',/liturgiadiaria/instagram/stories/,/video/,/scripts/reels/transicoes/,/_abertura-teste.html,/.vscode/,/.impeccable/,__pycache__,/.github/,/.vercelignore} \
  ./ vps:/opt/mediaserver/catecismo/
```

⚠️ O `--delete` apaga na VPS o que não existe no clone. **Nunca rode isso com a `main`
desatualizada ou com o working tree sujo** — rode `git pull` e os verificadores antes.

⚠️ O rsync envia **tudo** o que está na pasta, inclusive o que o git ignora. As exclusões acima
tiram o que é só local — `.env.local` (chaves), `instagram-posts/` (pastas de trabalho dos Reels, com a voz clonada e vídeos de GB), `.claude/`, `.vercel/`, a pasta antiga
`catecismo/`, backups `.bak` — e sem elas esses arquivos vão para o ar. Rode antes um ensaio
com `-n --itemize-changes` e confira o que ele apagaria (`*deleting`) e se sobe algo fora do
git além de `liturgiadiaria/AAAA-MM-DD/`, `liturgiadiaria/og/` e `sitemap-liturgia.xml`.

⚠️ Lições do deploy de 18/12/2026 (o ensaio pegou as três antes do envio):
- `video/` (GB de trabalho, ignorada pelo git), `scripts/reels/transicoes/`, `.vscode/`, `.impeccable/` e `__pycache__` subiam sem as exclusões acima.
- `liturgiadiaria/instagram/stories/` e os backups `*.bak-*` só existem na VPS: sem exclusão, o `--delete` os apaga.
- `liturgiadiaria/instagram/AAAA-MM-DD.json` (legendas dos posts) pode estar **mais novo na VPS** do que no clone. Se o ensaio
  listar esses arquivos como alterados, compare as datas antes; na dúvida, acrescente `--exclude=/liturgiadiaria/instagram/`.
- Use `-c` no ensaio (compara conteúdo, não data): depois de um `git pull` ou `reset` todo arquivo fica com data nova.
- A produção só sai de um clone **sem mudança local pendente**: em 18/12 havia 148 arquivos sem commit já publicados, e um
  deploy da `main` limpa teria desfeito o que estava no ar. Trabalho publicado precisa de commit no mesmo dia.

Os vídeos dos Reels (`liturgiadiaria/instagram/reels/`, inclusive os extras `<dia>-2.mp4`) só existem na VPS:
por isso a exclusão no rsync. O publicador (`scripts/publicar-instagram.mjs`) solta o Reel do dia às 6h e,
se houver `reels/<dia>-2.mp4` + `<dia>-2.json` ({ legenda, hora }) + `capas/<dia>-2.jpg`, um Reel extra na hora indicada.

Se algo em `api/` mudou, depois do rsync: `docker restart catecismo-api` na VPS.

Coisas que existem só na VPS e nunca aparecem no `git status`: `api-server.mjs` e o
`Caddyfile`. IP/SSH/credenciais: memória privada `infra-servers`.

Variáveis de ambiente (container `catecismo-api`; as mesmas existem no painel da Vercel
para o espelho):
- `GROK_API_KEY` — usada por `api/resumo.js` (**hoje vazia em produção** → o botão
  "Resumir com IA" está quebrado no ar; ver `HANDOFF.md` §5)
- `TELEGRAM_BOT_TOKEN` e `TELEGRAM_CHAT_ID` — usadas por `api/correcao.js` (encaminha correções; bot = Haddock)

Contexto completo de arquitetura, pipelines e pendências: **`HANDOFF.md`**.

### Liturgia: reflexão/homilia por IA (removida)

A homilia gerada por IA para o Evangelho do dia foi removida do runtime (decisão do dono: o texto
saía com cara de IA e alucinava). `/liturgiadiaria/` e o widget da home mostram só as leituras
oficiais. `scripts/gerar-reflexoes.mjs` continua no repo como ferramenta offline para uma eventual
retomada, mas não é mais chamado por nenhuma página nem função de API.

### Liturgia diária (NÃO editar data/liturgia/ à mão)

`data/liturgia/` é gerado e o CI prova isso via `scripts/verifica-liturgia.mjs`:

```
data/liturgia-fonte/AAAA-MM-DD-leituras.json   formato cru da API de origem (intocado)
  --scripts/build-liturgia.mjs-->              data/liturgia/AAAA-MM-DD.json + indice.json
```

A fonte mistura tudo nos campos `salmo`/`evangelho` (2ª leitura, sequência, aclamação, vigílias,
leituras à escolha) e parte do texto vem em Unicode NFD; o build separa cada leitura em
`missas[].leituras[]` com referência completa. O nome do dia ("24º Domingo do Tempo Comum",
transferências do Brasil) vem de `scripts/lib-calendario-liturgico.mjs`. O verificador exige
reprodutibilidade, zero linha da fonte perdida, nenhum cabeçalho vazado e calendário coerente com
as leituras. Para novo ano: pôr os arquivos crus em `data/liturgia-fonte/` e rodar
`node scripts/build-liturgia.mjs`. Página: `liturgiadiaria/liturgiadiaria.js` (data local do
aparelho, não UTC).

O `indice.json` também leva `marcos` (Advento, Natal, Cinzas, Páscoa, dias de preceito do Brasil…),
usados nos avisos "faltam N dias" da página; a tabela fica em `MARCOS` no build.

O resumo da Wikipédia sobre o santo ou a festa do dia fica embaixo do calendário (telas > 760px) ou
num modal aberto por "Saiba mais" (celular). `data/santos/` é gerado (com rede) por
`node scripts/build-santos.mjs` a partir de `data/santos-fonte.json` (celebração → títulos de artigo
da pt.wikipedia, curado à mão). Para trocar ou acrescentar um artigo, edite a fonte e rode o
script; ele falha em título inexistente ou desambiguação. Com nomes de celebrações como argumento, baixa só essas. Erro no texto (escrita, trecho
cortado, fato errado) se corrige em `data/santos-ajustes.json` (`artigo`, `de`, `para`, `motivo`, `fonte`) e
`node scripts/build-santos.mjs --ajustes` (sem rede); o verificador falha se sobrar defeito. Com `texto` (parágrafos) no lugar de
`de`/`para`, o ajuste troca o resumo inteiro. A pintura, quando a da Wikipédia falta ou não serve, vem de `data/santos-imagens.json`.
Cada imagem leva a licença do Wikimedia Commons e, quando ela pede, autor e links, que o site e o app mostram; `node scripts/build-santos.mjs --licencas` refaz só isso, e o verificador cobra.
Todo santo marcado no calendário (`DEVOCOES_FIXAS` no build da liturgia) precisa de texto: o verificador cobra. O CI confere que toda celebração do
índice existe no calendário e tem resumo e link.

### Liturgia Diária: páginas por dia e SEO (gerar antes do deploy)

`/liturgiadiaria/` mostra hoje (JavaScript). Para o Google, cada dia tem uma página pronta, com
título, descrição, canonical, dados estruturados (WebPage + BreadcrumbList) e as leituras no HTML:

```
node scripts/build-paginas-liturgia.mjs   # liturgiadiaria/AAAA-MM-DD/index.html + sitemap-liturgia.xml
python3 scripts/build-og-liturgia.py      # liturgiadiaria/og/AAAA-MM-DD.jpg (imagem do WhatsApp; --tudo refaz)
```

### Liturgia Diária: `/liturgiadiaria/` com as leituras de hoje no HTML

O endereço principal servia uma casca ("Buscando leituras do dia…") que o JavaScript preenche; o Google
ficava sem texto no endereço que responde a "liturgia de hoje". Agora o Caddy serve
`liturgiadiaria/hoje.html` em `/liturgiadiaria/` (e cai no `index.html` se ele não existir). O arquivo é
gerado por `scripts/pagina-hoje.mjs` (dia de Brasília, canonical `/liturgiadiaria/`, título "de hoje") e
**só existe na VPS**: um cron de hora em hora (`docker exec -w /app catecismo-api node scripts/pagina-hoje.mjs`)
o renova, então a virada do dia leva no máximo 1 h. O rsync de deploy leva `--exclude=/liturgiadiaria/hoje.html`
(sem isso o `--delete` apaga o arquivo e o endereço volta ao `index.html` até o próximo cron). Regra no Caddyfile
(backup `Caddyfile.bak-hoje-*`): `@liturgiaRaiz path /liturgiadiaria/` → `try_files hoje.html index.html`.
Os títulos e descrições das páginas de cada dia vêm de `tituloDoDia` (render.mjs) e `descricaoDeBusca`.

Esses arquivos são gerados e ficam fora do git (.gitignore): **rode os dois antes de cada deploy** e
envie `liturgiadiaria/`, `sitemap-liturgia.xml` e `robots.txt`. O desenho das leituras mora em
`liturgiadiaria/render.mjs`, usado pela página e pelo gerador (o HTML pronto é idêntico ao que o JS
redesenha, então não há salto de layout). O modelo é `liturgiadiaria/index.html`; se ele mudar a ponto
de o gerador não encaixar, `verifica-liturgia.mjs` falha no CI. No Caddy, fontes, imagens, os JSON dos
dias, os santos e as imagens `og/` têm cache de 30 dias; HTML, JS, CSS e `indice.json`, não.

### Santo do dia: páginas (gerar antes do deploy)

Páginas estáticas para a busca "santo do dia 1 de outubro", na família visual da Liturgia:

```
node scripts/build-paginas-santos.mjs   # santos/<slug>/ · santos/dia/<MM-DD>/ · santos/index.html · sitemap-santos.xml
```

Entram `data/santos/<slug>.json` (resumo da Wikipédia), `data/liturgia/*.json` (em que datas cada
celebração cai: memorial que caiu em domingo some naquele ano, festa móvel muda de data) e
`data/santos-frases.json` (frase e pintura, quando há; a pintura vira imagem da página e OG). Tudo o que o
script gera fica fora do git; só `santos/santos.css` é versionado. O texto da Wikipédia é **CC BY-SA 4.0**:
toda página que o usa traz o crédito e o link do artigo (não remova). `sitemap-santos.xml` vai no `robots.txt`.

### Liturgia Diária: resumo das leituras

Antes da 1ª leitura, um parágrafo resume as leituras do dia ("Hoje, a primeira leitura (…) …; o
Salmo …; e o Evangelho …"). Os textos ficam em `data/liturgia-resumos/AAAA-MM-DD.json` (sem o
"Hoje,"/"Neste dia,", que a página acrescenta), escritos fora do site e gravados com
`node scripts/grava-resumos.mjs resumos.json`. Cada arquivo guarda as referências que resume: se as
leituras do dia mudarem, o resumo some e `verifica-liturgia.mjs` falha. O verificador também exige
40–110 palavras e que todo nome próprio do resumo esteja nas leituras daquele dia (só o que está no
texto: nada de interpretação). Nenhuma chamada de IA em tempo de execução.

### Catena Aurea: páginas por capítulo (gerar antes do deploy)

`/catena/lc/15/` = "Lucas 15 comentado pelos Padres da Igreja": uma página estática por capítulo com
alguma lectio traduzida em `data/catena/<Ev>/<NN>.json` (só itens com `pt`; o latim nunca vai para a
página; lectio sem `versos` ou sem tradução fica fora), com os versículos de `data/biblia/` como
epígrafe e a lista dos dias da Liturgia que leem o capítulo (`data/liturgia-comentario/`).

```
node scripts/build-paginas-catena.mjs   # catena/index.html, catena/<ev>/<cap>/index.html (mt, mc, lc, jo),
                                        # sitemap-catena.xml e data/catena-publicados.json
```

Tudo isso é gerado e fica fora do repositório; só `catena/catena.css` e o script são versionados. `sitemap-catena.xml`
precisa estar listado no `robots.txt`. A página do dia mostra "Ler Lucas 15 inteiro comentado pelos
Padres →" **só se** o capítulo está em `data/catena-publicados.json` (o `liturgiadiaria.js` busca o arquivo e
passa a lista a `comentarioHtml` como opção `publicados`; sem o arquivo, sem link). `verifica-liturgia.mjs`
roda o gerador em memória e confere canonical, dados estruturados e ausência de latim/`undefined`.
### Catecismo por parágrafo e por tema: páginas (gerar antes do deploy)

O buscador em `/` abre os parágrafos por `#paragrafo-N`, que o Google não indexa. Para isso existem páginas prontas:

```
node scripts/build-paginas-cic.mjs   # cic/index.html, cic/<n>/ (2865 §§), cic/tema/ e cic/tema/<slug>/ ("O que o Catecismo diz sobre…"), sitemap-cic.xml
```

Entram `data/catecismo.json`, `notas.json`, `indice_analitico.json`, `relacoes.json`, `saopiox.json` e `data/liturgia-comentario/`
(os dias que citam cada §). Só `cic/cic.css` e o script são versionados; o resto fica fora do git. `sitemap-cic.xml` vai no `robots.txt`.
O índice analítico traz remissões coladas nos nomes ("Advento vide também: espera consumação", "Bom conforme bem"): o script
separa o nome da remissão e liga o que casar com um tema existente. `verifica-integridade.mjs` monta todas as páginas em memória e confere
canonical, marcador de nota cru, "vide" no texto e o sitemap. Os links "Abrir o §" da Liturgia apontam para `/cic/<n>/`.

### Liturgia Diária: avisos push ("Evangelho de hoje" às 6h)

Quem liga os avisos no menu do app (seção "Evangelho de hoje") recebe, às 6h de Brasília, uma
notificação com a referência do Evangelho e a celebração do dia, que abre `/liturgiadiaria/`.
Web Push sem dependência: `api/_push.mjs` faz VAPID (RFC 8292) e a cifra aes128gcm (RFC 8291) só
com `node:crypto` (a função `cifrar` aceita salt e chave fixos para conferir com o vetor da RFC).

- Cliente: `liturgiadiaria/pwa.mjs` (`estadoAvisos`, `ligarAvisos`, `desligarAvisos`), `sw.js`
  (`push`, `notificationclick`, `pushsubscriptionchange`), `menu.mjs` (botão "Ativar avisos").
  A chave pública VAPID vem de `data/push.json` (pública, versionada). Eventos Umami: `push-ativar`
  (`resultado`), `push-desativar`.
- Servidor: `api/push-inscrever.js` (POST `{ inscricao }`) e `api/push-cancelar.js` (POST
  `{ endpoint }`) gravam em `PUSH_ARQUIVO` (padrão `/dados/push.json`, volume `apoio-dados` da VPS):
  `{ inscricoes: [{ endpoint, keys, desde }], ultimoEnvio: "AAAA-MM-DD" }`.
- Envio: `scripts/enviar-push.mjs`. O cron da VPS (root) roda **toda hora** (`0 * * * *`), porque o
  cron roda no fuso de Berlim (com horário de verão) e não aceita fuso por tarefa; o script só manda
  quando em Brasília já passou das 6h e `ultimoEnvio` ainda não é hoje. Inscrições com 404/410 são
  apagadas. Log: `/var/log/push-liturgia.log`. Para mandar na hora (teste): `--agora`.
- Variáveis (container `catecismo-api`, de `/opt/mediaserver/.env`): `VAPID_PUBLIC_KEY`,
  `VAPID_PRIVATE_KEY` (nunca sai da VPS), `VAPID_SUBJECT`. Par novo: `gerarChaves()` em `_push.mjs`;
  trocar a chave invalida todas as inscrições.
- Testar localmente: `PUSH_ARQUIVO=/tmp/push.json VAPID_PUBLIC_KEY=… VAPID_PRIVATE_KEY=… node
  scripts/dev-api.mjs 8787` (site + handlers), pôr a mesma pública em `data/push.json`, abrir
  `http://localhost:8787/liturgiadiaria/` no Chrome, ligar os avisos no menu e rodar
  `node scripts/enviar-push.mjs --agora` com as mesmas variáveis. Devolver a chave de produção a
  `data/push.json` antes de commitar.
- iPhone: só com o app instalado na tela inicial (iOS 16.4+); no Safari comum a seção mostra a
  instrução de instalar. Chrome/Edge/Firefox no desktop e Android funcionam direto.

### Integridade do texto do Catecismo (NÃO editar catecismo.json à mão)

`data/catecismo.json` é gerado deterministicamente e o CI (`.github/workflows/verifica.yml`)
prova isso a cada PR via `scripts/verifica-integridade.mjs`:

```
data/fonte-vaticano.json        texto oficial (scrape validado de vatican.va — scripts/scrape-cic-vaticano.mjs)
  + data/grafia-ptbr-pares.json adaptação ortográfica pt-PT → pt-BR (palavra inteira, caixa preservada)
  + data/grafia-ajustes.json    ajustes por ocorrência (concordância de particípios, errata da fonte)
  = data/catecismo.json
```

Para corrigir texto: nunca edite `catecismo.json` diretamente — registre um par em
`grafia-ptbr-pares.json` (vale para todas as ocorrências) ou um ajuste escopado por § em
`grafia-ajustes.json`, e rode `node scripts/aplica-grafia.mjs` (idempotente, com trava de
vocabulário). Se o Vaticano atualizar o texto (como o §2267 em 2018), re-rode o scraper e
o `aplica-fonte.mjs` + `aplica-grafia.mjs`.

### Notas de rodapé (NÃO editar notas.json à mão)

`data/notas.json` (`{ "§": { "marcador": "texto" } }`, consumido por `assets/js/data.js`) é
reconstruído deterministicamente e o CI valida via `scripts/verifica-notas.mjs`:

```
cache HTML do vatican.va (../cache-vaticano) --scrape-notas-vaticano.mjs--> data/fonte-notas-vaticano.json
data/fonte-notas-vaticano.json + marcadores "(N)" de catecismo.json --build-notas.mjs--> data/notas.json
```

As notas são numeradas contínuas POR ARQUIVO (capítulo); `build-notas.mjs` casa a nota N com o §
cujo texto tem o marcador "(N)". Cobertura atual ~99,4% (21 marcadores sem nota por número de nota
danificado no OCR da fonte — ex.: §2831 nota "101" saiu como "10.1" grudada na 100). `verifica-notas.mjs`
exige reprodutibilidade (notas.json == build) + piso de cobertura. Helpers HTML em `scripts/lib-html.mjs`.

---

## Scripts Python (processamento offline)

Rodar apenas quando precisar regenerar os dados:

```bash
# Regenerar mapeamento Pio X ↔ CIC
python3 scripts/gerar_relacoes.py

# Normalizar ortografia PT-PT → PT-BR no índice analítico
python3 scripts/normalizar_portugues.py

# Raspar índice analítico do catecismo.net
python3 scripts/scrape_indice.py
```

---

## Contexto e decisões de design

- **Sem dependências externas**: deliberado — facilita hospedagem estática e elimina supply chain risk
- **Dois mini-sites em vez de um**: São Pio X tem estrutura de dados diferente (Q&A vs parágrafos numerados)
- **`relacoes.json`**: cross-links entre os dois catecismos gerados por TF-IDF + revisão manual
- **Grok para resumos**: escolha de API, não arquitetural — pode ser trocada em `api/resumo.js`
- **Dados em PT-BR**: o `normalizar_portugues.py` existe porque fontes originais usam PT-PT

### Vigia e resumo semanal (Telegram, sem IA)

Dois scripts rodam no **host** da VPS (não no container, para avisar mesmo com o `catecismo-api` fora do ar),
com o node do sistema, a partir de `/opt/mediaserver/catecismo`:

- `scripts/saude-liturgia.mjs` (cron `20 * * * *`, log `/var/log/saude-liturgia.log`): containers, `/liturgiadiaria/`
  com o Evangelho de hoje e o comentário, página e JSON do dia, card e áudio, home/Pio X/`/cic/`, `hoje.html` renovado,
  depois das 7h o post/Reel do Instagram e o push nos logs, erros novos nos logs dos crons, certificado e pelo menos 7
  dias de conteúdo. Só avisa quando muda (falha nova, lembrete a cada 20 h, resolvido). Estado em `/var/lib/saude-liturgia.json`.
- `scripts/resumo-semanal.mjs` (cron `0 12 * * 1`, segunda de manhã em Brasília): visitas do Umami (com e sem Lorena),
  compartilhamentos, inscritos no push, números do Instagram e até quando cada conteúdo está pronto, com o que fazer.

Os dois usam `--ensaio` para imprimir sem mandar; `saude-liturgia.mjs --teste` manda uma mensagem de teste. Os avisos saem
pelo Haddock (@Bot_haddock_bot, o Claude da VPS no Telegram): o script lê o token e o destinatário do canal dele no volume
`claude-terminal_claude_config` (`channels/telegram/.env` e `access.json`). Mandar pela API não atrapalha a sessão do Claude,
que só lê as mensagens recebidas. As correções do site (`api/correcao.js`) também saem pelo Haddock: o `TELEGRAM_BOT_TOKEN` do
`catecismo-api` no docker-compose da VPS é o dele desde 06/11/2026 (o antigo @santadoutrina_bot foi bloqueado). Peças comuns em `scripts/lib-vigia.mjs`.

### Modo Missa (protótipo, `/liturgiadiaria/missa/`)

A missa do dia em telas, uma parte por vez, para acompanhar no banco: `missa.mjs` monta o Ordinário (partes do povo em
tradução de trabalho do latim), as leituras de `data/liturgia/` (via `render.mjs`) e, se existir,
`data/liturgia-oracoes/AAAA-MM-DD.json` (coleta, oferendas, depois da comunhão, antífonas; Missal Romano da CNBB, com
crédito "© Edições CNBB" na tela), gerado por `node scripts/baixa-oracoes-missa.mjs AAAA-MM-DD +60`. Glória e Credo
seguem o dia (domingo fora do Advento/Quaresma, solenidade, festa). Consagração e Comunhão escurecem a tela e soltam o
wake lock. Por enquanto só local: fora do deploy (exclusão no rsync) e da Vercel (.vercelignore); `data/liturgia-oracoes/` fora do git. Pedido de autorização à CNBB:
`docs/email-cnbb-modo-missa.md`.

### Santo intercessor 2027 (`/intercessor/`, gerar antes do deploy)

Página do Reel "tire um print" do @liturgia_hoje: os 24 selos (grade + modal no computador; busca com lista no
celular; `/intercessor/#<id>` abre um santo). Cada santo traz um resumo curto da Wikipédia (CC BY-SA, com crédito),
a oração de `data/intercessor-oracoes.json` (texto do site + `texto_original` + fonte; aprovadas pelo Daniel em
14/12/2026).

```
python3 scripts/build-selos-intercessor.py   # só quando um selo muda: assets/img/intercessor/NN.webp, mini/ e og.jpg
node scripts/build-pagina-intercessor.mjs    # intercessor/index.html (fora do git), depois de build-paginas-santos
```

Santos que não são celebração do dia em `data/liturgia/` (memórias facultativas que a fonte não traz, como Santa
Rita, e calendários próprios, como São Josemaria) têm a data fixa em `data/santos-memorias.json`, com fonte;
`verifica-liturgia.mjs` aceita esses nomes no índice dos santos.
