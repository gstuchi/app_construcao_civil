// A amostra real do runner que não inicializou, comum às guardas dos testes refeitos e dos testes repetidos
// (tests/testes-refeitos.test.mjs e tests/testes-repetidos.test.mjs), que fazem a mesma pergunta à mesma árvore.
//
// A 2ª rodada do job auditoria do #157 (run 47896395540, t1, 07/12, Xcode 26.6 da CI): o runner não inicializou, e nenhum
// teste rodou. O Xcode põe a falha num caso da suíte "System Failures", que não é teste e que o log não tem.
// - O log é o fim do log da rodada, sem o build, sem uma linha do objc e sem o carimbo de hora do GitHub.
// - A árvore é a do `xcresulttool get test-results tests` do Mac (Xcode 27.2) sobre o artefato, sem os aparelhos e sem o
//   testPlanConfigurations, que a guarda não lê. Neste nó, ela vale para a CI: o erro da CI já trazia o caso como
//   "System Failures/CusttaUITests-Runner (254) encountered an error", e o texto da falha é o `compactDescription` do banco
//   do xcresult, que o 26.6 só prefixa com "Arquivo.swift:N: " quando a falha tem lugar no código (como a queda da 1ª
//   rodada), e esta não tem.
export const LOG_RUNNER = [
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
export const ARVORE_RUNNER = String.raw`{"testNodes":[{"children":[{"children":[{"children":[{"children":[{"name":"The test runner failed to initialize for UI testing. (Underlying Error: Timed out waiting for AX loaded notification)","nodeType":"Failure Message"}],"name":"CusttaUITests-Runner (254) encountered an error","nodeIdentifier":"CusttaUITests-Runner (254) encountered an error","nodeType":"Test Case","result":"Failed"}],"name":"System Failures","nodeType":"Test Suite","result":"Failed"}],"name":"CusttaUITests","nodeIdentifierURL":"test://com.apple.xcode/Custta/CusttaUITests","nodeType":"UI test bundle","result":"Failed"}],"name":"Custta","nodeType":"Test Plan","result":"Failed"}]}`;
export const FALHA_DO_RUNNER = 'CusttaUITests-Runner (254) encountered an error (The test runner failed to initialize for UI testing. ' +
  '(Underlying Error: Timed out waiting for AX loaded notification))';
