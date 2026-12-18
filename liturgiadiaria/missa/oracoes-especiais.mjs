// Missale Romanum, Appendix ad Ordinem Missae. As quatro formas para diversas
// necessidades têm o mesmo relato da instituição e intercessões diferentes.
export function oracoesEspeciais(pao, calice) {
  const povo = p => ({ p });
  const enviai = povo('Enviai o vosso Espírito Santo!');
  const aceitai = povo('Aceitai, ó Senhor, a nossa oferta!');
  const unidade = povo('O Espírito nos una num só corpo!');
  const igreja = povo('Lembrai-vos, ó Pai, da vossa Igreja!');
  const luz = povo('Concedei-lhes, ó Senhor, a luz eterna!');
  function diversas(intercessao, resposta) {
    return {
      antes: [
        'Sois verdadeiramente santo e digno de glória, ó Deus que amais os seres humanos e os acompanhais sempre no caminho da vida. Bendito é vosso Filho, presente entre nós quando seu amor nos reúne. Como outrora fez aos discípulos, ele nos abre as Escrituras e parte para nós o pão.',
        povo('Bendito o vosso Filho, presente entre nós!'),
        'Nós vos pedimos, Pai de clemência, que envieis vosso Espírito Santo. Que ele santifique estes dons do pão e do vinho para que se tornem para nós o Corpo e o Sangue de nosso Senhor Jesus Cristo.',
        enviai,
      ],
      consagracao: [
        'Na véspera de sua paixão, na noite da última ceia, ele tomou o pão, abençoou-o, partiu-o e o deu aos discípulos, dizendo:', pao,
        'Também depois da ceia tomou o cálice, deu-vos graças e o entregou aos discípulos, dizendo:', calice,
      ],
      depois: [
        'Pai santo, recordamos Cristo, vosso Filho e nosso Salvador. Pela paixão e pela morte de cruz o conduzistes à glória da ressurreição e o fizestes sentar-se à vossa direita. Anunciamos a obra do vosso amor até que ele venha e vos oferecemos o pão da vida e o cálice da bênção.', aceitai,
        'Olhai com bondade para a oferta da vossa Igreja, na qual apresentamos o sacrifício pascal de Cristo que nos foi confiado. Pela força do Espírito do vosso amor, contai-nos agora e por toda a eternidade entre os membros de vosso Filho, de cujo Corpo e Sangue participamos.', unidade,
        intercessao, povo(resposta),
        'Lembrai-vos dos nossos irmãos que adormeceram na paz de Cristo e de todos os mortos, cuja fé só vós conheceis. Acolhei-os na luz da vossa face e dai-lhes na ressurreição a plenitude da vida.', luz,
        'Quando terminar a nossa peregrinação na terra, concedei também a nós chegar à morada eterna, onde viveremos sempre convosco. Em comunhão com Maria, Virgem e Mãe de Deus, com os apóstolos e mártires e com todos os santos, havemos de vos louvar e engrandecer por Jesus Cristo, vosso Filho.',
      ],
    };
  }
  return {
    R: {
      antes: [
        'Senhor, sois verdadeiramente santo. Desde a origem do mundo trabalhais sem cessar para que o ser humano se torne santo como vós sois santo. Olhai para os dons de vosso povo e derramai sobre eles a força do vosso Espírito. Que se tornem o Corpo e o Sangue de vosso amado Filho Jesus Cristo, em quem também nós somos vossos filhos.', enviai,
        'Quando estávamos perdidos e já não podíamos nos aproximar de vós, vós nos amastes com imenso amor. Vosso Filho, o único justo, entregou-se à morte e aceitou por nós ser pregado ao madeiro da cruz.',
      ],
      consagracao: [
        'Antes que seus braços estendidos entre o céu e a terra se tornassem o sinal indelével da vossa aliança, ele quis celebrar a Páscoa com seus discípulos. À mesa tomou o pão, deu-vos graças, abençoou-o, partiu-o e o deu a eles, dizendo:', pao,
        'Depois da ceia, sabendo que pelo sangue derramado na cruz reconciliaria em si todas as coisas, tomou o cálice cheio do fruto da videira, deu-vos graças de novo e o entregou aos discípulos, dizendo:', calice,
      ],
      depois: [
        'Recordando Jesus Cristo, vosso Filho, nossa Páscoa e nossa paz segura, celebramos sua morte e ressurreição. Aguardando sua bendita vinda, oferecemos a vós, Deus fiel e misericordioso, a vítima que reconcilia a humanidade convosco.', aceitai,
        'Pai de clemência, olhai com bondade para aqueles que unis a vós pelo sacrifício de vosso Filho. Que a força do Espírito Santo reúna em Cristo, num só corpo livre de toda divisão, os que partilham deste único pão e cálice.', unidade,
        'Guardai-nos sempre na comunhão de coração e de espírito com o nosso Papa e o nosso Bispo.', igreja,
        'Ajudai-nos a esperar juntos a vinda do vosso reino até a hora de estarmos diante de vós, santos entre os santos na morada celeste, com Maria, Virgem e Mãe de Deus, os apóstolos e todos os santos, e com nossos irmãos falecidos que confiamos à vossa misericórdia. Livres enfim da ferida da corrupção e plenamente renovados, cantaremos com alegria a ação de graças de Cristo, que vive para sempre.',
      ],
    },
    R2: {
      antes: [
        'Pai todo-poderoso, nós vos bendizemos por Jesus Cristo, vosso Filho, que veio em vosso nome. Ele é para nós palavra de salvação, mão que estendeis aos pecadores, caminho pelo qual nos chega a vossa paz.',
        'Quando por nossos pecados nos afastamos de vós, Senhor, nos reconduzistes à reconciliação. Voltando para vós, pudemos amar-nos uns aos outros por vosso Filho, que por nós entregastes à morte.',
        'Celebramos agora a reconciliação que Cristo nos trouxe e vos pedimos que santifiqueis estes dons pela efusão do vosso Espírito. Que se tornem o Corpo e o Sangue de vosso Filho, a cujo mandamento obedecemos ao celebrar estes mistérios.', enviai,
      ],
      consagracao: [
        'Ao dar sua vida para nos libertar, ele se pôs à mesa, tomou o pão em suas mãos, deu-vos graças, abençoou-o, partiu-o e o deu aos discípulos, dizendo:', pao,
        'Naquela mesma noite tomou em suas mãos o cálice da bênção e, proclamando a vossa misericórdia, o entregou aos discípulos, dizendo:', calice,
      ],
      depois: [
        'Fazendo memória da morte e ressurreição de vosso Filho, que nos deixou este sinal de seu amor, oferecemos o que de vós recebemos, o sacrifício da perfeita reconciliação.', aceitai,
        'Pai santo, nós vos pedimos que nos acolhais com vosso Filho e que nesta ceia de salvação nos concedais seu Espírito. Que ele afaste tudo o que nos separa uns dos outros.', unidade,
        'Faça ele de vossa Igreja, no meio dos povos, sinal de unidade e instrumento da vossa paz. Guarde-nos na comunhão com o nosso Papa, o nosso Bispo, todos os bispos e todo o vosso povo.', igreja,
        'Como agora nos reunistes à mesa de vosso Filho, reuni-nos com a gloriosa Virgem Maria, Mãe de Deus, os apóstolos e todos os santos, nossos irmãos e as pessoas de toda origem e língua que morreram na vossa amizade. Conduzi-nos ao banquete da unidade para sempre, nos novos céus e na nova terra, onde resplandece a plenitude da vossa paz, em Cristo Jesus, nosso Senhor.',
      ],
    },
    D: diversas('Renovai, Senhor, a vossa Igreja à luz do Evangelho. Estreitai o laço que une os fiéis e os pastores de vosso povo ao nosso Papa, ao nosso Bispo e a todos os bispos. Neste mundo dilacerado por discórdias, resplandeça o vosso povo como sinal profético de unidade e concórdia.', 'Confirmai na unidade a vossa Igreja!'),
    D2: diversas('Senhor, chamastes-nos à vossa mesa. Confirmai-nos na unidade, para que, com o nosso Papa, o nosso Bispo, todos os bispos, presbíteros, diáconos e todo o vosso povo, sigamos com fé e esperança os vossos caminhos e levemos ao mundo alegria e confiança.', 'Confirmai na unidade a vossa Igreja!'),
    D3: diversas('Pai todo-poderoso, ao participarmos deste mistério, vivificai-nos pelo Espírito, tornai-nos semelhantes ao vosso Filho e fortalecei o laço de comunhão com o nosso Papa, o nosso Bispo, os demais bispos, os presbíteros, diáconos e todo o vosso povo. Que os fiéis leiam os sinais dos tempos à luz da fé e se empenhem no serviço do Evangelho. Tornai-nos atentos às necessidades de todos. Partilhando suas tristezas e angústias, alegrias e esperanças, levemos fielmente a notícia da salvação e caminhemos com eles para o vosso reino.', 'Ajudai-nos a criar um mundo novo!'),
    D4: diversas('Levai a vossa Igreja à perfeição na fé e no amor, em união com o nosso Papa, o nosso Bispo, os bispos, presbíteros e diáconos e todo o povo que conquistastes. Abri os nossos olhos às necessidades dos irmãos. Inspirai palavras e gestos que confortem os cansados e oprimidos. Que os sirvamos de coração, seguindo o exemplo e o mandamento de Cristo. Seja vossa Igreja testemunha viva da verdade e da liberdade, da paz e da justiça, para que todos se ergam com nova esperança.', 'Ajudai-nos a criar um mundo novo!'),
  };
}

export const nomesEspeciais = {
  R: 'Reconciliação I', R2: 'Reconciliação II',
  D: 'Diversas circunstâncias I', D2: 'Diversas circunstâncias II',
  D3: 'Diversas circunstâncias III', D4: 'Diversas circunstâncias IV',
};

export const prefaciosEspeciais = {
  'Reconciliação I': ['É digno e justo dar-vos graças sempre, Senhor, Pai santo, Deus eterno e todo-poderoso. Sempre nos chamais a uma vida mais abundante. Rico em misericórdia, ofereceis sem cessar o perdão e convidais os pecadores a confiar na vossa indulgência.', 'Tantas vezes violamos a vossa aliança, e nunca vos afastastes de nós. Por Jesus, vosso Filho e nosso Redentor, ligastes a família humana a vós por um laço novo de amor que nada pode romper. Agora ofereceis ao povo um tempo de graça e reconciliação. Voltando-se para vós e confiando-se mais plenamente ao Espírito Santo, ele pode esperar em Cristo e servir a todos.', 'Maravilhados, exaltamos a força do vosso amor. Alegres pela salvação, cantamos sem fim com a multidão dos céus.'],
  'Reconciliação II': ['Pai todo-poderoso, é digno e justo agradecer e louvar tudo o que realizais neste mundo por nosso Senhor Jesus Cristo. Embora a humanidade esteja dividida por conflitos e discórdias, sabemos por experiência que inclinais os corações à reconciliação.', 'Por vosso Espírito moveis os corações, para que os inimigos voltem a conversar, os adversários se deem as mãos e os povos busquem o encontro. Pela vossa força o amor vence o ódio, o perdão toma o lugar da vingança e a discórdia se transforma em amor mútuo.', 'Com os coros do céu vos damos graças sem cessar e, na terra, aclamamos vossa majestade.'],
  'Diversas circunstâncias I': ['É digno e justo agradecer-vos e cantar um hino de glória e louvor, Senhor, Pai de infinita bondade. Pela palavra do Evangelho de vosso Filho reunistes numa só Igreja pessoas de todos os povos, línguas e nações. Nela, vivificada por vosso Espírito, continuais a reunir a humanidade.', 'Ela manifesta a aliança do vosso amor, oferece sempre a feliz esperança do reino e resplandece como sinal da fidelidade que prometestes para sempre em Cristo Jesus. Por isso, com as forças do céu, nós vos celebramos na terra e, com toda a Igreja, cantamos a uma só voz.'],
  'Diversas circunstâncias II': ['É digno e justo, é bom para a nossa salvação agradecer-vos sempre e em toda parte, Senhor, Pai santo, criador do mundo e fonte de toda vida. Nunca abandonais as obras da vossa sabedoria e continuais a agir entre nós com providência.', 'Com mão poderosa e braço estendido conduzistes Israel pelo deserto. Agora, pela força do Espírito Santo, acompanhais a vossa Igreja peregrina e a conduzis pelos caminhos do tempo à alegria eterna do vosso reino, por Cristo, nosso Senhor. Com os anjos e os santos cantamos sem cessar o hino da vossa glória.'],
  'Diversas circunstâncias III': ['É digno e justo, é bom para a nossa salvação agradecer-vos sempre e em toda parte, Pai santo, Senhor do céu e da terra, por Cristo, nosso Senhor. Pela vossa Palavra criastes o mundo e governais tudo com justiça. Destes-nos por mediador o Verbo feito carne. Ele nos comunicou vossas palavras e nos chamou a segui-lo. Ele é o caminho que conduz a vós, a verdade que liberta e a vida que nos enche de alegria.', 'Por vosso Filho reunis numa família os que criastes para a glória do vosso nome, redimidos pelo sangue da cruz e marcados com o selo do Espírito. Agora e para sempre, com todos os anjos, proclamamos alegremente a vossa glória.'],
  'Diversas circunstâncias IV': ['É digno e justo, é bom para a nossa salvação agradecer-vos sempre e em toda parte, Pai de misericórdia e Deus fiel. Destes-nos Jesus Cristo, vosso Filho, como Senhor e Redentor. Ele sempre mostrou misericórdia aos pequenos e pobres, aos enfermos e pecadores, e se fez próximo dos oprimidos e aflitos.', 'Por palavras e obras anunciou ao mundo que sois Pai e cuidais de todos os vossos filhos. Por isso, com os anjos e todos os santos, vos louvamos e bendizemos e cantamos sem cessar o hino da vossa glória.'],
};
