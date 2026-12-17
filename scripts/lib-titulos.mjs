/**
 * scripts/lib-titulos.mjs — os títulos da estrutura do Catecismo (parte, seção, capítulo, artigo).
 *
 * Em data/catecismo.json eles estão em CAIXA ALTA, como no vatican.va. Baixar a caixa por regra erra
 * os nomes sagrados e próprios ("creio em deus pai"), então cada título está escrito aqui como deve
 * aparecer, conferido um a um. Título novo sem linha nesta lista é erro, não palpite.
 *
 * Correções do título em si (palavra colada, grafia, § no artigo errado) ficam em
 * data/titulos-ajustes.json, aplicadas por aplica-grafia.mjs e cobradas por verifica-integridade.mjs.
 */
const CAMPOS = ['parte', 'secao', 'capitulo', 'artigo'];

const TITULOS = `
Prólogo
A profissão da fé
A celebração do mistério cristão
A vida em Cristo
A oração cristã

«Eu creio» – «Nós cremos»
A profissão da fé cristã
A «economia» sacramental
Os sete sacramentos da Igreja
A vocação do homem: a vida no Espírito
Os dez mandamentos
A oração na vida cristã
A oração do Senhor: «Pai nosso»

O homem é «capaz» de Deus
Deus ao encontro do homem
A resposta do homem a Deus
Creio em Deus Pai
Creio em Jesus Cristo, Filho único de Deus
Creio no Espírito Santo
O mistério pascal no tempo da Igreja
A celebração sacramental do mistério pascal
Os sacramentos da iniciação cristã
Os sacramentos de cura
Os sacramentos ao serviço da comunhão
As outras celebrações litúrgicas
A dignidade da pessoa humana
A comunidade humana
A salvação de Deus: a lei e a graça
«Amarás o Senhor teu Deus com todo o teu coração, com toda a tua alma e com todas as tuas forças»
«Amarás o teu próximo como a ti mesmo»
A revelação da oração
A tradição da oração
A vida de oração

A Revelação de Deus
A transmissão da Revelação divina
A Sagrada Escritura
Eu creio
Nós cremos
«Creio em Deus Pai todo-poderoso, Criador do céu e da terra»
«E em Jesus Cristo, seu único Filho, nosso Senhor»
«Jesus Cristo foi concebido pelo poder do Espírito Santo e nasceu da Virgem Maria»
«Jesus Cristo padeceu sob Pôncio Pilatos, foi crucificado, morto e sepultado»
«Jesus Cristo desceu à mansão dos mortos, ao terceiro dia ressuscitou dos mortos»
«Jesus subiu aos céus e está sentado à direita de Deus, Pai todo-poderoso»
«De onde há de vir a julgar os vivos e os mortos»
«Creio no Espírito Santo»
«Creio na santa Igreja Católica»
«Creio na remissão dos pecados»
«Creio na ressurreição da carne»
«Creio na vida eterna»
Artigo 1: A liturgia – obra da Santíssima Trindade
Artigo 2: O mistério pascal nos sacramentos da Igreja
Artigo 1: Celebrar a liturgia da Igreja
Artigo 2: Diversidade litúrgica e unidade do mistério
Artigo 1: O sacramento do Batismo
Artigo 2: O sacramento da Confirmação
Artigo 3: O sacramento da Eucaristia
Artigo 4: O sacramento da Penitência e da Reconciliação
Artigo 5: A Unção dos Enfermos
Artigo 6: O sacramento da Ordem
Artigo 7: O sacramento do Matrimônio
Artigo 1: Os sacramentais
Artigo 2: As exéquias cristãs
Artigo 1: O homem, imagem de Deus
Artigo 2: A nossa vocação para a bem-aventurança
Artigo 3: A liberdade do homem
Artigo 4: A moralidade dos atos humanos
Artigo 5: A moralidade das paixões
Artigo 6: A consciência moral
Artigo 7: As virtudes
Artigo 8: O pecado
Artigo 1: A pessoa e a sociedade
Artigo 2: A participação na vida social
Artigo 3: A justiça social
Artigo 1: A lei moral
Artigo 2: Graça e justificação
Artigo 3: A Igreja, Mãe e educadora
Artigo 1: O primeiro mandamento
Artigo 2: O segundo mandamento
Artigo 3: O terceiro mandamento
Artigo 4: O quarto mandamento
Artigo 5: O quinto mandamento
Artigo 6: O sexto mandamento
Artigo 7: O sétimo mandamento
Artigo 8: O oitavo mandamento
Artigo 9: O nono mandamento
Artigo 10: O décimo mandamento
`.split('\n').filter(Boolean);

const porCaixaAlta = new Map(TITULOS.map(t => [t.toUpperCase(), t]));

/** "CREIO EM DEUS PAI" → "Creio em Deus Pai". */
export function tituloDe(s) {
  if (!s) return '';
  const t = porCaixaAlta.get(s.trim());
  if (!t) throw new Error(`título do Catecismo sem forma conferida em scripts/lib-titulos.mjs: "${s}"`);
  return t;
}

/** O lugar do § na estrutura, do maior para o menor: ["A profissão da fé", …, "«Creio em Deus Pai…»"]. */
export const lugarDe = p => CAMPOS.map(c => p[c]).filter(Boolean).map(tituloDe);

/** Aplica data/titulos-ajustes.json aos metadados dos §§ (idempotente). Retorna quantos campos mudaram. */
export function aplicaAjustesTitulos(paragrafos, ajustes) {
  let n = 0;
  for (const { campo, de, para, paragrafos: [ini, fim] = [1, Infinity] } of ajustes) {
    if (!CAMPOS.includes(campo)) throw new Error(`titulos-ajustes: campo "${campo}" inexistente`);
    for (const p of paragrafos) {
      if (p.numero >= ini && p.numero <= fim && p[campo] === de) { p[campo] = para; n++; }
    }
  }
  return n;
}
