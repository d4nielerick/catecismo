/**
 * Modo Missa (protótipo): a missa do dia em telas, uma parte por vez, para acompanhar no banco.
 *
 * As leituras vêm de data/liturgia/AAAA-MM-DD.json (as mesmas da Liturgia Diária). O Ordinário da
 * Missa está aqui com as respostas do povo como se rezam no Brasil (e as Orações Eucarísticas em
 * tradução de trabalho feita do latim); quando a CNBB autorizar,
 * entra o texto oficial do Missal Romano. As orações próprias do dia aparecem quando instaladas
 * pelo gerador local; nos demais dias a tela orienta a acompanhar o sacerdote.
 *
 * Nas partes de recolhimento (Consagração e Comunhão) a tela escurece e solta o "manter a tela
 * acesa": o próprio app pede para guardar o celular.
 */
import { hojeLocal, esc, corpoLeitura, COR_PONTO, NOME_COR } from '../render.mjs';
import { suportado, ouvir, normalizar, comeco, ANCORAS, identificaOE } from './ouvir.mjs';
import { oracoesEspeciais, nomesEspeciais } from './oracoes-especiais.mjs';
import { prefacios, sugestaoPrefacio } from './prefacios.mjs';
import { criarSeguidor } from './seguir.mjs';
import { lerMissaSalva, prepararMissaOffline } from './offline.mjs';

// ── Textos ──────────────────────────────────────────────────────────────────
// s = sacerdote, p = povo (resposta), r = rubrica (o que acontece), t = texto livre
const S = t => ({ s: t });
const P = t => ({ p: t });
const R = t => ({ r: t });

const ICONES_RECOLHIMENTO = {
  silencioso: `<path pathLength="1" d="M18 13V9a6 6 0 0 0-8.8-5.3M6.1 7.8A6 6 0 0 0 6 9v4l-2 4h12M10 21h4"/>
    <path class="mm-icone-detalhe" pathLength="1" d="m3 3 18 18"/>`,
  aviao: `<path pathLength="1" d="M12 2.5a1.6 1.6 0 0 1 1.6 1.6v5.4l7 4v2l-7-2v4.6l2.4 1.6v1.8l-4-1.3-4 1.3v-1.8l2.4-1.6v-4.6l-7 2v-2l7-4V4.1A1.6 1.6 0 0 1 12 2.5Z"/>`,
  homilia: `<path pathLength="1" d="M12 6v15M12 6C9 3 5 3 2.5 4.5v14C6 17 9 18 12 21c3-3 6-4 9.5-2.5v-14C19 3 15 3 12 6Z"/>
    <path class="mm-icone-detalhe" pathLength="1" d="M6 8c1 0 2 .4 3 1M6 12c1 0 2 .4 3 1M15 9c1-.6 2-1 3-1M15 13c1-.6 2-1 3-1"/>`,
  consagracao: `<path pathLength="1" d="M5 11h14c0 4-3 6-7 6s-7-2-7-6ZM12 17v4m-4 0h8"/>
    <circle class="mm-icone-detalhe" pathLength="1" cx="12" cy="5.5" r="3.5"/>`,
  comunhao: `<path pathLength="1" d="M3 17h3l3 3h5.5c.8 0 1.5-.3 2.1-.8l4.4-4.7c-1-1-2.2-1-3.3 0l-2 1.5h-4.2m3.7 0a2 2 0 0 0-2-2H10l-1.6-.9a3 3 0 0 0-1.5-.4H3"/>
    <circle class="mm-icone-detalhe" pathLength="1" cx="12" cy="6.5" r="4"/>
    <path class="mm-icone-detalhe" pathLength="1" d="M12 4.7v3.6m-1.7-1.9h3.4"/>`,
};

function iconeRecolhimento(nome) {
  return `<svg class="mm-recolhe-icone" viewBox="0 0 24 24" aria-hidden="true">${ICONES_RECOLHIMENTO[nome]}</svg>`;
}

function mensagemRecolhimento(icone, texto) {
  return `<div class="mm-recolhe-abertura">
    ${iconeRecolhimento(icone)}
    <p class="mm-recolhe-texto">${texto}</p>
  </div>`;
}

const GLORIA = 'Glória a Deus nas alturas, e paz na terra aos homens por ele amados. Senhor Deus, rei dos céus, Deus Pai todo-poderoso: nós vos louvamos, nós vos bendizemos, nós vos adoramos, nós vos glorificamos, nós vos damos graças por vossa imensa glória. Senhor Jesus Cristo, Filho Unigênito, Senhor Deus, Cordeiro de Deus, Filho de Deus Pai. Vós que tirais o pecado do mundo, tende piedade de nós. Vós que tirais o pecado do mundo, acolhei a nossa súplica. Vós que estais à direita do Pai, tende piedade de nós. Só vós sois o Santo, só vós, o Senhor, só vós, o Altíssimo, Jesus Cristo, com o Espírito Santo, na glória de Deus Pai. Amém.';

const CREDO_NICENO = 'Creio em um só Deus, Pai todo-poderoso, criador do céu e da terra, de todas as coisas visíveis e invisíveis. Creio em um só Senhor, Jesus Cristo, Filho Unigênito de Deus, nascido do Pai antes de todos os séculos: Deus de Deus, luz da luz, Deus verdadeiro de Deus verdadeiro; gerado, não criado, consubstancial ao Pai. Por ele todas as coisas foram feitas. E por nós, homens, e para a nossa salvação, desceu dos céus [todos se inclinam] e se encarnou pelo Espírito Santo, no seio da Virgem Maria, e se fez homem. Também por nós foi crucificado sob Pôncio Pilatos; padeceu e foi sepultado. Ressuscitou ao terceiro dia, conforme as Escrituras, e subiu aos céus, onde está sentado à direita do Pai. E de novo há de vir, em sua glória, para julgar os vivos e os mortos; e o seu reino não terá fim. Creio no Espírito Santo, Senhor que dá a vida, que procede do Pai e do Filho; e com o Pai e o Filho é adorado e glorificado: ele que falou pelos profetas. Creio na Igreja una, santa, católica e apostólica. Professo um só batismo para a remissão dos pecados. E espero a ressurreição dos mortos e a vida do mundo que há de vir. Amém.';

const CREDO_APOSTOLOS = 'Creio em Deus Pai todo-poderoso, criador do céu e da terra; e em Jesus Cristo, seu único Filho, nosso Senhor, que foi concebido pelo poder do Espírito Santo; nasceu da Virgem Maria; padeceu sob Pôncio Pilatos, foi crucificado, morto e sepultado; desceu à mansão dos mortos; ressuscitou ao terceiro dia; subiu aos céus; está sentado à direita de Deus Pai todo-poderoso, donde há de vir a julgar os vivos e os mortos. Creio no Espírito Santo, na santa Igreja Católica, na comunhão dos santos, na remissão dos pecados, na ressurreição da carne, na vida eterna. Amém.';

const PAI_NOSSO = 'Pai nosso que estais nos céus, santificado seja o vosso nome; venha a nós o vosso reino; seja feita a vossa vontade, assim na terra como no céu. O pão nosso de cada dia nos dai hoje; perdoai-nos as nossas ofensas, assim como nós perdoamos a quem nos tem ofendido; e não nos deixeis cair em tentação, mas livrai-nos do mal.';

const COMUNHAO_ESPIRITUAL = 'Meu Jesus, creio que estais presente no Santíssimo Sacramento. Amo-vos sobre todas as coisas e desejo receber-vos em minha alma. Já que agora não posso receber-vos sacramentalmente, vinde ao menos espiritualmente ao meu coração. Como se já tivésseis vindo, eu vos abraço e me uno todo a vós. Não permitais que eu jamais me separe de vós. Amém.';

const ORACOES_EUCARISTICAS = [
  ['I', 'Cânon Romano', 'a mais antiga e a mais longa; o sacerdote lembra pelo nome os apóstolos e os mártires de Roma.'],
  ['II', 'Oração Eucarística II', 'a mais breve, a de muitos dias de semana; tem um prefácio próprio.'],
  ['III', 'Oração Eucarística III', 'comum aos domingos; pede que nos tornemos uma oferenda perfeita.'],
  ['IV', 'Oração Eucarística IV', 'percorre a história da salvação, da criação até Cristo; prefácio próprio.'],
  ['R', nomesEspeciais.R, 'Para missas de reconciliação.'],
  ['R2', nomesEspeciais.R2, 'Para missas de reconciliação.'],
  ['D', nomesEspeciais.D, 'A Igreja a caminho da unidade.'],
  ['D2', nomesEspeciais.D2, 'Deus conduz a sua Igreja.'],
  ['D3', nomesEspeciais.D3, 'Jesus, caminho para o Pai.'],
  ['D4', nomesEspeciais.D4, 'Jesus passa fazendo o bem.'],
];

const EVANGELISTA = { Mt: 'Mateus', Mc: 'Marcos', Lc: 'Lucas', Jo: 'João' };

// Texto das Orações Eucarísticas, em tradução de trabalho feita do latim (Missale Romanum, editio typica
// tertia). Cada uma em três partes: até a epiclese (tela "Oração Eucarística"), o relato da instituição
// (tela escura da Consagração) e da anamnese até a doxologia (tela "Mistério da fé").
// As palavras de Cristo vão entre « », para o CSS destacar.
const PALAVRAS_PAO = '«Tomai, todos, e comei: isto é o meu Corpo, que será entregue por vós.»';
const PALAVRAS_CALICE = '«Tomai, todos, e bebei dele: este é o cálice do meu Sangue, o Sangue da nova e eterna aliança, que será derramado por vós e por muitos para a remissão dos pecados. Fazei isto em memória de mim.»';
const TEXTO_OE = {
  ...oracoesEspeciais(PALAVRAS_PAO, PALAVRAS_CALICE),
  I: {
    antes: [
      'Pai cheio de clemência, nós vos suplicamos por Jesus Cristo, vosso Filho e Senhor nosso. Acolhei e abençoai estes dons que vos trazemos, estas ofertas, estes sacrifícios santos e sem mancha.',
      'Nós os oferecemos antes de tudo por vossa santa Igreja católica. Dai-lhe paz, guardai-a, reuni-a e conduzi-a pelo mundo inteiro, em união com o nosso Papa, com o nosso Bispo e com todos os que guardam e professam a fé católica recebida dos apóstolos.',
      P('Abençoai nossa oferenda, ó Senhor!'),
      'Lembrai-vos, Senhor, dos vossos servos e servas e de todos os que estão aqui reunidos. Conheceis a fé e a dedicação de cada um. Por eles vos oferecemos este sacrifício de louvor, ou eles mesmos o oferecem por si e pelos seus, pela redenção de suas almas, na esperança de salvação e saúde. A vós, Deus eterno, vivo e verdadeiro, cumprem suas promessas.',
      P('Lembrai-vos, ó Pai, dos vossos filhos!'),
      'Unidos na mesma comunhão, veneramos primeiro a memória da gloriosa e sempre Virgem Maria, Mãe de nosso Deus e Senhor Jesus Cristo, e a de São José, seu esposo. Veneramos também os vossos apóstolos e mártires Pedro e Paulo, André, Tiago e João, Tomé, Tiago, Filipe, Bartolomeu, Mateus, Simão e Tadeu, Lino, Cleto, Clemente, Sisto, Cornélio, Cipriano, Lourenço, Crisógono, João e Paulo, Cosme e Damião, e todos os vossos santos. Por seus méritos e suas preces, seja vossa proteção o nosso amparo em todas as coisas.',
      P('Em comunhão com vossos Santos vos louvamos!'),
      'Acolhei com bondade, Senhor, esta oferta do nosso serviço e de toda a vossa família. Disponde os nossos dias na vossa paz, livrai-nos da condenação eterna e contai-nos entre os vossos eleitos.',
      'Pedimos, ó Deus, que esta oferta receba em tudo a vossa bênção e aprovação. Confirmai-a como sacrifício espiritual que vos agrada, para que se torne para nós o Corpo e o Sangue de vosso Filho muito amado, nosso Senhor Jesus Cristo.',
      P('Enviai o vosso Espírito Santo!'),
    ],
    consagracao: [
      'Na véspera de sua paixão, ele tomou o pão em suas mãos santas e veneráveis. Ergueu os olhos ao céu, para vós, seu Pai todo-poderoso, deu-vos graças, abençoou o pão, partiu-o e o deu aos discípulos, dizendo:',
      PALAVRAS_PAO,
      'Também depois da ceia, tomou em suas mãos santas e veneráveis este cálice precioso. Deu-vos graças novamente, abençoou-o e o entregou aos discípulos, dizendo:',
      PALAVRAS_CALICE,
    ],
    depois: [
      'Senhor, nós, vossos servos, e o vosso povo santo recordamos a bendita paixão de Cristo, vosso Filho e Senhor nosso, sua ressurreição dentre os mortos e sua gloriosa subida ao céu. Dos bens que nos destes oferecemos à vossa majestade a vítima pura, santa e sem mancha, o pão santo da vida eterna e o cálice da salvação que não tem fim.',
      P('Aceitai, ó Senhor, a nossa oferta!'),
      'Voltai para estes dons o vosso olhar sereno e favorável. Dignai-vos acolhê-los como acolhestes os presentes de Abel, vosso servo justo, o sacrifício de Abraão, nosso patriarca, e a oferta do sumo sacerdote Melquisedec, sacrifício santo e vítima sem mancha.',
      'Deus todo-poderoso, humildemente vos pedimos que o vosso santo anjo leve esta oferta ao altar do céu, diante da vossa majestade. Que todos nós, ao recebermos deste altar o santíssimo Corpo e Sangue do vosso Filho, fiquemos repletos de toda graça e bênção do céu.',
      P('O Espírito nos una num só corpo!'),
      'Lembrai-vos ainda, Senhor, dos vossos servos e servas que nos precederam com o sinal da fé e agora dormem o sono da paz. A eles e a todos os que repousam em Cristo, concedei um lugar de alívio, de luz e de paz.',
      P('Concedei-lhes, ó Senhor, a luz eterna!'),
      'Também a nós, pecadores, vossos servos que esperamos na abundância da vossa misericórdia, dai alguma parte na companhia dos vossos santos apóstolos e mártires. Com João, Estêvão, Matias, Barnabé, Inácio, Alexandre, Marcelino, Pedro, Felicidade, Perpétua, Águeda, Luzia, Inês, Cecília, Anastácia e todos os santos, admiti-nos à sua comunhão. Nós vos pedimos que, sem pesar nossos méritos, nos concedais o perdão. Por Cristo, nosso Senhor.',
      'Por ele, Senhor, criais sem cessar todos estes bens, os santificais, lhes dais vida, os abençoais e os concedeis a nós.',
    ],
  },
  IV: {
    antes: [
      'Pai santo, proclamamos a vossa grandeza. Fizestes todas as vossas obras com sabedoria e amor. Criastes o ser humano à vossa imagem e lhe confiastes o cuidado do mundo inteiro, para que servisse só a vós, seu Criador, e governasse todas as criaturas.',
      'Quando pela desobediência perdeu vossa amizade, não o abandonastes ao domínio da morte. Com misericórdia viestes em auxílio de todos, para que vos encontrasse quem vos procurasse. Muitas vezes oferecestes aos homens a vossa aliança e, pelos profetas, os ensinastes a esperar a salvação.',
      P('A todos socorrestes com bondade!'),
      'Tanto amastes o mundo, Pai santo, que, ao chegar a plenitude dos tempos, nos enviastes como Salvador o vosso Filho único. Encarnado pelo Espírito Santo e nascido da Virgem Maria, viveu a nossa condição em tudo, exceto no pecado. Anunciou aos pobres a salvação, aos cativos a liberdade e aos corações tristes a alegria.',
      'Para cumprir o vosso desígnio, entregou-se à morte e, ressurgindo dentre os mortos, destruiu a morte e renovou a vida.',
      P('Por amor nos enviastes vosso Filho!'),
      'Para que vivêssemos daí em diante para ele, que morreu e ressuscitou por nós, enviou de junto de vós, ó Pai, o Espírito Santo como primeiro dom aos que creem. O Espírito leva a termo a obra de Cristo no mundo e realiza plenamente a santificação.',
      'Nós vos pedimos, Senhor, que este mesmo Espírito Santo santifique estes dons. Que se tornem o Corpo e o Sangue de nosso Senhor Jesus Cristo, para celebrarmos o grande mistério que ele nos deixou como aliança eterna.',
      P('Enviai o vosso Espírito Santo!'),
    ],
    consagracao: [
      'Quando chegou a hora de ser glorificado por vós, Pai santo, ele, que amara os seus neste mundo, amou-os até o fim. Enquanto ceavam, tomou o pão, abençoou-o, partiu-o e o deu aos discípulos, dizendo:',
      PALAVRAS_PAO,
      'Do mesmo modo, tomou o cálice cheio do fruto da videira, deu graças e o entregou aos discípulos, dizendo:',
      PALAVRAS_CALICE,
    ],
    depois: [
      'Ao celebrarmos agora, Senhor, o memorial da nossa redenção, recordamos a morte de Cristo e sua descida à morada dos mortos. Professamos sua ressurreição e sua ascensão à vossa direita. Enquanto aguardamos sua vinda na glória, nós vos oferecemos seu Corpo e seu Sangue, sacrifício que vos agrada e traz salvação ao mundo inteiro.',
      P('Aceitai, ó Senhor, a nossa oferta!'),
      'Senhor, olhai para a vítima que preparastes para a vossa Igreja. Concedei a quantos partilharem deste único pão e deste cálice que o Espírito Santo os reúna num só corpo, para que se tornem, em Cristo, uma oferenda viva em louvor da vossa glória.',
      P('O Espírito nos una num só corpo!'),
      'Lembrai-vos agora, Senhor, de todos por quem vos apresentamos esta oferta. Em primeiro lugar, do nosso Papa, do nosso Bispo e de todos os bispos, do clero, dos que trazem os dons, dos que aqui estão, de todo o vosso povo e de todos os que vos procuram de coração sincero.',
      P('Lembrai-vos, ó Pai, da vossa Igreja!'),
      'Lembrai-vos também dos que morreram na paz de Cristo e de todos os falecidos, cuja fé só vós conhecestes.',
      P('Concedei-lhes, ó Senhor, a luz eterna!'),
      'Pai de clemência, dai a todos nós, vossos filhos, alcançar a herança celeste com a Virgem Maria, Mãe de Deus, com São José, seu esposo, com os apóstolos e os santos. No vosso reino, com toda a criação enfim livre da corrupção do pecado e da morte, havemos de vos glorificar por Cristo, nosso Senhor, por quem concedeis ao mundo todos os bens.',
    ],
  },
  II: {
    antes: [
      'Na verdade, ó Senhor, vós sois santo, fonte de toda a santidade.',
      'Santificai, pois, estes dons, nós vos pedimos, derramando sobre eles o vosso Espírito como o orvalho, para que se tornem para nós o Corpo e o Sangue de nosso Senhor Jesus Cristo.',
      { p: 'Santificai nossa oferenda, ó Senhor!' },
    ],
    consagracao: [
      'Ele, ao ser entregue à paixão que livremente abraçou, tomou o pão, deu graças, partiu-o e o deu a seus discípulos, dizendo:',
      PALAVRAS_PAO,
      'Do mesmo modo, depois da ceia, tomou também o cálice, de novo deu graças e o deu a seus discípulos, dizendo:',
      PALAVRAS_CALICE,
    ],
    depois: [
      'Celebrando, pois, a memória da sua morte e ressurreição, nós vos oferecemos, ó Senhor, o pão da vida e o cálice da salvação, e vos damos graças porque nos tornastes dignos de estar em vossa presença e de vos servir.',
      { p: 'Recebei, ó Senhor, a nossa oferta!' },
      'E humildemente vos suplicamos que, participando do Corpo e do Sangue de Cristo, sejamos reunidos pelo Espírito Santo num só corpo.',
      { p: 'Fazei de nós um só corpo e um só espírito!' },
      'Lembrai-vos, ó Senhor, da vossa Igreja, espalhada por toda a terra: tornai-a perfeita na caridade, em comunhão com o nosso Papa Leão, o nosso Bispo e todo o clero.',
      { p: 'Lembrai-vos, ó Pai, da vossa Igreja!' },
      'Lembrai-vos também dos nossos irmãos e irmãs que adormeceram na esperança da ressurreição, e de todos os que partiram desta vida na vossa misericórdia: acolhei-os na luz da vossa face.',
      { p: 'Concedei-lhes, ó Senhor, a luz eterna!' },
      'Tende piedade de todos nós, nós vos pedimos, para que, com a bem-aventurada Virgem Maria, Mãe de Deus, com São José, seu esposo, com os bem-aventurados Apóstolos e todos os Santos que desde sempre vos agradaram, mereçamos ter parte na vida eterna e vos louvar e glorificar, por Jesus Cristo, vosso Filho.',
    ],
  },
  III: {
    antes: [
      'Na verdade, ó Senhor, vós sois santo, e com razão vos louva toda criatura que fizestes, pois, por vosso Filho, nosso Senhor Jesus Cristo, com o poder do Espírito Santo, dais vida e santificais todas as coisas, e não cessais de reunir para vós um povo que, do nascer ao pôr do sol, ofereça ao vosso nome um sacrifício puro.',
      'Por isso, nós vos suplicamos, ó Senhor: dignai-vos santificar pelo mesmo Espírito estes dons que vos trouxemos para serem consagrados, a fim de que se tornem o Corpo e o Sangue do vosso Filho, nosso Senhor Jesus Cristo, por cuja ordem celebramos estes mistérios.',
      { p: 'Santificai nossa oferenda, ó Senhor!' },
    ],
    consagracao: [
      'Pois ele mesmo, na noite em que ia ser entregue, tomou o pão, deu-vos graças, abençoou-o, partiu-o e o deu a seus discípulos, dizendo:',
      PALAVRAS_PAO,
      'Do mesmo modo, depois da ceia, tomou o cálice, deu-vos graças, abençoou-o e o deu a seus discípulos, dizendo:',
      PALAVRAS_CALICE,
    ],
    depois: [
      'Celebrando agora, ó Senhor, a memória da paixão salvadora do vosso Filho, da sua admirável ressurreição e ascensão ao céu, e esperando a sua segunda vinda, nós vos oferecemos, em ação de graças, este sacrifício vivo e santo.',
      { p: 'Recebei, ó Senhor, a nossa oferta!' },
      'Olhai, nós vos pedimos, para a oferenda da vossa Igreja e, reconhecendo a Vítima por cuja imolação quisestes reconciliar-nos convosco, concedei que, alimentados pelo Corpo e Sangue do vosso Filho e repletos do seu Espírito Santo, nos tornemos em Cristo um só corpo e um só espírito.',
      { p: 'Fazei de nós um só corpo e um só espírito!' },
      'Que ele faça de nós uma oferenda perfeita para vós, a fim de alcançarmos a herança com os vossos eleitos: em primeiro lugar com a bem-aventurada Virgem Maria, Mãe de Deus, com São José, seu esposo, com os vossos bem-aventurados Apóstolos e gloriosos Mártires e com todos os Santos, por cuja intercessão contamos sempre com o vosso auxílio.',
      { p: 'Fazei de nós uma perfeita oferenda!' },
      'Nós vos pedimos, ó Senhor: que esta Vítima da nossa reconciliação traga a paz e a salvação ao mundo inteiro. Confirmai na fé e na caridade a vossa Igreja, peregrina na terra, com o vosso servo, o nosso Papa Leão, o nosso Bispo, a ordem dos bispos, todo o clero e o povo que conquistastes.',
      { p: 'Lembrai-vos, ó Pai, da vossa Igreja!' },
      'Atendei com bondade às preces desta família que quisestes reunir em vossa presença. Reuni a vós, Pai de misericórdia, todos os vossos filhos dispersos pelo mundo.',
      'Acolhei com bondade no vosso reino os nossos irmãos e irmãs falecidos e todos os que partiram deste mundo na vossa amizade. Lá esperamos também nós saciar-nos para sempre da vossa glória, por Cristo, nosso Senhor, por quem dais ao mundo todos os bens.',
      { p: 'A todos saciai com vossa glória!' },
    ],
  },
};
// Domingo: a III é a mais comum; nos dias de semana, a II
const oePadrao = d => (ehDomingo(d) ? 'III' : 'II');
// Texto: a oração do sacerdote; { p } = aclamação do povo (as do Missal no Brasil, que não existem no latim)
const oracaoDoSacerdote = paragrafos => `<div class="mm-oracao">${paragrafos.map(t => typeof t === 'string'
  ? `<p>${esc(t).replace(/«([^»]+)»/g, '<span class="mm-cristo">$1</span>')}</p>`
  : falas([t])).join('')}</div>`;
function trechoOE(oe, parte) {
  const t = TEXTO_OE[oe]?.[parte];
  if (t) return oracaoDoSacerdote(t);
  const nome = ORACOES_EUCARISTICAS.find(o => o[0] === oe)?.[1] || 'esta Oração Eucarística';
  return `<p class="mm-calmo">O texto d${/^Oração/.test(nome) ? 'a' : 'o'} ${esc(nome)} ainda não está aqui.</p>`;
}


// ── Regras do dia ───────────────────────────────────────────────────────────
const ehDomingo = d => { const [a, m, dd] = d.split('-').map(Number); return new Date(a, m - 1, dd).getDay() === 0; };
const ehSolenidade = dia => /Solenidade|Natal|Páscoa|Ascensão|Pentecostes|Santíssima Trindade|Corpo e Sangue|Imaculada|Assunção|Todos os Santos|Rei do Universo|Sagrado Coração|Aparecida|São José|Pedro e (São )?Paulo/i.test(dia.celebracao || '');
const temGloria = (d, dia) => ehSolenidade(dia) || /Festa/i.test(dia.celebracao || '')
  || (ehDomingo(d) && !/Advento|Quaresma/.test(dia.tempo || ''));
const temCredo = (d, dia) => ehDomingo(d) || ehSolenidade(dia);

// ── Montagem das telas ──────────────────────────────────────────────────────
function falas(itens) {
  // Como nos missais: V. (o sacerdote) e R. (todos) em vermelho, rubrica em vermelho itálico
  return itens.map(i => i.s ? `<p class="mm-s"><span class="mm-sig" aria-hidden="true">V.</span><span class="mm-sr">Sacerdote: </span>${esc(i.s)}</p>`
    : i.p ? `<p class="mm-p"><span class="mm-sig" aria-hidden="true">R.</span><span class="mm-sr">Todos: </span>${esc(i.p)}</p>`
    : i.r ? `<p class="mm-r">${esc(i.r)}</p>`
    : `<p>${esc(i.t)}</p>`).join('');
}

// Oração própria do dia (se o arquivo local existir); senão, só a rubrica
const propria = (rotulo, texto) => texto
  ? `<figure class="mm-propria"><figcaption>${esc(rotulo)}</figcaption><blockquote>${esc(texto)}</blockquote><small class="mm-credito">Missal Romano · © Edições CNBB</small></figure>` : '';

function montarPassos(d, dia, missa, or = {}) {
  const passos = [];
  const add = (secao, titulo, html, extra = {}) => passos.push({ secao, titulo, html, ...extra });

  // Ritos iniciais
  const RI = 'Ritos iniciais';
  add(RI, 'Entrada', propria('Antífona de entrada', or.antifonas?.entrada) + falas([R('Canto de entrada. Todos de pé.'), S('Em nome do Pai e do Filho e do Espírito Santo.'), P('Amém.'),
    S('A graça de nosso Senhor Jesus Cristo, o amor do Pai e a comunhão do Espírito Santo estejam convosco.'), P('Bendito seja Deus, que nos reuniu no amor de Cristo.')]));
  add(RI, 'Ato penitencial', falas([R('O sacerdote convida a reconhecer os pecados. Silêncio.'),
    P('Confesso a Deus todo-poderoso e a vós, irmãos e irmãs, que pequei muitas vezes por pensamentos e palavras, atos e omissões, por minha culpa, minha tão grande culpa. E peço à Virgem Maria, aos anjos e santos, e a vós, irmãos e irmãs, que rogueis por mim a Deus, nosso Senhor.'),
    S('Deus todo-poderoso tenha compaixão de nós, perdoe os nossos pecados e nos conduza à vida eterna.'), P('Amém.'),
    R('Pode ser usada outra fórmula; nela também se responde às invocações.')]));
  add(RI, 'Senhor, tende piedade', falas([S('Senhor, tende piedade de nós.'), P('Senhor, tende piedade de nós.'),
    S('Cristo, tende piedade de nós.'), P('Cristo, tende piedade de nós.'), S('Senhor, tende piedade de nós.'), P('Senhor, tende piedade de nós.')]));
  if (temGloria(d, dia)) add(RI, 'Glória', falas([R('Hino de louvor, rezado ou cantado.'), P(GLORIA)]));
  add(RI, 'Oração do dia', falas([S('Oremos.'), R(or.coleta ? 'Silêncio. Depois o sacerdote reza:' : 'Silêncio. O sacerdote reza a oração própria do dia (coleta).')])
    + propria('Coleta', or.coleta) + falas([P('Amém.'), R('Todos se sentam.')]));

  // Liturgia da Palavra
  const LP = 'Liturgia da Palavra';
  for (const s of missa.leituras) {
    if (s.alternativa) continue; // "ou…": a principal basta para acompanhar
    const cab = `<div class="mm-ref">${esc(s.referencia || '')}</div>`;
    if (s.tipo === 'leitura') {
      add(LP, s.rotulo, cab + corpoLeitura(s) + falas([S('Palavra do Senhor.'), P('Graças a Deus.')]), { leitura: true, ancoras: ['leitura do', 'leitura da', 'leitura dos', 'leitura do livro', 'leitura da carta', 'leitura da profecia', 'leitura dos atos', comeco(s.texto)], trechos: pedacos(s.texto) });
    } else if (s.tipo === 'salmo') {
      add(LP, 'Salmo responsorial', cab + falas([R('Todos repetem o refrão (R.) depois de cada estrofe.')]) + corpoLeitura(s), { leitura: true, ancoras: ['salmo', comeco(s.texto, 5)], trechos: pedacos(s.texto) });
    } else if (s.tipo === 'sequencia') {
      add(LP, s.rotulo || 'Sequência', cab + corpoLeitura(s), { leitura: true });
    } else if (s.tipo === 'aclamacao') {
      add(LP, 'Aclamação ao Evangelho', falas([R('Todos de pé.')]) + corpoLeitura(s), { leitura: true, ancoras: ['aleluia', comeco(s.texto.replace(/^[RV]\.\s*/gm, ''), 3)] });
    } else if (s.tipo === 'evangelho') {
      const ev = EVANGELISTA[(s.referencia || '').split(' ')[0]] || '';
      add(LP, 'Evangelho', cab + falas([S('O Senhor esteja convosco.'), P('Ele está no meio de nós.'),
        S(`Proclamação do Evangelho de Jesus Cristo${ev ? ` segundo ${ev}` : ''}.`), P('Glória a vós, Senhor.')])
        + corpoLeitura(s) + falas([S('Palavra da Salvação.'), P('Glória a vós, Senhor.')]), { leitura: true, evangelho: true, trechos: pedacos(s.texto) });
    }
  }
  add(LP, 'Homilia', `${mensagemRecolhimento('homilia', 'Ouça a homilia.')}
    <p class="mm-recolhe-dica">O sacerdote explica a Palavra que acabou de ser proclamada. Todos sentados.<br>Avance quando ele terminar.</p>`, { recolhimento: true });
  if (temCredo(d, dia)) add(LP, 'Profissão de fé', falas([R('Todos de pé.'), P(CREDO_NICENO)])
    + `<details class="mm-alt"><summary>Às vezes se reza o Símbolo dos Apóstolos</summary>${falas([P(CREDO_APOSTOLOS)])}</details>`);
  add(LP, 'Oração dos fiéis', falas([R('Preces pela Igreja, pelo mundo, pelos que sofrem e pela comunidade. A resposta é anunciada no começo; a mais comum:'),
    P('Senhor, escutai a nossa prece.')]));

  // Liturgia Eucarística
  const LE = 'Liturgia Eucarística';
  add(LE, 'Apresentação das oferendas', falas([R('Todos sentados. Canto e coleta. O sacerdote prepara o altar com o pão e o vinho.'),
    R('Se as orações sobre o pão e o vinho forem ditas em voz alta, responde-se:'), S('Bendito sejais, Senhor, Deus do universo. De vossa generosidade recebemos o pão que vos oferecemos, fruto da terra e do trabalho humano. Ele será para nós pão da vida.'), P('Bendito seja Deus para sempre!'),
    S('Bendito sejais, Senhor, Deus do universo. De vossa generosidade recebemos o vinho que vos oferecemos, fruto da videira e do trabalho humano. Ele será para nós bebida espiritual.'), P('Bendito seja Deus para sempre!'),
    S('Orai, irmãos e irmãs, para que o meu e o vosso sacrifício seja aceito por Deus Pai todo-poderoso.'),
    P('Receba o Senhor por tuas mãos este sacrifício, para glória do seu nome, para nosso bem e de toda a santa Igreja.'),
    R('Todos de pé. O sacerdote reza a oração sobre as oferendas.')]) + propria('Sobre as oferendas', or.oferendas) + falas([P('Amém.')]));
  add(LE, 'Prefácio e Santo', oe => {
    const salvo = ler(`mm-pref-${chaveMissa}`);
    const fixo = oe === 'IV' || oe.startsWith('D');
    const sugerido = sugestaoPrefacio(dia, oe, ehDomingo(d), missa);
    const opcoes = fixo ? [sugerido] : Object.keys(prefacios).filter(n => !Object.values(nomesEspeciais).includes(n) || n === nomesEspeciais[oe]);
    const nome = opcoes.includes(salvo) ? salvo : sugerido;
    const escolha = `<label class="mm-pref">Prefácio${fixo ? ' próprio' : salvo === nome ? ' escolhido' : ' sugerido'}
      <select id="mm-pref" ${fixo ? 'disabled' : ''}>${opcoes.map(n => `<option${n === nome ? ' selected' : ''}>${esc(n)}</option>`).join('')}</select></label>`;
    const trocarOE = `<details class="mm-alt"><summary>Escolher a Oração Eucarística</summary><label class="mm-pref">Oração Eucarística
      <select id="mm-pref-oe">${ORACOES_EUCARISTICAS.map(([id, titulo]) => `<option value="${id}"${id === oe ? ' selected' : ''}>${esc(titulo)}</option>`).join('')}</select></label></details>`;
    return escolha + trocarOE + falas([S('O Senhor esteja convosco.'), P('Ele está no meio de nós.'), S('Corações ao alto.'), P('O nosso coração está em Deus.'),
    S('Demos graças ao Senhor, nosso Deus.'), P('É nosso dever e nossa salvação.')]) + oracaoDoSacerdote(prefacios[nome]) + falas([
    P('Santo, Santo, Santo, Senhor, Deus do universo! O céu e a terra proclamam a vossa glória. Hosana nas alturas! Bendito o que vem em nome do Senhor! Hosana nas alturas!'),
    R('Todos se ajoelham (onde for o costume).')]);
  });
  add(LE, 'Oração Eucarística', oe => `${falas([R('O centro da missa. O sacerdote reza em nome de todos; o povo acompanha em silêncio.')])}
    <details class="mm-oe-escolha">
      <summary><span class="mm-oe-qual">${esc(ORACOES_EUCARISTICAS.find(o => o[0] === oe)?.[1] || '')}</span><span class="mm-oe-trocar">trocar</span></summary>
      <p class="mm-oe-pergunta" id="mm-oe-pergunta">Qual está sendo rezada?</p>
      <div class="mm-oe" role="radiogroup" aria-labelledby="mm-oe-pergunta">${ORACOES_EUCARISTICAS.map(([n, nome, desc]) => `<button type="button" role="radio" aria-checked="false" data-oe="${n}"><span class="mm-oe-marca" aria-hidden="true"></span><strong>${esc(nome)}</strong><span>${esc(desc)}</span></button>`).join('')}</div>
    </details>
    <div class="mm-oe-texto">${trechoOE(oe, 'antes')}</div>`, { oe: true });
  add(LE, 'Consagração', oe => `${mensagemRecolhimento('consagracao', 'O pão e o vinho se tornam o Corpo e o Sangue de Cristo.<br>Olhe para o altar e adore.')}
    <p class="mm-recolhe-dica">Guarde o celular. Avance quando o sacerdote disser “Eis o mistério da fé”.</p>
    ${TEXTO_OE[oe] ? `<details class="mm-alt mm-recolhe-alt"><summary>As palavras da consagração</summary>${trechoOE(oe, 'consagracao')}</details>` : ''}`, { recolhimento: true });
  add(LE, 'Mistério da fé', oe => falas([S('Eis o mistério da fé.'), P('Anunciamos, Senhor, a vossa morte e proclamamos a vossa ressurreição. Vinde, Senhor Jesus!'),
    R('A oração eucarística continua: o sacerdote reza pela Igreja, pelos vivos e pelos falecidos.')]) + trechoOE(oe, 'depois') + falas([
    S('Por Cristo, com Cristo e em Cristo, a vós, Deus Pai todo-poderoso, na unidade do Espírito Santo, toda a honra e toda a glória, por todos os séculos dos séculos.'),
    P('Amém.')]));

  // Rito da Comunhão
  const RC = 'Rito da Comunhão';
  add(RC, 'Pai-Nosso', falas([R('Todos de pé.'), S('Guiados pelo ensinamento do Salvador e formados pela sua instrução divina, ousamos dizer.'), P(PAI_NOSSO), S('Senhor, livrai-nos de todos os males. Concedei a paz aos nossos dias, para que, amparados pela vossa misericórdia, estejamos sempre livres do pecado e a salvo de toda perturbação, enquanto esperamos a esperança feliz e a vinda de nosso Salvador Jesus Cristo.'),
    P('Vosso é o reino, o poder e a glória para sempre!')]));
  add(RC, 'Paz e Cordeiro de Deus', falas([S('Senhor Jesus Cristo, dissestes aos vossos apóstolos que lhes deixáveis a paz e lhes dáveis a vossa paz. Olhai para a fé da vossa Igreja, sem levar em conta os nossos pecados. Dai-lhe a paz e a unidade segundo a vossa vontade. Vós que viveis e reinais pelos séculos dos séculos.'), P('Amém.'), S('A paz do Senhor esteja sempre convosco.'), P('O amor de Cristo nos uniu.'), R('Saudação da paz.'),
    P('Cordeiro de Deus, que tirais o pecado do mundo, tende piedade de nós. Cordeiro de Deus, que tirais o pecado do mundo, tende piedade de nós. Cordeiro de Deus, que tirais o pecado do mundo, dai-nos a paz.')]));
  add(RC, 'Eis o Cordeiro de Deus', falas([S('Felizes os convidados para a ceia do Senhor. Eis o Cordeiro de Deus, que tira o pecado do mundo.'),
    P('Senhor, eu não sou digno(a) de que entreis em minha morada, mas dizei uma palavra e serei salvo(a).')]));
  add(RC, 'Comunhão', `${mensagemRecolhimento('comunhao', 'Guarde o celular e vá em paz ao encontro do Senhor.')}
    ${or.antifonas?.comunhao ? `<p class="mm-recolhe-dica">${esc(or.antifonas.comunhao)}</p>` : ''}
    <details class="mm-alt mm-recolhe-alt"><summary>Se não for comungar: comunhão espiritual</summary>${falas([P(COMUNHAO_ESPIRITUAL)])}</details>
    <p class="mm-recolhe-dica">Avance quando o sacerdote disser “Oremos”.</p>`, { recolhimento: true });
  add(RC, 'Oração depois da comunhão', falas([S('Oremos.'), R(or.comunhao ? 'O sacerdote reza:' : 'O sacerdote reza a oração própria do dia.')])
    + propria('Depois da comunhão', or.comunhao) + falas([P('Amém.'), R('Avisos da comunidade, se houver.')]));

  // Ritos finais
  const RF = 'Ritos finais';
  add(RF, 'Bênção e despedida', falas([S('O Senhor esteja convosco.'), P('Ele está no meio de nós.'),
    S('Abençoe-vos Deus todo-poderoso, Pai e Filho e Espírito Santo.'), P('Amém.'), S('Ide em paz, e o Senhor vos acompanhe.'), P('Graças a Deus.')])
    + `<span class="mm-divisor" aria-hidden="true"></span><p class="mm-calmo">A missa terminou. Ide em paz.</p>`);
  return passos;
}

// ── Estado e tela ───────────────────────────────────────────────────────────
const $ = id => document.getElementById(id);
const guardar = (k, v) => { try { localStorage.setItem(k, v); } catch {} };
const ler = k => { try { return localStorage.getItem(k); } catch { return null; } };

let passos = [];
let atual = 0;
let chaveDia = '';
let chaveMissa = '';
let travaTela = null;
let pedindoTrava = false;
let querAcesa = false;

function guardarPosicao(i) {
  // A preparação tem posição própria: os números das partes da missa já salvos continuam válidos.
  guardar(`mm-pos-${chaveMissa}`, i === 1 ? 'preparo' : String(Math.max(0, i - 1)));
}

function lerPosicao() {
  const salvo = ler(`mm-pos-${chaveMissa}`);
  if (salvo === 'preparo') return 1;
  const numero = Number(salvo);
  return Number.isInteger(numero) && numero > 0 ? numero + 1 : 0;
}

async function manterAcesa(sim) {
  querAcesa = sim && document.visibilityState === 'visible';
  if (!querAcesa) {
    const trava = travaTela;
    travaTela = null;
    if (trava) await trava.release().catch(() => {});
    return;
  }
  if (travaTela || pedindoTrava || !navigator.wakeLock) return;
  pedindoTrava = true;
  try {
    const trava = await navigator.wakeLock.request('screen');
    if (!querAcesa) { await trava.release(); return; }
    travaTela = trava;
    trava.addEventListener('release', () => { if (travaTela === trava) travaTela = null; });
  } catch { /* O aparelho pode recusar a trava no modo de economia. */ }
  finally { pedindoTrava = false; }
}

function mostrar(i, { rolar = true } = {}) {
  const antes = atual;
  atual = Math.max(0, Math.min(passos.length - 1, i));
  const p = passos[atual];
  const daSecao = passos.filter(q => q.secao === p.secao);
  $('mm-secao').textContent = p.secao;
  $('mm-onde-n').textContent = atual > 1 ? `${daSecao.indexOf(p) + 1} de ${daSecao.length}` : '';
  if ($('mm-passo').textContent !== p.titulo) $('mm-passo').textContent = p.titulo;
  const palco = $('mm-palco');
  const sentido = atual > antes ? 'frente' : atual < antes ? 'tras' : '';
  const oe = ler(`mm-oe-${chaveMissa}`) || oePadrao(chaveDia);
  const html = typeof p.html === 'function' ? p.html(oe) : p.html;
  palco.innerHTML = `<section class="mm-tela${p.leitura ? ' mm-leitura' : ''}${sentido ? ` mm-vem-${sentido}` : ''}">${html}</section>`;
  if (rolar) { palco.scrollTop = 0; document.body.classList.remove('mm-rolou'); }
  clearTimeout(saltoTimer);
  seguidor.novaTela(palco.firstElementChild);   // marca as frases já agora (seguir.mjs), junto com o texto
  document.body.classList.toggle('mm-recolhido', !!p.recolhimento);
  manterAcesa(!p.recolhimento);
  $('mm-ant').disabled = atual === 0;
  const prox = passos[atual + 1];
  const avancar = $('mm-prox');
  const sair = $('mm-sair');
  const foco = document.activeElement;
  avancar.hidden = !prox;
  avancar.disabled = !prox;
  sair.hidden = !!prox;
  if (prox) {
    $('mm-prox-nome').textContent = prox.titulo;
    avancar.setAttribute('aria-label', `A seguir: ${prox.titulo}`);
    if (foco === sair) avancar.focus({ preventScroll: true });
  } else if (foco === avancar) {
    sair.focus({ preventScroll: true });
  }
  for (const seg of $('mm-barra').children) {
    const ini = +seg.dataset.ini, fim = +seg.dataset.fim;
    seg.style.setProperty('--enche', atual >= fim ? 1 : atual < ini ? 0 : (atual - ini + 1) / (fim - ini + 1));
    seg.classList.toggle('agora', atual >= ini && atual <= fim);
  }
  $('mm-barra').setAttribute('aria-valuenow', String(Math.round(Math.max(0, atual - 1) / (passos.length - 2) * 100)));
  for (const li of $('mm-lista').children) {
    const eh = +li.dataset.i === atual;
    li.classList.toggle('atual', eh);
    if (li.dataset.i) li.querySelector('button').setAttribute('aria-current', eh ? 'step' : 'false');
  }
  $('mm-pref-oe')?.addEventListener('change', e => {
    guardar(`mm-oe-${chaveMissa}`, e.target.value);
    indexarTelas();
    mostrar(atual);
    palco.querySelector('summary').focus({ preventScroll: true });
  });
  const pref = $('mm-pref');
  pref?.addEventListener('change', () => {
    if (pref.value === 'Oração Eucarística IV') guardar(`mm-oe-${chaveMissa}`, 'IV');
    else guardar(`mm-pref-${chaveMissa}`, pref.value);
    indexarTelas();
    mostrar(atual, { rolar: false });
    $('mm-pref').focus({ preventScroll: true });
  });
  if (p.oe) {
    palco.querySelectorAll('[data-oe]').forEach(b => {
      b.setAttribute('aria-checked', String(b.dataset.oe === oe));
      b.addEventListener('click', () => {
        guardar(`mm-oe-${chaveMissa}`, b.dataset.oe);
        palco.querySelectorAll('[data-oe]').forEach(o => o.setAttribute('aria-checked', String(o === b)));
        palco.querySelector('.mm-oe-texto').innerHTML = trechoOE(b.dataset.oe, 'antes');
        palco.querySelector('.mm-oe-qual').textContent = ORACOES_EUCARISTICAS.find(o => o[0] === b.dataset.oe)?.[1] || '';
        palco.querySelector('.mm-oe-escolha').open = false;
        indexarTelas();
        palco.querySelector('summary').focus({ preventScroll: true });
        seguidor.novaTela(palco.firstElementChild);   // o texto da oração mudou
      });
    });
  }
  guardarPosicao(atual);
}

const MESES = ['janeiro', 'fevereiro', 'março', 'abril', 'maio', 'junho', 'julho', 'agosto', 'setembro', 'outubro', 'novembro', 'dezembro'];
const SEMANA = ['domingo', 'segunda-feira', 'terça-feira', 'quarta-feira', 'quinta-feira', 'sexta-feira', 'sábado'];
function dataPorExtenso(d) {
  const [a, m, dd] = d.split('-').map(Number);
  return `${SEMANA[new Date(a, m - 1, dd).getDay()]}, ${dd} de ${MESES[m - 1]}`;
}

function ir(n) {
  const destino = atual + n;
  if (passos[destino]) mostrar(destino);
}

// Tamanho do texto: os mesmos quatro níveis e a mesma preferência da Liturgia (menu.mjs, 'lp-fonte')
const ESCALAS = [1, 1.125, 1.25, 1.375];
function tamanho(nivel) {
  const n = Math.max(0, Math.min(ESCALAS.length - 1, nivel | 0));
  document.documentElement.style.setProperty('--lp-k', String(ESCALAS[n]));
  guardar('lp-fonte', String(n));
  $('mm-letras').querySelectorAll('button').forEach((b, k) => b.setAttribute('aria-checked', String(k === n)));
}
$('mm-letras').innerHTML = ESCALAS.map((e, k) => `<button type="button" role="radio" aria-checked="false" aria-label="Texto ${['normal', 'médio', 'grande', 'maior'][k]}" style="font-size:${15 * e}px">A</button>`).join('');
$('mm-letras').querySelectorAll('button').forEach((b, k) => b.addEventListener('click', () => tamanho(k)));

let avisoOffline = 'Para usar o modo avião, aguarde o texto ficar salvo neste aparelho.';

function telaPrepararCelular() {
  return `<div class="mm-preparo">
    <div class="mm-preparo-opcoes">
      <div class="mm-preparo-item">
        <div class="mm-preparo-simbolo">${iconeRecolhimento('silencioso')}</div>
        <h2>Ative o silencioso</h2>
      </div>
      <div class="mm-preparo-item">
        <div class="mm-preparo-simbolo">${iconeRecolhimento('aviao')}</div>
        <div>
          <h2>Modo avião</h2>
          <p id="mm-aviso-offline" role="status">${esc(avisoOffline)}</p>
        </div>
      </div>
    </div>
    <p class="mm-preparo-dica">Para usar <strong>Ouvir</strong>, mantenha a internet ligada.</p>
  </div>`;
}

async function carregarMissa(d) {
  const salva = await lerMissaSalva(d);
  if (!navigator.onLine) return salva;
  try {
    const r = await fetch(`/data/liturgia/${d}.json`);
    if (!r.ok) return salva;
    const dia = await r.json();
    let or = salva?.or || {};
    // Orações próprias são opcionais. Sem o arquivo local, a missa ainda abre.
    try {
      const indice = await fetch('./dias-com-oracoes.json', { cache: 'no-cache' });
      if (indice.ok && (await indice.json()).includes(d)) {
        const propria = await fetch(`/data/liturgia-oracoes/${d}.json`);
        if (propria.ok) or = await propria.json();
      }
    } catch {}
    return { dia, or };
  } catch { return salva; }
}

async function iniciar() {
  const q = new URLSearchParams(location.search).get('data');
  const d = /^\d{4}-\d{2}-\d{2}$/.test(q || '') ? q : hojeLocal();
  chaveDia = d;
  $('mm-sair').href = `/liturgiadiaria/?data=${d}`;
  tamanho(Number(ler('lp-fonte')) || 0);
  const dados = await carregarMissa(d);
  if (!dados) {
    $('mm-palco').innerHTML = `<section class="mm-tela"><p class="mm-calmo">${navigator.onLine
      ? 'Não encontrei as leituras deste dia.'
      : 'Abra esta data com internet para ler em modo avião.'}</p></section>`;
    $('mm-passo').textContent = d;
    return;
  }
  const { dia, or } = dados;
  document.documentElement.style.setProperty('--mm-cor', COR_PONTO[dia.cor] || '#b8972e');
  const n = Math.max(0, Math.min(dia.missas.length - 1, parseInt(new URLSearchParams(location.search).get('missa') || '0', 10) || 0));
  chaveMissa = n ? `${d}-${n}` : d;
  passos = montarPassos(d, dia, dia.missas[n], or);
  passos.unshift({ secao: 'Modo Missa', titulo: 'Antes da missa', html: `
    <p class="mm-abertura-data">${esc(dataPorExtenso(d))}</p>
    <p class="mm-abertura-cel">${esc(dia.celebracao)}</p>
    <p class="mm-abertura-tempo">${esc(dia.tempo || '')}${dia.cor ? ` · cor ${esc(NOME_COR[dia.cor] || dia.cor)}` : ''}</p>
    ${dia.missas.length > 1 ? `<p class="mm-r">Hoje há mais de uma missa: ${dia.missas.map((m, i) => `<a href="?data=${d}&missa=${i}"${i === n ? ' aria-current="true"' : ''}>${esc(m.nome || `missa ${i + 1}`)}</a>`).join(' · ')}</p>` : ''}
    <p class="mm-abertura-dica">Avance pelo botão de baixo para acompanhar no seu ritmo. Com internet, toque em <strong>Ouvir</strong> para destacar a frase que está sendo dita.</p>` },
  { secao: 'Modo Missa', titulo: 'Prepare o celular', html: telaPrepararCelular, recolhimento: true });

  indexarTelas();
  // Linha de progresso: um trecho por seção, largura proporcional ao número de partes
  const secoes = [];
  passos.forEach((p, i) => { if (i < 2) return; const s = secoes.at(-1); if (s?.nome === p.secao) s.fim = i; else secoes.push({ nome: p.secao, ini: i, fim: i }); });
  $('mm-barra').innerHTML = secoes.map(s => `<span style="flex:${s.fim - s.ini + 1}" data-ini="${s.ini}" data-fim="${s.fim}"><i></i></span>`).join('');
  $('mm-lista').innerHTML = passos.map((p, i) => `${i > 0 && p.secao !== passos[i - 1].secao ? `<li class="mm-lista-secao" aria-hidden="true">${esc(p.secao)}</li>` : ''}<li data-i="${i}"><button type="button">${esc(p.titulo)}</button></li>`).join('');
  [...$('mm-lista').querySelectorAll('li[data-i]')].forEach(li => li.querySelector('button').addEventListener('click', () => { $('mm-indice').close(); mostrar(+li.dataset.i); }));

  mostrar(lerPosicao());

  avisoOffline = await prepararMissaOffline(d, dados)
    ? 'Texto salvo. Você já pode ativar o modo avião.'
    : 'Mantenha a página aberta se ativar o modo avião.';
  const aviso = $('mm-aviso-offline');
  if (aviso) aviso.textContent = avisoOffline;
}


// ── Acompanhar pelo áudio (ouvir.mjs) ───────────────────────────────────────
let escuta = null;
let monitorSom, ultimoSinal = 0, somNativo = false;
let historico = '';       // o que foi ouvido desde o último reconhecimento (só na memória, só o fim)
let sincronizado = false; // já achou uma vez onde a missa está?
let avisoTimer = null;
let trechos = 0;          // diagnóstico: quantos pedaços o reconhecimento já entregou
let ultimo = '';
let mostrarOuvido = false;
let diag = { sessoes: 0, evento: '' };
let ultimoTempo = 0; // tocar na linha de baixo mostra o que ele está entendendo
const JANELA = 6;         // depois de achar, olha primeiro só as próximas 6 partes
let saltoTimer = null;    // mudança de parte adiada (ver achar)
const ADIAR_MS = 3500;
// A frase que está sendo dita fica destacada e à vista (seguir.mjs)
const seguidor = criarSeguidor({ palco: $('mm-palco'), botao: $('mm-retomar') });

function ancorasDe(p) { return (p.ancoras || ANCORAS[p.titulo] || []).filter(a => a && a.length >= 4); }
// Leituras: qualquer sequência de 5 palavras do texto do dia reconhece a leitura, mesmo entrando no meio
function pedacos(texto, n = 5) {
  const p = normalizar(String(texto || '').replace(/^R\.?\s*$/gm, ' ').replace(/\b\d+[a-z]?\b/g, ' ')).split(' ').filter(Boolean);
  const set = new Set();
  for (let i = 0; i + n <= p.length; i++) set.add(p.slice(i, i + n).join(' '));
  return set;
}
function temTrecho(p, texto, n = 5) {
  if (!p.trechos) return false;
  const w = texto.split(' ');
  for (let i = 0; i + n <= w.length; i++) if (p.trechos.has(w.slice(i, i + n).join(' '))) return true;
  return false;
}
// Frases longas o bastante para valer em qualquer ponto da missa (não "oremos", não "aleluia")
const forte = a => a.length >= 12;

function achar(texto) {
  // Uma frase que faz parte do que se diz na própria tela ("O Senhor esteja convosco" na Entrada, o
  // "Aleluia" do refrão de um salmo) não serve para sair dela. A exceção são as próximas partes com
  // frase longa ("Palavra da Salvação" fecha o Evangelho e abre a Homilia): aí a mudança espera um
  // pouco, para a resposta do povo aparecer destacada antes de a tela trocar.
  const daqui = a => seguidor.contem(a) || ancorasDe(passos[atual]).includes(a);
  // 1) as próximas partes, em ordem
  for (let k = atual + 1; k <= Math.min(passos.length - 1, atual + JANELA); k++) {
    for (const a of ancorasDe(passos[k])) {
      if (!(` ${texto} `).includes(` ${a} `)) continue;
      if (!forte(a) && (k > atual + 1 || !sincronizado)) continue;
      if (!daqui(a)) return { k };
      if (!(passos[atual].evangelho && a === 'palavra da salvacao')) continue;
      if (forte(a)) return { k, adiar: true };
    }
  }
  // Saltos para longe (2 e 3) esperam um pouco depois de cada troca: o que acabou de ser ouvido não
  // pode mandar a tela de um lado para o outro
  if (Date.now() - ultimoSalto < 4000) return null;
  // 2) em qualquer ponto (também para trás), só com frase longa e que seja de uma parte só
  //    ("O Senhor esteja convosco" se diz no Evangelho, no Prefácio e na Bênção: não serve para saltar)
  const trechoDaAtual = temTrecho(passos[atual], texto);
  for (let k = 1; k < passos.length; k++) {
    if (k === atual) continue;
    if (ancorasDe(passos[k]).some(a => forte(a) && (usoDaAncora.get(a) || 0) <= 1 && texto.includes(a) && !daqui(a)) || (!trechoDaAtual && temTrecho(passos[k], texto))) return { k };
  }
  // 3) pelo texto de cada tela: trios de palavras seguidas do que foi ouvido que aparecem no texto da
  //    tela (Pai-Nosso, Glória, Credo, as leituras…). Tolera uma palavra errada ("estás" por "estais"),
  //    porque basta acertar dois trios. Trios que aparecem em várias telas não contam.
  const w = texto.split(' ').filter(Boolean).slice(-14);
  const contagem = new Map(), vistos = new Set();
  for (let i = 0; i + 3 <= w.length; i++) {
    const t = w.slice(i, i + 3).join(' ');
    if (vistos.has(t) || !w.slice(i, i + 3).some(p => p.length >= 5)) continue;
    vistos.add(t);
    const onde = indiceTrios.get(t);
    if (!onde || onde.size > 2) continue;
    for (const k of onde) contagem.set(k, (contagem.get(k) || 0) + 1);
  }
  let melhor = null, pontos = 0;
  for (const [k, n] of contagem) if (n > pontos) { melhor = k; pontos = n; }
  const aqui = contagem.get(atual) || 0;
  if (melhor !== null && melhor !== atual && pontos >= 2 && pontos > aqui) return { k: melhor };
  return null;
}

// Índice: trio de palavras → telas em cujo texto ele aparece (feito uma vez, depois de montar as telas)
let indiceTrios = new Map();
let usoDaAncora = new Map();   // frase-âncora → em quantas partes ela aparece
let ultimoSalto = 0;
function indexarTelas() {
  indiceTrios = new Map();
  usoDaAncora = new Map();
  passos.forEach(p => { for (const a of new Set(ancorasDe(p))) usoDaAncora.set(a, (usoDaAncora.get(a) || 0) + 1); });
  const oe = ler(`mm-oe-${chaveMissa}`) || oePadrao(chaveDia);
  passos.forEach((p, k) => {
    if (k < 2) return;
    const html = typeof p.html === 'function' ? p.html(oe) : p.html;
    const modelo = document.createElement('template');
    modelo.innerHTML = html;
    modelo.content.querySelectorAll('select, label.mm-pref, .mm-oe-escolha, .mm-r').forEach(el => el.remove());
    const texto = normalizar(modelo.innerHTML.replace(/<sup[^>]*>.*?<\/sup>/g, ' ').replace(/<[^>]+>/g, ' ').replace(/&[a-z]+;/g, ' '));
    const w = texto.split(' ').filter(Boolean);
    for (let i = 0; i + 3 <= w.length; i++) {
      const t = w.slice(i, i + 3).join(' ');
      if (!indiceTrios.has(t)) indiceTrios.set(t, new Set());
      indiceTrios.get(t).add(k);
    }
  });
}

function aoOuvir(texto, final) {
  if (!passos.length) return;
  procurarParte(texto);
  // na parte em que a missa está (talvez recém-trocada), qual frase é a de agora
  if (seguidor.ouvido(ultimo) && !sincronizado) { sincronizado = true; aviso('Acompanhando a missa'); }
}

// O texto chega acumulado, mas só as últimas 40 palavras: o começo vai sumindo, e o Chrome ainda reescreve
// o fim. Por isso o que já serviu para um reconhecimento é procurado pelas suas últimas palavras (8, 5 ou 3),
// e não pelo texto inteiro; sem isso a mesma frase voltava a valer e a tela ficava indo e voltando.
function depoisDoReconhecido(texto) {
  if (!historico) return texto;
  const h = historico.split(' ');
  for (const n of [8, 5, 3]) {
    const marca = h.slice(-n).join(' ');
    const i = ` ${texto} `.lastIndexOf(` ${marca} `);
    if (i >= 0) return texto.slice(i + marca.length).trim();
  }
  return texto;
}

function procurarParte(texto) {
  trechos++;
  ultimo = texto;
  ultimoTempo = Date.now();
  if (mostrarOuvido) aviso(`(${trechos}) ${texto.split(' ').slice(-12).join(' ')}`);
  else if (!$('mm-escuta').classList.contains('achou')) aviso(sincronizado ? 'Acompanhando a missa' : 'Fala reconhecida. Procurando a parte da missa…');
  // o texto já vem acumulado da sessão (ouvir.mjs); depois de um reconhecimento, só conta o que veio depois
  const agora = depoisDoReconhecido(texto);
  // Qual Oração Eucarística: entre o Prefácio e a Consagração
  const iPref = passos.findIndex(p => p.titulo === 'Prefácio e Santo');
  const iCons = passos.findIndex(p => p.titulo === 'Consagração');
  if (!sincronizado || (atual >= iPref && atual < iCons)) {
    const oe = identificaOE(agora);
    if (oe && (!sincronizado || atual === iPref || ler(`mm-oe-${chaveMissa}`) !== oe)) {
      guardar(`mm-oe-${chaveMissa}`, oe);
      indexarTelas();
      const iOE = passos.findIndex(p => p.oe);
      historico = ultimo;
      reconhecido(iOE, nomesEspeciais[oe] || `Oração Eucarística ${oe}`);
      return;
    }
  }
  const achado = achar(agora);
  if (!achado) return;
  historico = ultimo;
  clearTimeout(saltoTimer);
  if (achado.adiar) { const de = atual; saltoTimer = setTimeout(() => { if (atual === de && escutando()) reconhecido(achado.k); }, ADIAR_MS); }
  else reconhecido(achado.k);
}

function reconhecido(k, rotulo) {
  sincronizado = true;
  ultimoSalto = Date.now();
  mostrar(k, { rolar: k !== atual });
  aviso(`Reconhecido: ${rotulo || passos[k].titulo}`, true);
  clearTimeout(avisoTimer);
  avisoTimer = setTimeout(() => aviso('Acompanhando a missa'), 5000);
}

function aviso(texto, destaque = false) {
  $('mm-ouvido').textContent = texto;
  $('mm-escuta').classList.toggle('achou', destaque);
}

const escutando = () => !!escuta || teste;
let teste = false;        // __mmOuvir (localhost): acompanha sem microfone

function alternarEscuta() {
  if (escuta) { escuta.parar(); escuta = null; definirEscuta('parado'); return; }
  if (!navigator.onLine) { definirEscuta('erro', 'Sem internet. Continue pelo botão de avançar.'); return; }
  if (!suportado()) { definirEscuta('erro', 'Este navegador não reconhece voz. Use o Chrome ou o Safari.'); return; }
  $('mm-escuta').hidden = false; aviso('Esperando o microfone…');
  $('mm-mic').setAttribute('aria-pressed', 'true');
  $('mm-mic').setAttribute('aria-label', 'Cancelar a escuta');
  $('mm-mic-rotulo').textContent = 'Parar';
  seguidor.ligar();
  historico = ultimo = '';
  sincronizado = false;
  ultimoSinal = 0;
  somNativo = false;
  ultimoTempo = Date.now();
  monitorSom = setInterval(() => {
    if (!document.body.classList.contains('mm-ouvindo') || Date.now() - ultimoTempo < 5000 || mostrarOuvido) return;
    aviso(somNativo || Date.now() - ultimoSinal < 3000 ? 'Há som, mas ainda não identifiquei as palavras.' : 'Aguardando som. Deixe o microfone descoberto.');
  }, 1500);
  escuta = ouvir({ aoOuvir, aoSinal: (temSom, nativo) => { if (nativo) somNativo = temSom; if (temSom) ultimoSinal = Date.now(); }, aoMudar: definirEscuta, aoDiagnostico: d => { diag = d; if (mostrarOuvido) aviso(`(${trechos}) sessão ${d.sessoes} · ${d.evento}`); } });
}

function definirEscuta(estado, detalhe = '') {
  const escutaAtiva = estado === 'ouvindo' || estado === 'aguardando';
  if (estado === 'erro') { escuta?.parar(); escuta = null; $('mm-erro-voz').textContent = detalhe; }
  else $('mm-erro-voz').textContent = '';
  if (estado !== 'ouvindo') clearTimeout(avisoTimer);
  if (!escutaAtiva) { clearInterval(monitorSom); seguidor.desligar(); clearTimeout(saltoTimer); }
  else seguidor.ligar();
  $('mm-mic-rotulo').textContent = escutaAtiva ? 'Parar' : 'Ouvir';
  document.body.classList.toggle('mm-ouvindo', estado === 'ouvindo');
  $('mm-mic').setAttribute('aria-pressed', String(escutaAtiva));
  $('mm-mic').setAttribute('aria-label', escutaAtiva ? 'Parar de acompanhar pelo áudio' : 'Acompanhar pelo áudio');
  if (detalhe) aviso(detalhe);
  else if (estado === 'ouvindo' && !$('mm-escuta').classList.contains('achou')) aviso(sincronizado ? 'Acompanhando a missa' : 'Ouvindo… procurando em que parte a missa está');
  $('mm-escuta').hidden = estado === 'parado';
  $('mm-escuta').classList.toggle('erro', estado === 'erro');
}

// ── Controles ───────────────────────────────────────────────────────────────
$('mm-mic').addEventListener('click', alternarEscuta);
$('mm-escuta').addEventListener('click', () => { mostrarOuvido = !mostrarOuvido; aviso(mostrarOuvido ? `(${trechos}) sessão ${diag.sessoes} · ${diag.evento} · ${ultimo.split(' ').slice(-8).join(' ') || 'nada ainda'}` : 'Ouvindo…'); });
// Teste sem microfone (só em localhost): __mmOuvir('coracoes ao alto')
if (location.hostname === 'localhost') {
  window.__mmOuvir = t => { teste = true; seguidor.ligar(); $('mm-escuta').hidden = false; aoOuvir(normalizar(t).split(' ').slice(-40).join(' '), true); };
  window.__mmSeguir = () => ({ parte: passos[atual]?.titulo, ...seguidor.estado() });
}
$('mm-ant').addEventListener('click', () => ir(-1));
$('mm-prox').addEventListener('click', () => ir(1));
$('mm-sair').addEventListener('click', e => {
  if (!e.metaKey && !e.ctrlKey && !e.shiftKey && !e.altKey) guardarPosicao(0);
});
$('mm-onde').addEventListener('click', () => { $('mm-indice').showModal(); $('mm-lista').querySelector('.atual')?.scrollIntoView({ block: 'center' }); });
$('mm-indice').addEventListener('click', e => { if (e.target === $('mm-indice')) $('mm-indice').close(); }); // toque fora fecha
$('mm-indice-fechar').addEventListener('click', () => $('mm-indice').close());
document.addEventListener('keydown', e => {
  if ($('mm-indice').open) return;
  if (e.target.closest('select, input, [role=radiogroup]')) return;
  if (e.key === 'ArrowRight' || e.key === 'PageDown') ir(1);
  if (e.key === 'ArrowLeft' || e.key === 'PageUp') ir(-1);
});
// Deslizar para o lado troca de parte (o rolar vertical continua lendo o texto)
let toque = null;
$('mm-palco').addEventListener('touchstart', e => { const t = e.touches[0]; toque = { x: t.clientX, y: t.clientY }; }, { passive: true });
$('mm-palco').addEventListener('touchend', e => {
  if (!toque) return;
  const t = e.changedTouches[0];
  const dx = t.clientX - toque.x, dy = t.clientY - toque.y;
  toque = null;
  if (Math.abs(dx) > 60 && Math.abs(dx) > Math.abs(dy) * 1.5) ir(dx < 0 ? 1 : -1);
}, { passive: true });
// Texto longo: ao rolar, o título encolhe e devolve espaço à leitura
$('mm-palco').addEventListener('scroll', () => document.body.classList.toggle('mm-rolou', $('mm-palco').scrollTop > 24), { passive: true });
window.addEventListener('offline', () => {
  if (escuta) definirEscuta('erro', 'Sem internet. Continue pelo botão de avançar.');
});
window.addEventListener('pagehide', () => { escuta?.parar(); escuta = null; definirEscuta('parado'); });
document.addEventListener('visibilitychange', () => { if (passos.length && !passos[atual].recolhimento) manterAcesa(true); });

iniciar();
