// Missale Romanum, editio typica tertia, Ordo Missae, nn. 39–83, 99 e 116.
// Traduções de trabalho do latim. O diálogo inicial e o Santo são comuns à tela.
import { prefaciosEspeciais, nomesEspeciais } from './oracoes-especiais.mjs';

const inicio = 'É verdadeiramente digno e justo, é bom para a nossa salvação dar-vos graças sempre e em todo lugar, Senhor, Pai santo, Deus eterno e todo-poderoso.';
const cristo = ' Por Cristo, nosso Senhor.';
const coros = 'Por isso, com os anjos e arcanjos, os tronos e dominações e todo o exército do céu, cantamos sem cessar o hino da vossa glória.';
const alegria = 'Também nós vos louvamos com todos os anjos e, em alegre celebração, aclamamos.';
const santos = 'Por isso, com todos os santos e anjos, vos louvamos sem cessar.';
const vozes = 'Unimos nossa voz aos coros dos anjos e, com alegria, proclamamos o vosso louvor.';
const majestade = 'Por ele os anjos louvam vossa majestade, as dominações vos adoram e as potestades tremem. Os céus, as virtudes celestes e os serafins se alegram juntos. Pedimos que às suas vozes se unam as nossas, em humilde louvor.';
const exercito = 'Por ele o exército dos anjos adora vossa majestade e se alegra para sempre diante de vós. Permiti que nossas vozes se unam às deles no mesmo júbilo.';
const pascoa = 'É verdadeiramente digno e justo, é bom para a nossa salvação celebrar-vos em todo tempo, Senhor, e sobretudo neste tempo proclamar a vossa glória, pois Cristo, nossa Páscoa, foi imolado.';
const pascal = 'Por isso a alegria da Páscoa transborda e o mundo inteiro exulta. Também as virtudes do céu e as potestades angélicas cantam sem fim o hino da vossa glória.';
const peloFilho = 'É verdadeiramente digno e justo, é bom para a nossa salvação dar-vos graças sempre e em todo lugar, Pai santo, por Jesus Cristo, vosso Filho amado.';
const verbo = 'Ele é a vossa Palavra, por quem fizestes todas as coisas. Vós o enviastes a nós como Salvador e Redentor, encarnado pelo Espírito Santo e nascido da Virgem. Cumprindo a vossa vontade e conquistando para vós um povo santo, estendeu as mãos na paixão, para desfazer a morte e revelar a ressurreição.';
const umaVoz = 'Por isso, com os anjos e todos os santos, anunciamos a vossa glória a uma só voz.';

export const prefacios = {
  ...prefaciosEspeciais,
  'Comum I': [inicio + cristo, 'Nele quisestes renovar todas as coisas e a todos nós destes participar da sua plenitude. Sendo de condição divina, esvaziou-se a si mesmo e, pelo sangue de sua cruz, trouxe a paz ao universo. Por isso foi exaltado acima de tudo e se tornou fonte de salvação eterna para os que lhe obedecem.', coros],
  'Comum II': [inicio, 'Por bondade criastes o ser humano. Quando a justiça o condenou, vossa misericórdia o resgatou por Cristo, nosso Senhor.', majestade],
  'Comum III': [inicio, 'Por vosso Filho amado criastes a humanidade e com imensa bondade a renovais. Por isso todas as criaturas vos servem, todos os redimidos vos louvam e os vossos santos vos bendizem com um só coração.', alegria],
  'Comum IV': [inicio, 'Ainda que dispenseis o nosso louvor, é dom vosso podermos agradecer. Nossos cantos nada acrescentam à vossa grandeza, mas contribuem para a nossa salvação, por Cristo, nosso Senhor.', vozes],
  'Comum V': [inicio + cristo, 'Celebramos com amor a sua morte, confessamos com fé viva a sua ressurreição e aguardamos com esperança firme a sua vinda na glória.', santos],
  'Comum VI': [peloFilho, verbo, umaVoz],
  'Domingos do Tempo Comum I': [inicio + cristo, 'Pelo mistério da Páscoa ele realizou esta maravilha. Do pecado e do jugo da morte nos chamou à glória de sermos raça eleita, sacerdócio real, nação santa, povo que lhe pertence. Assim anunciamos em toda parte as proezas daquele que nos chamou das trevas para a sua luz admirável.', coros],
  'Domingos do Tempo Comum II': [inicio + cristo, 'Compadecido dos nossos descaminhos, ele quis nascer da Virgem. Sofrendo na cruz, libertou-nos da morte sem fim e, ressurgindo dos mortos, deu-nos a vida eterna.', coros],
  'Domingos do Tempo Comum III': [inicio, 'Reconhecemos a vossa imensa glória em terdes socorrido os mortais com o poder de vossa divindade. Da nossa própria condição mortal tirastes o remédio, para salvar os que se perderam por aquilo mesmo em que se haviam perdido, por Cristo, nosso Senhor.', exercito],
  'Domingos do Tempo Comum IV': [inicio + cristo, 'Ao nascer, ele renovou a humanidade envelhecida. Com sua paixão apagou nossas faltas. Ressuscitando, deu-nos acesso à vida eterna e, subindo para junto de vós, ó Pai, abriu as portas do céu.', 'Por isso, com a multidão dos anjos e dos santos, cantamos sem fim o hino do vosso louvor.'],
  'Domingos do Tempo Comum V': [inicio, 'Fizestes todos os elementos do mundo e dispusestes a sucessão dos tempos. Formastes o ser humano à vossa imagem e a ele confiastes as maravilhas do universo, para que governasse em vosso nome tudo o que criastes e sempre vos louvasse pela grandeza das vossas obras, por Cristo, nosso Senhor.', alegria],
  'Domingos do Tempo Comum VI': [inicio, 'Em vós vivemos, nos movemos e existimos. Ainda neste corpo, experimentamos a cada dia os efeitos da vossa bondade e já temos a garantia da eternidade. Recebemos as primícias do Espírito pelo qual ressuscitastes Jesus dentre os mortos, e esperamos que o mistério da Páscoa permaneça para sempre em nós.', alegria],
  'Domingos do Tempo Comum VII': [inicio, 'Amastes o mundo com tanta misericórdia que nos enviastes o Redentor. Quisestes que ele vivesse à nossa semelhança em tudo, exceto no pecado, para amardes em nós o que amáveis no Filho. Sua obediência nos restituiu os dons que havíamos perdido ao pecar pela desobediência.', 'Também nós, Senhor, com todos os anjos e santos, vos celebramos com alegria.'],
  'Domingos do Tempo Comum VIII': [inicio, 'Quisestes reunir de novo junto de vós, pelo sangue de vosso Filho e pela força do Espírito, os filhos que o pecado havia afastado. Assim, para louvor da vossa sabedoria multiforme, a Igreja é reconhecida como povo reunido na unidade da Trindade, corpo de Cristo e templo do Espírito.', vozes],
  'Advento I': [inicio + cristo, 'Em sua primeira vinda, na humildade de nossa carne, ele cumpriu o desígnio antigo e abriu para nós o caminho da salvação eterna. Quando vier de novo no esplendor da sua majestade, receberemos em plena luz o dom prometido que agora ousamos esperar em vigilância.', coros],
  'Advento II': [inicio + cristo, 'Todos os profetas anunciaram a sua vinda. A Virgem Mãe o esperou com amor indizível. João proclamou que ele viria e o apontou já presente. Ele nos concede esperar com alegria o mistério do seu nascimento, para nos encontrar vigilantes na oração e jubilosos no seu louvor.', coros],
  'Natal I': [inicio, 'No mistério do Verbo feito carne, a luz nova do vosso esplendor brilhou aos olhos da nossa alma. Ao conhecermos Deus de modo visível, somos por ele atraídos ao amor das coisas invisíveis.', coros],
  'Natal II': [inicio + cristo, 'Nesta festa do mistério que veneramos, ele, invisível em sua natureza, apareceu visível na nossa. Gerado antes dos tempos, começou a viver no tempo, para erguer em si o que estava caído, restaurar o universo e chamar de volta ao reino do céu a humanidade perdida.', alegria],
  'Natal III': [inicio + cristo, 'Nele brilha hoje a troca que nos restaura. Quando o vosso Verbo assume a nossa fragilidade, nossa condição mortal recebe uma honra perene e, por essa admirável comunhão, também nós participamos da eternidade.', vozes],
  'Quaresma I': [inicio + cristo, 'A cada ano concedeis aos fiéis esperar com alegria e coração purificado os mistérios da Páscoa. Mais dedicados à oração e às obras de caridade, pela participação nos mistérios em que renasceram, chegam à plenitude da graça de filhos.', coros],
  'Quaresma II': [inicio, 'Reservastes para os vossos filhos um tempo favorável para recuperar a pureza do coração. Livres dos afetos desordenados, ocupam-se do que passa com o coração voltado para o que permanece.', santos],
  'Quaresma III': [inicio, 'Quisestes que pela abstinência vos déssemos graças. Ela refreia o orgulho de nós, pecadores, e, ao prover alimento a quem precisa, nos faz imitar vossa bondade.', 'Por isso, com inúmeros anjos, vos engrandecemos numa só voz de louvor.'],
  'Quaresma IV': [inicio, 'Pelo jejum do corpo refreais os vícios, elevais o espírito e concedeis força e recompensa, por Cristo, nosso Senhor.', majestade],
  'Páscoa I': [pascoa, 'Ele é o verdadeiro Cordeiro que tirou os pecados do mundo. Morrendo, destruiu a nossa morte e, ressuscitando, restaurou a vida.', pascal],
  'Páscoa II': [pascoa, 'Por ele os filhos da luz nascem para a vida eterna e os átrios do reino celeste se abrem aos fiéis. Sua morte resgatou a nossa morte e em sua ressurreição ressurgiu a vida de todos.', pascal],
  'Páscoa III': [pascoa, 'Ele continua a oferecer-se por nós e sempre nos defende junto de vós. Uma vez imolado, já não morre. Aquele que foi morto vive para sempre.', pascal],
  'Páscoa IV': [pascoa, 'Destruído o que havia envelhecido, renova-se tudo o que caíra, e em Cristo nos é restituída a vida em sua integridade.', pascal],
  'Páscoa V': [pascoa, 'Ao oferecer o próprio corpo, levou os antigos sacrifícios à plenitude na realidade da cruz. Entregando-se a vós pela nossa salvação, ele mesmo se apresentou como sacerdote, altar e cordeiro.', pascal],
  'Nossa Senhora I': [inicio, 'Ao celebrarmos a sempre Virgem Maria, nós vos louvamos, bendizemos e proclamamos vossa grandeza. À sombra do Espírito Santo, ela concebeu o vosso Filho único. Conservando a glória da virgindade, deu ao mundo a luz eterna, Jesus Cristo, nosso Senhor.', majestade],
  'Nossa Senhora II': ['É verdadeiramente digno e justo, é bom para a nossa salvação proclamar vossas maravilhas na santidade de todos os santos. Sobretudo ao recordar a Virgem Maria, engrandecemos vossa bondade com o seu próprio canto de gratidão.', 'Fizestes grandes coisas até os confins da terra e estendestes pelos séculos vossa generosa misericórdia. Olhando a humildade da vossa serva, destes por meio dela o autor da nossa salvação, vosso Filho Jesus Cristo, nosso Senhor.', exercito],
  'Oração Eucarística II': [peloFilho, verbo, umaVoz],
  'Oração Eucarística IV': ['É verdadeiramente digno agradecer-vos e justo glorificar-vos, Pai santo. Só vós sois o Deus vivo e verdadeiro. Existis antes dos séculos e permaneceis para sempre, habitando uma luz inacessível.', 'Só vós sois bom e fonte da vida. Fizestes todas as coisas para encher as criaturas de bênçãos e alegrar muitas delas com a claridade da vossa luz.', 'Diante de vós estão incontáveis multidões de anjos. Eles vos servem dia e noite e, contemplando o esplendor da vossa face, vos glorificam sem cessar. Com eles também nós e, por nossa voz, toda criatura debaixo do céu proclamamos com alegria o vosso nome, cantando.'],
};

export function sugestaoPrefacio(dia, oe, domingo, missa) {
  const nome = dia.celebracao || '';
  const tempo = dia.tempo || '';
  if (nomesEspeciais[oe]) return nomesEspeciais[oe];
  if (oe === 'IV') return 'Oração Eucarística IV';
  if (/Nossa Senhora|Virgem Maria|Mãe de Deus|Imaculada Conceição|Assunção de Maria/i.test(nome)) return 'Nossa Senhora I';
  if ((dia.data.endsWith('-12-24') && missa?.nome) || /natal/i.test(tempo) || /natal do senhor/i.test(missa?.nome || nome)) return 'Natal I';
  if (/advento/i.test(tempo)) return dia.data.slice(5) >= '12-17' ? 'Advento II' : 'Advento I';
  if (nome === 'Sábado Santo' || /pascal|páscoa/i.test(tempo) || /vigília pascal/i.test(missa?.nome || nome)) return 'Páscoa I';
  if (/quaresma/i.test(tempo)) return 'Quaresma I';
  if (domingo) return 'Domingos do Tempo Comum I';
  return oe === 'II' ? 'Oração Eucarística II' : 'Comum I';
}
