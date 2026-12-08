// Os testes refeitos no fim do job auditoria do app nativo (decisão do Giovani, 04/12/2026). Quando o xcodebuild test do job
// cai com teste caído, um 2º xcodebuild, no mesmo passo, roda de novo só os testes que caíram, com o simulador já assentado.
// O -56 do começo frio derrubou o job 3 vezes em 2 dias (#130 t1, #130 t2 e #152 t2): no #152 t2, a VM do iOS 26 ficou
// degradada ~3 min, e a pausa de 20 s da nova tentativa da auditoria salvou 0 de 2. A repetição do xcodebuild
// (-retry-tests-on-failure, a do app-etapa3-b) roda logo depois da queda, na mesma janela.
//
// uso: node scripts/testes-refeitos.mjs caidos <passou|caiu> <log> <resultado.xcresult> <lista>
//      node scripts/testes-refeitos.mjs conferir <passou|caiu> <log 1> <resultado 1> <log 2> <resultado 2>
//
// - caidos, depois do 1º xcodebuild, em todo job: confere o log contra o xcresult (os testes que rodaram e os que caíram),
//   como o passo dos repetidos do #149, para um formato novo do Xcode aparecer já no 1º run, e não na 1ª queda. Com teste
//   caído, grava na lista os `-only-testing:` dos que caíram, lidos do xcresult, uma tabela no resumo do job e
//   `refez=true` no GITHUB_OUTPUT (o xcresult da 1ª rodada sobe também no verde).
// - conferir, depois do 2º xcodebuild: a 2ª rodada tem de rodar exatamente os que caíram, com o log e o xcresult dela
//   batendo, e todos passando. Um aviso por teste refeito, e a tabela das duas rodadas no resumo.
// - Vermelho (sai 1), falhando fechado, com a lista vazia: o desfecho, o log ou o xcresult que não vêm; os dois leitores
//   discordando; a rodada sem o resumo final do XCTest, ou com outra conta nele (o xcodebuild que desiste no meio não o
//   escreve, e os testes que não rodaram não aparecem em lugar nenhum); o xcodebuild caído antes do 1º teste ou sem teste
//   caído (a queda não é de teste); o nome que o
//   -only-testing não aceita; a trava do app no stdout dele ("main thread busy for", "MT did not respond"), na 1ª rodada
//   antes de refazer e na 2ª antes do verde, com o stdout fora do xcresult ou o export falhando também; e o teste que cai
//   de novo na 2ª rodada (a mesma cena 2x).
import { appendFileSync, readFileSync, writeFileSync } from 'node:fs';
import { basename } from 'node:path';
import { fileURLToPath } from 'node:url';
import { CARAS_DE_VM, celula, comando, lerArvore, porNome, procurarTrava } from './testes-repetidos.mjs';

/** As quedas com cara de VM no job auditoria: o -56 da auditoria (o começo frio, #130 e #152) e as três do #149. */
export const CARAS_DE_VM_DA_AUDITORIA = [[/Audit failed to complete in time/, 'auditoria sem resposta (-56)'], ...CARAS_DE_VM];

const DESFECHOS = ['passou', 'caiu'];

// "Test Case '-[CusttaUITests.AuditoriaUITests testX]' started." e "… failed (115.580 seconds).", sem o módulo. O bloco
// "Failing tests:" do fim do xcodebuild não serve: ele sai embaralhado com o stderr.
const comecou = /^Test Case '-\[(?:[\w.]*\.)?(\w+) (\w+)\]' started/gm;
const caiu = /^Test Case '-\[(?:[\w.]*\.)?(\w+) (\w+)\]' failed/gm;
const nomes = (texto, padrao) => [...new Set([...texto.matchAll(padrao)].map(([, classe, metodo]) => `${classe}/${metodo}`))].sort(porNome);

/** Os testes que começaram e os que caíram no log do xcodebuild, como `Classe/metodo`. */
export function testesNoLog(log) {
  return { rodaram: nomes(log, comecou), caidos: nomes(log, caiu) };
}

/** O número de testes do último resumo da suíte de cima ("Test Suite 'Selected tests' failed at …" e, logo abaixo,
    "Executed 19 tests, with 2 failures …"), ou null sem ele: o xcodebuild que desiste no meio não o escreve. */
export function executadosNoResumo(log) {
  const linhas = log.split('\n');
  for (let i = linhas.length - 1; i >= 0; i--) {
    if (!/^Test Suite '(?:Selected tests|All tests)' (?:passed|failed) at /.test(linhas[i])) continue;
    for (const linha of linhas.slice(i + 1, i + 6)) {
      const executados = linha.match(/^\s*Executed (\d+) tests?, with /);
      if (executados) return Number(executados[1]);
    }
    return null;
  }
  return null;
}

/** Os casos de teste da árvore do `xcresulttool get test-results tests`: `Classe/metodo` (para casar com o log), o id do
    -only-testing (`Pacote/Classe/metodo`), o resultado, a duração e onde e com que mensagem caiu. */
export function testesNoXcresult(arvore) {
  const casos = [];
  const anda = (no, pacote, suite) => {
    if (/test bundle$/.test(no.nodeType || '')) pacote = no.name;
    if (no.nodeType === 'Test Suite') suite = no.name;
    if (no.nodeType === 'Test Case') {
      const metodo = String(no.name).replace(/\(\)$/, '');
      const queda = (no.children || []).find(f => f.nodeType === 'Failure Message');
      const onde = queda?.sourceLocation;
      casos.push({ teste: `${suite}/${metodo}`, id: `${pacote}/${suite}/${metodo}`, resultado: no.result, duracao: no.duration || '?',
        mensagem: queda?.name || '', local: onde?.filePath ? `${basename(onde.filePath)}:${onde.lineNumber}` : '' });
    }
    for (const filho of no.children || []) anda(filho, pacote, suite);
  };
  for (const no of arvore?.testNodes || []) anda(no, '', '');
  casos.sort((a, b) => porNome(a.teste, b.teste));
  return { casos, rodaram: casos.map(c => c.teste), caidos: casos.filter(c => c.resultado === 'Failed') };
}

/** A cara da queda: o nome da assinatura de VM, ou null (asserção ou outra). */
export function caraDaQueda(mensagem) {
  return CARAS_DE_VM_DA_AUDITORIA.find(([padrao]) => padrao.test(mensagem || ''))?.[1] ?? null;
}

const cara = mensagem => { const c = caraDaQueda(mensagem); return c ? `cara de VM: ${c}` : 'asserção ou outra: o merge espera o diagnóstico'; };
const lista = nomes => `[${nomes.join(', ')}]`;
const testes = n => `${n} ${n === 1 ? 'teste' : 'testes'}`;
const RESULTADOS = { Passed: 'passou', Failed: 'caiu', Skipped: 'pulou', 'Expected Failure': 'falha esperada' };
const resultado = r => RESULTADOS[r] || r || '?';
// O id que o -only-testing aceita: pacote, classe e método, sem espaço nem parênteses (o nome vai para a linha de comando).
const ID_DO_ONLY_TESTING = /^\w+\/\w+\/\w+$/;
// O runner que não inicializou (#157 t1, na 2ª rodada: "Timed out waiting for AX loaded notification") não roda teste
// nenhum, e o Xcode põe a falha no xcresult num caso da suíte "System Failures", que não é teste e que o log não tem. Os
// leitores discordam por isso, e não por um formato novo do Xcode: a mensagem nomeia o runner, e a rodada segue vermelha.
const FALHAS_DE_SISTEMA = 'System Failures/';
const RUNNER_NAO_INICIALIZOU = /failed to initialize for UI testing/;

/** Uma rodada lida e conferida: o log e o xcresult têm de concordar nos testes que rodaram e nos que caíram. */
function lerRodada(qual, log, arvore, erroArvore) {
  if (log == null) return { erro: `o log do ${qual} xcodebuild não se leu` };
  if (!arvore) return { erro: `o xcresult do ${qual} xcodebuild não se leu: ${erroArvore || 'sem árvore'}` };
  const peloLog = testesNoLog(log), peloXcresult = testesNoXcresult(arvore);
  if (peloLog.rodaram.join('\n') !== peloXcresult.rodaram.join('\n')) {
    const runner = peloXcresult.casos.find(c => c.teste.startsWith(FALHAS_DE_SISTEMA) && RUNNER_NAO_INICIALIZOU.test(c.mensagem));
    if (runner)
      return { erro: `o runner dos testes não inicializou no ${qual} xcodebuild: ${runner.teste.slice(FALHAS_DE_SISTEMA.length)} (${runner.mensagem})` };
    const soNoLog = peloLog.rodaram.filter(t => !peloXcresult.rodaram.includes(t));
    const soNoXcresult = peloXcresult.rodaram.filter(t => !peloLog.rodaram.includes(t));
    return { erro: `o log e o xcresult do ${qual} xcodebuild discordam nos testes que rodaram (${peloLog.rodaram.length} no log, ` +
      `${peloXcresult.rodaram.length} no xcresult; só no log: ${lista(soNoLog)}; só no xcresult: ${lista(soNoXcresult)}): ` +
      'um dos leitores não entende o formato deste Xcode' };
  }
  const caidosNoXcresult = peloXcresult.caidos.map(c => c.teste);
  if (peloLog.caidos.join('\n') !== caidosNoXcresult.join('\n'))
    return { erro: `o log e o xcresult do ${qual} xcodebuild discordam nos testes que caíram: o log mostra ${lista(peloLog.caidos)}, ` +
      `e o xcresult, ${lista(caidosNoXcresult)}` };
  // Os testes que não rodaram não aparecem nem no log nem no xcresult: sem o resumo final, com a conta certa, um refeito que
  // passa deixaria o job verde sem eles.
  const executados = executadosNoResumo(log);
  if (executados == null)
    return { erro: `o log do ${qual} xcodebuild não traz o resumo final do XCTest ("Executed N tests"): a rodada não terminou, ` +
      'e um teste que não rodou passaria sem rastro' };
  if (executados !== peloXcresult.rodaram.length)
    return { erro: `o resumo final do XCTest do ${qual} xcodebuild conta ${testes(executados)}, e ${peloXcresult.rodaram.length} ` +
      'começaram: a rodada não terminou inteira' };
  return peloXcresult;
}

/** A trava do app, conferida antes de um verde: sem ela lida, falha fechado; com ela, vermelho. */
function vermelhoDaTrava(trava, erroTrava) {
  if (erroTrava || trava === undefined) return `a guarda da trava do app não rodou: ${erroTrava || 'o stdout do app não foi lido'}`;
  if (trava) return `trava do app no stdout dele, e não da VM: "${trava}"`;
  return null;
}

const montar = ({ linhas = [], tabela = [], vermelhos = [], fim = '', cabecalho, conferirTrava = false }) => ({
  codigo: vermelhos.length ? 1 : 0,
  linhas: [...linhas, ...vermelhos.map(v => comando('error', 'Testes refeitos', v))],
  resumo: [...cabecalho, ...tabela, ...(tabela.length ? [''] : []), ...(vermelhos.length ? vermelhos.map(v => `**Vermelho:** ${v}.`) : [fim])].join('\n') + '\n',
  conferirTrava,
});

/** O veredito depois do 1º xcodebuild. Entradas: o desfecho dele (passou ou caiu), o log (null se não se leu), a árvore do
    xcresult (ou o erro dela), a trava (a linha do stdout do app; null quando o stdout foi lido e não tem trava; sem o campo,
    não foi conferida) ou o erro de quem não achou o stdout, e o nome do job. Saída: o código, as linhas da saída padrão, o
    resumo em Markdown, os ids a refazer (vazio no verde sem queda e em todo vermelho) e o `conferirTrava` (há o que refazer
    e a trava não veio: quem chama lê o stdout do app e pergunta de novo). */
export function quemCaiu({ primeira, log, arvore, erroArvore, trava, erroTrava, job = 'job' }) {
  const cabecalho = [`### Testes refeitos (${job})`, ''];
  const vermelho = texto => ({ ...montar({ cabecalho, vermelhos: [texto] }), refazer: [] });
  if (!DESFECHOS.includes(primeira)) return vermelho(`o desfecho do 1º xcodebuild não veio: "${primeira}"`);
  if (log == null) return vermelho('o log do 1º xcodebuild não se leu');
  if (testesNoLog(log).rodaram.length === 0)
    return vermelho(primeira === 'caiu' ? 'o 1º xcodebuild caiu antes do 1º teste (build ou simulador): não há teste para refazer'
      : 'o 1º xcodebuild passou, e o log não mostra teste nenhum: um leitor fora do formato do Xcode deixaria uma queda passar sem rastro');
  const rodada = lerRodada('1º', log, arvore, erroArvore);
  if (rodada.erro) return vermelho(rodada.erro);
  const caidos = rodada.caidos;
  if (primeira === 'passou') {
    if (caidos.length) return vermelho(`o 1º xcodebuild passou, e o log e o xcresult mostram teste caído: ${lista(caidos.map(c => c.teste))}`);
    const nenhum = `Nenhum teste caiu, em ${testes(rodada.rodaram.length)}.`;
    return { ...montar({ cabecalho, linhas: [nenhum], fim: nenhum }), refazer: [] };
  }
  if (!caidos.length) return vermelho('o 1º xcodebuild caiu sem teste caído no log nem no xcresult: a queda não é de teste, e não há o que refazer');

  const tabela = ['| teste | a 1ª caiu em | com | cara da queda |', '| --- | --- | --- | --- |',
    ...caidos.map(c => `| \`${c.teste}\` | ${celula(c.local || '?')} | ${celula(c.mensagem || '?')} | ${cara(c.mensagem)} |`)];
  const linhas = caidos.map(c => `Caiu: ${c.teste}${c.local ? `, em ${c.local}` : ''} (${cara(c.mensagem)}): ${c.mensagem || '?'}`);
  const vermelhos = caidos.filter(c => !ID_DO_ONLY_TESTING.test(c.id)).map(c => `o nome de ${c.teste} não serve ao -only-testing: "${c.id}"`);
  let conferirTrava = false;
  if (!vermelhos.length) {
    const daTrava = vermelhoDaTrava(trava, erroTrava);
    if (daTrava) { vermelhos.push(trava ? `${daTrava}: nenhum teste é refeito` : daTrava); conferirTrava = trava === undefined && !erroTrava; }
  }
  const fim = `${caidos.length === 1 ? '1 teste caiu e roda' : `${caidos.length} testes caíram e rodam`} de novo no fim do job, num 2º xcodebuild.`;
  const v = montar({ cabecalho, linhas: vermelhos.length ? linhas : [...linhas, fim], tabela, vermelhos, fim, conferirTrava });
  return { ...v, refazer: v.codigo === 0 ? caidos.map(c => c.id) : [] };
}

/** O veredito depois do 2º xcodebuild: as duas rodadas lidas e conferidas, a 2ª só com os que caíram na 1ª, todos passando,
    e a trava do app conferida no stdout da 2ª (os mesmos campos do quemCaiu). */
export function conferir({ segunda, log1, arvore1, erroArvore1, log2, arvore2, erroArvore2, trava, erroTrava, job = 'job' }) {
  const cabecalho = ['', '#### A 2ª rodada, no fim do job', ''];
  const vermelho = texto => montar({ cabecalho, vermelhos: [texto] });
  if (!DESFECHOS.includes(segunda)) return vermelho(`o desfecho do 2º xcodebuild não veio: "${segunda}"`);
  const r1 = lerRodada('1º', log1, arvore1, erroArvore1);
  if (r1.erro) return vermelho(r1.erro);
  if (!r1.caidos.length) return vermelho('o 1º xcodebuild não tem teste caído no log nem no xcresult: não há o que conferir na 2ª rodada');
  const r2 = lerRodada('2º', log2, arvore2, erroArvore2);
  if (r2.erro) return vermelho(r2.erro);
  const esperados = r1.caidos.map(c => c.teste);
  if (r2.rodaram.join('\n') !== esperados.join('\n'))
    return vermelho(`o 2º xcodebuild rodou ${lista(r2.rodaram)}, e não os que caíram na 1ª rodada, ${lista(esperados)}`);

  const linhas = [], vermelhos = [];
  const tabela = ['| teste | 1ª rodada | 2ª rodada | cara da queda |', '| --- | --- | --- | --- |'];
  for (const c1 of r1.caidos) {
    const c2 = r2.casos.find(c => c.teste === c1.teste);
    const onde = c => `${resultado(c.resultado)} (${c.duracao})${c.local ? ` em ${celula(c.local)}` : ''}`;
    tabela.push(`| \`${c1.teste}\` | ${onde(c1)} | ${onde(c2)} | ${cara(c1.mensagem)} |`);
    if (c2.resultado === 'Passed')
      linhas.push(comando('warning', 'Teste refeito', `${c1.teste}: passou na 2ª rodada, no fim do job; ` +
        `a 1ª caiu${c1.local ? ` em ${c1.local}` : ''} (${cara(c1.mensagem)}): ${c1.mensagem || '?'}`));
    else if (c2.resultado === 'Failed')
      vermelhos.push(`${c1.teste} caiu nas duas rodadas (mesma cena 2x): a 2ª caiu${c2.local ? ` em ${c2.local}` : ''}: ${c2.mensagem || '?'}`);
    else vermelhos.push(`${c1.teste} não passou na 2ª rodada: ${resultado(c2.resultado)}`);
  }
  if (segunda === 'caiu' && !r2.caidos.length) vermelhos.push('o 2º xcodebuild caiu sem teste caído no log nem no xcresult: a queda não é de teste');
  if (segunda === 'passou' && r2.caidos.length) vermelhos.push(`o 2º xcodebuild passou, e o log e o xcresult mostram teste caído: ${lista(r2.caidos.map(c => c.teste))}`);
  let conferirTrava = false;
  if (!vermelhos.length) {
    const daTrava = vermelhoDaTrava(trava, erroTrava);
    if (daTrava) { vermelhos.push(daTrava); conferirTrava = trava === undefined && !erroTrava; }
  }
  const n = r1.caidos.length;
  const fim = `${n === 1 ? 'O teste refeito passou' : `Os ${n} testes refeitos passaram`} na 2ª rodada: o job segue verde.`;
  return montar({ cabecalho, linhas, tabela, vermelhos, fim, conferirTrava });
}

const ler = caminho => { try { return readFileSync(caminho, 'utf8'); } catch { return null; } };
const USO = 'uso: node scripts/testes-refeitos.mjs caidos <passou|caiu> <log> <resultado.xcresult> <lista>\n' +
  '     node scripts/testes-refeitos.mjs conferir <passou|caiu> <log 1> <resultado 1> <log 2> <resultado 2>';

/** O passo inteiro: lê, decide, escreve. Devolve o código de saída. */
export async function rodar([modo, desfecho, ...caminhos], ambiente = process.env) {
  const job = ambiente.GITHUB_JOB;
  let v;
  if (modo === 'caidos' && caminhos.length === 3) {
    const [caminhoDoLog, xcresult, arquivoDaLista] = caminhos;
    const log = ler(caminhoDoLog);
    const { arvore, erro: erroArvore } = log == null ? {} : lerArvore(xcresult);
    v = quemCaiu({ primeira: desfecho, log, arvore, erroArvore, job });
    // O stdout do app só é lido quando há o que refazer: é a 2ª rodada que pode esconder um defeito do app.
    if (v.conferirTrava) {
      const { trava = null, erro: erroTrava } = await procurarTrava(xcresult);
      v = quemCaiu({ primeira: desfecho, log, arvore, erroArvore, trava, erroTrava, job });
    }
    // A lista vai sempre, vazia no verde sem queda e no vermelho: o passo nunca refaz com uma lista velha.
    writeFileSync(arquivoDaLista, v.refazer.length ? v.refazer.map(id => `-only-testing:${id}`).join(' ') + '\n' : '');
    if (ambiente.GITHUB_OUTPUT) appendFileSync(ambiente.GITHUB_OUTPUT, `refez=${v.refazer.length > 0}\n`);
  } else if (modo === 'conferir' && caminhos.length === 4) {
    const [log1Caminho, xcresult1, log2Caminho, xcresult2] = caminhos;
    const log1 = ler(log1Caminho), log2 = ler(log2Caminho);
    const { arvore: arvore1, erro: erroArvore1 } = log1 == null ? {} : lerArvore(xcresult1);
    const { arvore: arvore2, erro: erroArvore2 } = log2 == null ? {} : lerArvore(xcresult2);
    const entrada = { segunda: desfecho, log1, arvore1, erroArvore1, log2, arvore2, erroArvore2, job };
    v = conferir(entrada);
    if (v.conferirTrava) {
      const { trava = null, erro: erroTrava } = await procurarTrava(xcresult2);
      v = conferir({ ...entrada, trava, erroTrava });
    }
  } else {
    console.error(USO);
    return 2;
  }
  console.log(v.linhas.join('\n'));
  if (ambiente.GITHUB_STEP_SUMMARY) appendFileSync(ambiente.GITHUB_STEP_SUMMARY, v.resumo);
  return v.codigo;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) process.exitCode = await rodar(process.argv.slice(2));
