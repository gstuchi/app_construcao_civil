import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, existsSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { TRAVA_DO_APP, caraDeVM, repetidosNoLog, repetidosNoXcresult, veredito } from '../scripts/testes-repetidos.mjs';
import { ARVORE_RUNNER, FALHA_DO_RUNNER, LOG_RUNNER } from './helpers/runner-nao-inicializou.mjs';

/* O passo dos testes repetidos do app-etapa3-b (decisão do Giovani, 02/12/2026): o xcodebuild repete uma vez o teste que
   cai, e o passo não deixa um verde com repetição sem rastro. Sem Xcode: a árvore e o stdout do app vêm de um xcrun falso. */
const raiz = join(dirname(fileURLToPath(import.meta.url)), '..');
const script = join(raiz, 'scripts', 'testes-repetidos.mjs');

// O log e a árvore da prova P1b no Mac (02/12, iOS 26.5): o app congelado 120 s na 1ª tentativa, que cai com a mensagem da
// queda do #141 t4; a 2ª passa. A árvore é a do `xcresulttool get test-results tests`, como saiu, com o caminho da CI.
const ARRASTAR = "Test Case '-[CusttaUITests.DetalheDoTopicoUITests testArrastarOUltimoGastoDesceAFolha]'";
const LOG_P1B = [
  "Test Suite 'Selected tests' started at 2026-12-02 01:03:36.390.",
  `${ARRASTAR} started (Iteration 1 of 2).`,
  '    t =     0.02s     Launch br.com.custta.app',
  '/Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/CusttaUITests/DetalheDoTopicoUITests.swift:23: error: ' +
    '-[CusttaUITests.DetalheDoTopicoUITests testArrastarOUltimoGastoDesceAFolha] : Failed to get matching snapshots: Timed out while evaluating UI query.',
  `${ARRASTAR} failed (135.214 seconds).`,
  `${ARRASTAR} started (Iteration 2 of 2).`,
  `${ARRASTAR} passed (23.119 seconds).`,
  '** TEST SUCCEEDED **',
].join('\n');
const ARVORE_P1B = '{"testNodes":[{"children":[{"children":[{"children":[{"children":[{"children":[{"name":"Failed to get matching snapshots: Timed out while evaluating UI query.","nodeType":"Failure Message","sourceLocation":{"filePath":"/Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/CusttaUITests/DetalheDoTopicoUITests.swift","lineNumber":23}}],"duration":"2m 15s","durationInSeconds":135.214222073555,"name":"First Run","nodeIdentifier":"1","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha?i=1","nodeType":"Repetition","result":"Failed"},{"duration":"23s","durationInSeconds":23.118746995925903,"name":"Retry 1","nodeIdentifier":"2","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha?i=2","nodeType":"Repetition","result":"Passed"}],"details":"⚠️ Passed after 1 retry","duration":"1m 19s","durationInSeconds":79.16648453474045,"name":"testArrastarOUltimoGastoDesceAFolha()","nodeIdentifier":"DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha()","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha","nodeType":"Test Case","result":"Passed"}],"name":"DetalheDoTopicoUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/DetalheDoTopicoUITests","nodeType":"Test Suite","result":"Passed"}],"name":"CusttaUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests","nodeType":"UI test bundle","result":"Passed"}],"name":"Custta","nodeType":"Test Plan","result":"Passed"}]}';

// Logs e árvores no mesmo formato, para os outros casos.
const inicio = (classe, metodo, n) => `Test Case '-[CusttaUITests.${classe} ${metodo}]' started (Iteration ${n} of 2).`;
const logDe = (...inicios) => inicios.map(([classe, metodo, n]) => inicio(classe, metodo, n)).join('\n') + '\n';
const queda = (mensagem, arquivo = 'GastoUITests.swift', linha = 40) =>
  ({ name: mensagem, nodeType: 'Failure Message', sourceLocation: { filePath: `/Users/runner/work/x/x/app-ios/CusttaUITests/${arquivo}`, lineNumber: linha } });
const tentativa = (nome, resultado, duracao, quedas = []) => ({ children: quedas, duration: duracao, name: nome, nodeType: 'Repetition', result: resultado });
const caso = (metodo, resultado, tentativas = []) => ({ children: tentativas, name: `${metodo}()`, nodeType: 'Test Case', result: resultado });
const suite = (nome, ...casos) => ({ children: casos, name: nome, nodeType: 'Test Suite' });
const arvoreDe = (...suites) => ({ testNodes: [{ name: 'Custta', nodeType: 'Test Plan', children: [{ name: 'CusttaUITests', nodeType: 'UI test bundle', children: suites }] }] });
const BUSCA = 'Failed to get matching snapshots: Timed out while evaluating UI query.';
const ASSERCAO = 'XCTAssertTrue failed - o segundo igual avisa';
const PIX = ['GastoUITests', 'testLancarNoPixAcendeALinhaNova'];
const CARTAO = ['GastoUITests', 'testLancarNoCartaoEm10xVaiParaOAVencer'];
const repetido = (metodo, mensagem = BUSCA, segunda = 'Passed') =>
  caso(metodo, segunda, [tentativa('First Run', 'Failed', '2m 15s', [queda(mensagem)]), tentativa('Retry 1', segunda, '23s', segunda === 'Failed' ? [queda(mensagem)] : [])]);

test('o log: o mesmo teste começando duas vezes é a repetição, com o sufixo da tentativa ou sem ele', () => {
  assert.deepEqual(repetidosNoLog(LOG_P1B), { rodaram: 1, repetidos: ['DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha'] });
  // Um Xcode que escrevesse o começo sem "(Iteration …)" não esconde a repetição.
  assert.deepEqual(repetidosNoLog(LOG_P1B.replace(/ \(Iteration \d of \d\)/g, '')).repetidos, ['DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha']);
  // A linha do erro cita o teste, mas não é um começo; o teste que passa de primeira começa uma vez.
  assert.deepEqual(repetidosNoLog(logDe([...PIX, 1], [...CARTAO, 1])), { rodaram: 2, repetidos: [] });
  assert.deepEqual(repetidosNoLog(logDe([...PIX, 1], [...PIX, 2], [...CARTAO, 1], [...CARTAO, 2])).repetidos,
    ['GastoUITests/testLancarNoCartaoEm10xVaiParaOAVencer', 'GastoUITests/testLancarNoPixAcendeALinhaNova']);
  assert.deepEqual(repetidosNoLog(''), { rodaram: 0, repetidos: [] });
});

test('o xcresult: o caso com duas tentativas, cada uma com a duração, e onde e com que mensagem a 1ª caiu', () => {
  assert.deepEqual(repetidosNoXcresult(JSON.parse(ARVORE_P1B)), { rodaram: 1, repetidos: [{
    teste: 'DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha', final: 'Passed',
    tentativas: [{ resultado: 'Failed', duracao: '2m 15s' }, { resultado: 'Passed', duracao: '23s' }],
    mensagem: BUSCA, local: 'DetalheDoTopicoUITests.swift:23' }] });
  // Quem passa de primeira não tem tentativas na árvore (P1, no Mac).
  assert.deepEqual(repetidosNoXcresult(arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed'), caso(CARTAO[1], 'Failed', [])))), { rodaram: 2, repetidos: [] });
  assert.deepEqual(repetidosNoXcresult({}), { rodaram: 0, repetidos: [] });
});

test('a cara da queda: as três assinaturas de VM da decisão; o resto, até o toque perdido, espera o diagnóstico', () => {
  // As mensagens das quedas do app-etapa3-b na CI (#130, #131, #141).
  assert.equal(caraDeVM(BUSCA), 'busca acima de 30 s');
  assert.equal(caraDeVM('Failed to launch <XCUIApplicationImpl: 0x10601f280 br.com.custta.app at /Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/build/Build/Products/Debug-iphonesimulator/Custta.app>'), 'Failed to launch');
  assert.equal(caraDeVM('Failed to get background assertion for target app with pid 0: No failure details provided'), 'background assertion');
  for (const mensagem of [ASSERCAO, 'XCTAssertEqual failed: ("XCTWaiterResult(rawValue: 2)") is not equal to ("XCTWaiterResult(rawValue: 1)")',
    'Failed to tap "apagar-g012" Button: No matches found for Elements matching predicate \'"apagar-g012" IN identifiers\' from input {(',
    'Failed to get matching snapshot: No matches found for Elements matching predicate \'"salvarGasto" IN identifiers\' from input {(',
    'Failed to terminate br.com.custta.app:16472: Failed to terminate br.com.custta.app:0', '', undefined])
    assert.equal(caraDeVM(mensagem), null, String(mensagem));
});

test('a trava do app: as duas linhas que o agente do XCTest escreve no stdout do app com a thread principal presa', () => {
  // Do stdout do app na sonda do #131 (27/11, a trava das LazyVStack), e as linhas de todo dia, que não contam.
  for (const linha of ['2026-11-27 21:37:02.268498+0000 Custta[15183:48747] [Default] XCTPerformOnMainRunLoop[not MT]: MT did not respond in time (lost the race to the busy flag)',
    '2026-11-27 21:37:02.269473+0000 Custta[15183:48747] [Default] XCTAS Error: Error Domain=com.apple.dt.xctest.automation-support.error Code=6 "Unable to perform work on main run loop, process main thread busy for 30.0s"'])
    assert.match(linha, TRAVA_DO_APP);
  for (const linha of ['Custta[19723:59396] [Default] Sending main run loop idle reply', 'Custta[1:2] [Default] XCTPerformOnMainRunLoop[not MT]: waiting with 30.00s responsiveness timeout',
    'Custta[1:2] [Default] XCTPerformOnMainRunLoop[MT]: inside CFRunLoopPerform', 'o servidor did not respond'])
    assert.doesNotMatch(linha, TRAVA_DO_APP);
});

const comLog = (log, arvore, extra = {}) => veredito({ log, arvore, job: 'app-etapa3-b', ...extra });

test('sem repetição, o passo é verde e o xcresult não sobe', () => {
  const v = comLog(logDe([...PIX, 1], [...CARTAO, 1]), arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed'), caso(CARTAO[1], 'Passed'))));
  assert.equal(v.codigo, 0);
  assert.equal(v.repetiu, false);
  assert.equal(v.conferirTrava, undefined, 'sem repetição, o stdout do app nem é lido');
  assert.equal(v.resumo, '### Testes repetidos (app-etapa3-b)\n\nNenhum, em 2 testes.\n');
});

test('uma repetição com cara de VM e sem trava do app: verde, com aviso, tabela e o xcresult no artefato', () => {
  const v = comLog(LOG_P1B, JSON.parse(ARVORE_P1B), { trava: null });
  assert.equal(v.codigo, 0);
  assert.equal(v.repetiu, true);
  assert.equal(v.conferirTrava, false);
  assert.equal(v.linhas[0], '::warning title=Teste repetido::DetalheDoTopicoUITests/testArrastarOUltimoGastoDesceAFolha: passou na 2ª tentativa; ' +
    `a 1ª caiu em DetalheDoTopicoUITests.swift:23 (cara de VM: busca acima de 30 s): ${BUSCA}`);
  assert.match(v.resumo, /\| `DetalheDoTopicoUITests\/testArrastarOUltimoGastoDesceAFolha` \| passou na 2ª tentativa \| 1ª caiu \(2m 15s\); 2ª passou \(23s\) \| DetalheDoTopicoUITests\.swift:23 \| Failed to get matching snapshots: Timed out while evaluating UI query\. \| cara de VM: busca acima de 30 s \|/);
  assert.match(v.resumo, /Uma repetição, sem trava do app: o job segue verde\.\n$/);
  assert.ok(!v.linhas.some(l => l.startsWith('::error')));
});

test('a 1ª tentativa caída numa asserção também passa, mas a tabela diz que o merge espera o diagnóstico', () => {
  const v = comLog(logDe([...PIX, 1], [...PIX, 2]), arvoreDe(suite('GastoUITests', repetido(PIX[1], ASSERCAO))), { trava: null });
  assert.equal(v.codigo, 0);
  assert.match(v.linhas[0], /^::warning title=Teste repetido::GastoUITests\/testLancarNoPixAcendeALinhaNova: passou na 2ª tentativa; a 1ª caiu em GastoUITests\.swift:40 \(asserção ou outra: o merge espera o diagnóstico\)/);
});

test('sem a trava conferida, a repetição falha fechado e pede a leitura do stdout do app', () => {
  const v = comLog(LOG_P1B, JSON.parse(ARVORE_P1B));
  assert.equal(v.codigo, 1);
  assert.equal(v.conferirTrava, true);
  assert.ok(v.linhas.includes('::error title=Testes repetidos::a guarda da trava do app não rodou: o stdout do app não foi lido'));
});

test('vermelho: trava do app no stdout dele, ou o stdout fora do xcresult', () => {
  const trava = '2026-11-27 21:37:02.268498+0000 Custta[15183:48747] [Default] XCTPerformOnMainRunLoop[not MT]: MT did not respond in time (lost the race to the busy flag)';
  const comTrava = comLog(LOG_P1B, JSON.parse(ARVORE_P1B), { trava });
  assert.equal(comTrava.codigo, 1);
  assert.ok(comTrava.linhas.includes(`::error title=Testes repetidos::trava do app no stdout dele, e não da VM: "${trava}"`));
  assert.match(comTrava.resumo, /\*\*Vermelho:\*\* trava do app no stdout dele/);
  const semStdout = comLog(LOG_P1B, JSON.parse(ARVORE_P1B), { trava: null, erroTrava: 'o xcresult não traz o stdout do app' });
  assert.equal(semStdout.codigo, 1);
  assert.equal(semStdout.repetiu, true, 'o xcresult sobe mesmo assim');
});

test('vermelho: dois testes repetidos no job, mesmo os dois passando na 2ª', () => {
  const v = comLog(logDe([...CARTAO, 1], [...CARTAO, 2], [...PIX, 1], [...PIX, 2]),
    arvoreDe(suite('GastoUITests', repetido(CARTAO[1]), repetido(PIX[1]))), { trava: null });
  assert.equal(v.codigo, 1);
  assert.equal(v.linhas.filter(l => l.startsWith('::warning')).length, 2);
  assert.ok(v.linhas.includes('::error title=Testes repetidos::2 testes precisaram de repetição no job: não é uma queda isolada da VM'));
});

test('dois repetidos cujos nomes ordenam diferente por código e por idioma: a tabela, os dois avisos e o vermelho certo', () => {
  // Um par real (do AfazeresUITests, posto no Gasto): pelo localeCompare, "testObra…" vem antes; pelo código dos caracteres,
  // "testOMais…". Os dois detectores têm de ordenar do mesmo jeito, senão o passo acusa uma discordância que não existe.
  const OBRA = ['GastoUITests', 'testObraApagadaEmOutroAparelhoVoltaParaObras'];
  const OMAIS = ['GastoUITests', 'testOMaisDaCapsulaLancaGastoNaObra'];
  const log = logDe([...OBRA, 1], [...OBRA, 2], [...OMAIS, 1], [...OMAIS, 2]);
  const arvore = arvoreDe(suite('GastoUITests', repetido(OBRA[1]), repetido(OMAIS[1])));
  assert.deepEqual(repetidosNoXcresult(arvore).repetidos.map(r => r.teste), repetidosNoLog(log).repetidos);
  const v = comLog(log, arvore, { trava: null });
  assert.equal(v.codigo, 1);
  assert.deepEqual(v.linhas.filter(l => l.startsWith('::warning')).map(l => l.split('::')[2].split(':')[0]), [OMAIS.join('/'), OBRA.join('/')]);
  assert.ok(v.linhas.includes('::error title=Testes repetidos::2 testes precisaram de repetição no job: não é uma queda isolada da VM'));
  assert.ok(!v.linhas.some(l => /discordam/.test(l)), v.linhas.join('\n'));
  assert.match(v.resumo, /\| `GastoUITests\/testOMaisDaCapsulaLancaGastoNaObra` \| passou na 2ª tentativa \|/);
  assert.match(v.resumo, /\| `GastoUITests\/testObraApagadaEmOutroAparelhoVoltaParaObras` \| passou na 2ª tentativa \|/);
});

test('caiu nas duas tentativas: o xcodebuild já reprova o job, e a tabela diz que é a mesma cena 2x', () => {
  const v = comLog(logDe([...PIX, 1], [...PIX, 2]), arvoreDe(suite('GastoUITests', repetido(PIX[1], ASSERCAO, 'Failed'))), { trava: null });
  assert.equal(v.codigo, 0);
  assert.match(v.resumo, /\| caiu nas duas tentativas \(mesma cena 2x\) \| 1ª caiu \(2m 15s\); 2ª caiu \(23s\) \|/);
});

test('vermelho: os dois detectores discordam, nos repetidos ou no número de testes', () => {
  const doisNaArvore = arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed'), repetido(CARTAO[1])));
  const discorda = comLog(logDe([...PIX, 1], [...CARTAO, 1]), doisNaArvore, { trava: null });
  assert.equal(discorda.codigo, 1);
  assert.equal(discorda.repetiu, true, 'o xcresult sobe');
  assert.match(discorda.linhas[0], /^::error title=Testes repetidos::os dois detectores discordam: o log mostra \[\], e o xcresult, \[GastoUITests\/testLancarNoCartaoEm10xVaiParaOAVencer\]$/);
  assert.equal(comLog(logDe([...PIX, 1], [...PIX, 2]), arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed'))), { trava: null }).codigo, 1);
  // Um leitor que não entende o formato do Xcode da vez: some na contagem, mesmo sem repetição nenhuma.
  const semLog = comLog('Test Case com outro formato\n', arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed'))));
  assert.equal(semLog.codigo, 1);
  assert.match(semLog.linhas[0], /o log mostra 0 teste\(s\), e o xcresult, 1: um dos leitores não entende o formato deste Xcode/);
  assert.equal(comLog(logDe([...PIX, 1]), { outraChave: [] }).codigo, 1);
});

test('vermelho: o runner que não inicializou é nomeado, em vez de culpar os leitores (o #157 t1, no job auditoria)', () => {
  // No app-etapa3-b a falha não apareceu: a amostra é a do job auditoria, com o mesmo Xcode e o mesmo runner.
  const v = comLog(LOG_RUNNER, JSON.parse(ARVORE_RUNNER));
  assert.equal(v.codigo, 1);
  assert.equal(v.repetiu, false);
  assert.deepEqual(v.linhas, [`::error title=Testes repetidos::o runner dos testes não inicializou: ${FALHA_DO_RUNNER}`]);
  assert.equal(v.resumo, `### Testes repetidos (app-etapa3-b)\n\nO runner dos testes não inicializou: ${FALHA_DO_RUNNER}.\n`);
});

test('a falha de sistema de outra forma segue no vermelho dos leitores', () => {
  const leitores = '::error title=Testes repetidos::o log mostra 0 teste(s), e o xcresult, 1: um dos leitores não entende o formato deste Xcode';
  // Só a do runner que não inicializou foi vista na CI: outro texto na suíte "System Failures" fica como era.
  const outra = comLog(LOG_RUNNER, JSON.parse(ARVORE_RUNNER.replace('The test runner failed to initialize for UI testing.',
    'Early unexpected exit, operation never finished bootstrapping.')));
  assert.equal(outra.codigo, 1);
  assert.deepEqual(outra.linhas, [leitores]);
  // O mesmo texto num caso de fora da suíte "System Failures", como um teste comum, também fica como era.
  const foraDaSuite = comLog(LOG_RUNNER, JSON.parse(ARVORE_RUNNER.replace('"name":"System Failures"', '"name":"GastoUITests"')));
  assert.equal(foraDaSuite.codigo, 1);
  assert.deepEqual(foraDaSuite.linhas, [leitores]);
});

test('falha fechado: o log ilegível, e o xcresult ilegível depois de algum teste rodar; sem teste nenhum, nada a conferir', () => {
  const semLog = veredito({ log: null, arvore: JSON.parse(ARVORE_P1B), job: 'app-etapa3-b' });
  assert.equal(semLog.codigo, 1);
  assert.match(semLog.linhas[0], /^::error title=Testes repetidos::o log do xcodebuild não se leu/);
  const semArvore = comLog(LOG_P1B, undefined, { erroArvore: 'Error: falso' });
  assert.equal(semArvore.codigo, 1);
  assert.equal(semArvore.repetiu, true, 'o log já mostrou a repetição: o xcresult sobe');
  assert.match(semArvore.linhas[0], /o log mostra 1 teste\(s\), e o xcresult não se leu: Error: falso$/);
  const nadaRodou = comLog("Testing failed:\n\tCannot find 'x' in scope\n** TEST FAILED **\n", undefined, { erroArvore: 'sem testes' });
  assert.equal(nadaRodou.codigo, 0);
  assert.equal(nadaRodou.repetiu, false);
  assert.deepEqual(nadaRodou.linhas, ['Nenhum teste rodou: o xcodebuild parou antes do 1º teste.']);
});

test('vermelho: o xcodebuild verde sem teste nenhum no log, como um formato que os dois leitores não entendem', () => {
  const erro = '::error title=Testes repetidos::o xcodebuild passou, e o log não mostra teste nenhum: um leitor fora do formato do Xcode deixaria uma repetição passar sem rastro';
  // O fim do `xcodebuild test` da CI e o do `test-without-building`; com a árvore vazia (os dois leitores em zero) e sem ela.
  for (const fim of ['** TEST SUCCEEDED **', '** TEST EXECUTE SUCCEEDED **'])
    for (const [arvore, extra] of [[{ testNodes: [] }, {}], [undefined, { erroArvore: 'sem testes' }]]) {
      const v = comLog(`Test Suite 'Selected tests' started.\n${fim}\n`, arvore, extra);
      assert.equal(v.codigo, 1, fim);
      assert.deepEqual(v.linhas, [erro], fim);
    }
  // Com teste no log, o fim verde é o de sempre.
  assert.equal(comLog(`${logDe([...PIX, 1])}** TEST SUCCEEDED **\n`, arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed')))).codigo, 0);
});

test('os comandos do GitHub saem numa linha só', () => {
  const mensagem = 'Failed to tap "x": No matches found from input {(\n    Application, 0x1, pid: 1 %\n)}';
  const v = comLog(logDe([...PIX, 1], [...PIX, 2]), arvoreDe(suite('GastoUITests', repetido(PIX[1], mensagem))), { trava: null });
  const aviso = v.linhas.find(l => l.startsWith('::warning'));
  assert.ok(!/[\r\n]/.test(aviso), aviso);
  assert.match(aviso, /input \{\(%0A    Application, 0x1, pid: 1 %25%0A\)\}$/);
  assert.match(v.resumo, /\| Failed to tap "x": No matches found from input \{\( Application, 0x1, pid: 1 % \)\} \|/, 'na tabela, sem quebra de linha');
});

/* A linha de comando, com um xcrun falso no PATH: `xcresulttool get test-results tests` devolve a árvore de XCRUN_ARVORE
   (sem ela, falha), e `export diagnostics` grava o stdout do app de XCRUN_STDOUT (sem ela, nenhum; com XCRUN_EXPORT_FALHA,
   falha); cada chamada fica em XCRUN_CHAMADAS. */
const XCRUN_FALSO = `#!/usr/bin/env node
const fs = require('fs'), path = require('path');
const a = process.argv.slice(2);
fs.appendFileSync(process.env.XCRUN_CHAMADAS, a.slice(0, 3).join(' ') + '\\n');
if (a[0] !== 'xcresulttool') process.exit(64);
if (a[1] === 'get') {
  if (!process.env.XCRUN_ARVORE) { process.stderr.write('Error: o xcresult não abre\\n'); process.exit(1); }
  process.stdout.write(fs.readFileSync(process.env.XCRUN_ARVORE));
} else if (a[1] === 'export') {
  if (process.env.XCRUN_EXPORT_FALHA) { process.stderr.write('Error: o export falhou\\n'); process.exit(1); }
  const pasta = path.join(a[a.indexOf('--output-path') + 1], '0_Test_iPhone 17 Pro_Diagnostics', 'CusttaUITests-1', 'CusttaUITests-2');
  fs.mkdirSync(pasta, { recursive: true });
  fs.writeFileSync(path.join(pasta, 'StandardOutputAndStandardError.txt'), 'o runner: MT did not respond in time\\n');
  if (process.env.XCRUN_STDOUT) fs.writeFileSync(path.join(pasta, 'StandardOutputAndStandardError-br.com.custta.app.txt'), fs.readFileSync(process.env.XCRUN_STDOUT));
}
`;

function passo({ log = LOG_P1B, arvore = ARVORE_P1B, stdout, xcresult = true, exportFalha = false } = {}) {
  const pasta = mkdtempSync(join(tmpdir(), 'testes-repetidos-teste-'));
  writeFileSync(join(pasta, 'xcrun'), XCRUN_FALSO);
  chmodSync(join(pasta, 'xcrun'), 0o755);
  const arquivo = (nome, texto) => { if (texto == null) return ''; writeFileSync(join(pasta, nome), texto); return join(pasta, nome); };
  const caminhoDoLog = arquivo('testes-etapa3-b.log', log);
  const resultado = join(pasta, 'testes-etapa3-b.xcresult');
  if (xcresult) writeFileSync(resultado, '');
  const env = { ...process.env, PATH: `${pasta}:${process.env.PATH}`, GITHUB_JOB: 'app-etapa3-b',
    GITHUB_OUTPUT: join(pasta, 'saida'), GITHUB_STEP_SUMMARY: join(pasta, 'resumo'), XCRUN_CHAMADAS: join(pasta, 'chamadas'),
    XCRUN_ARVORE: arquivo('arvore.json', arvore), XCRUN_STDOUT: arquivo('stdout.txt', stdout), XCRUN_EXPORT_FALHA: exportFalha ? '1' : '' };
  const r = spawnSync(process.execPath, [script, caminhoDoLog || join(pasta, 'sem-log'), resultado], { env, encoding: 'utf8' });
  const ler = nome => existsSync(join(pasta, nome)) ? readFileSync(join(pasta, nome), 'utf8') : '';
  return { codigo: r.status, dito: r.stdout + r.stderr, saida: ler('saida'), resumo: ler('resumo'), chamadas: ler('chamadas') };
}

test('a linha de comando: um verde com repetição grava repetiu=true, avisa e põe a tabela no resumo do job', () => {
  const r = passo({ stdout: 'process ID 1\nCustta[1:2] [Default] Sending main run loop idle reply\n' });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.saida, 'repetiu=true\n');
  assert.match(r.dito, /^::warning title=Teste repetido::DetalheDoTopicoUITests\/testArrastarOUltimoGastoDesceAFolha: passou na 2ª tentativa/m);
  assert.match(r.resumo, /^### Testes repetidos \(app-etapa3-b\)\n\n\| teste \| final \|/);
  assert.equal(r.chamadas, 'xcresulttool get test-results\nxcresulttool export diagnostics\n');
});

test('a linha de comando: sem repetição, verde, repetiu=false, e o stdout do app nem é lido', () => {
  const r = passo({ log: logDe([...PIX, 1]), arvore: JSON.stringify(arvoreDe(suite('GastoUITests', caso(PIX[1], 'Passed')))) });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.saida, 'repetiu=false\n');
  assert.equal(r.dito, 'Nenhum teste repetido, em 1 teste.\n');
  assert.equal(r.chamadas, 'xcresulttool get test-results\n', 'a árvore é lida em todo job, para o leitor ser posto à prova já no 1º run');
});

test('a linha de comando falha fechado: trava do app, stdout ausente, xcresult ilegível, log ausente', () => {
  const comTrava = passo({ stdout: 'process ID 7\nCustta[7:8] [Default] XCTAS Error: Unable to perform work on main run loop, process main thread busy for 30.0s\n' });
  assert.equal(comTrava.codigo, 1);
  assert.equal(comTrava.saida, 'repetiu=true\n');
  assert.match(comTrava.dito, /^::error title=Testes repetidos::trava do app no stdout dele, e não da VM: "Custta\[7:8\] \[Default\] XCTAS Error: Unable to perform work on main run loop, process main thread busy for 30\.0s"$/m);
  // O stdout do runner (o arquivo sem o bundle) não conta: a trava é a do app.
  const semStdout = passo({});
  assert.equal(semStdout.codigo, 1);
  assert.match(semStdout.dito, /a guarda da trava do app não rodou: o xcresult não traz o stdout do app/);
  const semArvore = passo({ arvore: null });
  assert.equal(semArvore.codigo, 1);
  assert.match(semArvore.dito, /o xcresult não se leu: Error: o xcresult não abre/);
  const semXcresult = passo({ xcresult: false });
  assert.equal(semXcresult.codigo, 1);
  assert.match(semXcresult.dito, /testes-etapa3-b\.xcresult não existe/);
  const semLog = passo({ log: null });
  assert.equal(semLog.codigo, 1);
  assert.equal(semLog.chamadas, '', 'sem log, nada mais é lido');
  assert.equal(spawnSync(process.execPath, [script], { encoding: 'utf8' }).status, 2, 'sem argumentos, o uso');
});

test('a linha de comando falha fechado quando o export diagnostics falha: a trava não foi conferida', () => {
  const r = passo({ stdout: 'process ID 1\nCustta[1:2] [Default] Sending main run loop idle reply\n', exportFalha: true });
  assert.equal(r.codigo, 1, r.dito);
  assert.equal(r.saida, 'repetiu=true\n');
  assert.match(r.dito, /^::error title=Testes repetidos::a guarda da trava do app não rodou: o export diagnostics falhou: Error: o export falhou$/m);
  assert.equal(r.chamadas, 'xcresulttool get test-results\nxcresulttool export diagnostics\n');
});

test('a linha de comando: o runner que não inicializou, como o passo o veria na CI, sai vermelho e com o nome dele', () => {
  const r = passo({ log: LOG_RUNNER, arvore: ARVORE_RUNNER });
  assert.equal(r.codigo, 1, r.dito);
  assert.equal(r.dito, `::error title=Testes repetidos::o runner dos testes não inicializou: ${FALHA_DO_RUNNER}\n`);
  assert.equal(r.saida, 'repetiu=false\n');
  assert.match(r.resumo, /\nO runner dos testes não inicializou: CusttaUITests-Runner \(254\) encountered an error \(/);
  assert.equal(r.chamadas, 'xcresulttool get test-results\n', 'sem repetição, o stdout do app nem é procurado');
});
