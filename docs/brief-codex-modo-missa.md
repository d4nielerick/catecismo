# Briefing para o Codex: terminar o Modo Missa

Responda sempre em português do Brasil, curto e sem jargão. Antes de tudo, leia `AGENTS.md` e a seção
"Modo Missa" do `CLAUDE.md`.

## O que é

`/liturgiadiaria/missa/` é um companheiro para acompanhar a missa do dia no celular, no banco da igreja,
uma parte por vez. A ideia do dono é que seja um app de **acessibilidade**: enquanto o microfone escuta,
a frase que está sendo dita fica em destaque no texto, para quem ouve mal, está numa igreja com som ruim
ou ainda não conhece a missa.

Arquivos (só estes são o projeto):

- `liturgiadiaria/missa/index.html`, `missa.css`
- `liturgiadiaria/missa/missa.mjs`: monta as telas (Ordinário, leituras do dia via `../render.mjs`,
  Orações Eucarísticas em `TEXTO_OE`, escolha da OE, telas escuras da Consagração e da Comunhão)
- `liturgiadiaria/missa/ouvir.mjs`: reconhecimento de voz (Web Speech API) e âncoras que mudam de parte
- `liturgiadiaria/missa/seguir.mjs`: acha a frase dita no texto da tela, destaca e rola até ela
- `scripts/baixa-oracoes-missa.mjs` e `data/liturgia-oracoes/AAAA-MM-DD.json`: orações próprias do dia
  (Missal da CNBB). Essa pasta fica **fora do git** (direitos da CNBB). Num worktree novo ela não existe:
  a página precisa funcionar sem ela, e você não deve copiá-la para o git.

Histórico: `git log --oneline -- liturgiadiaria/missa` (o último é `797e2e4`). Já funciona no Chrome do Mac
com uma missa transmitida: reconhece o Evangelho, passa para a Homilia e destaca a frase.

## O que falta (nesta ordem)

1. **Orações Eucarísticas I (Cânon Romano) e IV**: hoje só II e III têm texto em `TEXTO_OE`. Traduzir do latim
   (Missale Romanum, editio typica tertia, que é de domínio público), no mesmo formato e tom das II e III
   (três partes: `antes`, `consagracao`, `depois`; palavras de Cristo entre « »), com as aclamações do povo
   como se rezam no Brasil. **Nunca copiar a tradução oficial da CNBB**: ela é protegida. Acrescente as
   âncoras de voz delas em `ANCORAS_OE` (`ouvir.mjs`).
2. **Prefácios**: hoje a tela diz só "o sacerdote reza o prefácio". Traduzir do latim os prefácios mais usados
   (comuns I a VI, dos domingos do Tempo Comum, Advento I e II, Natal I a III, Quaresma, Páscoa I a V, Nossa
   Senhora I e II) e mostrar o provável do dia pelo tempo litúrgico de `data/liturgia/AAAA-MM-DD.json`,
   com um jeito de trocar (como a escolha da OE). A OE II e a IV têm prefácio próprio.
3. **Robustez do acompanhamento por voz**, testando com os textos novos: palavras puladas ou erradas, o
   Safari do iPhone entregando uma palavra por vez, refrão do salmo que se repete. O destaque deve avançar
   com firmeza, sem piscar nem pular por palavras comuns. Respeitar VoiceOver (sem repetir tudo no leitor de
   tela) e `prefers-reduced-motion`.
4. **Revisão final**: tudo funcionando sem `data/liturgia-oracoes/`, sem erro no console, no celular
   (375 px) e no computador, e sem quebrar o que já existe (pular de parte, escolher a OE, tamanho do texto,
   telas escuras, manter a tela acesa).

O teste numa missa de verdade e a decisão de deixar a página no ar ficam com o Daniel.

## Como testar

```bash
python3 -m http.server 8000
```

Abra `http://localhost:8000/liturgiadiaria/missa/`; `?data=AAAA-MM-DD` abre outro dia e `?missa=N` a outra missa
do dia (vigília, por exemplo). Para testar o destaque sem microfone, use as funções exportadas de
`seguir.mjs` (`cortar`, `semelhanca`, `rastreador`) com frases simuladas, palavra por palavra e com erros.

## Regras

- Pode fazer commits no worktree, com mensagens em português no padrão `feat(missa): …` / `fix(missa): …`.
- **Não faça push, não faça deploy e não rode rsync.** O Daniel revisa e decide.
- Não edite nada fora de `liturgiadiaria/missa/`, `scripts/baixa-oracoes-missa.mjs` e deste arquivo, a
  não ser que seja indispensável; se for, explique por quê.
- Nada de texto inventado sobre a fé: rubricas curtas e factuais, conferidas no Missal (vatican.va).
- No fim, entregue um resumo curto: o que mudou, como foi testado e o que ficou para o Daniel.
