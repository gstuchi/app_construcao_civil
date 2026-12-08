import { test } from 'node:test';
import assert from 'node:assert/strict';
import { spawnSync } from 'node:child_process';
import { chmodSync, existsSync, mkdirSync, mkdtempSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { dirname, join } from 'node:path';
import { fileURLToPath } from 'node:url';
import { caraDaQueda, conferir, executadosNoResumo, quemCaiu, testesNoLog, testesNoXcresult } from '../scripts/testes-refeitos.mjs';

/* Os testes refeitos no fim do job auditoria (decisão do Giovani, 04/12/2026): quando o 1º xcodebuild cai com teste caído,
   um 2º xcodebuild, no mesmo passo, roda de novo só os que caíram. Sem Xcode: a árvore e o stdout do app vêm de um xcrun
   falso, e o passo do app-ios.yml roda num bash com um xcodebuild falso. */
const raiz = join(dirname(fileURLToPath(import.meta.url)), '..');
const script = join(raiz, 'scripts', 'testes-refeitos.mjs');

// O log e a árvore do job auditoria do #152 (run 47401591001, t2, 04/12, Xcode 26.6 da CI), recortados nos 2 testes que
// caíram com -56 no começo frio, no 3º e na leitura. O log é o do job sem o carimbo de hora do GitHub, como o tee o grava; a
// árvore é a do `xcresulttool get test-results tests`, como saiu, sem os outros 15 casos e sem os aparelhos. O resumo final do
// XCTest conta os 4 do recorte (no job, "Executed 19 tests", em 3135,279 s).
const QUEDA_56 = 'failed: caught error: "Error Domain=com.apple.xcode.xctest.accessibilityAudit Code=-56 "Audit failed to complete in time" UserInfo={NSLocalizedDescription=Audit failed to complete in time}"';
const caso = (classe, metodo) => `Test Case '-[CusttaUITests.${classe} ${metodo}]'`;
const erro56 = metodo => '/Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/CusttaUITests/SegundaLeituraDaAuditoria.swift:66: ' +
  `error: -[CusttaUITests.AuditoriaUITests ${metodo}] : ${QUEDA_56}`;
const ACOES = ['AuditoriaUITests', 'testAcoesDaFaseNoMaiorTamanho'];
const AJUSTES = ['AuditoriaUITests', 'testAjustesNoMaiorTamanho'];
const APAGAR = ['AuditoriaUITests', 'testAPagarNoMaiorTamanho'];
const LEITURA = ['LeituraNoVidroUITests', 'testLeituraDaFolhaDoGasto'];
const LOG_T2 = [
  "Test Suite 'Selected tests' started at 2026-12-04 21:26:24.101.",
  "Test Suite 'CusttaUITests.xctest' started at 2026-12-04 21:26:24.103.",
  "Test Suite 'AuditoriaUITests' started at 2026-12-04 21:26:24.103.",
  `${caso(...ACOES)} started.`,
  'auditoria | nova tentativa por -56 | obra:a1 a 2770 #1 | Audit failed to complete in time',
  erro56(ACOES[1]),
  `${caso(...ACOES)} failed (115.580 seconds).`,
  `${caso(...AJUSTES)} started.`,
  erro56(AJUSTES[1]),
  `${caso(...AJUSTES)} failed (125.654 seconds).`,
  `${caso(...APAGAR)} started.`,
  `${caso(...APAGAR)} passed (64.630 seconds).`,
  "Test Suite 'AuditoriaUITests' failed at 2026-12-04 21:58:47.911.",
  "Test Suite 'LeituraNoVidroUITests' started at 2026-12-04 21:58:47.920.",
  `${caso(...LEITURA)} started.`,
  `${caso(...LEITURA)} passed (1191.536 seconds).`,
  "Test Suite 'LeituraNoVidroUITests' passed at 2026-12-04 22:18:39.458.",
  '\t Executed 1 test, with 0 failures (0 unexpected) in 1191.536 (1191.539) seconds',
  "Test Suite 'CusttaUITests.xctest' failed at 2026-12-04 22:18:39.459.",
  '\t Executed 4 tests, with 2 failures (2 unexpected) in 1497.400 (1497.403) seconds',
  "Test Suite 'Selected tests' failed at 2026-12-04 22:18:39.460.",
  '\t Executed 4 tests, with 2 failures (2 unexpected) in 1497.400 (1497.405) seconds',
  '2026-12-04 22:19:55.121 xcodebuild[4036:18039] [MT] IDETestOperationsObserverDebug: 3258.880 elapsed -- Testing started completed.',
  'Failing tests:',
  '',
  'Test session results, code coverage, and logs:',
  '\tAuditoriaUITests.testAcoesDaFaseNoMaiorTamanho()',
  '\t/Users/runner/work/_temp/auditoria.xcresult',
  '\tAuditoriaUITests.testAjustesNoMaiorTamanho()',
  '',
  '** TEST FAILED **',
].join('\n') + '\n';
const ARVORE_T2 = String.raw`{"testNodes":[{"children":[{"children":[{"children":[{"children":[{"name":"failed: caught error: \"Error Domain=com.apple.xcode.xctest.accessibilityAudit Code=-56 \"Audit failed to complete in time\" UserInfo={NSLocalizedDescription=Audit failed to complete in time}\"","nodeType":"Failure Message","sourceLocation":{"filePath":"/Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/CusttaUITests/SegundaLeituraDaAuditoria.swift","lineNumber":66}}],"duration":"1m 55s","durationInSeconds":115.58046805858612,"name":"testAcoesDaFaseNoMaiorTamanho()","nodeIdentifier":"AuditoriaUITests/testAcoesDaFaseNoMaiorTamanho()","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/AuditoriaUITests/testAcoesDaFaseNoMaiorTamanho","nodeType":"Test Case","result":"Failed"},{"children":[{"name":"failed: caught error: \"Error Domain=com.apple.xcode.xctest.accessibilityAudit Code=-56 \"Audit failed to complete in time\" UserInfo={NSLocalizedDescription=Audit failed to complete in time}\"","nodeType":"Failure Message","sourceLocation":{"filePath":"/Users/runner/work/app_construcao_civil/app_construcao_civil/app-ios/CusttaUITests/SegundaLeituraDaAuditoria.swift","lineNumber":66}}],"duration":"2m 5s","durationInSeconds":125.65435194969177,"name":"testAjustesNoMaiorTamanho()","nodeIdentifier":"AuditoriaUITests/testAjustesNoMaiorTamanho()","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/AuditoriaUITests/testAjustesNoMaiorTamanho","nodeType":"Test Case","result":"Failed"},{"duration":"1m 4s","durationInSeconds":64.62998902797699,"name":"testAPagarNoMaiorTamanho()","nodeIdentifier":"AuditoriaUITests/testAPagarNoMaiorTamanho()","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/AuditoriaUITests/testAPagarNoMaiorTamanho","nodeType":"Test Case","result":"Passed"}],"name":"AuditoriaUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/AuditoriaUITests","nodeType":"Test Suite","result":"Failed"},{"children":[{"duration":"19m","durationInSeconds":1191.5358819961548,"name":"testLeituraDaFolhaDoGasto()","nodeIdentifier":"LeituraNoVidroUITests/testLeituraDaFolhaDoGasto()","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/LeituraNoVidroUITests/testLeituraDaFolhaDoGasto","nodeType":"Test Case","result":"Passed"}],"name":"LeituraNoVidroUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests/LeituraNoVidroUITests","nodeType":"Test Suite","result":"Passed"}],"name":"CusttaUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests","nodeType":"UI test bundle","result":"Failed"}],"name":"Custta","nodeType":"Test Plan","result":"Failed"}]}`;
const OS_4 = ['AuditoriaUITests/testAPagarNoMaiorTamanho', 'AuditoriaUITests/testAcoesDaFaseNoMaiorTamanho', 'AuditoriaUITests/testAjustesNoMaiorTamanho',
  'LeituraNoVidroUITests/testLeituraDaFolhaDoGasto'];
const OS_2 = ['AuditoriaUITests/testAcoesDaFaseNoMaiorTamanho', 'AuditoriaUITests/testAjustesNoMaiorTamanho'];
const IDS_2 = OS_2.map(teste => `CusttaUITests/${teste}`);

// Logs e árvores no mesmo formato, para os outros casos: cada teste é [classe, método, resultado, mensagem da queda]. No log, o
// pulado sai como "skipped", como o CruzadoUITests no job app.
const logDe = (fim, ...testes) => testes.map(([classe, metodo, resultado]) =>
  `${caso(classe, metodo)} started.\n${caso(classe, metodo)} ${{ Failed: 'failed', Skipped: 'skipped' }[resultado] || 'passed'} (64.630 seconds).\n`).join('') +
  `Test Suite 'Selected tests' ${fim === 'SUCCEEDED' ? 'passed' : 'failed'} at 2026-12-04 22:18:39.460.\n` +
  `\t Executed ${testes.length} ${testes.length === 1 ? 'test' : 'tests'}, with 0 failures (0 unexpected) in 1.000 (1.001) seconds\n** TEST ${fim} **\n`;
const casoDe = ([, metodo, resultado, mensagem]) => ({
  children: mensagem ? [{ name: mensagem, nodeType: 'Failure Message',
    sourceLocation: { filePath: '/Users/runner/work/x/x/app-ios/CusttaUITests/AuditoriaUITests.swift', lineNumber: 40 } }] : [],
  duration: '1m 4s', name: `${metodo}()`, nodeType: 'Test Case', result: resultado });
function arvoreDe(...testes) {
  const suites = [];
  for (const t of testes) {
    let suite = suites.find(s => s.name === t[0]);
    if (!suite) suites.push(suite = { children: [], name: t[0], nodeType: 'Test Suite' });
    suite.children.push(casoDe(t));
  }
  return { testNodes: [{ name: 'Custta', nodeType: 'Test Plan', children: [{ name: 'CusttaUITests', nodeType: 'UI test bundle', children: suites }] }] };
}
const ASSERCAO = 'XCTAssertTrue failed - o rótulo cabe na maior letra';
const VERDES = [[...ACOES, 'Passed'], [...APAGAR, 'Passed']];
const REFEITOS = [[...ACOES, 'Passed'], [...AJUSTES, 'Passed']];
const LOG_2 = logDe('SUCCEEDED', ...REFEITOS), ARVORE_2 = arvoreDe(...REFEITOS);
const erros = v => v.linhas.filter(l => l.startsWith('::error')).join('\n');

test('o log: os testes que rodaram e os que caíram, pelas linhas "Test Case" do XCTest, no formato da CI (#152 t2)', () => {
  assert.deepEqual(testesNoLog(LOG_T2), { rodaram: OS_4, caidos: OS_2 });
  // O bloco "Failing tests:" do fim não conta: ele sai embaralhado com o stderr (o caminho do xcresult no meio da lista).
  assert.deepEqual(testesNoLog(LOG_T2.replace(/^Test Case .*$/gm, '')), { rodaram: [], caidos: [] });
  assert.deepEqual(testesNoLog(''), { rodaram: [], caidos: [] });
});

test('o xcresult: cada caso com o resultado, a duração, onde e com que mensagem caiu, e o id do -only-testing com o pacote', () => {
  const r = testesNoXcresult(JSON.parse(ARVORE_T2));
  assert.deepEqual(r.rodaram, OS_4);
  assert.deepEqual(r.caidos, [
    { teste: OS_2[0], id: IDS_2[0], resultado: 'Failed', duracao: '1m 55s', mensagem: QUEDA_56, local: 'SegundaLeituraDaAuditoria.swift:66' },
    { teste: OS_2[1], id: IDS_2[1], resultado: 'Failed', duracao: '2m 5s', mensagem: QUEDA_56, local: 'SegundaLeituraDaAuditoria.swift:66' },
  ]);
  assert.equal(r.casos.length, 4);
  assert.deepEqual(testesNoXcresult({}), { casos: [], rodaram: [], caidos: [] });
});

test('o resumo final do XCTest: o número de testes executados na suíte de cima, do último resumo dela', () => {
  assert.equal(executadosNoResumo(LOG_T2), 4);
  assert.equal(executadosNoResumo(logDe('SUCCEEDED', VERDES[0])), 1);
  assert.equal(executadosNoResumo(logDe('SUCCEEDED')), 0);
  // Com um teste pulado, o resumo traz "with 1 test skipped" antes das quedas, e o pulado conta nos executados (job app do
  // #156, run 47567613812, 05/12, com o CruzadoUITests pulado).
  assert.equal(executadosNoResumo("Test Suite 'Selected tests' passed at 2026-12-05 22:19:56.287.\n" +
    '\t Executed 103 tests, with 1 test skipped and 0 failures (0 unexpected) in 3175.983 (3176.174) seconds\n'), 103);
  // As suítes de dentro (a classe, o pacote) não contam; sem o resumo da de cima, a rodada não terminou.
  assert.equal(executadosNoResumo(LOG_T2.replace(/^Test Suite 'Selected tests' (?:passed|failed) at .*\n.*\n/m, '')), null);
  assert.equal(executadosNoResumo(''), null);
});

test('a rodada que não terminou falha fechado: sem o resumo final do XCTest, ou com outro número, um teste que não rodou passaria', () => {
  // O xcodebuild que desiste no meio ("no restart will be attempted") não deixa o resumo da suíte de cima, e os testes que
  // não rodaram não aparecem nem no log nem no xcresult: os dois concordariam, e o refeito passaria sem eles.
  const semResumo = LOG_T2.replace(/^Test Suite 'Selected tests' (?:passed|failed) at .*\n.*\n/m, '');
  const v = quemCaiu({ primeira: 'caiu', log: semResumo, arvore: JSON.parse(ARVORE_T2), trava: null });
  assert.equal(v.codigo, 1);
  assert.deepEqual(v.refazer, []);
  assert.match(erros(v), /o log do 1º xcodebuild não traz o resumo final do XCTest \("Executed N tests"\): a rodada não terminou, e um teste que não rodou passaria sem rastro/);
  const outroNumero = quemCaiu({ primeira: 'caiu', log: LOG_T2.replace(/(Selected tests' failed at .*\n\t Executed )4 tests/, '$119 tests'), arvore: JSON.parse(ARVORE_T2), trava: null });
  assert.equal(outroNumero.codigo, 1);
  assert.match(erros(outroNumero), /o resumo final do XCTest do 1º xcodebuild conta 19 testes, e 4 começaram: a rodada não terminou inteira/);
  const verde = quemCaiu({ primeira: 'passou', log: logDe('SUCCEEDED', ...VERDES).replace(/^Test Suite 'Selected tests' (?:passed|failed) at .*\n.*\n/m, ''), arvore: arvoreDe(...VERDES) });
  assert.equal(verde.codigo, 1, 'o resumo é conferido em todo job, também no verde');
  const segunda = conferir({ segunda: 'passou', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2: LOG_2.replace(/^Test Suite 'Selected tests' (?:passed|failed) at .*\n.*\n/m, ''), arvore2: ARVORE_2, trava: null });
  assert.equal(segunda.codigo, 1);
  assert.match(erros(segunda), /o log do 2º xcodebuild não traz o resumo final do XCTest/);
});

test('a cara da queda: o -56 da auditoria e as três do #149; o resto espera o diagnóstico', () => {
  assert.equal(caraDaQueda(QUEDA_56), 'auditoria sem resposta (-56)');
  assert.equal(caraDaQueda('Failed to get matching snapshots: Timed out while evaluating UI query.'), 'busca acima de 30 s');
  assert.equal(caraDaQueda(ASSERCAO), null);
  assert.equal(caraDaQueda(''), null);
});

test('quem caiu, no #152 t2: os 2 do começo frio rodam de novo no fim do job, com a cara de VM na tabela', () => {
  const v = quemCaiu({ primeira: 'caiu', log: LOG_T2, arvore: JSON.parse(ARVORE_T2), trava: null, job: 'auditoria' });
  assert.equal(v.codigo, 0, v.linhas.join('\n'));
  assert.deepEqual(v.refazer, IDS_2);
  assert.equal(erros(v), '');
  assert.match(v.resumo, /^### Testes refeitos \(auditoria\)\n\n\| teste \| a 1ª caiu em \| com \| cara da queda \|\n\| --- \| --- \| --- \| --- \|\n/);
  assert.match(v.resumo, /\n\| `AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho` \| SegundaLeituraDaAuditoria\.swift:66 \| failed: caught error: "Error Domain=com\.apple\.xcode\.xctest\.accessibilityAudit Code=-56 .* \| cara de VM: auditoria sem resposta \(-56\) \|\n/);
  assert.match(v.resumo, /\n\n2 testes caíram e rodam de novo no fim do job, num 2º xcodebuild\.\n$/);
  assert.match(v.linhas.join('\n'), /^Caiu: AuditoriaUITests\/testAjustesNoMaiorTamanho, em SegundaLeituraDaAuditoria\.swift:66 \(cara de VM: auditoria sem resposta \(-56\)\)/m);
});

test('quem caiu, sem queda: verde e nada a refazer, com o log e o xcresult conferidos um contra o outro mesmo assim', () => {
  const v = quemCaiu({ primeira: 'passou', log: logDe('SUCCEEDED', ...VERDES), arvore: arvoreDe(...VERDES), job: 'auditoria' });
  assert.equal(v.codigo, 0, v.linhas.join('\n'));
  assert.deepEqual(v.refazer, []);
  assert.equal(v.conferirTrava, false, 'sem queda, o stdout do app nem é lido');
  assert.deepEqual(v.linhas, ['Nenhum teste caiu, em 2 testes.']);
  assert.equal(v.resumo, '### Testes refeitos (auditoria)\n\nNenhum teste caiu, em 2 testes.\n');
});

test('quem caiu falha fechado na trava do app: sem conferir o stdout, com trava ou sem o stdout no xcresult, nada é refeito', () => {
  const base = { primeira: 'caiu', log: LOG_T2, arvore: JSON.parse(ARVORE_T2), job: 'auditoria' };
  const semConferir = quemCaiu(base);
  assert.equal(semConferir.codigo, 1);
  assert.equal(semConferir.conferirTrava, true, 'quem chama lê o stdout do app e pergunta de novo');
  assert.deepEqual(semConferir.refazer, []);
  assert.match(erros(semConferir), /a guarda da trava do app não rodou: o stdout do app não foi lido/);
  const comTrava = quemCaiu({ ...base, trava: 'Custta[7:8] [Default] XCTAS Error: process main thread busy for 30.0s' });
  assert.equal(comTrava.codigo, 1);
  assert.equal(comTrava.conferirTrava, false);
  assert.deepEqual(comTrava.refazer, []);
  assert.match(erros(comTrava), /^::error title=Testes refeitos::trava do app no stdout dele, e não da VM: "Custta\[7:8\] \[Default\] XCTAS Error: process main thread busy for 30\.0s": nenhum teste é refeito$/m);
  assert.match(comTrava.resumo, /\| cara de VM: auditoria sem resposta \(-56\) \|\n\n\*\*Vermelho:\*\* trava do app/, 'a tabela de quem caiu sai também no vermelho');
  const semStdout = quemCaiu({ ...base, erroTrava: 'o xcresult não traz o stdout do app' });
  assert.equal(semStdout.codigo, 1);
  assert.deepEqual(semStdout.refazer, []);
  assert.match(erros(semStdout), /a guarda da trava do app não rodou: o xcresult não traz o stdout do app/);
});

test('quem caiu falha fechado: o desfecho, o log ou o xcresult que não vêm, e a queda que não é de teste', () => {
  const casos = [
    [{ primeira: undefined, log: LOG_T2, arvore: JSON.parse(ARVORE_T2) }, /o desfecho do 1º xcodebuild não veio: "undefined"/],
    [{ primeira: 'cancelled', log: LOG_T2, arvore: JSON.parse(ARVORE_T2) }, /o desfecho do 1º xcodebuild não veio: "cancelled"/],
    [{ primeira: 'caiu', log: null }, /o log do 1º xcodebuild não se leu/],
    [{ primeira: 'caiu', log: LOG_T2, erroArvore: 'Error: o xcresult não abre' }, /o xcresult do 1º xcodebuild não se leu: Error: o xcresult não abre/],
    [{ primeira: 'caiu', log: 'error: o build caiu\n** TEST FAILED **\n' }, /o 1º xcodebuild caiu antes do 1º teste \(build ou simulador\): não há teste para refazer/],
    [{ primeira: 'passou', log: '** TEST SUCCEEDED **\n', arvore: {} }, /o 1º xcodebuild passou, e o log não mostra teste nenhum/],
    [{ primeira: 'caiu', log: logDe('FAILED', ...VERDES), arvore: arvoreDe(...VERDES) }, /o 1º xcodebuild caiu sem teste caído no log nem no xcresult: a queda não é de teste, e não há o que refazer/],
    [{ primeira: 'passou', log: LOG_T2, arvore: JSON.parse(ARVORE_T2) }, /o 1º xcodebuild passou, e o log e o xcresult mostram teste caído: \[AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho, AuditoriaUITests\/testAjustesNoMaiorTamanho\]/],
  ];
  for (const [entrada, motivo] of casos) {
    const v = quemCaiu({ trava: null, job: 'auditoria', ...entrada });
    assert.equal(v.codigo, 1, `${JSON.stringify(entrada.primeira)}: ${v.linhas.join('\n')}`);
    assert.deepEqual(v.refazer, []);
    assert.match(erros(v), motivo);
  }
});

test('quem caiu: o log e o xcresult discordam nos que rodaram ou nos que caíram, ou o nome não serve ao -only-testing', () => {
  // Um teste que começou no log e não está no xcresult (o runner que cai no meio, por exemplo).
  const aMais = quemCaiu({ primeira: 'caiu', log: LOG_T2 + `${caso('AuditoriaUITests', 'testObraNoMaiorTamanho')} started.\n`, arvore: JSON.parse(ARVORE_T2), trava: null });
  assert.equal(aMais.codigo, 1);
  assert.match(erros(aMais), /o log e o xcresult do 1º xcodebuild discordam nos testes que rodaram \(5 no log, 4 no xcresult; só no log: \[AuditoriaUITests\/testObraNoMaiorTamanho\]; só no xcresult: \[\]\): um dos leitores não entende o formato deste Xcode/);
  const caidoSoNoLog = quemCaiu({ primeira: 'caiu', log: logDe('FAILED', [...ACOES, 'Failed'], [...APAGAR, 'Passed']), arvore: arvoreDe(...VERDES), trava: null });
  assert.equal(caidoSoNoLog.codigo, 1);
  assert.match(erros(caidoSoNoLog), /o log e o xcresult do 1º xcodebuild discordam nos testes que caíram: o log mostra \[AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho\], e o xcresult, \[\]/);
  const arvore = arvoreDe([...ACOES, 'Failed', ASSERCAO], [...APAGAR, 'Passed']);
  arvore.testNodes[0].children[0].name = 'Custta UITests';
  const nome = quemCaiu({ primeira: 'caiu', log: logDe('FAILED', [...ACOES, 'Failed'], [...APAGAR, 'Passed']), arvore, trava: null });
  assert.equal(nome.codigo, 1);
  assert.deepEqual(nome.refazer, []);
  assert.match(erros(nome), /o nome de AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho não serve ao -only-testing: "Custta UITests\/AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho"/);
});

test('conferir: os 2 refeitos passaram no fim do job; verde, com um aviso por teste e a tabela das duas rodadas', () => {
  const v = conferir({ segunda: 'passou', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2: LOG_2, arvore2: ARVORE_2, trava: null, job: 'auditoria' });
  assert.equal(v.codigo, 0, v.linhas.join('\n'));
  assert.deepEqual(v.linhas.filter(l => l.startsWith('::')), OS_2.map(teste => `::warning title=Teste refeito::${teste}: passou na 2ª rodada, no fim do job; ` +
    `a 1ª caiu em SegundaLeituraDaAuditoria.swift:66 (cara de VM: auditoria sem resposta (-56)): ${QUEDA_56}`));
  assert.match(v.resumo, /^\n#### A 2ª rodada, no fim do job\n\n\| teste \| 1ª rodada \| 2ª rodada \| cara da queda \|\n\| --- \| --- \| --- \| --- \|\n/);
  assert.match(v.resumo, /\n\| `AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho` \| caiu \(1m 55s\) em SegundaLeituraDaAuditoria\.swift:66 \| passou \(1m 4s\) \| cara de VM: auditoria sem resposta \(-56\) \|\n/);
  assert.match(v.resumo, /\n\nOs 2 testes refeitos passaram na 2ª rodada: o job segue verde\.\n$/);
});

test('conferir: o que cai de novo na 2ª rodada deixa o job vermelho, como a mesma cena 2x', () => {
  const log2 = logDe('FAILED', [...ACOES, 'Failed'], [...AJUSTES, 'Passed']);
  const arvore2 = arvoreDe([...ACOES, 'Failed', ASSERCAO], [...AJUSTES, 'Passed']);
  const v = conferir({ segunda: 'caiu', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2, arvore2, job: 'auditoria' });
  assert.equal(v.codigo, 1);
  assert.equal(v.conferirTrava, false, 'no vermelho, o stdout do app nem é lido');
  assert.match(erros(v), /^::error title=Testes refeitos::AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho caiu nas duas rodadas \(mesma cena 2x\): a 2ª caiu em AuditoriaUITests\.swift:40: XCTAssertTrue failed - o rótulo cabe na maior letra$/m);
  assert.match(v.linhas.join('\n'), /^::warning title=Teste refeito::AuditoriaUITests\/testAjustesNoMaiorTamanho: passou na 2ª rodada/m);
  assert.match(v.resumo, /\| `AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho` \| caiu \(1m 55s\) em SegundaLeituraDaAuditoria\.swift:66 \| caiu \(1m 4s\) em AuditoriaUITests\.swift:40 \|/);
  assert.match(v.resumo, /\*\*Vermelho:\*\* AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho caiu nas duas rodadas/);
});

test('conferir falha fechado: a 2ª rodada que não roda os que caíram, ou roda outros', () => {
  const casos = [
    [logDe('SUCCEEDED'), arvoreDe(), /o 2º xcodebuild rodou \[\], e não os que caíram na 1ª rodada, \[AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho, AuditoriaUITests\/testAjustesNoMaiorTamanho\]/],
    [logDe('SUCCEEDED', ...REFEITOS, [...APAGAR, 'Passed']), arvoreDe(...REFEITOS, [...APAGAR, 'Passed']), /o 2º xcodebuild rodou \[AuditoriaUITests\/testAPagarNoMaiorTamanho, /],
    [logDe('SUCCEEDED', REFEITOS[0]), arvoreDe(REFEITOS[0]), /o 2º xcodebuild rodou \[AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho\], e não/],
  ];
  for (const [log2, arvore2, motivo] of casos) {
    const v = conferir({ segunda: 'passou', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2, arvore2, trava: null });
    assert.equal(v.codigo, 1, v.linhas.join('\n'));
    assert.match(erros(v), motivo);
  }
});

test('conferir falha fechado: o desfecho, o log ou o xcresult de uma rodada que não vêm, a queda que não é de teste, o refeito que pula ou só tem falha esperada, e a trava', () => {
  const base = { segunda: 'passou', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2: LOG_2, arvore2: ARVORE_2, trava: null };
  const casos = [
    [{ segunda: '' }, /o desfecho do 2º xcodebuild não veio: ""/],
    [{ log1: null }, /o log do 1º xcodebuild não se leu/],
    [{ log1: logDe('FAILED', ...VERDES), arvore1: arvoreDe(...VERDES) }, /o 1º xcodebuild não tem teste caído no log nem no xcresult: não há o que conferir/],
    [{ log2: null }, /o log do 2º xcodebuild não se leu/],
    [{ arvore2: undefined, erroArvore2: '/tmp/auditoria-refeita.xcresult não existe' }, /o xcresult do 2º xcodebuild não se leu: \/tmp\/auditoria-refeita\.xcresult não existe/],
    [{ log2: LOG_2 + `${caso(...APAGAR)} started.\n` }, /o log e o xcresult do 2º xcodebuild discordam nos testes que rodaram/],
    [{ segunda: 'caiu' }, /o 2º xcodebuild caiu sem teste caído no log nem no xcresult: a queda não é de teste/],
    // O refeito que não passa nem cai na 2ª rodada não vale como passou: o pulado (XCTSkip) e o que só tem falha esperada
    // (XCTExpectFailure) deixam o job vermelho, e não com o aviso de "Teste refeito".
    [{ log2: logDe('SUCCEEDED', [...ACOES, 'Skipped'], REFEITOS[1]), arvore2: arvoreDe([...ACOES, 'Skipped'], REFEITOS[1]) },
      /AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho não passou na 2ª rodada: pulou/],
    [{ log2: logDe('SUCCEEDED', [...ACOES, 'Expected Failure'], REFEITOS[1]), arvore2: arvoreDe([...ACOES, 'Expected Failure'], REFEITOS[1]) },
      /AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho não passou na 2ª rodada: falha esperada/],
    [{ trava: 'Custta[7:8] [Default] MT did not respond in time' }, /trava do app no stdout dele, e não da VM: "Custta\[7:8\] \[Default\] MT did not respond in time"/],
    [{ trava: undefined, erroTrava: 'o export diagnostics falhou: Error: x' }, /a guarda da trava do app não rodou: o export diagnostics falhou: Error: x/],
  ];
  for (const [entrada, motivo] of casos) {
    const v = conferir({ ...base, ...entrada });
    assert.equal(v.codigo, 1, `${JSON.stringify(entrada)}: ${v.linhas.join('\n')}`);
    assert.match(erros(v), motivo);
  }
  const semConferir = conferir({ ...base, trava: undefined });
  assert.equal(semConferir.codigo, 1);
  assert.equal(semConferir.conferirTrava, true, 'o verde só sai depois de o stdout do app da 2ª rodada ser lido');
});

// A 2ª rodada do job auditoria do #157 (run 47896395540, t1, 07/12, Xcode 26.6 da CI): o runner não inicializou, e nenhum
// teste rodou. O Xcode põe a falha num caso da suíte "System Failures", que não é teste e que o log não tem.
// - O log é o fim do log da rodada, sem o build, sem uma linha do objc e sem o carimbo de hora do GitHub.
// - A árvore é a do `xcresulttool get test-results tests` do Mac (Xcode 27.2) sobre o artefato, sem os aparelhos e sem o
//   testPlanConfigurations, que a guarda não lê. Neste nó, ela vale para a CI: o erro da CI já trazia o caso como
//   "System Failures/CusttaUITests-Runner (254) encountered an error", e o texto da falha é o `compactDescription` do banco
//   do xcresult, que o 26.6 só prefixa com "Arquivo.swift:N: " quando a falha tem lugar no código (como a queda da 1ª
//   rodada), e esta não tem.
const LOG_RUNNER = [
  '2026-12-07 20:43:27.345121+0000 CusttaUITests-Runner[254:266588] [Default] Running tests...',
  '2026-12-07 20:44:32.682886+0000 CusttaUITests-Runner[254:266588] [Default] Failed to initialize for UI testing: Error Domain=XCTDaemonErrorDomain ' +
    'Code=18 "Timed out waiting for AX loaded notification" UserInfo={NSLocalizedDescription=Timed out waiting for AX loaded notification}',
  '',
  '',
  '*** If you believe this error represents a bug, please attach the result bundle at /Users/runner/work/_temp/auditoria-refeita.xcresult',
  '',
  '2026-12-07 20:45:47.308 xcodebuild[96087:257225] [MT] IDETestOperationsObserverDebug: 168.599 elapsed -- Testing started completed.',
  '2026-12-07 20:45:47.308 xcodebuild[96087:257225] [MT] IDETestOperationsObserverDebug: 0.000 sec, +0.000 sec -- start',
  '2026-12-07 20:45:47.308 xcodebuild[96087:257225] [MT] IDETestOperationsObserverDebug: 168.599 sec, +168.599 sec -- end',
  '',
  'Test session results, code coverage, and logs:',
  '\t/Users/runner/work/_temp/auditoria-refeita.xcresult',
  '',
  'Testing failed:',
  '\tCusttaUITests-Runner (254) encountered an error (The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification))',
  '',
  '** TEST FAILED **',
  '',
  'Testing started',
].join('\n') + '\n';
const ARVORE_RUNNER = String.raw`{"testNodes":[{"children":[{"children":[{"children":[{"children":[{"name":"The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification)","nodeType":"Failure Message"}],"name":"CusttaUITests-Runner (254) encountered an error","nodeIdentifier":"CusttaUITests-Runner (254) encountered an error","nodeType":"Test Case","result":"Failed"}],"name":"System Failures","nodeType":"Test Suite","result":"Failed"}],"name":"CusttaUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests","nodeType":"UI test bundle","result":"Failed"}],"name":"Custta","nodeType":"Test Plan","result":"Failed"}]}`;
const FALHA_DO_RUNNER = 'CusttaUITests-Runner (254) encountered an error (The test runner failed to initialize for UI testing. ' +
  '(Underlying Error: Timed out waiting for AX loaded notification))';
// A 1ª rodada é a do #152 t2, como nos outros casos do conferir.
const COM_O_RUNNER = { segunda: 'caiu', log1: LOG_T2, arvore1: JSON.parse(ARVORE_T2), log2: LOG_RUNNER, job: 'auditoria' };

test('conferir falha fechado e nomeia o runner que não inicializou na 2ª rodada (#157 t1), em vez de culpar os leitores', () => {
  const v = conferir({ ...COM_O_RUNNER, arvore2: JSON.parse(ARVORE_RUNNER) });
  assert.equal(v.codigo, 1);
  assert.equal(v.conferirTrava, false, 'no vermelho, o stdout do app nem é lido');
  assert.equal(erros(v), `::error title=Testes refeitos::o runner dos testes não inicializou no 2º xcodebuild: ${FALHA_DO_RUNNER}`);
  assert.match(v.resumo, /\n\*\*Vermelho:\*\* o runner dos testes não inicializou no 2º xcodebuild: CusttaUITests-Runner \(254\) encountered an error \(/);
});

test('a falha de sistema de outra forma segue no vermelho dos leitores, e o runner que não inicializa na 1ª rodada cai antes do 1º teste', () => {
  // Só a do runner que não inicializou foi vista na CI: outro texto na suíte "System Failures" fica como era.
  const outra = conferir({ ...COM_O_RUNNER, arvore2: JSON.parse(ARVORE_RUNNER.replace('The test runner failed to initialize for UI testing.',
    'Early unexpected exit, operation never finished bootstrapping.')) });
  assert.equal(outra.codigo, 1);
  assert.match(erros(outra), /o log e o xcresult do 2º xcodebuild discordam nos testes que rodaram \(0 no log, 1 no xcresult; só no log: \[\]; só no xcresult: \[System Failures\/CusttaUITests-Runner \(254\) encountered an error\]\): um dos leitores/);
  // O mesmo texto num caso de fora da suíte "System Failures", como um teste comum, também fica como era.
  const foraDaSuite = conferir({ ...COM_O_RUNNER, arvore2: JSON.parse(ARVORE_RUNNER.replace('"name":"System Failures"', '"name":"AuditoriaUITests"')) });
  assert.equal(foraDaSuite.codigo, 1);
  assert.match(erros(foraDaSuite), /discordam nos testes que rodaram \(0 no log, 1 no xcresult; só no log: \[\]; só no xcresult: \[AuditoriaUITests\/CusttaUITests-Runner \(254\) encountered an error\]\): um dos leitores/);
  // Na 1ª rodada, o log sem teste nenhum já deixa o job vermelho, antes de o xcresult ser lido, e nada é refeito.
  const primeira = quemCaiu({ primeira: 'caiu', log: LOG_RUNNER, arvore: JSON.parse(ARVORE_RUNNER), trava: null });
  assert.equal(primeira.codigo, 1);
  assert.deepEqual(primeira.refazer, []);
  assert.match(erros(primeira), /o 1º xcodebuild caiu antes do 1º teste \(build ou simulador\): não há teste para refazer/);
});

/* A linha de comando, com um xcrun falso no PATH: `xcresulttool get test-results tests --path X` devolve X.arvore.json (sem
   ele, falha), e `export diagnostics` grava X.stdout.txt como o stdout do app; cada chamada fica em XCRUN_CHAMADAS. */
const XCRUN_FALSO = `#!/usr/bin/env node
const fs = require('fs'), path = require('path');
const a = process.argv.slice(2);
const xcresult = a[a.indexOf('--path') + 1];
fs.appendFileSync(process.env.XCRUN_CHAMADAS, [a[0], a[1], path.basename(xcresult)].join(' ') + '\\n');
if (a[0] !== 'xcresulttool') process.exit(64);
if (a[1] === 'get') {
  if (!fs.existsSync(xcresult + '.arvore.json')) { process.stderr.write('Error: o xcresult não abre\\n'); process.exit(1); }
  process.stdout.write(fs.readFileSync(xcresult + '.arvore.json'));
} else if (a[1] === 'export') {
  const pasta = path.join(a[a.indexOf('--output-path') + 1], '0_Test_iPhone 17 Pro_Diagnostics', 'CusttaUITests-1', 'CusttaUITests-2');
  fs.mkdirSync(pasta, { recursive: true });
  fs.writeFileSync(path.join(pasta, 'StandardOutputAndStandardError.txt'), 'o runner: MT did not respond in time\\n');
  if (fs.existsSync(xcresult + '.stdout.txt'))
    fs.copyFileSync(xcresult + '.stdout.txt', path.join(pasta, 'StandardOutputAndStandardError-br.com.custta.app.txt'));
}
`;
const STDOUT_LIMPO = 'process ID 1\nCustta[1:2] [Default] Sending main run loop idle reply\n';
const STDOUT_TRAVADO = 'process ID 7\nCustta[7:8] [Default] XCTAS Error: Unable to perform work on main run loop, process main thread busy for 30.0s\n';

function pastaFalsa() {
  const pasta = mkdtempSync(join(tmpdir(), 'testes-refeitos-teste-'));
  mkdirSync(join(pasta, 'bin'));
  writeFileSync(join(pasta, 'bin', 'xcrun'), XCRUN_FALSO);
  chmodSync(join(pasta, 'bin', 'xcrun'), 0o755);
  const ler = nome => existsSync(join(pasta, nome)) ? readFileSync(join(pasta, nome), 'utf8') : '';
  const env = { ...process.env, PATH: `${join(pasta, 'bin')}:${process.env.PATH}`, RUNNER_TEMP: pasta, GITHUB_JOB: 'auditoria',
    GITHUB_OUTPUT: join(pasta, 'saida'), GITHUB_STEP_SUMMARY: join(pasta, 'resumo'), XCRUN_CHAMADAS: join(pasta, 'chamadas') };
  return { pasta, ler, env };
}

// Uma rodada como o xcodebuild a deixa: o log e o xcresult (a árvore e o stdout ao lado, para o xcrun falso).
function gravarRodada(pasta, nome, { log, arvore, stdout }) {
  if (log != null) writeFileSync(join(pasta, `${nome}.log`), log);
  if (arvore) {
    mkdirSync(join(pasta, `${nome}.xcresult`), { recursive: true });
    writeFileSync(join(pasta, `${nome}.xcresult.arvore.json`), typeof arvore === 'string' ? arvore : JSON.stringify(arvore));
  }
  if (stdout != null) writeFileSync(join(pasta, `${nome}.xcresult.stdout.txt`), stdout);
}

function linhaDeComando(args, rodadas = {}) {
  const f = pastaFalsa();
  for (const [nome, rodada] of Object.entries(rodadas)) gravarRodada(f.pasta, nome, rodada);
  const caminhos = args.map(a => a.replace(/^@/, `${f.pasta}/`));
  const r = spawnSync(process.execPath, [script, ...caminhos], { env: f.env, encoding: 'utf8' });
  return { codigo: r.status, dito: r.stdout + r.stderr, saida: f.ler('saida'), resumo: f.ler('resumo'), chamadas: f.ler('chamadas'), lista: f.ler('refazer.txt') };
}
const CAIDOS = ['caidos', 'caiu', '@auditoria.log', '@auditoria.xcresult', '@refazer.txt'];

test('a linha de comando, quem caiu: a lista do 2º xcodebuild num arquivo, refez=true e o stdout do app conferido', () => {
  const r = linhaDeComando(CAIDOS, { auditoria: { log: LOG_T2, arvore: ARVORE_T2, stdout: STDOUT_LIMPO } });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.lista, IDS_2.map(id => `-only-testing:${id}`).join(' ') + '\n');
  assert.equal(r.saida, 'refez=true\n');
  assert.match(r.resumo, /^### Testes refeitos \(auditoria\)\n\n\| teste \|/);
  assert.equal(r.chamadas, 'xcresulttool get auditoria.xcresult\nxcresulttool export auditoria.xcresult\n');
});

test('a linha de comando, quem caiu: sem queda, a lista vazia, refez=false, e o stdout do app nem é lido', () => {
  const r = linhaDeComando(['caidos', 'passou', '@auditoria.log', '@auditoria.xcresult', '@refazer.txt'],
    { auditoria: { log: logDe('SUCCEEDED', ...VERDES), arvore: arvoreDe(...VERDES) } });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.lista, '');
  assert.equal(r.saida, 'refez=false\n');
  assert.equal(r.dito, 'Nenhum teste caiu, em 2 testes.\n');
  assert.equal(r.chamadas, 'xcresulttool get auditoria.xcresult\n', 'a árvore é lida em todo job, para o leitor ser posto à prova já no 1º run');
});

test('a linha de comando, quem caiu, falha fechado: trava, stdout ausente, xcresult ilegível e log ausente deixam a lista vazia', () => {
  const comTrava = linhaDeComando(CAIDOS, { auditoria: { log: LOG_T2, arvore: ARVORE_T2, stdout: STDOUT_TRAVADO } });
  assert.equal(comTrava.codigo, 1);
  assert.equal(comTrava.lista, '');
  assert.equal(comTrava.saida, 'refez=false\n');
  assert.match(comTrava.dito, /trava do app no stdout dele, e não da VM/);
  // O stdout do runner (o arquivo sem o bundle) não conta: a trava é a do app.
  const semStdout = linhaDeComando(CAIDOS, { auditoria: { log: LOG_T2, arvore: ARVORE_T2 } });
  assert.equal(semStdout.codigo, 1);
  assert.match(semStdout.dito, /a guarda da trava do app não rodou: o xcresult não traz o stdout do app/);
  const semArvore = linhaDeComando(CAIDOS, { auditoria: { log: LOG_T2 } });
  assert.equal(semArvore.codigo, 1);
  assert.match(semArvore.dito, /o xcresult do 1º xcodebuild não se leu: .*auditoria\.xcresult não existe/);
  const semLog = linhaDeComando(CAIDOS, {});
  assert.equal(semLog.codigo, 1);
  assert.equal(semLog.chamadas, '', 'sem log, nada mais é lido');
  assert.equal(semLog.lista, '');
});

test('a linha de comando, conferir: lê as duas árvores e o stdout do app da 2ª rodada; o uso errado sai 2', () => {
  const rodadas = { auditoria: { log: LOG_T2, arvore: ARVORE_T2 }, 'auditoria-refeita': { log: LOG_2, arvore: ARVORE_2, stdout: STDOUT_LIMPO } };
  const r = linhaDeComando(['conferir', 'passou', '@auditoria.log', '@auditoria.xcresult', '@auditoria-refeita.log', '@auditoria-refeita.xcresult'], rodadas);
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.saida, '', 'o refez sai do quem caiu, antes da 2ª rodada');
  assert.equal(r.chamadas, 'xcresulttool get auditoria.xcresult\nxcresulttool get auditoria-refeita.xcresult\nxcresulttool export auditoria-refeita.xcresult\n');
  assert.match(r.dito, /^::warning title=Teste refeito::AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho: passou na 2ª rodada/m);
  for (const args of [[], ['caidos', 'caiu', 'a', 'b'], ['refazer', 'caiu', 'a', 'b', 'c'], ['conferir', 'passou', 'a', 'b', 'c']])
    assert.equal(spawnSync(process.execPath, [script, ...args], { encoding: 'utf8' }).status, 2, `uso: ${args.join(' ')}`);
});

/* O passo do job auditoria, como está no app-ios.yml, num bash -e (o shell do run: do GitHub) com o node, o xcodebuild e o
   xcrun falsos no PATH. O node falso responde pelo scripts/simulador-ios.mjs e passa o resto ao node de verdade; o xcodebuild
   falso grava os argumentos, escreve o log da rodada, deixa o xcresult (a árvore e o stdout ao lado, para o xcrun falso) e
   sai com o código da rodada. */
const NODE_FALSO = `#!/bin/bash
if [ "$1" = scripts/simulador-ios.mjs ]; then
  if [ "$2" != --esperar ]; then echo 'platform=iOS Simulator,id=FALSO'; fi
  exit 0
fi
exec "$NODE_DE_VERDADE" "$@"
`;
const XCODEBUILD_FALSO = `#!/usr/bin/env node
const fs = require('fs');
const a = process.argv.slice(2);
fs.appendFileSync(process.env.XCODEBUILD_CHAMADAS, JSON.stringify(a) + '\\n');
const vez = fs.readFileSync(process.env.XCODEBUILD_CHAMADAS, 'utf8').trim().split('\\n').length;
const rodada = JSON.parse(fs.readFileSync(process.env.RODADAS, 'utf8'))[vez - 1];
if (!rodada) process.exit(70);
const xcresult = a[a.indexOf('-resultBundlePath') + 1];
process.stdout.write(rodada.log);
if (rodada.arvore) { fs.mkdirSync(xcresult, { recursive: true }); fs.writeFileSync(xcresult + '.arvore.json', JSON.stringify(rodada.arvore)); }
if (rodada.stdout != null) fs.writeFileSync(xcresult + '.stdout.txt', rodada.stdout);
process.exit(rodada.codigo);
`;

function passoDoJob() {
  const yml = readFileSync(join(raiz, '.github', 'workflows', 'app-ios.yml'), 'utf8');
  const job = (yml.match(/\n {2}auditoria:\n(?:(?!\n {2}\S)[\s\S])*/) || [''])[0];
  const passo = job.match(/\n {8}id: testes\n(?: {8}.*\n)*? {8}run: \|\n((?:(?: {10}.*)?\n)+)/);
  assert.ok(passo, 'o passo das auditorias (id: testes) no job auditoria do app-ios.yml');
  return passo[1].replace(/^ {10}/gm, '');
}

function rodarOPasso(...rodadas) {
  const f = pastaFalsa();
  for (const [nome, texto] of [['node', NODE_FALSO], ['xcodebuild', XCODEBUILD_FALSO]]) {
    writeFileSync(join(f.pasta, 'bin', nome), texto);
    chmodSync(join(f.pasta, 'bin', nome), 0o755);
  }
  writeFileSync(join(f.pasta, 'passo.sh'), passoDoJob());
  writeFileSync(join(f.pasta, 'rodadas.json'), JSON.stringify(rodadas));
  const env = { ...f.env, NODE_DE_VERDADE: process.execPath, RODADAS: join(f.pasta, 'rodadas.json'), XCODEBUILD_CHAMADAS: join(f.pasta, 'xcodebuild') };
  const r = spawnSync('bash', ['-e', join(f.pasta, 'passo.sh')], { cwd: raiz, env, encoding: 'utf8' });
  const chamadas = f.ler('xcodebuild').trim().split('\n').filter(Boolean).map(l => JSON.parse(l).map(x => x.replace(f.pasta, '$RUNNER_TEMP')));
  return { codigo: r.status, dito: r.stdout + r.stderr, saida: f.ler('saida'), resumo: f.ler('resumo'), chamadas };
}
const selecao = args => args.filter(x => /^-(?:only|skip)-testing:/.test(x));
const semSelecao = args => args.filter(x => !/^-(?:only|skip)-testing:/.test(x));

test('o passo do job, verde: um xcodebuild só, o log e o xcresult conferidos, e refez=false', () => {
  const r = rodarOPasso({ log: logDe('SUCCEEDED', ...VERDES), arvore: arvoreDe(...VERDES), codigo: 0 });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.chamadas.length, 1);
  assert.ok(r.chamadas[0].includes('-only-testing:CusttaUITests/AuditoriaUITests'), 'a 1ª rodada é a do job inteiro');
  assert.equal(r.saida, 'refez=false\n');
  assert.match(r.dito, /^Nenhum teste caiu, em 2 testes\.$/m);
});

test('o passo do job, no #152 t2: o 2º xcodebuild repete o 1º, só com os 2 que caíram e outro xcresult, e o job fica verde', () => {
  const r = rodarOPasso({ log: LOG_T2, arvore: JSON.parse(ARVORE_T2), stdout: STDOUT_LIMPO, codigo: 65 },
    { log: LOG_2, arvore: ARVORE_2, stdout: STDOUT_LIMPO, codigo: 0 });
  assert.equal(r.codigo, 0, r.dito);
  assert.equal(r.chamadas.length, 2);
  const [primeira, segunda] = r.chamadas;
  assert.deepEqual(selecao(segunda), IDS_2.map(id => `-only-testing:${id}`));
  assert.deepEqual(semSelecao(segunda), semSelecao(primeira).map(x => x.replace('$RUNNER_TEMP/auditoria.xcresult', '$RUNNER_TEMP/auditoria-refeita.xcresult')),
    'as mesmas opções do 1º, com o xcresult da 2ª rodada');
  assert.ok(semSelecao(primeira).includes('$RUNNER_TEMP/auditoria.xcresult'));
  assert.equal(r.saida, 'refez=true\n');
  assert.equal((r.dito.match(/^::warning title=Teste refeito::/gm) || []).length, 2, r.dito);
  assert.match(r.resumo, /^### Testes refeitos \(auditoria\)\n[\s\S]*\n#### A 2ª rodada, no fim do job\n[\s\S]*o job segue verde\.\n$/);
});

test('o passo do job: o que cai de novo no fim deixa o passo vermelho', () => {
  const r = rodarOPasso({ log: LOG_T2, arvore: JSON.parse(ARVORE_T2), stdout: STDOUT_LIMPO, codigo: 65 },
    { log: logDe('FAILED', [...ACOES, 'Failed'], [...AJUSTES, 'Passed']), arvore: arvoreDe([...ACOES, 'Failed', ASSERCAO], [...AJUSTES, 'Passed']), codigo: 65 });
  assert.equal(r.codigo, 1, r.dito);
  assert.equal(r.chamadas.length, 2);
  assert.match(r.dito, /^::error title=Testes refeitos::AuditoriaUITests\/testAcoesDaFaseNoMaiorTamanho caiu nas duas rodadas/m);
});

test('o passo do job: o build que cai antes do 1º teste, ou a trava do app, deixam o passo vermelho sem a 2ª rodada', () => {
  const build = rodarOPasso({ log: 'error: o build caiu\n** TEST FAILED **\n', codigo: 65 });
  assert.equal(build.codigo, 1, build.dito);
  assert.equal(build.chamadas.length, 1);
  assert.equal(build.saida, 'refez=false\n');
  const trava = rodarOPasso({ log: LOG_T2, arvore: JSON.parse(ARVORE_T2), stdout: STDOUT_TRAVADO, codigo: 65 });
  assert.equal(trava.codigo, 1, trava.dito);
  assert.equal(trava.chamadas.length, 1);
});
