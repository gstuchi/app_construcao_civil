// Os testes repetidos de um job de tela do app nativo. O app-etapa3-b roda o xcodebuild test com `-retry-tests-on-failure
// -test-iterations 2` (decisão do Giovani, 02/12/2026): o teste que cai roda de novo, uma vez, no mesmo runner. Um verde com
// repetição diz "Passed, 0 failed" no resumo do xcresult; este passo não deixa a repetição passar sem rastro.
//
// uso: node scripts/testes-repetidos.mjs <log do xcodebuild test> <resultado.xcresult>
//
// - Dois detectores, conferidos um contra o outro em todo job, para um formato novo do Xcode aparecer já no 1º run, e não na
//   1ª repetição: o log (o mesmo teste com dois "Test Case '-[…]' started"; o 2º vem com "(Iteration 2 of 2)") e o xcresult
//   (`xcresulttool get test-results tests`: o caso com duas "Repetition", a "First Run" e a "Retry 1"). Os dois ordenam os
//   repetidos pelo mesmo critério.
// - Com repetição: uma tabela no resumo do job (o final, cada tentativa com a duração, onde e com que mensagem a 1ª caiu, e
//   a cara dessa queda) e um ::warning por teste. Cara de VM é a 1ª tentativa caída por busca acima de 30 s ("Timed out
//   while evaluating UI query"), por "Failed to launch" ou por "background assertion"; com outra mensagem, o merge espera
//   o diagnóstico da Forja ou da Lupa no xcresult.
// - Vermelho (sai 1) em todo job, falhando fechado: o log ilegível; o xcresult ilegível depois de algum teste rodar; os dois
//   detectores discordando nos repetidos ou no número de testes (com o runner que não inicializou, a mensagem o nomeia); e o
//   xcodebuild verde sem teste nenhum no log.
// - Vermelho só com repetição: 2 ou mais testes repetidos no job, e trava do app no stdout dele ("main thread busy for", "MT
//   did not respond"). Esse stdout só é lido quando há repetição, pelo `xcresulttool export diagnostics`; sem ele no
//   xcresult, ou com o export falhando, o passo também falha fechado.
// - Grava `repetiu=true|false` no GITHUB_OUTPUT (o xcresult sobe também no verde com repetição) e o resumo no
//   GITHUB_STEP_SUMMARY.
import { execFileSync } from 'node:child_process';
import { appendFileSync, createReadStream, existsSync, mkdtempSync, readFileSync, readdirSync, rmSync, statSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';
import { createInterface } from 'node:readline';
import { fileURLToPath } from 'node:url';

/** As quedas da 1ª tentativa com cara de VM (a decisão de 02/12 nomeia as três): mensagem → o que ela é. */
export const CARAS_DE_VM = [
  [/Timed out while evaluating UI query/, 'busca acima de 30 s'],
  [/Failed to launch/, 'Failed to launch'],
  [/background assertion/, 'background assertion'],
];

/** O que o agente do XCTest dentro do app escreve quando a thread principal dele fica presa. */
export const TRAVA_DO_APP = /main thread busy for|MT did not respond/;

/** O fim de um xcodebuild verde: "** TEST SUCCEEDED **" no `xcodebuild test` da CI, "** TEST EXECUTE SUCCEEDED **" no
    `test-without-building`. */
const XCODEBUILD_VERDE = /\*\* TEST (?:EXECUTE )?SUCCEEDED \*\*/;

// "Test Case '-[CusttaUITests.GastoUITests testX]' started (Iteration 2 of 2)." O módulo e o sufixo da tentativa ficam de
// fora: o mesmo teste começando duas vezes é a repetição, com o sufixo que o Xcode da vez escrever.
const linhaDoTeste = /^Test Case '-\[(?:[\w.]*\.)?(\w+) (\w+)\]' started/gm;

// Os dois detectores ordenam os repetidos pelo mesmo critério, o código dos caracteres, porque um é comparado com o outro:
// com critérios diferentes, "testOMais…" e "testObra…" sairiam em ordens trocadas, e o passo acusaria uma discordância que
// não existe, sem a tabela e sem os avisos.
export const porNome = (a, b) => (a < b ? -1 : a > b ? 1 : 0);

/** Os testes que começaram no log e os que começaram mais de uma vez, como `Classe/metodo`. */
export function repetidosNoLog(log) {
  const inicios = new Map();
  for (const [, classe, metodo] of log.matchAll(linhaDoTeste)) {
    const teste = `${classe}/${metodo}`;
    inicios.set(teste, (inicios.get(teste) || 0) + 1);
  }
  return { rodaram: inicios.size, repetidos: [...inicios].filter(([, n]) => n > 1).map(([teste]) => teste).sort(porNome) };
}

const RESULTADOS = { Passed: 'passou', Failed: 'caiu', Skipped: 'pulou', 'Expected Failure': 'falha esperada' };
const resultado = r => RESULTADOS[r] || r || '?';

/** Os casos de teste da árvore do `xcresulttool get test-results tests` e os que têm mais de uma tentativa, como
    `Classe/metodo` (a suíte de cima e o nome do caso sem os parênteses, para casar com o log). */
export function repetidosNoXcresult(arvore) {
  const casos = [];
  const anda = (no, suite) => {
    if (no.nodeType === 'Test Suite') suite = no.name;
    if (no.nodeType === 'Test Case') casos.push({ no, teste: `${suite}/${String(no.name).replace(/\(\)$/, '')}` });
    for (const filho of no.children || []) anda(filho, suite);
  };
  for (const no of arvore?.testNodes || []) anda(no, '');
  const repetidos = casos.map(({ no, teste }) => {
    const tentativas = (no.children || []).filter(f => f.nodeType === 'Repetition');
    if (tentativas.length < 2) return null;
    const quedas = (tentativas[0].children || []).filter(f => f.nodeType === 'Failure Message');
    const onde = quedas[0]?.sourceLocation;
    return {
      teste, final: no.result,
      tentativas: tentativas.map(t => ({ resultado: t.result, duracao: t.duration || '?' })),
      mensagem: quedas[0]?.name || '',
      local: onde?.filePath ? `${basename(onde.filePath)}:${onde.lineNumber}` : '',
    };
  }).filter(Boolean).sort((a, b) => porNome(a.teste, b.teste));
  return { rodaram: casos.length, repetidos };
}

// O runner que não inicializou (o #157 t1, no job auditoria: "Timed out waiting for AX loaded notification") não roda teste
// nenhum, e o Xcode põe a falha no xcresult num caso da suíte "System Failures", que não é teste e que o log não tem. Os
// leitores discordam na contagem por isso, e não por um formato novo do Xcode: esta guarda e a dos testes refeitos perguntam
// aqui antes de culpar os leitores, nomeiam o runner e seguem vermelhas.
const RUNNER_NAO_INICIALIZOU = /failed to initialize for UI testing/;

/** O caso do runner que não inicializou, como `caso (a falha)`, ou null. */
export function runnerQueNaoInicializou(arvore) {
  const achados = [];
  const anda = (no, suite) => {
    if (no.nodeType === 'Test Suite') suite = no.name;
    if (no.nodeType === 'Test Case' && suite === 'System Failures') {
      const falha = (no.children || []).find(f => f.nodeType === 'Failure Message')?.name || '';
      if (RUNNER_NAO_INICIALIZOU.test(falha)) achados.push(`${String(no.name).replace(/\(\)$/, '')} (${falha})`);
    }
    for (const filho of no.children || []) anda(filho, suite);
  };
  for (const no of arvore?.testNodes || []) anda(no, '');
  return achados.sort(porNome)[0] ?? null;
}

/** A cara da queda da 1ª tentativa: o nome da assinatura de VM, ou null (asserção ou outra). */
export function caraDeVM(mensagem) {
  return CARAS_DE_VM.find(([padrao]) => padrao.test(mensagem || ''))?.[1] ?? null;
}

// Comando do GitHub Actions numa linha só: %, CR e LF escapados.
export const comando = (tipo, titulo, texto) => `::${tipo} title=${titulo}::${String(texto).replace(/%/g, '%25').replace(/\r/g, '%0D').replace(/\n/g, '%0A')}`;
export const celula = texto => String(texto).replace(/\s+/g, ' ').replace(/\|/g, '\\|').slice(0, 200);

/** A 1ª tentativa e o final de um teste repetido, em palavras. */
export function leitura(r) {
  const cara = caraDeVM(r.mensagem);
  return {
    final: r.final === 'Passed' ? 'passou na 2ª tentativa'
      : r.tentativas.every(t => t.resultado === 'Failed') ? 'caiu nas duas tentativas (mesma cena 2x)' : resultado(r.final),
    cara: cara ? `cara de VM: ${cara}` : 'asserção ou outra: o merge espera o diagnóstico',
    tentativas: r.tentativas.map((t, i) => `${i + 1}ª ${resultado(t.resultado)} (${t.duracao})`).join('; '),
  };
}

/** O veredito do passo. Entradas: o log (null se não se leu), a árvore do xcresult (ou o erro dela), a trava (a linha do
    stdout do app; null quando o stdout foi lido e não tem trava; sem o campo, não foi conferida) ou o erro de quem não achou
    o stdout, e o nome do job. Saída: o código, as linhas da saída padrão (com os comandos do GitHub), o resumo em Markdown,
    o `repetiu` e o `conferirTrava` (houve repetição e a trava não veio: quem chama lê o stdout e pergunta de novo). */
export function veredito({ log, arvore, erroArvore, trava, erroTrava, job = 'job' }) {
  const titulo = `### Testes repetidos (${job})`;
  const saida = (codigo, linhas, resumo, repetiu) => ({ codigo, linhas, resumo: [titulo, '', ...resumo].join('\n') + '\n', repetiu });
  const erro = texto => comando('error', 'Testes repetidos', texto);
  if (log == null) return saida(1, [erro('o log do xcodebuild não se leu: sem ele, uma repetição passaria sem rastro')], ['O log do xcodebuild não se leu.'], false);
  const peloLog = repetidosNoLog(log);
  // O xcodebuild verde sem teste nenhum no log: o leitor do log ficou para trás do formato do Xcode (e, com o do xcresult
  // também, os dois concordariam em zero), ou o filtro dos testes não achou nada. Uma repetição passaria sem rastro.
  if (peloLog.rodaram === 0 && XCODEBUILD_VERDE.test(log))
    return saida(1, [erro('o xcodebuild passou, e o log não mostra teste nenhum: um leitor fora do formato do Xcode deixaria uma repetição passar sem rastro')],
      ['O xcodebuild passou, e o log não mostra teste nenhum.'], false);
  if (!arvore) {
    if (peloLog.rodaram === 0) return saida(0, ['Nenhum teste rodou: o xcodebuild parou antes do 1º teste.'], ['Nenhum teste rodou.'], false);
    return saida(1, [erro(`o log mostra ${peloLog.rodaram} teste(s), e o xcresult não se leu: ${erroArvore || 'sem árvore'}`)],
      [`O xcresult não se leu (${celula(erroArvore || 'sem árvore')}).`], peloLog.repetidos.length > 0);
  }
  const peloXcresult = repetidosNoXcresult(arvore);
  const repetiu = peloLog.repetidos.length > 0 || peloXcresult.repetidos.length > 0;
  // Os dois leitores contam os mesmos testes em todo job, com repetição ou sem: o leitor que ficar para trás do formato do
  // Xcode aparece já no 1º run, e não só na 1ª repetição. O runner que não inicializou desfaz a conta sem culpa deles.
  if (peloLog.rodaram !== peloXcresult.rodaram) {
    const runner = runnerQueNaoInicializou(arvore);
    if (runner) return saida(1, [erro(`o runner dos testes não inicializou: ${runner}`)], [`O runner dos testes não inicializou: ${celula(runner)}.`], repetiu);
    return saida(1, [erro(`o log mostra ${peloLog.rodaram} teste(s), e o xcresult, ${peloXcresult.rodaram}: um dos leitores não entende o formato deste Xcode`)],
      [`O log mostra ${peloLog.rodaram} testes, e o xcresult, ${peloXcresult.rodaram}.`], repetiu);
  }
  const noXcresult = peloXcresult.repetidos.map(r => r.teste);
  if (peloLog.repetidos.join('\n') !== noXcresult.join('\n'))
    return saida(1, [erro(`os dois detectores discordam: o log mostra [${peloLog.repetidos.join(', ')}], e o xcresult, [${noXcresult.join(', ')}]`)],
      ['Os detectores de repetição discordam.'], repetiu);
  const testes = n => `${n} ${n === 1 ? 'teste' : 'testes'}`;
  if (!repetiu) return saida(0, [`Nenhum teste repetido, em ${testes(peloXcresult.rodaram)}.`], [`Nenhum, em ${testes(peloXcresult.rodaram)}.`], false);

  const linhas = [], tabela = ['| teste | final | tentativas | a 1ª caiu em | com | cara da queda |', '| --- | --- | --- | --- | --- | --- |'];
  for (const r of peloXcresult.repetidos) {
    const l = leitura(r);
    tabela.push(`| \`${r.teste}\` | ${l.final} | ${l.tentativas} | ${celula(r.local || '?')} | ${celula(r.mensagem || '?')} | ${l.cara} |`);
    linhas.push(comando('warning', 'Teste repetido', `${r.teste}: ${l.final}; a 1ª caiu${r.local ? ` em ${r.local}` : ''} (${l.cara}): ${r.mensagem || '?'}`));
  }
  const vermelhos = [];
  // Sem a trava conferida, falha fechado: o verde com repetição só sai depois de o stdout do app ser lido.
  if (erroTrava || trava === undefined) vermelhos.push(`a guarda da trava do app não rodou: ${erroTrava || 'o stdout do app não foi lido'}`);
  else if (trava) vermelhos.push(`trava do app no stdout dele, e não da VM: "${trava}"`);
  if (peloXcresult.repetidos.length >= 2) vermelhos.push(`${peloXcresult.repetidos.length} testes precisaram de repetição no job: não é uma queda isolada da VM`);
  const resumo = [...tabela, '', ...(vermelhos.length ? vermelhos.map(v => `**Vermelho:** ${v}.`) : ['Uma repetição, sem trava do app: o job segue verde.'])];
  return { ...saida(vermelhos.length ? 1 : 0, [...linhas, ...tabela, ...vermelhos.map(erro)], resumo, true),
    conferirTrava: trava === undefined && !erroTrava };
}

/** A árvore dos testes do xcresult, pelo xcresulttool. */
export function lerArvore(xcresult) {
  if (!existsSync(xcresult)) return { erro: `${xcresult} não existe` };
  try {
    return { arvore: JSON.parse(execFileSync('xcrun', ['xcresulttool', 'get', 'test-results', 'tests', '--path', xcresult],
      { encoding: 'utf8', maxBuffer: 256 << 20, stdio: ['ignore', 'pipe', 'pipe'] })) };
  } catch (e) {
    return { erro: String(e.stderr || e.message).trim().split('\n')[0] };
  }
}

/** A 1ª linha de trava do app nos stdouts do app que o xcresult guarda (`StandardOutputAndStandardError-<bundle>.txt`, com
    todos os processos do job; pode passar de 250 MB, por isso linha a linha). */
export async function procurarTrava(xcresult) {
  const pasta = mkdtempSync(join(tmpdir(), 'testes-repetidos-'));
  try {
    execFileSync('xcrun', ['xcresulttool', 'export', 'diagnostics', '--path', xcresult, '--output-path', pasta],
      { encoding: 'utf8', maxBuffer: 16 << 20, stdio: ['ignore', 'ignore', 'pipe'] });
    const stdouts = [];
    const anda = d => { for (const nome of readdirSync(d)) {
      const caminho = join(d, nome);
      if (statSync(caminho).isDirectory()) anda(caminho);
      else if (/^StandardOutputAndStandardError-.+\.txt$/.test(nome)) stdouts.push(caminho);
    } };
    anda(pasta);
    if (!stdouts.length) return { erro: 'o xcresult não traz o stdout do app (StandardOutputAndStandardError-<bundle>.txt)' };
    for (const arquivo of stdouts) {
      const linhas = createInterface({ input: createReadStream(arquivo), crlfDelay: Infinity });
      for await (const linha of linhas) if (TRAVA_DO_APP.test(linha)) { linhas.close(); return { trava: linha.trim().slice(0, 200) }; }
    }
    return { trava: null };
  } catch (e) {
    return { erro: `o export diagnostics falhou: ${String(e.stderr || e.message).trim().split('\n')[0]}` };
  } finally {
    rmSync(pasta, { recursive: true, force: true });
  }
}

/** O passo inteiro: lê, decide, escreve. Devolve o código de saída. */
export async function rodar(caminhoDoLog, xcresult, ambiente = process.env) {
  let log = null;
  try { log = readFileSync(caminhoDoLog, 'utf8'); } catch {}
  const { arvore, erro: erroArvore } = log == null ? {} : lerArvore(xcresult);
  let v = veredito({ log, arvore, erroArvore, job: ambiente.GITHUB_JOB });
  // O stdout do app só é lido quando houve repetição: é ela que pode esconder um defeito do app.
  if (v.conferirTrava) {
    const { trava = null, erro: erroTrava } = await procurarTrava(xcresult);
    v = veredito({ log, arvore, erroArvore, trava, erroTrava, job: ambiente.GITHUB_JOB });
  }
  console.log(v.linhas.join('\n'));
  if (ambiente.GITHUB_OUTPUT) appendFileSync(ambiente.GITHUB_OUTPUT, `repetiu=${v.repetiu}\n`);
  if (ambiente.GITHUB_STEP_SUMMARY) appendFileSync(ambiente.GITHUB_STEP_SUMMARY, v.resumo);
  return v.codigo;
}

if (process.argv[1] === fileURLToPath(import.meta.url)) {
  const [caminhoDoLog, xcresult] = process.argv.slice(2);
  if (!caminhoDoLog || !xcresult) {
    console.error('uso: node scripts/testes-repetidos.mjs <log do xcodebuild test> <resultado.xcresult>');
    process.exit(2);
  }
  process.exitCode = await rodar(caminhoDoLog, xcresult);
}
