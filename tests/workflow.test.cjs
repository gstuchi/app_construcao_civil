'use strict';
const assert = require('assert');
const { readFileSync, readdirSync, existsSync } = require('fs');
const { join, posix } = require('path');

const dir = join(__dirname, '..', '.github', 'workflows');
// O GitHub executa .yml e .yaml: ler só um dos dois deixaria o outro fora de todas as regras abaixo.
const ehWorkflow = f => /\.ya?ml$/.test(f);
const arquivos = readdirSync(dir).filter(ehWorkflow);
assert.ok(arquivos.length >= 3, `poucos workflows: ${arquivos}`);
assert.deepStrictEqual(['a.yml', 'b.yaml', 'c.yml.bak', 'd.txt', 'yaml'].filter(ehWorkflow), ['a.yml', 'b.yaml'],
  'o leitor de workflows tem de ver .yml e .yaml, e só eles');

/* Em run:, ${{ }} vira texto do script antes de o shell rodar: título de PR, nome
   de branch ou mensagem de commit ali viram comando, e um segredo ali sai pelo texto do script. Só passam os
   números do run; segredos e o resto entram por env: e o shell lê como variável. */
const PERMITIDAS_EM_RUN = /^(github\.run_number|github\.run_attempt)$/;
function expressoesEmRun(texto){
  const linhas = texto.split(/\r?\n/);
  const blocos = [];
  for(let i = 0; i < linhas.length; i++){
    const m = /^(\s*)(?:-\s+)?run:\s*(.*)$/.exec(linhas[i]);
    if(!m) continue;
    if(!/^[|>]/.test(m[2])){ blocos.push(m[2]); continue; }
    const recuo = m[1].length;
    const corpo = [];
    for(let j = i + 1; j < linhas.length; j++){
      const l = linhas[j];
      if(l.trim() && l.length - l.trimStart().length <= recuo) break;
      corpo.push(l);
    }
    blocos.push(corpo.join('\n'));
  }
  return blocos.flatMap(b => [...b.matchAll(/\$\{\{([\s\S]*?)\}\}/g)].map(m => m[1].trim()));
}
// O leitor pega bloco com linha em branco no meio e ignora env: (lá a expressão é segura).
const AMOSTRA = [
  'jobs:', '  x:', '    steps:',
  '      - run: |', '          echo um', '', '          echo "${{ github.head_ref }}"',
  '      - name: y', '        env:', '          T: ${{ github.event.issue.title }}',
  '        run: echo "${{ secrets.A }}"',
];
assert.deepStrictEqual(expressoesEmRun(AMOSTRA.join('\n')), ['github.head_ref', 'secrets.A']);
// Chave dentro da expressão não a esconde: format('{0}', ...) devolve o texto de fora
// como comando, e o `[^}]*` parava na chave de dentro e não devolvia nada.
const COM_FORMAT = ['jobs:', '  x:', '    steps:',
  `      - run: echo "\${{ format('{0}', github.head_ref) }}"`,
  '      - run: |', `          echo "\${{ format('{0}-{1}', github.run_number, github.event.pull_request.title) }}"`];
const FORMATS = ["format('{0}', github.head_ref)", "format('{0}-{1}', github.run_number, github.event.pull_request.title)"];
assert.deepStrictEqual(expressoesEmRun(COM_FORMAT.join('\n')), FORMATS, 'format(...) com chave dentro sumiu do leitor');
for(const expr of FORMATS)
  assert.doesNotMatch(expr, PERMITIDAS_EM_RUN, `${expr} leva texto de fora para o shell e precisa reprovar`);
// Arquivo com fim de linha do Windows (CRLF), com \r\n até na última linha como o editor grava:
// o `.` não casa o \r e, sem separar por \r?\n, nenhuma linha de run: era reconhecida e o leitor saía vazio.
const emCrlf = linhas => linhas.join('\r\n') + '\r\n';
assert.deepStrictEqual(expressoesEmRun(emCrlf(AMOSTRA)), ['github.head_ref', 'secrets.A'], 'CRLF deixou o leitor vazio');
assert.deepStrictEqual(expressoesEmRun(emCrlf(COM_FORMAT)), FORMATS, 'CRLF escondeu o format(...) do leitor');
let expressoesVistas = 0;

// Gatilhos que rodam com segredo em resposta a código ou texto de terceiros.
// O GitHub aceita várias grafias do gatilho: mapa (on:\n  trigger:), curta
// (on: trigger), lista (on: [a, trigger]), mapa inline (on: {trigger: {}}) e
// até comentário — por isso o teste tira comentários e procura a palavra.
const GATILHO_PERIGOSO = /\b(pull_request_target|workflow_run|issue_comment)\b/;
const temGatilhoPerigoso = texto => GATILHO_PERIGOSO.test(texto.replace(/#.*$/gm, ''));
// Testa cada grafia e certifica que comentário não ativa o alerta.
assert.ok(temGatilhoPerigoso('on: pull_request_target'), 'forma curta não foi detectada');
assert.ok(temGatilhoPerigoso('on: [push, pull_request_target]'), 'forma lista não foi detectada');
assert.ok(temGatilhoPerigoso('on:\n  - workflow_run'), 'forma híbrida não foi detectada');
assert.ok(temGatilhoPerigoso('on: {pull_request_target: {}}'), 'forma mapa inline não foi detectada');
assert.ok(temGatilhoPerigoso('on: issue_comment'), 'forma curta issue_comment não foi detectada');
assert.ok(temGatilhoPerigoso('on:\n  pull_request_target:'), 'forma mapa tradicional não foi detectada');
assert.ok(!temGatilhoPerigoso('# não usar pull_request_target\non:\n  push:'), 'comentário ativou alerta indevido');
assert.ok(!temGatilhoPerigoso('on:\n  pull_request:\n  push:'), 'pull_request normal foi bloqueado');

// Regras que valem para todo workflow, não só para o do push.
for(const arquivo of arquivos){
  const texto = readFileSync(join(dir, arquivo), 'utf8');
  const usos = [...texto.matchAll(/uses:\s*([^\s#]+)/g)].map(m => m[1]);
  assert.ok(usos.length > 0, `${arquivo}: workflow sem actions`);
  for(const uso of usos){
    const ref = uso.split('@')[1] || '';
    assert.match(ref, /^[0-9a-f]{40}$/, `${arquivo}: action sem SHA imutável: ${uso}`);
  }
  assert.match(texto, /permissions:\s*\n\s*contents:\s*read/, `${arquivo}: sem permissão mínima`);
  assert.ok(!temGatilhoPerigoso(texto),
    `${arquivo}: gatilho que roda com segredo para texto de terceiros`);
  for(const expr of expressoesEmRun(texto)){
    expressoesVistas++;
    assert.match(expr, PERMITIDAS_EM_RUN,
      `${arquivo}: \${{ ${expr} }} dentro de run: — passe por env: e leia como variável do shell`);
  }
}
assert.ok(expressoesVistas >= 2, 'o leitor de run: não achou nem o número do build do TestFlight — está quebrado');

const workflow = readFileSync(join(dir, 'push-diario.yml'), 'utf8');

const nodeVersion = Number(workflow.match(/node-version:\s*['"]?(\d+)/)?.[1]);
assert.ok(nodeVersion >= 22, `Firebase Admin 14 exige Node >=22; workflow usa ${nodeVersion}`);

// dois disparos por dia: 12:00 UTC = 9h e 21:00 UTC = 18h de Brasília.
// Quem mexer aqui tem que mexer no PERIODO junto — é o cron que o escolhe.
const crons = [...workflow.matchAll(/-\s*cron:\s*'([^']+)'/g)].map(m => m[1]);
assert.deepStrictEqual(crons, ['0 12 * * *', '0 21 * * *'], `crons inesperados: ${crons}`);
assert.match(workflow, /PERIODO:.*'0 12 \* \* \*'.*'manha'/,
  'o PERIODO precisa derivar do cron da manhã');

const ios = readFileSync(join(dir, 'ios-build.yml'), 'utf8');

assert.match(ios, /runs-on:\s*macos-latest/, 'o build iOS precisa do runner macOS');

// ios-build.yml fica sem assinatura de propósito: roda sem secrets (até em PR
// de fork) e prova que a Release manual (perfil "Custta App Store" no
// pbxproj) não quebra um build sem assinatura. A assinatura de verdade e o
// envio moram em ios-testflight.yml.
assert.match(ios, /CODE_SIGNING_ALLOWED=NO/, 'o build precisa dispensar assinatura');
assert.match(ios, /CODE_SIGNING_REQUIRED=NO/, 'o build precisa dispensar assinatura');

// Rodar a cada push queima runner à toa — o build nativo só interessa quando
// o diff mexe em algo que pode quebrá-lo.
assert.ok(!/^on:\n(?:.*\n)*?\s{2}push:/m.test(ios),
  'o build iOS não pode disparar em todo push');
assert.match(ios, /workflow_dispatch:/, 'o build iOS precisa do botão manual');

// Capacitor 8 é SPM: não existe Podfile no projeto, e `pod install` aqui só
// falharia depois de dez minutos de runner pago. Os comentários do YAML saem
// antes da checagem — eles explicam justamente por que o passo não existe.
const iosSemComentario = ios.split('\n').filter(l => !/^\s*#/.test(l)).join('\n');
assert.ok(!/pod install/.test(iosSemComentario), 'projeto é SPM, não CocoaPods');
assert.ok(!existsSync(join(__dirname, '..', 'ios', 'App', 'Podfile')),
  'apareceu um Podfile: o build do CI assume SPM');

// Os pacotes locais do Package.swift apontam para node_modules, então npm ci
// precisa vir antes do xcodebuild.
assert.ok(ios.indexOf('npm ci') < ios.indexOf('xcodebuild \\'),
  'npm ci precisa rodar antes do xcodebuild');

// xcodebuild -scheme só enxerga scheme compartilhado; o do Xcode local fica em
// xcuserdata, que é ignorado pelo git e nunca chega no runner.
const scheme = join(__dirname, '..', 'ios', 'App', 'App.xcodeproj',
  'xcshareddata', 'xcschemes', 'App.xcscheme');
assert.ok(existsSync(scheme), 'falta o scheme compartilhado App.xcscheme');
const xml = readFileSync(scheme, 'utf8');
assert.match(xml, /BlueprintName\s*=\s*"App"/, 'scheme não aponta para o target App');
assert.match(xml, /ReferencedContainer\s*=\s*"container:App\.xcodeproj"/,
  'scheme aponta para container errado');

const tf = readFileSync(join(dir, 'ios-testflight.yml'), 'utf8');
const tfSemComentario = tf.split('\n').filter(l => !/^\s*#/.test(l)).join('\n');
assert.match(tf, /runs-on:\s*macos-latest/, 'o envio precisa do runner macOS');
assert.match(tf, /workflow_dispatch:/, 'o envio precisa do botão manual');
// Cada execução vira um build no TestFlight: nada de disparo em todo push.
assert.ok(!/^on:\n(?:.*\n)*?\s{2}push:/m.test(tf), 'o envio não pode disparar em push');
assert.match(tf, /cancel-in-progress:\s*false/, 'cancelar no meio pode matar um upload');
assert.ok(!/pod install/.test(tfSemComentario), 'projeto é SPM, não CocoaPods');
assert.ok(tf.indexOf('npm ci') < tf.indexOf('xcodebuild \\'), 'npm ci precisa rodar antes do xcodebuild');
// Re-run repete o run_number; a Apple recusa build repetido.
assert.match(tf, /CURRENT_PROJECT_VERSION="\$\{\{ github\.run_number \}\}\.\$\{\{ github\.run_attempt \}\}"/,
  'build number precisa crescer e não repetir em re-run');
assert.match(tf, /if:\s*always\(\)[\s\S]*delete-keychain/, 'keychain temporária precisa sumir mesmo com falha');
for(const s of ['ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_KEY_P8', 'APPLE_TEAM_ID', 'DIST_CERT_P12', 'DIST_CERT_SENHA', 'PERFIL_APP_STORE'])
  assert.match(tf, new RegExp(`secrets\\.${s}\\b`), `workflow não lê o secret ${s}`);
assert.ok(!/-----BEGIN/.test(tf), 'chave literal no workflow — repositório é público');
assert.match(tf, /AppleWWDRCAG3\.cer/, 'sem o intermediário WWDR G3 a identidade não é válida para assinar');

// PR de fork não recebe secrets — sem essa guarda o job roda vermelho com
// "secret ausente" em vez de simplesmente não disparar.
assert.match(tf, /github\.event\.pull_request\.head\.repo\.full_name\s*==\s*github\.repository/,
  'falta a guarda de PR de fork no job enviar');

// Perfil errado ainda assina, mas gera .ipa que a Apple recusa lá na frente —
// o Name e o TeamIdentifier do perfil precisam ser conferidos contra o
// esperado antes do archive.
assert.match(tf, /TeamIdentifier/, 'perfil precisa ter o TeamIdentifier conferido');
assert.match(tf, /!=\s*"Custta App Store"/, 'perfil precisa ter o Name conferido contra "Custta App Store"');
assert.match(tf, /TEAM"\s*!=\s*"\$APPLE_TEAM_ID"/,
  'perfil precisa comparar o time do perfil com APPLE_TEAM_ID');

// Sem jargão de plano interno sobrevivendo no comentário do workflow.
assert.ok(!/Task 2/.test(tf), 'comentário ainda referencia "Task 2" (jargão de plano interno)');

const exportOpts = readFileSync(join(__dirname, '..', 'ios', 'App', 'ExportOptions.plist'), 'utf8');
assert.match(exportOpts, /<key>method<\/key>\s*<string>app-store-connect<\/string>/);
assert.match(exportOpts, /<key>destination<\/key>\s*<string>upload<\/string>/);
assert.match(exportOpts, /<key>signingStyle<\/key>\s*<string>manual<\/string>/);
assert.match(exportOpts, /<key>teamID<\/key>\s*<string>4S7JKDKN27<\/string>/);
assert.match(exportOpts, /<key>br\.com\.custta\.app<\/key>\s*<string>Custta App Store<\/string>/);

// Pacotes Swift: o ios-build tem um botão para resolver de novo e mostrar o Package.resolved
// novo, que é como a versão travada é atualizada.
assert.match(ios, /resolver_de_novo:/, 'ios-build sem o botão de resolver os pacotes Swift de novo');

/* Pacotes Swift travados: o xcodebuild dos dois workflows usa só as versões do
   Package.resolved versionado, e cada pacote vem de repositório de dono revisado,
   preso por versão e commit — nunca por branch. Versão nova entra por commit. */
// googleads: google-ads-on-device-conversion-ios-sdk, puxado pelo GoogleAppMeasurement do Firebase.
const DONOS_SWIFT = new Set(['ionic-team', 'firebase', 'google', 'openid', 'googleads']);
function pinsForaDaLista(pins){
  return pins.filter(p => {
    const m = /^https:\/\/github\.com\/([^/]+)\/[^/]+?(?:\.git)?$/.exec(p.location || '');
    return !m || !DONOS_SWIFT.has(m[1]) || !/^[0-9a-f]{40}$/.test(p.state?.revision || '') || !p.state?.version;
  }).map(p => p.identity || p.location);
}
const commit40 = 'a'.repeat(40);
assert.deepStrictEqual(pinsForaDaLista([
  { identity: 'estranho', location: 'https://github.com/outro-dono/x.git', state: { revision: commit40, version: '1.0.0' } },
  { identity: 'em-branch', location: 'https://github.com/firebase/y.git', state: { revision: commit40, branch: 'main' } },
  { identity: 'ok', location: 'https://github.com/google/z', state: { revision: commit40, version: '2.0.0' } },
]), ['estranho', 'em-branch']);
for(const [nome, yml] of [['ios-build', iosSemComentario], ['ios-testflight', tfSemComentario]])
  assert.match(yml, /-onlyUsePackageVersionsFromResolvedFile/, `${nome}: xcodebuild sem trava de versão dos pacotes Swift`);
const resolved = join(__dirname, '..', 'ios', 'App', 'App.xcodeproj', 'project.xcworkspace', 'xcshareddata', 'swiftpm', 'Package.resolved');
assert.ok(existsSync(resolved), 'falta o Package.resolved versionado');
const pins = JSON.parse(readFileSync(resolved, 'utf8')).pins || [];
assert.ok(pins.some(p => /capacitor-swift-pm/.test(p.location)), 'o Package.resolved não tem o Capacitor — arquivo errado?');
assert.deepStrictEqual(pinsForaDaLista(pins), [], 'pacote Swift de dono não revisado ou preso a branch');

/* App nativo (app-ios/): núcleo contra os vetores do site e app no simulador, num macOS fixo. */
const appIos = readFileSync(join(dir, 'app-ios.yml'), 'utf8');
const appIosSemComentario = appIos.split('\n').filter(l => !/^\s*#/.test(l)).join('\n');
assert.match(appIos, /runs-on:\s*macos-26/, 'o app nativo precisa do runner macOS 26 (Xcode 26)');
assert.match(appIos, /swift test --package-path app-ios\/CusttaNucleo/, 'sem o swift test do núcleo');
assert.match(appIos, /TZ:\s*America\/Sao_Paulo/, 'os testes do núcleo rodam no fuso dos vetores');
assert.match(appIos, /DEVELOPER_DIR:\s*\/Applications\/Xcode_26\.6\.app\/Contents\/Developer/, 'o Xcode da CI é fixo: o padrão do runner muda sem aviso');
for(const caminho of ['app-ios/**', 'calc.js', 'dados.js', 'push.js', 'cadastro.js', 'teclado.js', 'scripts/vetores-calc.mjs', 'scripts/simulador-ios.mjs', 'tests/vetores/**', '.github/workflows/app-ios.yml'])
  assert.ok(appIos.includes(`- '${caminho}'`), `app-ios.yml não dispara quando ${caminho} muda`);
// Todo script que o app-ios.yml cita fora de comentário, e o que ele importa do repositório, dispara o workflow: sem isso, o
// PR que só mexe num deles passa sem rodar o job que o usa (decisão do Giovani, 08/12/2026, quando as guardas dos testes
// repetidos e refeitos e o script dos portões estavam de fora). O script conta com flag no node, entre aspas ou chamado por
// outro executor, e a importação, com qualquer aspa; o que um glob do paths cobre, como o tests/vetores/**, já dispara.
const caminhosDoAppIos = [...(/\n  pull_request:\n    paths:\n((?:      - .*\n)+)/.exec(appIos)?.[1] ?? '').matchAll(/- '([^']+)'/g)].map(m => m[1]);
const cobre = arquivo => caminhosDoAppIos.some(c => (c.endsWith('/**') ? arquivo.startsWith(c.slice(0, -2)) : c === arquivo));
const usadosPeloAppIos = new Set([...appIosSemComentario.matchAll(/(?<![\w./-])(?:\.\/)?(scripts\/[\w.-]+\.(?:mjs|cjs|js|sh))/g)].map(m => m[1]));
for (const script of usadosPeloAppIos) // o Set cresce durante o laço: o que as importações importam também entra
  if (/\.[mc]?js$/.test(script)) // um .sh entra no conjunto, mas não é lido
    for (const [, , relativo] of readFileSync(join(__dirname, '..', script), 'utf8').matchAll(/(?:\bfrom|\bimport|\brequire\(|\bimport\()\s*(['"`])(\.{1,2}\/[^'"`]+)\1/g))
      usadosPeloAppIos.add(posix.join(posix.dirname(script), relativo));
assert.ok(usadosPeloAppIos.has('scripts/simulador-ios.mjs'), 'o leitor dos scripts do app-ios.yml não acha nem o do simulador');
assert.deepStrictEqual([...usadosPeloAppIos].filter(arquivo => !cobre(arquivo)), [],
  'o app-ios.yml roda estes scripts e não dispara quando eles mudam');
assert.ok(!/^on:\n(?:.*\n)*?\s{2}push:/m.test(appIos), 'o app nativo não roda em todo push');
assert.match(appIos, /workflow_dispatch:/, 'o app nativo precisa do botão manual');
assert.match(appIos, /resolver_de_novo:/, 'sem o botão de resolver os pacotes Swift do app nativo de novo');
assert.match(appIosSemComentario, /- name: Resolver os pacotes Swift de novo\n\s+if: inputs\.resolver_de_novo\n/, 'o passo de resolver de novo só roda no botão (if: inputs.resolver_de_novo)');
assert.equal((appIosSemComentario.match(/CODE_SIGNING_ALLOWED=NO/g) || []).length, 23, 'build, testes, os testes da etapa 3 (app-etapa3, app-etapa3-b, app-etapa3-c e app-etapa3-d), os quatro laudos, auditoria (as duas rodadas), o unidade (build e testes) e os nove jobs da etapa 4 sem assinatura');
assert.match(appIosSemComentario, /-project app-ios\/Custta\.xcodeproj[\s\S]*-configuration Release[\s\S]*CODE_SIGNING_ALLOWED=NO/, 'o app compila em Release sem assinatura');
assert.match(appIosSemComentario, /xcodebuild test[\s\S]*-destination "\$DESTINO"/, 'os testes rodam no simulador escolhido pelo script');
assert.equal((appIosSemComentario.match(/-onlyUsePackageVersionsFromResolvedFile/g) || []).length, 23, 'build, testes, os testes da etapa 3 (app-etapa3, app-etapa3-b, app-etapa3-c e app-etapa3-d), os quatro laudos, auditoria (as duas rodadas), o unidade (build e testes) e os nove jobs da etapa 4 com os pacotes travados');
// O laudo de leitura e as auditorias moram nos jobs laudo, laudo-parte3, laudo-etapa3, laudo-etapa3-b e auditoria, em
// paralelo: o app pula os dois. O laudo roda a leitura; o laudo-parte3 (as leituras da parte 3 da etapa 2), o laudo-etapa3 e
// o laudo-etapa3-b (as da etapa 3) e o auditoria rodam as leituras que o laudo pula, e o auditoria também as auditorias, menos
// as da parte 3 e as da etapa 3, que rodam no laudo-parte3, no laudo-etapa3 e no laudo-etapa3-b, para cada job caber no teto
// com folga.
// Cada job vai do nome até o próximo job (as linhas de comentário já saíram).
const jobAppIos = nome => (appIosSemComentario.match(new RegExp(`\\n  ${nome}:\\n(?:(?!\\n  \\S)[\\s\\S])*`)) || [''])[0];
const jobApp = jobAppIos('app'), jobLaudo = jobAppIos('laudo'), jobParte3 = jobAppIos('laudo-parte3'), jobAuditoria = jobAppIos('auditoria');
const jobEtapa3 = jobAppIos('laudo-etapa3'), jobEtapa3b = jobAppIos('laudo-etapa3-b'), jobAppEtapa3 = jobAppIos('app-etapa3');
const jobAppEtapa3b = jobAppIos('app-etapa3-b');
const jobAppEtapa3c = jobAppIos('app-etapa3-c'), jobAppEtapa3d = jobAppIos('app-etapa3-d');
// Os jobs da etapa 4 (as telas da análise) e os dos portões por superfície.
const jobAppEtapa4 = jobAppIos('app-etapa4'), jobAppEtapa4b = jobAppIos('app-etapa4-b'), jobLaudoEtapa4 = jobAppIos('laudo-etapa4'), jobAuditoriaEtapa4 = jobAppIos('auditoria-etapa4');
const jobLaudoEtapa4b = jobAppIos('laudo-etapa4-b'), jobLaudoEtapa4c = jobAppIos('laudo-etapa4-c'), jobLaudoEtapa4d = jobAppIos('laudo-etapa4-d'), jobAuditoriaEtapa4b = jobAppIos('auditoria-etapa4-b');
const jobAuditoriaEtapa4c = jobAppIos('auditoria-etapa4-c');
const jobPortoes = jobAppIos('portoes'), jobUnidade = jobAppIos('unidade'), jobNucleo = jobAppIos('nucleo');
assert.match(jobApp, /-skip-testing:CusttaUITests\/LeituraNoVidroUITests[\s\S]*-skip-testing:CusttaUITests\/AuditoriaUITests/,
  'o job app pula o laudo e as auditorias');
assert.match(jobLaudo, /-only-testing:CusttaUITests\/LeituraNoVidroUITests \\\n/, 'o job laudo roda o laudo de leitura');
assert.ok(!/AuditoriaUITests/.test(jobLaudo), 'as auditorias rodam no auditoria e nos outros laudos, não no laudo');
assert.match(jobAuditoria, /-only-testing:CusttaUITests\/AuditoriaUITests \\\n/, 'o job auditoria roda as auditorias');
assert.ok(!/-only-testing:CusttaUITests\/LeituraNoVidroUITests \\\n/.test(jobAuditoria + jobParte3 + jobEtapa3 + jobEtapa3b), 'o laudo-parte3, o laudo-etapa3, o laudo-etapa3-b e o auditoria rodam só as leituras que o laudo pula');
assert.match(jobEtapa3, /-only-testing:CusttaUITests\/LeituraNoVidroUITests\/\w+ \\\n/, 'o job laudo-etapa3 roda as leituras da etapa 3');
assert.match(jobEtapa3b, /-only-testing:CusttaUITests\/LeituraNoVidroUITests\/\w+ \\\n/, 'o job laudo-etapa3-b roda as leituras da etapa 3 que não cabem no laudo-etapa3');
assert.match(jobParte3, /-only-testing:CusttaUITests\/LeituraNoVidroUITests\/\w+ \\\n/, 'o job laudo-parte3 roda as leituras da parte 3');
// Nenhuma leitura se perde nem roda duas vezes: a que o laudo pula roda no laudo-parte3, no laudo-etapa3, no laudo-etapa3-b ou
// no auditoria, e só nele.
const leiturasDe = (job, opcao) => [...job.matchAll(new RegExp(`-${opcao}-testing:CusttaUITests/LeituraNoVidroUITests/(\\w+)`, 'g'))].map(m => m[1]).sort();
const puladasNoLaudo = leiturasDe(jobLaudo, 'skip');
assert.deepStrictEqual([...leiturasDe(jobParte3, 'only'), ...leiturasDe(jobEtapa3, 'only'), ...leiturasDe(jobEtapa3b, 'only'), ...leiturasDe(jobAuditoria, 'only')].sort(),
  puladasNoLaudo, 'a leitura que o laudo pula roda num dos outros quatro, uma vez só, e eles só rodam essas');
const leituraNoVidro = readFileSync(join(__dirname, '..', 'app-ios', 'CusttaUITests', 'LeituraNoVidroUITests.swift'), 'utf8');
for(const metodo of puladasNoLaudo)
  assert.match(leituraNoVidro, new RegExp(`func ${metodo}\\(`), `o app-ios.yml divide ${metodo}, que não existe mais no LeituraNoVidroUITests`);
// As auditorias da parte 3 e as da etapa 3 rodam no laudo-parte3, no laudo-etapa3 e no laudo-etapa3-b: a que o auditoria
// pula roda num deles, uma vez só, e só ela.
const auditoriasDe = (job, opcao) => [...job.matchAll(new RegExp(`-${opcao}-testing:CusttaUITests/AuditoriaUITests/(\\w+)`, 'g'))].map(m => m[1]).sort();
const puladasNoAuditoria = auditoriasDe(jobAuditoria, 'skip');
assert.deepStrictEqual([...auditoriasDe(jobParte3, 'only'), ...auditoriasDe(jobEtapa3, 'only'), ...auditoriasDe(jobEtapa3b, 'only')].sort(), puladasNoAuditoria,
  'a auditoria que o auditoria pula roda no laudo-parte3, no laudo-etapa3 ou no laudo-etapa3-b, uma vez só, e só ela');
assert.ok(!/-only-testing:CusttaUITests\/AuditoriaUITests \\\n/.test(jobParte3 + jobEtapa3 + jobEtapa3b), 'o laudo-parte3, o laudo-etapa3 e o laudo-etapa3-b rodam só as auditorias que o auditoria pula');
const auditoria = readFileSync(join(__dirname, '..', 'app-ios', 'CusttaUITests', 'AuditoriaUITests.swift'), 'utf8');
for(const metodo of puladasNoAuditoria)
  assert.match(auditoria, new RegExp(`func ${metodo}\\(`), `o app-ios.yml divide ${metodo}, que não existe mais no AuditoriaUITests`);
for(const [nome, job] of [['laudo', jobLaudo], ['laudo-parte3', jobParte3], ['laudo-etapa3', jobEtapa3], ['laudo-etapa3-b', jobEtapa3b], ['auditoria', jobAuditoria],
  ['laudo-etapa4', jobLaudoEtapa4], ['laudo-etapa4-b', jobLaudoEtapa4b], ['laudo-etapa4-c', jobLaudoEtapa4c], ['laudo-etapa4-d', jobLaudoEtapa4d],
  ['auditoria-etapa4', jobAuditoriaEtapa4], ['auditoria-etapa4-b', jobAuditoriaEtapa4b], ['auditoria-etapa4-c', jobAuditoriaEtapa4c]]){
  assert.match(job, /\n    runs-on: macos-26\n/, `o job ${nome} roda no macOS 26 fixo`);
  assert.match(job, /\n\s+TEST_RUNNER_CUSTTA_VARREDURA: curta\n/, `o job ${nome} usa a varredura curta (a lista sob a cápsula só em 0, 20, 40 e 260 pt)`);
}
// Os testes de tela da etapa 3 rodam do app-etapa3 ao app-etapa3-d (o app-etapa3 não cresce mais: 55 a 58,8 min; o
// app-etapa3-b, com as suítes do PR 3, chegaria a ~50; o app-etapa3-d leva a guarda das pilhas preguiçosas, que não cabia
// em nenhum), em paralelo com o app, que passou do teto de 75 min com eles. Cada suíte de tela que o app pula (inteira) roda
// noutro job, uma vez só: as leituras e as auditorias nos laudos e no auditoria (teste por teste, acima), e as outras,
// inteiras, num dos quatro app-etapa3, que só rodam o que o app pula. Pega a suíte que sai do app e não entra em nenhum
// job, a que entra num deles sem sair do app (roda duas vezes) e a que entra em dois deles.
const suitesInteiras = (job, opcao) => [...job.matchAll(new RegExp(`-${opcao}-testing:CusttaUITests/(\\w+)(?![\\w/])`, 'g'))].map(m => m[1]);
const suitesQueRodam = job => [...job.matchAll(/-only-testing:CusttaUITests\/(\w+)/g)].map(m => m[1]);
assert.ok(!/-skip-testing:CusttaUITests\/\w+\//.test(jobApp), 'o app pula suítes de tela inteiras');
for(const [nome, job] of [['app-etapa3', jobAppEtapa3], ['app-etapa3-b', jobAppEtapa3b], ['app-etapa3-c', jobAppEtapa3c], ['app-etapa3-d', jobAppEtapa3d],
  ['app-etapa4', jobAppEtapa4], ['app-etapa4-b', jobAppEtapa4b], ['laudo-etapa4', jobLaudoEtapa4], ['laudo-etapa4-b', jobLaudoEtapa4b], ['laudo-etapa4-c', jobLaudoEtapa4c],
  ['laudo-etapa4-d', jobLaudoEtapa4d], ['auditoria-etapa4', jobAuditoriaEtapa4], ['auditoria-etapa4-b', jobAuditoriaEtapa4b],
  ['auditoria-etapa4-c', jobAuditoriaEtapa4c]]){
  assert.ok(!/-(?:only|skip)-testing:CusttaUITests\/\w+\//.test(job), `o ${nome} roda suítes de tela inteiras`);
  assert.ok(suitesInteiras(job, 'only').length > 0, `o ${nome} roda só as suítes dele (sem -only-testing, rodaria todas)`);
  assert.match(job, /\n    runs-on: macos-26\n/, `o job ${nome} roda no macOS 26 fixo`);
}
const puladasNoApp = suitesInteiras(jobApp, 'skip');
const nosLaudos = [...new Set([jobLaudo, jobParte3, jobEtapa3, jobEtapa3b, jobAuditoria].flatMap(suitesQueRodam))];
const daEtapa4 = [jobAppEtapa4, jobAppEtapa4b, jobLaudoEtapa4, jobLaudoEtapa4b, jobLaudoEtapa4c, jobLaudoEtapa4d, jobAuditoriaEtapa4, jobAuditoriaEtapa4b, jobAuditoriaEtapa4c].flatMap(job => suitesInteiras(job, 'only'));
assert.deepStrictEqual([...nosLaudos, ...[jobAppEtapa3, jobAppEtapa3b, jobAppEtapa3c, jobAppEtapa3d].flatMap(job => suitesInteiras(job, 'only')), ...daEtapa4].sort(), [...puladasNoApp].sort(),
  'a suíte de tela que o app pula roda nos laudos, no auditoria, no app-etapa3, no app-etapa3-b, no app-etapa3-c, no app-etapa3-d ou num job da etapa 4, uma vez só, e eles rodam só o que o app pula');
// O app passou de 85 min e foi cortado no teto de 90 três vezes, em 26 e 27/11 (33f611c, #129 e #131):
// o GastoUITests, a maior suíte dele (25 testes, 20 a 23 min), roda no app-etapa3-b, que levava de 26 a 29 min. Com ele, o
// app-etapa3-b levou 49,5 min (run 46060006917); numa VM 1,5x mais lenta seriam 74, rente ao teto de 75, que passou a 90.
assert.deepStrictEqual(suitesInteiras(jobAppEtapa3b, 'only').sort(), ['DetalheDoTopicoUITests', 'GastoUITests'],
  'o app-etapa3-b roda o detalhe do tópico e o GastoUITests, que saiu do app');
assert.match(jobAppEtapa3b, /\n    timeout-minutes: 90\n/, 'o app-etapa3-b, com o GastoUITests, tem teto de 90 min');
assert.match(jobApp, /\n    timeout-minutes: 90\n/, 'o app, sem o GastoUITests, fica no teto de 90 min');
// A guarda das pilhas preguiçosas (#134), ~16 min em 8 cenas, num job só dela: no app-etapa3-b, com o Gasto, ela levaria o
// job a 58 a 65 min, e de 88 a 98 numa VM lenta (Lupa, 01/12).
assert.deepStrictEqual(suitesInteiras(jobAppEtapa3d, 'only'), ['RolagemNaMaiorLetraUITests'],
  'o app-etapa3-d roda a guarda das pilhas preguiçosas, e só ela');
assert.match(jobAppEtapa3d, /\n    timeout-minutes: 60\n/, 'o app-etapa3-d, com as 8 cenas (~24 min, ~36 numa VM lenta), tem teto de 60 min');
// As telas da análise: toda suíte de tela da pasta CusttaUITests/Analise roda num job da etapa 4, e eles só rodam as dela. No
// nível telas, o app não roda: a suíte da análise que ficasse com ele não rodaria em PR nenhum que só mexe na análise.
const pastaDaAnalise = join(__dirname, '..', 'app-ios', 'CusttaUITests', 'Analise');
const suitesDaAnalise = readdirSync(pastaDaAnalise).filter(f => f.endsWith('.swift'))
  .flatMap(f => [...readFileSync(join(pastaDaAnalise, f), 'utf8').matchAll(/^(?:@MainActor\s+)?final class (\w+): XCTestCase/gm)].map(m => m[1]));
assert.ok(suitesDaAnalise.length >= 4, `as suítes de tela da análise: ${suitesDaAnalise}`);
assert.deepStrictEqual([...daEtapa4].sort(), [...suitesDaAnalise].sort(),
  'cada suíte de CusttaUITests/Analise roda num job da etapa 4 (app-etapa4, app-etapa4-b, laudo-etapa4, laudo-etapa4-b, laudo-etapa4-c, laudo-etapa4-d, auditoria-etapa4, auditoria-etapa4-b ou auditoria-etapa4-c), uma vez só, e eles só rodam as dela');
// Uma suíte vazia passa verde com 0 teste: cada uma tem teste, na classe ou numa extension dela da pasta. Conta só o que o
// XCTest roda: `func test…()` sem parâmetro, dentro do tipo. Uma função solta na coluna 0, ou com parâmetro, não é teste, e
// `teste…` é nome natural de função de apoio (Lupa, revisão do #163, menor 2).
const testesDaSuite = suite => readdirSync(pastaDaAnalise).filter(f => f.endsWith('.swift'))
  .flatMap(f => readFileSync(join(pastaDaAnalise, f), 'utf8').split(/\n(?=(?:@MainActor\s+)?(?:final class|class|extension|struct|enum|protocol) )/))
  .filter(bloco => new RegExp(`^(?:@MainActor\\s+)?(?:final class|extension) ${suite}\\b`).test(bloco))
  .flatMap(bloco => [...bloco.matchAll(/\n[ \t]+(?:@MainActor\s+)?func (test\w*)\(\)/g)].map(m => m[1]));
for(const suite of suitesDaAnalise)
  assert.ok(testesDaSuite(suite).length > 0, `a ${suite} roda num job da etapa 4 sem teste nenhum: passaria verde com 0 teste`);
// O laudo dos Gráficos (etapa 4, marco 2) num job só dele: na fatia 3 do 2a, as cenas de texto e os testes de tela dos
// Gráficos levavam o app-etapa4 a 45,7 min projetados, acima dos ~45 do spec. Ele nasce com as marcas da faixa do Vale a
// pena, que saíram do LeituraDaAnaliseUITests.
assert.deepStrictEqual(suitesInteiras(jobLaudoEtapa4b, 'only'), ['LeituraDosGraficosUITests'], 'o laudo-etapa4-b roda o laudo dos Gráficos, e só ele');
assert.match(jobLaudoEtapa4b, /\n    timeout-minutes: 60\n/, 'o laudo-etapa4-b tem o teto de 60 min dos jobs da etapa 4');
// As marcas dos Gráficos num job só delas: no 2b (#165), o laudo-etapa4-b mediu 40,2 min, e as marcas do gasto por mês
// o levariam de 44 a 61 min projetados, acima dos ~42 do plano. Elas rodaram no laudo-etapa4 e vêm para cá com as do
// anel, que saem do LeituraDosGraficosUITests.
assert.deepStrictEqual(suitesInteiras(jobLaudoEtapa4c, 'only'), ['MarcasDosGraficosUITests'], 'o laudo-etapa4-c roda as marcas dos Gráficos, e só elas');
assert.match(jobLaudoEtapa4c, /\n    timeout-minutes: 60\n/, 'o laudo-etapa4-c tem o teto de 60 min dos jobs da etapa 4');
// As leituras da análise que não cabem no laudo-etapa4, num job só delas: o laudo-etapa4 chegou a 41,1 min depois do 2c
// (#174), e o laudo do Relatório não cabe nele. O job nasce com a leitura dos estados do Vale a pena, que saiu do
// LeituraDaAnaliseUITests.
assert.deepStrictEqual(suitesInteiras(jobLaudoEtapa4d, 'only'), ['OutrasLeiturasDaAnaliseUITests'], 'o laudo-etapa4-d roda as outras leituras da análise, e só elas');
assert.match(jobLaudoEtapa4d, /\n    timeout-minutes: 60\n/, 'o laudo-etapa4-d tem o teto de 60 min dos jobs da etapa 4');
// As auditorias da análise que rodam à parte, num job só delas: as do Vale a pena, que no 7º push do 2b (#165) levaram 9,0
// dos 35,1 min do auditoria-etapa4, e a da evolução na maior letra, que o 2c pôs aqui, como extension da mesma classe. A
// cena da legenda dos Gráficos ficou no auditoria-etapa4, e a da evolução na letra padrão foi ao auditoria-etapa4-c.
assert.deepStrictEqual(suitesInteiras(jobAuditoriaEtapa4b, 'only'), ['OutrasAuditoriasDaAnaliseUITests'], 'o auditoria-etapa4-b roda as outras auditorias da análise, e só elas');
assert.match(jobAuditoriaEtapa4b, /\n    timeout-minutes: 60\n/, 'o auditoria-etapa4-b tem o teto de 60 min dos jobs da etapa 4');
// As auditorias do Relatório num job só delas: o auditoria-etapa4-b mediu até 33,3 min depois do 2c (#173), e com elas
// chegaria ao portão de 45 min. O job nasce com a auditoria da evolução na letra padrão, que saiu do auditoria-etapa4-b.
assert.deepStrictEqual(suitesInteiras(jobAuditoriaEtapa4c, 'only'), ['AuditoriasDoRelatorioUITests'], 'o auditoria-etapa4-c roda as auditorias do Relatório, e só elas');
assert.match(jobAuditoriaEtapa4c, /\n    timeout-minutes: 60\n/, 'o auditoria-etapa4-c tem o teto de 60 min dos jobs da etapa 4');
// Os testes de tela do Relatório (etapa 4, marco 3) num job só deles: o app-etapa4 passou de 45 min em dois runs depois
// do 2c (46,1 no #175), e o marco 3 não põe nada nele. O job nasce com o teste da costura do Relatório, que saiu do
// AnaliseUITests.
assert.deepStrictEqual(suitesInteiras(jobAppEtapa4b, 'only'), ['RelatorioUITests'], 'o app-etapa4-b roda os testes de tela do Relatório, e só eles');
assert.match(jobAppEtapa4b, /\n    timeout-minutes: 60\n/, 'o app-etapa4-b tem o teto de 60 min dos jobs da etapa 4');
assert.ok(existsSync(join(__dirname, '..', 'app-ios', 'CusttaTests', 'Analise')), 'os testes de unidade da análise moram em CusttaTests/Analise (o filtro de portões conta com a pasta)');
const telas = readdirSync(join(__dirname, '..', 'app-ios', 'CusttaUITests'), { recursive: true }).filter(f => f.endsWith('.swift'))
  .map(f => readFileSync(join(__dirname, '..', 'app-ios', 'CusttaUITests', f), 'utf8')).join('\n');
for(const suite of puladasNoApp)
  assert.match(telas, new RegExp(`\\bclass ${suite}\\b`), `o app-ios.yml divide ${suite}, que não existe no CusttaUITests`);
// O resultado sobe também quando o job é cancelado: o run 39710458060 foi cortado no teto e ficou sem xcresult. Os laudos e
// as auditorias também: no run 45863923045, o auditoria foi cortado aos 62 min e o xcresult dele não subiu. O app-etapa3-b,
// que repete o teste que cai, também sobe o dele quando um teste repetiu, e o auditoria, quando um teste foi refeito no fim
// do job (abaixo, com a repetição e com os refeitos).
for(const [nome, job, resultado] of [['app', jobApp, 'testes'], ['app-etapa3', jobAppEtapa3, 'testes-etapa3'],
  ['app-etapa3-c', jobAppEtapa3c, 'testes-etapa3-c'], ['app-etapa3-d', jobAppEtapa3d, 'testes-etapa3-d'], ['app-etapa4', jobAppEtapa4, 'testes-etapa4'],
  ['app-etapa4-b', jobAppEtapa4b, 'testes-etapa4-b'], ['unidade', jobUnidade, 'unidade'],
  ['laudo', jobLaudo, 'laudo'], ['laudo-parte3', jobParte3, 'laudo-parte3'], ['laudo-etapa3', jobEtapa3, 'laudo-etapa3'],
  ['laudo-etapa3-b', jobEtapa3b, 'laudo-etapa3-b'], ['laudo-etapa4', jobLaudoEtapa4, 'laudo-etapa4'], ['laudo-etapa4-b', jobLaudoEtapa4b, 'laudo-etapa4-b'], ['laudo-etapa4-c', jobLaudoEtapa4c, 'laudo-etapa4-c'],
  ['laudo-etapa4-d', jobLaudoEtapa4d, 'laudo-etapa4-d'],
  ['auditoria-etapa4', jobAuditoriaEtapa4, 'auditoria-etapa4'], ['auditoria-etapa4-b', jobAuditoriaEtapa4b, 'auditoria-etapa4-b'],
  ['auditoria-etapa4-c', jobAuditoriaEtapa4c, 'auditoria-etapa4-c']])
  assert.match(job, new RegExp(`-resultBundlePath "\\$RUNNER_TEMP/${resultado}\\.xcresult"[\\s\\S]*\\n\\s+if: failure\\(\\) \\|\\| cancelled\\(\\)\\n[\\s\\S]*path: \\$\\{\\{ runner\\.temp \\}\\}/${resultado}\\.xcresult`),
    `o job ${nome} guarda o próprio resultado quando reprova e quando é cortado no teto`);
/* Portões por superfície (spec da etapa 4): o job portoes escolhe o nível pelo diff do PR, e cada job diz em que nível roda.
   Um job novo sem nível reprova aqui: a tabela é a lista inteira dos jobs do app-ios.yml. Só o `if` exato de cada nível
   passa; o de quem roda no nível tudo é escrito pela negativa, para o job rodar na dúvida (o portoes falhou ou não disse
   nada) e só ser pulado quando o filtro disse nucleo ou telas. */
const SE = {
  tudo: "${{ !cancelled() && needs.portoes.outputs.nivel != 'nucleo' && needs.portoes.outputs.nivel != 'telas' }}",
  telasETudo: "${{ !cancelled() && needs.portoes.outputs.nivel != 'nucleo' }}",
  nucleoETelas: "${{ !cancelled() && (needs.portoes.outputs.nivel == 'nucleo' || needs.portoes.outputs.nivel == 'telas') }}",
};
const NIVEL_DOS_JOBS = {
  portoes: null, nucleo: null,
  app: 'tudo', 'app-etapa3': 'tudo', 'app-etapa3-b': 'tudo', 'app-etapa3-c': 'tudo', 'app-etapa3-d': 'tudo',
  laudo: 'tudo', 'laudo-parte3': 'tudo', 'laudo-etapa3': 'tudo', 'laudo-etapa3-b': 'tudo', auditoria: 'tudo',
  unidade: 'nucleoETelas',
  'app-etapa4': 'telasETudo', 'app-etapa4-b': 'telasETudo', 'laudo-etapa4': 'telasETudo', 'laudo-etapa4-b': 'telasETudo', 'laudo-etapa4-c': 'telasETudo', 'laudo-etapa4-d': 'telasETudo', 'auditoria-etapa4': 'telasETudo',
  'auditoria-etapa4-b': 'telasETudo', 'auditoria-etapa4-c': 'telasETudo',
};
const jobsDoAppIos = [...appIosSemComentario.slice(appIosSemComentario.indexOf('\njobs:\n')).matchAll(/\n  ([\w-]+):\n/g)].map(m => m[1]);
assert.deepStrictEqual(jobsDoAppIos.sort(), Object.keys(NIVEL_DOS_JOBS).sort(), 'todo job do app-ios.yml tem nível na tabela dos portões, e a tabela não tem job que não existe');
for(const [nome, nivel] of Object.entries(NIVEL_DOS_JOBS)){
  const job = jobAppIos(nome);
  const condicoes = [...job.matchAll(/\n    (needs|if): (.*)/g)].map(m => `${m[1]}: ${m[2]}`);
  assert.deepStrictEqual(condicoes, nivel ? ['needs: portoes', `if: ${SE[nivel]}`] : [],
    nivel ? `o job ${nome} roda no nível ${nivel}: needs: portoes e o if exato desse nível` : `o job ${nome} roda em todo nível, sem needs nem if`);
  assert.ok(!/continue-on-error/.test(job), `o job ${nome} é portão: nenhum passa com erro`);
}
// O portoes roda no Ubuntu (não ocupa vaga de macOS), lê o diff do commit de merge do PR e entrega o nível.
assert.match(jobPortoes, /\n    runs-on: ubuntu-latest\n/, 'o portoes roda no Ubuntu');
assert.match(jobPortoes, /\n    outputs:\n      nivel: \$\{\{ steps\.nivel\.outputs\.nivel \}\}\n/, 'o portoes entrega o nível aos outros jobs');
assert.match(jobPortoes, /fetch-depth: 2\n/, 'o portoes precisa do 1º pai do merge do PR (HEAD^1) para o diff');
assert.match(jobPortoes, /\n        id: nivel\n        env:\n          EVENTO: \$\{\{ github\.event_name \}\}\n          NIVEL: \$\{\{ inputs\.nivel \}\}\n/, 'o evento e o nível pedido entram por env:');
assert.match(jobPortoes, /if \[ "\$EVENTO" = pull_request \]; then\n\s+node scripts\/portoes-app-ios\.mjs\n\s+else\n\s+node scripts\/portoes-app-ios\.mjs --nivel "\$NIVEL"\n\s+fi\n/,
  'no PR, o nível sai do diff; no botão, do nível pedido');
assert.ok(existsSync(join(__dirname, '..', 'scripts', 'portoes-app-ios.mjs')), 'falta o script dos portões');
assert.match(appIos, /\n      nivel:\n(?:.*\n)*?        type: choice\n        default: tudo\n        options:\n          - tudo\n          - telas\n          - nucleo\n/, 'no botão, o nível é escolhido, e o padrão é tudo');
// O unidade faz, nos níveis sem o app, o que o app faz além dos testes de tela: a Release sem assinatura e a unidade.
assert.match(jobUnidade, /-configuration Release[\s\S]*CODE_SIGNING_ALLOWED=NO[\s\S]*-only-testing:CusttaTests \\\n/, 'o unidade compila a Release sem assinatura e roda os testes de unidade');
assert.ok(!/CusttaUITests/.test(jobUnidade), 'o unidade não roda teste de tela');
for(const job of Object.keys(NIVEL_DOS_JOBS))
  assert.match(jobAppIos(job), /\n    timeout-minutes: \d+\n/, `o job ${job} do app nativo precisa de timeout-minutes (sem ele, um job travado só cai em 6 h)`);
// O resultado de cada job sobe com um nome só dele: no mesmo run o upload-artifact não aceita o mesmo nome duas vezes, e dois
// jobs reprovados juntos perderiam um dos resultados.
const artefatos = [...appIosSemComentario.matchAll(/uses: actions\/upload-artifact@[^\n]*\n\s+with:\n\s+name: (\S+)\n/g)].map(m => m[1]);
assert.ok(artefatos.length >= 7, `os resultados que sobem: ${artefatos.length}`);
assert.equal(new Set(artefatos).size, artefatos.length, `cada job sobe o resultado com um nome só dele: ${artefatos}`);
/* A repetição do teste que cai (decisão do Giovani, 02/12/2026): só no app-etapa3-b, uma vez (-test-iterations 2), no mesmo
   runner (sem -test-repetition-relaunch-enabled: a espera da 1ª abertura atrasada do Abrir.swift mora no processo do runner)
   e só na linha de comando. Um verde com repetição diz "Passed, 0 failed" no resumo do xcresult: o passo dos repetidos
   (scripts/testes-repetidos.mjs) lê o log e o xcresult, avisa, fica vermelho com trava do app ou 2+ repetidos e faz o
   xcresult subir também no verde. Com tee no meio, só o pipefail deixa a queda do xcodebuild reprovar o passo. */
const flagsDeRepeticao = /-retry-tests-on-failure|-test-iterations|-run-tests-until-failure|-test-repetition-relaunch-enabled/;
assert.deepStrictEqual(jobsDoAppIos.filter(nome => flagsDeRepeticao.test(jobAppIos(nome))), ['app-etapa3-b'], 'só o app-etapa3-b repete o teste que cai');
assert.match(jobAppEtapa3b, /\n            -resultBundlePath "\$RUNNER_TEMP\/testes-etapa3-b\.xcresult" \\\n            -retry-tests-on-failure \\\n            -test-iterations 2 \\\n/,
  'o app-etapa3-b repete o teste que cai uma vez só: -retry-tests-on-failure com -test-iterations 2');
for(const flag of ['-test-repetition-relaunch-enabled', '-run-tests-until-failure'])
  assert.ok(!jobAppEtapa3b.includes(flag), `o app-etapa3-b não usa ${flag}: a repetição roda no mesmo runner e só quando o teste cai`);
assert.equal((jobAppEtapa3b.match(/-test-iterations/g) || []).length, 1, 'uma linha de -test-iterations no app-etapa3-b');
assert.match(jobAppEtapa3b, /\n        run: \|\n          set -o pipefail\n[\s\S]*?\n            CODE_SIGNING_ALLOWED=NO 2>&1 \| tee "\$RUNNER_TEMP\/testes-etapa3-b\.log"\n/,
  'o log do xcodebuild test vai também para o arquivo que o passo dos repetidos lê, com o pipefail ligado antes');
assert.match(jobAppEtapa3b, /\n      - name: Testes repetidos \(parte b\)\n        id: repetidos\n        if: \$\{\{ !cancelled\(\) \}\}\n        run: node scripts\/testes-repetidos\.mjs "\$RUNNER_TEMP\/testes-etapa3-b\.log" "\$RUNNER_TEMP\/testes-etapa3-b\.xcresult"\n/,
  'o passo dos repetidos roda depois dos testes, também quando eles reprovam, com o log e o xcresult do job');
assert.ok(jobAppEtapa3b.indexOf('tee "$RUNNER_TEMP/testes-etapa3-b.log"') < jobAppEtapa3b.indexOf('id: repetidos')
  && jobAppEtapa3b.indexOf('id: repetidos') < jobAppEtapa3b.indexOf('uses: actions/upload-artifact'), 'testes, repetidos e upload, nessa ordem');
assert.match(jobAppEtapa3b, /\n        if: failure\(\) \|\| cancelled\(\) \|\| steps\.repetidos\.outputs\.repetiu == 'true'\n        uses: actions\/upload-artifact@[^\n]*\n        with:\n          name: testes-etapa3-b-app-ios\n          path: \$\{\{ runner\.temp \}\}\/testes-etapa3-b\.xcresult\n/,
  'o app-etapa3-b guarda o resultado quando reprova, quando um teste repetiu e quando é cortado no teto');
assert.ok(existsSync(join(__dirname, '..', 'scripts', 'testes-repetidos.mjs')), 'falta o script dos testes repetidos');
// No scheme ou num test plan, a repetição valeria também no Mac, e um RED de mutação que cai uma vez só viraria verde.
const pastaDosSchemes = join(__dirname, '..', 'app-ios', 'Custta.xcodeproj', 'xcshareddata', 'xcschemes');
const schemes = readdirSync(pastaDosSchemes).filter(f => f.endsWith('.xcscheme'));
assert.ok(schemes.includes('Custta.xcscheme'), `os schemes do app nativo: ${schemes}`);
for(const nome of schemes){
  const xmlDoScheme = readFileSync(join(pastaDosSchemes, nome), 'utf8');
  assert.ok(!/repetition|retry|iterations/i.test(xmlDoScheme), `${nome}: a repetição do teste que cai mora só na linha de comando do app-etapa3-b`);
  assert.ok(!/TestPlanReference/.test(xmlDoScheme), `${nome}: um test plan novo pede esta guarda da repetição estendida a ele`);
}
/* Os testes refeitos no fim do job auditoria (decisão do Giovani, 04/12/2026): o -56 do começo frio derrubou o job 3 vezes em
   2 dias (#130 t1, #130 t2 e #152 t2), e a repetição do app-etapa3-b roda logo depois da queda, na mesma janela. Quando o
   xcodebuild cai com teste caído, um 2º xcodebuild, no mesmo passo e com as mesmas opções, roda de novo só os que caíram,
   lidos do xcresult (scripts/testes-refeitos.mjs, que falha fechado). Num passo só, e não num passo com continue-on-error: o
   job é portão, e nenhum passo passa com erro. Antes do 2º, o simulador é religado (decisão do Giovani, 15/12/2026): no #170
   t2, o testmanagerd preso da 1ª rodada não deixou o runner da 2ª inicializar. O passo roda com xcodebuild falso em
   tests/testes-refeitos.test.mjs, e o --religar, com xcrun falso em tests/app-ios.test.cjs. */
const passoDasAuditorias = (jobAuditoria.match(/\n      - name: [^\n]*\n        id: testes\n[\s\S]*?(?=\n      - |$)/) || [''])[0];
assert.match(passoDasAuditorias, /\n        id: testes\n        env:\n          TEST_RUNNER_CUSTTA_VARREDURA: curta\n        run: \|\n          set -o pipefail\n          PRIMEIRA=passou\n          SEGUNDA=passou\n          DESTINO=/,
  'o passo das auditorias liga o pipefail e começa com as duas rodadas em passou');
const rodadasDasAuditorias = [...passoDasAuditorias.matchAll(/\n          xcodebuild test \\\n((?: {12}.*\n)+)/g)].map(m => m[1]);
assert.equal(rodadasDasAuditorias.length, 2, 'o passo das auditorias tem duas rodadas: o job inteiro e os testes que caíram');
const [rodada1, rodada2] = rodadasDasAuditorias;
assert.match(rodada1, /\n            CODE_SIGNING_ALLOWED=NO 2>&1 \| tee "\$RUNNER_TEMP\/auditoria\.log" \|\| PRIMEIRA=caiu\n$/,
  'a 1ª rodada grava o log que o script lê, e a queda dela marca PRIMEIRA=caiu sem parar o passo');
assert.match(rodada2, /\n            "\$\{REFAZER\[@\]\}" \\\n            CODE_SIGNING_ALLOWED=NO 2>&1 \| tee "\$RUNNER_TEMP\/auditoria-refeita\.log" \|\| SEGUNDA=caiu\n$/,
  'a 2ª rodada roda a lista dos que caíram, grava o log dela e marca SEGUNDA=caiu sem parar o passo');
const opcoesDaRodada = rodada => rodada.split('\n').filter(l => l && !/-resultBundlePath|-(?:only|skip)-testing:|REFAZER|CODE_SIGNING_ALLOWED/.test(l));
assert.ok(opcoesDaRodada(rodada1).length >= 7, `as opções da 1ª rodada: ${opcoesDaRodada(rodada1)}`);
assert.deepStrictEqual(opcoesDaRodada(rodada2), opcoesDaRodada(rodada1), 'a 2ª rodada tem as mesmas opções da 1ª, menos o xcresult e os testes');
assert.match(rodada1, /\n            -resultBundlePath "\$RUNNER_TEMP\/auditoria\.xcresult" \\\n/);
assert.match(rodada2, /\n            -resultBundlePath "\$RUNNER_TEMP\/auditoria-refeita\.xcresult" \\\n/, 'a 2ª rodada grava noutro xcresult: o xcodebuild não grava por cima');
assert.ok(!/-(?:only|skip)-testing:/.test(rodada2), 'a 2ª rodada roda só a lista dos que caíram');
// Entre as rodadas, o script decide em todo job (o log contra o xcresult) e só deixa a 2ª rodar com a lista dos que caíram;
// depois dela, confere a 2ª, e o código dele é o do passo.
assert.match(passoDasAuditorias, /\|\| PRIMEIRA=caiu\n          node scripts\/testes-refeitos\.mjs caidos "\$PRIMEIRA" "\$RUNNER_TEMP\/auditoria\.log" "\$RUNNER_TEMP\/auditoria\.xcresult" \\\n            "\$RUNNER_TEMP\/refazer\.txt"\n          if \[ "\$PRIMEIRA" = passou \]; then exit 0; fi\n          read -r -a REFAZER < "\$RUNNER_TEMP\/refazer\.txt"\n          node scripts\/simulador-ios\.mjs --religar\n          xcodebuild test \\\n/,
  'depois da 1ª rodada: quem caiu, em todo job, a saída no verde, a lista lida e o simulador religado antes da 2ª');
assert.match(passoDasAuditorias, /\|\| SEGUNDA=caiu\n          node scripts\/testes-refeitos\.mjs conferir "\$SEGUNDA" "\$RUNNER_TEMP\/auditoria\.log" "\$RUNNER_TEMP\/auditoria\.xcresult" \\\n            "\$RUNNER_TEMP\/auditoria-refeita\.log" "\$RUNNER_TEMP\/auditoria-refeita\.xcresult"\n$/,
  'o conferir é o último comando do passo: o código dele é o do passo');
assert.match(jobAuditoria, /\n        if: failure\(\) \|\| cancelled\(\) \|\| steps\.testes\.outputs\.refez == 'true'\n        uses: actions\/upload-artifact@[^\n]*\n        with:\n          name: auditoria-app-ios\n          path: \$\{\{ runner\.temp \}\}\/auditoria\.xcresult\n/,
  'o xcresult da 1ª rodada sobe quando o job reprova, quando um teste foi refeito e quando o job é cortado no teto');
assert.match(jobAuditoria, /\n        if: always\(\) && steps\.testes\.outputs\.refez == 'true'\n        uses: actions\/upload-artifact@[^\n]*\n        with:\n          name: auditoria-refeita-app-ios\n          path: \$\{\{ runner\.temp \}\}\/auditoria-refeita\.xcresult\n/,
  'o xcresult da 2ª rodada sobe num artefato à parte sempre que ela roda: o da 1ª fica como era');
assert.match(jobAuditoria, /\n    timeout-minutes: 100\n/, 'o auditoria tem teto de 100 min: os 90 dos testes refeitos (o #152 t2 levou 70 dos 75 sem eles) e os 10 do teto do --religar');
assert.deepStrictEqual(jobsDoAppIos.filter(nome => jobAppIos(nome).includes('testes-refeitos.mjs')), ['auditoria'], 'só o auditoria refaz no fim os testes que caem');
assert.ok(existsSync(join(__dirname, '..', 'scripts', 'testes-refeitos.mjs')), 'falta o script dos testes refeitos');
const appIosTf = readFileSync(join(dir, 'app-ios-testflight.yml'), 'utf8');
const appIosTfSemComentario = appIosTf.split('\n').filter(l => !/^\s*#/.test(l)).join('\n');
assert.match(appIosTf, /runs-on:\s*macos-26/);
assert.match(appIosTf, /^on:\n\s+workflow_dispatch:\s*\n(?!\s{2}\S)/m, 'o envio do app nativo é só no botão');
assert.match(appIosTf, /cancel-in-progress:\s*false/, 'cancelar no meio pode matar um upload');
assert.match(appIosTfSemComentario, /-project app-ios\/Custta\.xcodeproj/);
assert.match(appIosTfSemComentario, /-onlyUsePackageVersionsFromResolvedFile/);
assert.match(appIosTf, /CURRENT_PROJECT_VERSION="\$\{\{ github\.run_number \}\}\.\$\{\{ github\.run_attempt \}\}"/);
assert.match(appIosTf, /-exportOptionsPlist app-ios\/ExportOptions\.plist/);
assert.match(appIosTf, /if:\s*always\(\)[\s\S]*delete-keychain/, 'keychain temporária precisa sumir mesmo com falha');
for(const s of ['ASC_KEY_ID', 'ASC_ISSUER_ID', 'ASC_KEY_P8', 'APPLE_TEAM_ID', 'DIST_CERT_P12', 'DIST_CERT_SENHA', 'PERFIL_APP_STORE'])
  assert.match(appIosTf, new RegExp(`secrets\\.${s}\\b`), `envio do app nativo não lê o secret ${s}`);
assert.ok(!/-----BEGIN/.test(appIosTf), 'chave literal no workflow — repositório é público');
assert.equal(readFileSync(join(__dirname, '..', 'app-ios', 'ExportOptions.plist'), 'utf8'),
  readFileSync(join(__dirname, '..', 'ios', 'App', 'ExportOptions.plist'), 'utf8'), 'o envio do app nativo usa as mesmas opções do de hoje');
assert.match(appIosTf, /DEVELOPER_DIR:\s*\/Applications\/Xcode_26\.6\.app\/Contents\/Developer/, 'o envio usa o mesmo Xcode fixo da CI');
assert.match(appIosTf, /AppleWWDRCAG3\.cer/, 'sem o intermediário WWDR G3 a identidade não é válida para assinar');
assert.match(appIosTf, /TeamIdentifier/, 'perfil precisa ter o TeamIdentifier conferido');
assert.match(appIosTf, /!=\s*"Custta App Store"/, 'perfil precisa ter o Name conferido contra "Custta App Store"');
assert.match(appIosTf, /TEAM"\s*!=\s*"\$APPLE_TEAM_ID"/, 'perfil precisa comparar o time do perfil com APPLE_TEAM_ID');
assert.match(appIosTf, /ExpirationDate[\s\S]*-lt 30/, 'sem o aviso de perfil vencendo em menos de 30 dias');

console.log('ok - Actions com SHA imutável e permissão mínima; build iOS sem assinatura e sob demanda; envio ao TestFlight assinado e sob demanda');
// O simulador liga no começo de cada job que testa nele, junto da compilação, e o passo dos testes espera o boot acabar antes
// do xcodebuild test. Ligado dentro do xcodebuild test, depois da compilação, o simulador recém-ligado instalava em 37 s e
// abria o runner em 70 s, e o xcodebuild segurou a 1ª abertura do app por 75 s, além do prazo de 60 s do XCTest (runs
// 45409820911, 45892167230 e 46038573604; no 46016899019, a 2ª abertura ficou 113 s sem processo).
const comSimulador = jobsDoAppIos.filter(nome => jobAppIos(nome).includes('DESTINO="$(node scripts/simulador-ios.mjs)"'));
assert.equal(comSimulador.length, 20, `os jobs que testam no simulador: ${comSimulador}`);
for(const nome of comSimulador){
  const job = jobAppIos(nome);
  const ligar = job.indexOf('\n        run: node scripts/simulador-ios.mjs --ligar\n');
  assert.ok(ligar > 0 && ligar < job.indexOf('xcodebuild'), `o ${nome} liga o simulador antes do primeiro xcodebuild, junto da compilação`);
  assert.match(job, /DESTINO="\$\(node scripts\/simulador-ios\.mjs\)"\n\s+echo "Simulador: \$DESTINO"\n\s+node scripts\/simulador-ios\.mjs --esperar\n\s+xcodebuild test /,
    `o ${nome} espera o boot do simulador acabar antes do xcodebuild test`);
}
