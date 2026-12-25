'use strict';
/* Guardas do app nativo (app-ios/) que o Xcode não confere sozinho: formato do projeto, bundle,
   versão e plataforma, assinatura, pacotes travados, o que vem do app de hoje (ios/App/App),
   cores por token e os scripts dos testes locais. Sem rede e sem Xcode: roda no test:unit. */
const { test } = require('node:test');
const assert = require('node:assert/strict');
const { readFileSync, readdirSync, statSync } = require('node:fs');
const { join } = require('node:path');
const { execFileSync } = require('node:child_process');

const RAIZ = join(__dirname, '..');
const ler = p => readFileSync(join(RAIZ, p), 'utf8');
const PBX = 'app-ios/Custta.xcodeproj/project.pbxproj';
const RESOLVED = 'app-ios/Custta.xcodeproj/project.xcworkspace/xcshareddata/swiftpm/Package.resolved';

/* Blocos de build settings do alvo Custta (os que apontam para Custta/Info.plist), por nome. */
function configsDoApp(){
  const blocos = [...ler(PBX).matchAll(/isa = XCBuildConfiguration;\s*buildSettings = \{([\s\S]*?)\};\s*name = (\w+);/g)];
  return Object.fromEntries(blocos.filter(m => m[1].includes('INFOPLIST_FILE = Custta/Info.plist;')).map(m => [m[2], m[1]]));
}

function arquivosSwift(pasta){
  const r = [];
  for(const nome of readdirSync(join(RAIZ, pasta))){
    const rel = join(pasta, nome);
    if(statSync(join(RAIZ, rel)).isDirectory()) r.push(...arquivosSwift(rel));
    else if(nome.endsWith('.swift')) r.push(rel);
  }
  return r;
}

test('projeto no formato do Xcode 16+ (pastas sincronizadas), que o Xcode 26 da CI abre', () => {
  const pbx = ler(PBX);
  assert.match(pbx, /objectVersion = 77;/, 'abrir e salvar num Xcode mais novo pode subir o formato e quebrar a CI (Xcode 26)');
  assert.match(pbx, /preferredProjectObjectVersion = 77;/);
  for(const pasta of ['Custta', 'CusttaTests', 'CusttaUITests'])
    assert.match(pbx, new RegExp(`isa = PBXFileSystemSynchronizedRootGroup;[^}]*path = ${pasta};`), `pasta sincronizada ${pasta}`);
});

test('app: bundle br.com.custta.app, versão 2.0, iOS 26, só iPhone e só retrato', () => {
  const configs = configsDoApp();
  assert.deepEqual(Object.keys(configs).sort(), ['Debug', 'Release']);
  for(const [nome, c] of Object.entries(configs)){
    assert.match(c, /PRODUCT_BUNDLE_IDENTIFIER = br\.com\.custta\.app;/, nome);
    assert.match(c, /MARKETING_VERSION = 2\.0;/, nome);
    assert.match(c, /TARGETED_DEVICE_FAMILY = 1;/, nome);
    assert.match(c, /INFOPLIST_KEY_UISupportedInterfaceOrientations = UIInterfaceOrientationPortrait;/, nome);
    assert.match(c, /CODE_SIGN_ENTITLEMENTS = Custta\/Custta\.entitlements;/, nome);
  }
  const pbx = ler(PBX);
  const alvos = [...pbx.matchAll(/IPHONEOS_DEPLOYMENT_TARGET = ([\d.]+);/g)].map(m => m[1]);
  assert.ok(alvos.length >= 2 && alvos.every(v => v === '26.0'), `iOS mínimo 26.0: ${alvos}`);
  assert.ok(!pbx.includes('TARGETED_DEVICE_FAMILY = "1,2"'), 'só iPhone');
});

test('Release assina com o perfil App Store e push de produção; Debug assina sozinho', () => {
  const { Debug, Release } = configsDoApp();
  assert.match(Release, /CODE_SIGN_STYLE = Manual;/);
  assert.match(Release, /PROVISIONING_PROFILE_SPECIFIER = "Custta App Store";/);
  assert.match(Release, /"CODE_SIGN_IDENTITY\[sdk=iphoneos\*\]" = "Apple Distribution";/);
  assert.match(Release, /APS_ENVIRONMENT = production;/);
  assert.match(Debug, /CODE_SIGN_STYLE = Automatic;/);
  assert.match(Debug, /APS_ENVIRONMENT = development;/);
  assert.match(ler(PBX), /DEVELOPMENT_TEAM = 4S7JKDKN27;/);
});

test('pacotes: só Firebase e GoogleSignIn, em versão exata, e o Package.resolved bate', () => {
  const pbx = ler(PBX);
  assert.doesNotMatch(pbx, /upToNext(Major|Minor)Version|versionRange|minimumVersion/, 'pacote de terceiros só por versão exata');
  const remotos = [...pbx.matchAll(/repositoryURL = "([^"]+)";\s*requirement = \{\s*kind = (\w+);\s*version = ([\d.]+);/g)]
    .map(m => ({ url: m[1], tipo: m[2], versao: m[3] }));
  assert.deepEqual(remotos.map(r => r.url).sort(), ['https://github.com/firebase/firebase-ios-sdk.git', 'https://github.com/google/GoogleSignIn-iOS']);
  for(const r of remotos) assert.equal(r.tipo, 'exactVersion', `${r.url} preso por versão exata`);
  assert.deepEqual([...new Set([...pbx.matchAll(/isa = XCSwiftPackageProductDependency;[^}]*productName = (\w+);/g)].map(m => m[1]))].sort(),
    ['CusttaNucleo', 'FirebaseAppCheck', 'FirebaseAuth', 'FirebaseFirestore', 'GoogleSignIn']);
  assert.match(pbx, /isa = XCLocalSwiftPackageReference;\s*relativePath = CusttaNucleo;/);

  const pins = JSON.parse(ler(RESOLVED)).pins;
  for(const r of remotos){
    const id = r.url.split('/').pop().replace(/\.git$/, '').toLowerCase();
    assert.equal(pins.find(p => p.identity === id)?.state.version, r.versao, `${id} no Package.resolved`);
  }
  // Mesma regra do app de hoje (tests/workflow.test.cjs): dono revisado, versão e commit, nunca branch.
  const DONOS = new Set(['firebase', 'google', 'openid', 'googleads']);
  for(const p of pins){
    const dono = /^https:\/\/github\.com\/([^/]+)\//.exec(p.location)?.[1];
    assert.ok(DONOS.has(dono), `${p.identity}: dono ${dono} não revisado`);
    assert.match(p.state.revision, /^[0-9a-f]{40}$/, `${p.identity} preso por commit`);
    assert.ok(p.state.version, `${p.identity} preso por versão`);
  }
});

test('o app nativo não leva o Sentry', () => {
  assert.doesNotMatch(ler(PBX), /sentry/i);
  for(const f of arquivosSwift('app-ios/Custta')) assert.doesNotMatch(ler(f), /import Sentry|SentrySDK/, f);
});

test('reaproveita do app de hoje: Firebase, entitlements e o esquema de URL do Google', () => {
  // Enquanto ios/ existir (até a remoção do Capacitor), as cópias não podem divergir. O nativo leva a mais só o App
  // Attest do App Check, no ambiente de produção: o App Check não aceita token do ambiente de testes da Apple.
  assert.equal(ler('app-ios/Custta/GoogleService-Info.plist'), ler('ios/App/App/GoogleService-Info.plist'));
  const appAttest = /\t<key>com\.apple\.developer\.devicecheck\.appattest-environment<\/key>\n\t<string>production<\/string>\n/;
  const entitlements = ler('app-ios/Custta/Custta.entitlements');
  assert.match(entitlements, appAttest);
  assert.equal(entitlements.replace(appAttest, ''), ler('ios/App/App/App.entitlements'));
  const google = ler('app-ios/Custta/GoogleService-Info.plist');
  const valor = chave => google.match(new RegExp(`<key>${chave}</key>\\s*<string>([^<]+)</string>`))[1];
  const info = ler('app-ios/Custta/Info.plist');
  assert.equal(info.match(/<key>GIDClientID<\/key>\s*<string>([^<]+)<\/string>/)?.[1], valor('CLIENT_ID'));
  assert.ok(info.includes(`<string>${valor('REVERSED_CLIENT_ID')}</string>`), 'sem o esquema o login do Google derruba o app');
});

test('ícone 1024×1024 sem canal alfa', () => {
  const png = readFileSync(join(RAIZ, 'app-ios/Custta/Assets.xcassets/AppIcon.appiconset/AppIcon-1024.png'));
  assert.equal(png.toString('ascii', 12, 16), 'IHDR');
  assert.equal(png.readUInt32BE(16), 1024);
  assert.equal(png.readUInt32BE(20), 1024);
  assert.equal(png[25], 2, 'a App Store recusa ícone com canal alfa (ITMS-90717)');
});

test('scheme compartilhado Custta com o app e os dois alvos de teste', () => {
  const xml = ler('app-ios/Custta.xcodeproj/xcshareddata/xcschemes/Custta.xcscheme');
  for(const alvo of ['Custta', 'CusttaTests', 'CusttaUITests']) assert.match(xml, new RegExp(`BlueprintName = "${alvo}"`), alvo);
  assert.match(xml, /ReferencedContainer = "container:Custta\.xcodeproj"/);
});

test('manifesto de privacidade: sem rastreamento, UserDefaults pelo motivo certo e os dados da política', () => {
  const m = ler('app-ios/Custta/PrivacyInfo.xcprivacy');
  assert.match(m, /<key>NSPrivacyTracking<\/key>\s*<false\/>/);
  assert.match(m, /<key>NSPrivacyTrackingDomains<\/key>\s*<array\/>/);
  assert.match(m, /NSPrivacyAccessedAPICategoryUserDefaults<\/string>[\s\S]*?<string>CA92\.1<\/string>/, '@AppStorage e a marca de limpeza usam UserDefaults');
  // Os mesmos dados da política de privacidade do site (privacidade.html); o token do FCM entra na etapa 5.
  for(const tipo of ['EmailAddress', 'Name', 'UserID', 'OtherUserContent', 'OtherDataTypes'])
    assert.match(m, new RegExp(`NSPrivacyCollectedDataType${tipo}<`), `dado coletado ${tipo}`);
  assert.doesNotMatch(m, /<key>NSPrivacyCollectedDataTypeTracking<\/key>\s*<true\/>/, 'nada coletado para rastrear');
});

test('App Attest do App Check: no manifesto, como outros dados para o funcionamento do app, e na política', () => {
  // A página do Firebase sobre a coleta para a App Store (https://firebase.google.com/docs/ios/app-store-data-collection)
  // diz que o provedor App Attest coleta o objeto de atestação e o de asserção, dado que os manifestos do Firebase não
  // cobrem: a declaração é do app. Vai na entrada de outros dados que já existe, para o rótulo ter uma resposta por tipo.
  const outros = ler('app-ios/Custta/PrivacyInfo.xcprivacy')
    .match(/<dict>(?:(?!<\/?dict>)[\s\S])*NSPrivacyCollectedDataTypeOtherDataTypes<(?:(?!<\/?dict>)[\s\S])*<\/dict>/)?.[0];
  assert.ok(outros, 'outros dados declarados no manifesto');
  assert.match(outros, /<string>NSPrivacyCollectedDataTypePurposeAppFunctionality<\/string>/, 'a prova do App Attest serve ao funcionamento do app');
  assert.match(outros, /<string>NSPrivacyCollectedDataTypePurposeAnalytics<\/string>/, 'o que já era declarado continua');
  assert.match(ler('privacidade.html'), /<strong>App Attest<\/strong> da Apple/, 'a política cita o App Attest');
});

test('App Check da produção: a FabricaDeProva entra antes do FirebaseApp.configure() do Release', () => {
  // Nenhum teste monta a composição com rede, então só a fonte guarda o ramo da produção. Sem o prepararAppCheck() logo
  // antes do configure, ou com outra fábrica no Release, o app cairia na fábrica padrão do SDK (o DeviceCheck, que ninguém
  // configurou) e, com a exigência ligada no console, os pedidos do app seriam recusados.
  const c = ler('app-ios/Custta/Composicao.swift');
  assert.match(c, /\n( +)prepararAppCheck\(\)\n\1FirebaseApp\.configure\(\)\n/, 'prepararAppCheck() logo antes do FirebaseApp.configure() da produção');
  assert.match(c, /private static func prepararAppCheck\(\) \{\s*#if DEBUG\s*AppCheck\.setAppCheckProviderFactory\(nil\)\s*#else\s*AppCheck\.setAppCheckProviderFactory\(FabricaDeProva\(\)\)\s*#endif\s*\}/,
    'o Release registra a FabricaDeProva, e o Debug diz nil');
});

test('cores só por tokens: nenhuma cor solta no código do app', () => {
  const sistema = '(red|green|blue|orange|yellow|pink|purple|black|white|gray|brown|cyan|mint|indigo|teal|primary|secondary)';
  const solta = new RegExp(String.raw`\bColor\s*\(\s*(red|hue|white|\.sRGB|\.displayP3|uiColor|\.system\w+)\b|\bUIColor\s*\(\s*(red|white|hue|displayP3)\b|\bUIColor\.(${sistema}|label|system\w+)\b|#colorLiteral|\bColor\.${sistema}\b|\.(foreground(Style|Color)|background|fill|stroke|strokeBorder|border|tint)\(\s*\.${sistema}\b|\.shadow\(\s*color:\s*\.${sistema}\b`);
  for(const f of arquivosSwift('app-ios/Custta')) assert.doesNotMatch(ler(f), solta, `${f}: use paleta.cor(.token)`);
});

/* Spec da etapa 4, "Texto sempre em view": rótulo de eixo, leitura e legenda dos gráficos são Text em view, que cresce com
   a letra, e nunca texto desenhado num Canvas. Os rótulos de eixo param em 19 pt e ficam fora da árvore de acessibilidade
   (o gráfico é um ajustável só, com o descritor); a leitura e a legenda chegam a ela. A guarda barra o `draw` ou o
   `resolve` de um Text escrito na chamada e o Text levado ao Canvas como símbolo (`symbols:`). Um Text guardado numa
   variável e desenhado depois escapa dela, e fica para a revisão. O Canvas segue valendo para o resto: a aurora, o globo,
   o logo escrito e o padrão do orçamento. */
test('texto dos gráficos em view: nenhum Text desenhado num Canvas', () => {
  const desenhado = /\b(?:draw|resolve)\s*\(\s*Text\s*\(|\bsymbols\s*:\s*\{/;
  for(const f of arquivosSwift('app-ios/Custta')) assert.doesNotMatch(ler(f), desenhado, `${f}: Text em view, e não no Canvas`);
});

test('gráficos de mês: a escala só pela função da base, com a letra', () => {
  // A regra das 4 divisões, ou 2 na base grande (spec :477), mora na `escalaDosGraficos` (BaseDosGraficos.swift), e o bloco
  // a pede com a letra do ambiente, a mesma com que a base decide a altura e os meses fixos. Um bloco que chame o
  // `escalaRedonda` direto, ou a `escalaDosGraficos` com uma letra fixa, passa pelos testes de unidade, que não montam o
  // bloco inteiro, e pela tela, em que os rótulos do eixo ficam fora da árvore. Vale para a evolução, no 2c.
  const chamadas = (texto, nome) => [...texto.matchAll(new RegExp(`\\b${nome}\\s*\\(`, 'g'))].map(m => {
    let i = m.index + m[0].length, abertos = 1;
    while(abertos && i < texto.length) abertos += { '(': 1, ')': -1 }[texto[i++]] ?? 0;
    return texto.slice(m.index, i).replace(/\s+/g, ' ');
  });
  const fora = arquivosSwift('app-ios/Custta').filter(f => f !== 'app-ios/Custta/Analise/BaseDosGraficos.swift').flatMap(f => {
    const texto = ler(f).replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, ''); // sem os comentários
    return [...chamadas(texto, 'escalaRedonda'), ...chamadas(texto, 'escalaDosGraficos').filter(c => !/\bletra: letra\)$/.test(c))]
      .map(c => `${f}: ${c}`);
  });
  assert.deepEqual(fora, [], 'o bloco pede a escala à escalaDosGraficos(_:letra:), com a letra do ambiente');
});

test('catálogo de cores em dia com scripts/cores-app-ios.mjs e com os tokens da Paleta', async () => {
  execFileSync(process.execPath, ['scripts/cores-app-ios.mjs', '--conferir'], { cwd: RAIZ, stdio: 'pipe' });
  const paleta = ler('app-ios/Custta/Identidade/Paleta.swift');
  const enumToken = paleta.slice(paleta.indexOf('enum Token'), paleta.indexOf('}', paleta.indexOf('enum Token')));
  const tokens = [...enumToken.matchAll(/case \w+ = "(\w+)"/g)].map(m => m[1]).sort();
  const tabela = ler('scripts/cores-app-ios.mjs');
  // Uma pele só desde 21/10/2026: a Azul saiu do site e do app.
  assert.deepEqual(Object.keys((await import(join(RAIZ, 'scripts/cores-app-ios.mjs'))).CORES), ['Esmeralda'], 'só a pele Esmeralda');
  for(const pele of ['Esmeralda']){
    const bloco = tabela.slice(tabela.indexOf(`${pele}: {`), tabela.indexOf('}', tabela.indexOf(`${pele}: {`)));
    assert.deepEqual([...bloco.matchAll(/^\s+(\w+): \['/gm)].map(m => m[1]).sort(), tokens, `tokens da pele ${pele}`);
    // A linha fina dentro dos cartões de vidro: branco 9% no escuro, como o mockup (o Linha sólido, mais escuro que o vidro,
    // sumia a 1,0–1,5:1); no claro, o próprio Linha.
    const linha = bloco.match(/\bLinha: \['#\w+', '(#\w+)'\]/)[1];
    assert.match(bloco, new RegExp(`\\bLinhaNoVidro: \\['#FFFFFF17', '${linha}'\\]`), `LinhaNoVidro da pele ${pele}`);
    // O texto âmbar das etiquetas: no claro, um âmbar mais escuro que o Alerta do site, que ficava em 4,42:1 sob o véu do
    // topo no Pro Max (faixa que o laudo deixa de fora, porque ali o texto é borrado); no escuro, o próprio Alerta.
    const alerta = bloco.match(/\bAlerta: \['(#\w+)', '#\w+'\]/)[1];
    assert.match(bloco, new RegExp(`\\bAlertaEtiqueta: \\['${alerta}', '#7A5410'\\]`), `AlertaEtiqueta da pele ${pele}`);
    // O texto âmbar sobre o vidro do conteúdo (etapa 3, o --amber-v do mockup): no claro, #5E3A03, o AmbarTexto do mockup da
    // etapa 4 (o texto mais escuro do claro, aprovado em 28/10; o #6F4705 da etapa 3 ficava em 3,9:1 no pior ponto da aurora
    // clara do mockup); no escuro, #FFD98A (o Alerta ficava em 3,12:1 no alto da tela Orçamento rolada, na maior letra).
    assert.match(bloco, /\bAlertaNoVidro: \['#FFD98A', '#5E3A03'\]/, `AlertaNoVidro da pele ${pele}`);
    // Decisão 6 da etapa 3: no Fosco escuro, o texto secundário é o do Transparente (o do Fosco ficava abaixo de 4,5:1 em
    // dois pontos claros da aurora); no claro, o do Fosco fica.
    const secundario = nome => bloco.match(new RegExp(`\\b${nome}: \\['(#\\w+)', '(#\\w+)'\\]`)).slice(1);
    const [foscoEscuro, foscoClaro] = secundario('SecundarioFosco'), [transparenteEscuro, transparenteClaro] = secundario('SecundarioTransparente');
    assert.equal(foscoEscuro, transparenteEscuro, `SecundarioFosco no escuro da pele ${pele}: o do Transparente`);
    assert.notEqual(foscoClaro, transparenteClaro, `SecundarioFosco no claro da pele ${pele}: o do Fosco`);
  }
  const pecas = ler('app-ios/Custta/Telas/PecasDaObra.swift');
  assert.match(pecas.slice(pecas.indexOf('struct LinhaFina')), /^[^}]*paleta\.cor\(\.linhaNoVidro\)/, 'a linha fina sobre o vidro usa o LinhaNoVidro');
  // Sobre o fundo âmbar, o texto é o AlertaEtiqueta, nunca o Alerta.
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f), conta = token => (t.match(new RegExp(String.raw`\.${token}\b`, 'g')) || []).length;
    assert.equal(conta('alertaEtiqueta'), conta('alertaFundo'), `${f}: texto sobre a AlertaFundo no AlertaEtiqueta`);
  }
});

test('aurora nas mesmas cores do site, no escuro e no claro', async () => {
  const { CORES } = await import(join(RAIZ, 'scripts/cores-app-ios.mjs'));
  const css = ler('styles.css');
  const combos = { Esmeralda: [':root{', 'html[data-theme="light"]{'] };
  const hex = rgb => '#' + rgb.split(',').map(n => Number(n).toString(16).padStart(2, '0').toUpperCase()).join('');
  for(const [pele, [escuro, claro]] of Object.entries(combos)){
    for(const [lado, seletor] of [[0, escuro], [1, claro]]){
      const bloco = css.slice(css.indexOf(seletor + '\n    --aurora-1'));
      for(const n of [1, 2, 3, 4])
        assert.equal(CORES[pele][`Aurora${n}`][lado], hex(bloco.match(new RegExp(`--aurora-${n}:([\\d,]+);`))[1]), `${pele} Aurora${n}`);
    }
  }
});

test('cores de base iguais às do site, no escuro e no claro', async () => {
  const { CORES } = await import(join(RAIZ, 'scripts/cores-app-ios.mjs'));
  const css = ler('styles.css');
  const combos = { Esmeralda: [':root{', 'html[data-theme="light"]{'] };
  const site = { Fundo: 'bg', Superficie: 'surface-solid', Linha: 'line', Texto: 'text', TextoSecundario: 'muted', Marca: 'brand',
    Destaque: 'accent', Positivo: 'profit', Alerta: 'warn', Negativo: 'red', SobreMarca: 'btn-ink' };
  const hex = v => '#' + (v.length === 4 ? [...v.slice(1)].map(c => c + c).join('') : v.slice(1)).toUpperCase();
  for(const [pele, [escuro, claro]] of Object.entries(combos)){
    for(const [lado, seletor] of [[0, escuro], [1, claro]]){
      const bloco = css.slice(css.indexOf(seletor), css.indexOf('}', css.indexOf(seletor)));
      for(const [token, variavel] of Object.entries(site))
        assert.equal(CORES[pele][token][lado], hex(bloco.match(new RegExp(`--${variavel}:(#[0-9a-fA-F]+);`))[1]), `${pele} ${token} (--${variavel})`);
    }
  }
});

test('texto sobre sólido fecha 4,5:1 nos quatro combos', async () => {
  const { CORES, PARES_SOLIDOS } = await import(join(RAIZ, 'scripts/cores-app-ios.mjs'));
  const linear = c => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
  const luminancia = hex => {
    const [r, g, b] = [1, 3, 5].map(i => linear(parseInt(hex.slice(i, i + 2), 16) / 255));
    return 0.2126 * r + 0.7152 * g + 0.0722 * b;
  };
  for(const [pele, tokens] of Object.entries(CORES)){
    for(const [lado, nome] of [[0, 'escuro'], [1, 'claro']]){
      for(const [texto, fundo] of PARES_SOLIDOS){
        const [a, b] = [luminancia(tokens[texto][lado]), luminancia(tokens[fundo][lado])];
        const razao = (Math.max(a, b) + 0.05) / (Math.min(a, b) + 0.05);
        assert.ok(razao >= 4.5, `${pele} ${nome}: ${texto} sobre ${fundo} fica em ${razao.toFixed(2)}:1`);
      }
    }
  }
});

test('token do mockup da etapa 4 que o app já tem: o do app é igual ou mais forte', async () => {
  // Spec 2026-10-29, "Tokens: do mockup para o app": onde o app já tem um token com o mesmo papel, ele fica no lugar do do
  // mockup se o valor for igual ou mais forte (o do mockup não clareia o texto que o app já escureceu). Mais forte é mais
  // contraste contra o vidro de referência do mockup (#10241D no escuro, #DDF3EA no claro). O AmbarTexto do claro ficou
  // mais escuro em 28/10 (#6F4705 → #5E3A03) e vale no app inteiro (confirmação 5 de 29/10).
  const { CORES } = await import(join(RAIZ, 'scripts/cores-app-ios.mjs'));
  const linear = c => (c <= 0.04045 ? c / 12.92 : ((c + 0.055) / 1.055) ** 2.4);
  const luminancia = hex => [0.2126, 0.7152, 0.0722].reduce((s, peso, i) => s + peso * linear(parseInt(hex.slice(1 + 2 * i, 3 + 2 * i), 16) / 255), 0);
  const razao = (a, b) => { const [x, y] = [luminancia(a), luminancia(b)].sort((m, n) => n - m); return (x + 0.05) / (y + 0.05); };
  const vidro = ['#10241D', '#DDF3EA'];
  const doMockup = [['DestaqueNumero', 'PositivoNoVidro', '#8CF0B4', '#0A5530'], ['LinhaBanco', 'SecundarioTransparente', '#B8D4C7', '#2F4A3F'],
    ['AmbarTexto', 'AlertaNoVidro', '#FFD98A', '#5E3A03']];
  for(const [nome, token, ...valores] of doMockup){
    for(const [lado, tema] of [[0, 'escuro'], [1, 'claro']]){
      const app = CORES.Esmeralda[token][lado];
      assert.ok(razao(app, vidro[lado]) >= razao(valores[lado], vidro[lado]), `${token} no ${tema}: ${app} mais fraco que o ${valores[lado]} do ${nome}`);
    }
  }
});

test('ícones em dia com o icons.js do site', async () => {
  execFileSync(process.execPath, ['scripts/icones-app-ios.mjs', '--conferir'], { cwd: RAIZ, stdio: 'pipe' });
  // O quadro do SVG (viewBox, linha e pontas) e o traço de cada ícone iguais aos do ICON() do site.
  const { USADOS, svg } = await import(join(RAIZ, 'scripts/icones-app-ios.mjs'));
  const { ICON } = require(join(RAIZ, 'icons.js'));
  const partes = s => {
    const [, abre, traco] = s.trim().match(/^<svg([^>]*)>([\s\S]*)<\/svg>$/);
    return { traco, ...Object.fromEntries([...abre.matchAll(/([\w-]+)="([^"]*)"/g)].map(m => [m[1], m[2]])) };
  };
  for(const nome of USADOS){
    const app = partes(svg(nome)), site = partes(ICON(nome));
    for(const chave of ['viewBox', 'fill', 'stroke-width', 'stroke-linecap', 'stroke-linejoin', 'traco'])
      assert.equal(app[chave], site[chave], `${nome}: ${chave} diferente do ICON() do site`);
  }
  // Todo tópico do site tem o seu ícone no catálogo: o que faltasse cairia no "etiqueta" do iconeDoCatalogo.
  const { TOPICOS } = require(join(RAIZ, 'calc.js'));
  for(const t of TOPICOS) assert.ok(USADOS.includes(t.ic), `${t.nm}: ícone ${t.ic} fora do USADOS`);
});

test('globo com os mesmos continentes do globe.js', () => {
  const pares = texto => [...texto.matchAll(/\[\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\]|\(\s*(-?\d+(?:\.\d+)?)\s*,\s*(-?\d+(?:\.\d+)?)\s*\)/g)]
    .map(m => (m[1] ?? m[3]) + ',' + (m[2] ?? m[4]));
  const js = ler('globe.js'), swift = ler('app-ios/Custta/Identidade/Globo.swift');
  const doSite = pares(js.slice(js.indexOf('const CONTINENTS'), js.indexOf('];', js.indexOf('const CONTINENTS'))));
  const doApp = pares(swift.slice(swift.indexOf('static let continentes'), swift.indexOf('    ]\n', swift.indexOf('static let continentes'))));
  assert.ok(doSite.length > 150);
  assert.deepEqual(doApp, doSite);
});

test('globo desenhado como o globe.js: giro, centro, raio, halo, aro, pontos e grade', () => {
  const js = ler('globe.js'), swift = ler('app-ios/Custta/Identidade/Globo.swift'), mov = ler('app-ios/Custta/Identidade/Movimento.swift');
  const n = (texto, re) => { const m = texto.match(re); assert.ok(m, `não achei ${re}`); return m.slice(1).map(Number); };
  const paradas = (texto, re, ordem) => [...texto.matchAll(re)].flatMap(m => ordem.map(i => Number(m[i])));
  const pares = {
    'ângulo inicial e giro (rad/s)': [[...n(js, /let angle=([\d.]+)/), n(js, /\(now-last\)\*([\d.]+)/)[0] * 1000], n(swift, /let angulo = ([\d.]+) \+ ([\d.]+) \* relogio\.segundos/)],
    'centro': [n(js, /cx=W\*([\d.]+); cy=H\*([\d.]+)/), n(swift, /x: tamanho\.width \* ([\d.]+), y: tamanho\.height \* ([\d.]+)/)],
    'raio': [n(js, /R=Math\.min\(H\*([\d.]+), W\*([\d.]+)\)/), n(swift, /min\(tamanho\.height \* ([\d.]+), tamanho\.width \* ([\d.]+)\)/)],
    'halo: raios': [n(js, /createRadialGradient\(cx,cy,R\*([\d.]+),cx,cy,R\*([\d.]+)\)/), n(swift, /startRadius: r \* ([\d.]+), endRadius: r \* ([\d.]+)/)],
    'halo: paradas': [paradas(js, /addColorStop\(([\d.]+),`rgba\(\$\{C\.halo\},([\d.]+)\)`\)/g, [1, 2]), paradas(swift, /halo\.opacity\(([\d.]+)\), location: ([\d.]+)\)/g, [2, 1])],
    'aro': [[...n(js, /arc\(cx,cy,R\*([\d.]+)/), ...n(js, /\$\{C\.ring\},([\d.]+)\)/), ...n(js, /lineWidth=([\d.]+)/)],
      [...n(swift, /c\.x - r \* ([\d.]+)/), ...n(swift, /aro\.opacity\(([\d.]+)\)\), lineWidth: ([\d.]+)/)]],
    'alfa por profundidade': [n(js, /const a=bright \? ([\d.]+)\+depth\*([\d.]+) : ([\d.]+)\+depth\*([\d.]+)/),
      n(swift, /alfa = terra \? ([\d.]+) \+ profundidade \* ([\d.]+) : ([\d.]+) \+ profundidade \* ([\d.]+)/)],
    'lado por profundidade': [n(js, /const s=bright \? ([\d.]+)\+depth\*([\d.]+) : ([\d.]+)\+depth\*([\d.]+)/),
      n(swift, /lado = terra \? ([\d.]+) \+ profundidade \* ([\d.]+) : ([\d.]+) \+ profundidade \* ([\d.]+)/)],
    'hemisfério da frente, brilho e folga da tela': [[...n(js, /if\(z<([\d.]+)\)/), ...n(js, /depth>([\d.]+) \?/), ...n(js, /sx<-(\d+)\|\|sx>W\+(\d+)/)],
      [...n(swift, /guard z >= ([\d.]+)/), ...n(swift, /terra && z > ([\d.]+)/), ...n(swift, /guard sx >= -(\d+), sx <= w \+ (\d+)/)]],
    'grade do celular': [[...n(js, /innerWidth<700 \? ([\d.]+)/), ...n(js, /let lat=(-?\d+); lat<=(\d+)/), ...n(js, /max\(cosL,([\d.]+)\)/), ...n(js, /lat<(-\d+) \? true/)],
      [...n(swift, /let passo = ([\d.]+)/), ...n(swift, /var lat = (-?[\d.]+)/), ...n(swift, /while lat <= (\d+)/), ...n(swift, /max\(cosL, ([\d.]+)\)/), ...n(swift, /lat < (-\d+) \|\|/)]],
    'pixels por ponto': [n(js, /Math\.min\(([\d.]+), window\.devicePixelRatio/), n(swift, /densidade: CGFloat = ([\d.]+)/)],
    'no claro a 40%': [n(ler('styles.css'), /html\[data-theme="light"\] #globe\{opacity:([\d.]+)\}/), n(swift, /compositingGroup\(\)\.opacity\(([\d.]+)\)/)],
    '30 quadros por segundo': [n(js, /INTERVALO = 1000\/(\d+)/), n(mov, /preferred: (\d+)\)/)],
    'volta 400 ms depois da rolagem': [n(js, /setTimeout\(retomar,(\d+)\)/), n(mov, /\.milliseconds\((\d+)\)/)],
  };
  const arred = x => Math.round(x * 1e6) / 1e6;
  for(const [nome, [site, app]] of Object.entries(pares)) assert.deepEqual(app.map(arred), site.map(arred), nome);
});

test('aurora com a deriva do site: os três quadros, 26 s de ida e volta, ease-in-out', () => {
  const css = ler('styles.css'), swift = ler('app-ios/Custta/Identidade/Aurora.swift');
  assert.match(css, /animation:aurora-deriva 26s ease-in-out infinite alternate/);
  const quadro = /translate3d\((-?[\d.]+)%,(-?[\d.]+)%,0\) rotate\((-?[\d.]+)deg\) scale\(([\d.]+)\)/g;
  const doSite = [...css.slice(css.indexOf('@keyframes aurora-deriva')).matchAll(quadro)].slice(0, 3)
    .map(m => [m[1] / 100, m[2] / 100, Number(m[3]), Number(m[4])]);
  const doApp = [...swift.matchAll(/Deriva\(x: (-?[\d.]+), y: (-?[\d.]+), giro: (-?[\d.]+), escala: ([\d.]+)\)/g)]
    .map(m => m.slice(1, 5).map(Number));
  assert.equal(doSite.length, 3);
  assert.deepEqual(doApp, doSite);
  assert.match(swift, /truncatingRemainder\(dividingBy: 52\)/, 'ciclo de 52 s: 26 de ida e 26 de volta');
  assert.match(ler('app-ios/Custta/Identidade/Movimento.swift'), /static let suave = CurvaBezier\(x1: 0\.42, y1: 0, x2: 0\.58, y2: 1\)/,
    'o ease-in-out do CSS');
});

test('aurora desenhada como o #aurora do site: brilhos, base de 100°, camada, altura e máscara', () => {
  const css = ler('styles.css'), swift = ler('app-ios/Custta/Identidade/Aurora.swift');
  const regra = css.slice(css.indexOf('#aurora{'), css.indexOf('@keyframes aurora-deriva'));
  const pct = x => Math.round(x * 100);
  // No CSS o primeiro fundo fica por cima; no app os brilhos vão de baixo para cima.
  const doSite = [...regra.matchAll(/radial-gradient\((\d+)% (\d+)% at (\d+)% (\d+)%, rgba\(var\(--aurora-(\d)\),var\(--aurora-a\)\), transparent (\d+)%\)/g)]
    .map(m => [+m[1], +m[2], +m[3], +m[4], m[5] - 1, +m[6]]).reverse();
  const doApp = [...swift.slice(swift.indexOf('static let brilhos')).matchAll(/\(([\d.]+), ([\d.]+), ([\d.]+), ([\d.]+), (\d), ([\d.]+)\)/g)]
    .slice(0, 4).map(m => [pct(m[1]), pct(m[2]), pct(m[3]), pct(m[4]), +m[5], pct(m[6])]);
  assert.equal(doSite.length, 4);
  assert.deepEqual(doApp, doSite, 'os quatro brilhos: tamanho, centro, cor e fim');
  const linear = regra.slice(regra.indexOf('linear-gradient(100deg'));
  const base = [...linear.slice(0, linear.indexOf(';')).matchAll(/rgba\(var\(--aurora-(\d)\),var\(--aurora-a\)\)(?: (\d+)%)?/g)]
    .map((m, i) => [m[1] - 1, m[2] ? +m[2] : i ? 100 : 0]);
  assert.deepEqual([...swift.matchAll(/\.init\(color: cores\[(\d)\]\.opacity\(a\), location: ([\d.]+)\)/g)].map(m => [+m[1], pct(m[2])]), base,
    'base: linear-gradient(100deg, A3, A1 35%, A2 65%, A3)');
  assert.equal(+swift.match(/let angulo = ([\d.]+) \* \.pi \/ 180/)[1], +regra.match(/linear-gradient\((\d+)deg/)[1], 'base a 100°');
  const [, cima, lado] = regra.match(/inset:-(\d+)% -(\d+)%/);
  const [, largura, altura] = swift.match(/\.frame\(width: largura \* ([\d.]+), height: altura \* ([\d.]+)\)/);
  assert.deepEqual([pct((largura - 1) / 2), pct((altura - 1) / 2)], [+lado, +cima], 'camada −30% dos lados e −15% em cima e embaixo');
  assert.equal(pct(swift.match(/geo\.size\.height \* ([\d.]+)/)[1]), +regra.match(/height:(\d+)vh/)[1], '78% da altura da tela');
  assert.equal(pct(swift.match(/fundo\.opacity\(0\), location: ([\d.]+)/)[1]), +regra.match(/linear-gradient\(to bottom,#000 (\d+)%,transparent\)/)[1],
    'some para baixo a partir de 40%');
});

test('animação própria respeita Reduzir movimento', () => {
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f);
    // O relógio de animação (TimelineView(.animation(…))) segue o animaFundo (OpcoesDoAparelho), que junta o Reduzir
    // movimento, a Pouca Energia e o calor, como a entrada do anel dos Gráficos e o logo; o resto da animação olha o Reduzir
    // movimento. A conferência é por texto, no arquivo inteiro: quem cobre cada animação são os testes de unidade.
    if(/withAnimation|(?<!TimelineView\()\.animation\(|\.transition\(/.test(t))
      assert.match(t, /accessibilityReduceMotion|reduzirMovimento/, `${f}: anima sem olhar o Reduzir movimento`);
    if(/TimelineView\(\.animation\(/.test(t))
      assert.match(t, /animaFundo/, `${f}: o relógio de animação não olha o animaFundo`);
    for(const m of t.matchAll(/LogoEscrito\(animado: ([^,)]+)/g))
      assert.match(m[1], /animaFundo/, `${f}: o logo se escreve sem olhar Reduzir movimento e Pouca Energia`);
  }
});

test('o logo escrito do app usa os caminhos do logo do site', () => {
  const svg = ler('app.html').match(/<svg class="logo-escrito"[\s\S]*?<\/svg>/)[0];
  const swift = ler('app-ios/Custta/Identidade/LogoEscrito.swift');
  const caminhos = [...svg.matchAll(/\sd="([^"]+)"/g)].map(m => m[1]);
  assert.ok(caminhos.length >= 16, 'caminhos do logo no app.html');
  for(const d of caminhos) assert.ok(swift.includes(`"${d}"`), `caminho do logo ausente no app: ${d.slice(0, 40)}…`);
});

test('logo escrito na ordem e nos tempos do site: letra, máscara, pena, traço, carimbo e varredura', () => {
  const svg = ler('app.html').match(/<svg class="logo-escrito"[\s\S]*?<\/svg>/)[0], css = ler('styles.css');
  const swift = ler('app-ios/Custta/Identidade/LogoEscrito.swift');
  const n = (texto, re) => { const m = texto.match(re); assert.ok(m, `não achei ${re}`); return m.slice(1).join(',').split(',').map(Number); };
  // Cada letra, na ordem do desenho, é revelada pelas penas da sua máscara (le-m0…le-m5), numeradas le-p0…le-p8.
  const mascaras = Object.fromEntries([...svg.matchAll(/<mask id="(le-m\d)"[\s\S]*?<\/mask>/g)]
    .map(m => [m[1], [...m[0].matchAll(/class="le-pena le-p(\d)" pathLength="1" d="([^"]+)"/g)]]));
  const doSite = [...svg.matchAll(/<path class="le-(neutra|tt)" mask="url\(#(le-m\d)\)" d="([^"]+)"/g)]
    .map(m => ({ glifo: m[3], penas: mascaras[m[2]].map(p => p[2]), tt: m[1] === 'tt' }));
  const doApp = [...swift.matchAll(/Letra\(glifo: "([^"]+)",\s+penas: \[([^\]]+)\],\s+tt: (true|false)\)/g)]
    .map(m => ({ glifo: m[1], penas: [...m[2].matchAll(/"([^"]+)"/g)].map(p => p[1]), tt: m[3] === 'true' }));
  assert.equal(doSite.length, 6);
  assert.deepEqual(doApp, doSite, 'as letras na ordem do site, cada uma com as penas da sua máscara');
  assert.deepEqual(Object.values(mascaras).flat().map(p => +p[1]), [0, 1, 2, 3, 4, 5, 6, 7, 8], 'penas na ordem le-p0…le-p8');
  // Os números do styles.css (duração, curva, início) e do desenho.
  const traco = i => n(css, new RegExp(`\\.le-p${i}\\{animation:leEscreve ([\\d.]+)s cubic-bezier\\(([\\d.,]+)\\) ([\\d.]+)s both\\}`));
  const carimbo = n(css, /\.le-ponto\{animation:leCarimba ([\d.]+)s cubic-bezier\(([\d.,]+)\) ([\d.]+)s both\}/);
  const varre = n(css, /\.le-varredura\{animation:leVarre ([\d.]+)s cubic-bezier\(([\d.,]+)\) ([\d.]+)s both\}/);
  const curva = nome => n(swift, new RegExp(`${nome} = CurvaBezier\\(x1: ([\\d.]+), y1: ([\\d.]+), x2: ([\\d.]+), y2: ([\\d.]+)\\)`));
  const pares = {
    'traços: início e duração (le-p0…le-p8)': [[0, 1, 2, 3, 4, 5, 6, 7, 8].flatMap(i => [traco(i)[5], traco(i)[0]]),
      [...swift.match(/static let tracos[^=]+= \[([^\]]+)\]/)[1].matchAll(/\(([\d.]+), ([\d.]+)\)/g)].flatMap(m => [+m[1], +m[2]])],
    'traços: a mesma curva nos nove': [[0, 1, 2, 3, 4, 5, 6, 7, 8].flatMap(i => traco(i).slice(1, 5)), Array(9).fill(curva('curvaDoTraco')).flat()],
    'traço: largura e dashoffset de 1,1 a 0': [[...n(css, /\.le-pena\{[^}]*stroke-width:(\d+)/), ...n(css, /leEscreve\{from\{stroke-dashoffset:([\d.]+)\}/)],
      [...n(swift, /larguraDaPena = ([\d.]+)/), ...n(swift, /let fim = 1 - ([\d.]+) \* \(1 -/)]],
    'carimbo: início, duração e curva com repique': [[carimbo[5], carimbo[0], ...carimbo.slice(1, 5)],
      [...n(swift, /carimbo = \(inicio: ([\d.]+), duracao: ([\d.]+)\)/), ...curva('curvaDoCarimbo')]],
    'vibração 120 ms depois do carimbo (auth.js)': [[carimbo[5] + n(ler('auth.js'), /'leCarimba'\) setTimeout\([^,]+, (\d+)\)/)[0] / 1000],
      n(swift, /vibracao = ([\d.]+)/)],
    'letras inteiras (le-fim)': [n(css, /\.le-fim\{animation:leAparece [\d.]+s linear ([\d.]+)s both\}/), n(swift, /inteiras = ([\d.]+)/)],
    'varredura: início, duração e curva': [[varre[5], varre[0], ...varre.slice(1, 5)],
      [...n(swift, /varredura = \(inicio: ([\d.]+), duracao: ([\d.]+)\)/), ...curva('curvaDaVarredura')]],
    'varredura: retângulo que cresce de x 1440': [n(svg, /class="le-varredura" x="(\d+)" y="(-\d+)" width="(\d+)" height="(\d+)"/),
      n(swift, /CGRect\(x: (\d+), y: (-\d+), width: (\d+) \* v, height: (\d+)\)/)],
    'degradê do tt (le-deg)': [n(svg, /id="le-deg" x1="0" y1="(-?\d+)" x2="0" y2="(-?\d+)"/),
      n(swift, /startPoint: CGPoint\(x: 0, y: (-?\d+)\), endPoint: CGPoint\(x: 0, y: (-?\d+)\)/)],
    'tt escuro some (leSome)': [n(css, /\.le-tt\{animation:leSome [\d.]+s linear ([\d.]+)s both\}/), n(swift, /static let some = ([\d.]+)/)],
    'caixa (viewBox)': [n(svg, /viewBox="(-?\d+) (-?\d+) (\d+) (\d+)"/), n(swift, /caixa = CGRect\(x: (-?\d+), y: (-?\d+), width: (\d+), height: (\d+)\)/)],
  };
  const arred = x => Math.round(x * 1e6) / 1e6;
  for(const [nome, [site, app]] of Object.entries(pares)) assert.deepEqual(app.map(arred), site.map(arred), nome);
});

test('fonte do botão do Google: Roboto Medium travada, registrada e com a licença', () => {
  const fonte = readFileSync(join(RAIZ, 'app-ios/Custta/Fontes/Roboto-Medium.ttf'));
  const hash = require('node:crypto').createHash('sha256').update(fonte).digest('hex');
  assert.equal(hash, '663bedb17df44144ea2ccf4c3a3c1853547bcfed2395ad29904502ea92c74bcb', 'Roboto v3.016 (unhinted/static) do googlefonts/roboto-3-classic');
  assert.match(ler('app-ios/Custta/Fontes/OFL-Roboto.txt'), /SIL Open Font License, Version 1\.1/);
  assert.match(ler('app-ios/Custta/Info.plist'), /<key>UIAppFonts<\/key>\s*<array>\s*<string>Roboto-Medium\.ttf<\/string>/);
});

test('G do botão do Google igual ao do site, byte a byte (o oficial, com as cores do Google)', () => {
  assert.ok(readFileSync(join(RAIZ, 'app-ios/Custta/Assets.xcassets/LogoGoogle.imageset/google-g.svg'))
    .equals(readFileSync(join(RAIZ, 'google-g.svg'))), 'copie o google-g.svg da raiz para o LogoGoogle.imageset');
});

test('ganchos dos testes e do laudo só no Debug: chave custta.* (fora tema, pele e vidro) e CUSTTA_* dentro de #if DEBUG', () => {
  for(const f of arquivosSwift('app-ios/Custta')){
    const pilha = [];
    ler(f).split('\n').forEach((linha, i) => {
      const d = linha.trim();
      if(/^#if\b/.test(d)) pilha.push({ debug: /^#if\s+DEBUG\b/.test(d), ehDebug: /^#if\s+DEBUG\b/.test(d) });
      else if(/^#else\b/.test(d)){ const topo = pilha.at(-1); if(topo?.ehDebug) topo.debug = false; }
      else if(/^#endif\b/.test(d)) pilha.pop();
      else if(/"(custta\.(?!(tema|pele|vidro)")|CUSTTA_)/.test(linha))
        assert.ok(pilha.some(x => x.debug), `${f}:${i + 1}: gancho fora do #if DEBUG: ${d}`);
    });
  }
});

test('mensagem e aviso anunciados a cada texto novo, não só ao aparecer', () => {
  for(const f of arquivosSwift('app-ios/Custta'))
    assert.doesNotMatch(ler(f), /\.onAppear\s*\{\s*AccessibilityNotification\.Announcement/,
      `${f}: anuncie no .onChange(of:initial:); o 2º erro seguido não reaparece e o VoiceOver não o lê`);
});

test('escurecimento sob o vidro segue o esquema da tela: no claro, nenhum', () => {
  assert.match(ler('app-ios/Custta/Identidade/Vidro.swift'),
    /let escuro = esquema == \.dark\n[\s\S]*?paleta\.cor\(\.fundo\)\.opacity\(vidro\.escurecimento\(papel, escuro: escuro\)\)/,
    'a Superficie passa o esquema da tela ao escurecimento (o ImageRenderer não serve de guarda: o vidro dele varia)');
});

test('título grande de Obras, de Ajustes e de Afazeres e a versão em Ajustes com o halo no escuro', () => {
  // O título da barra é do UIKit, branco puro sobre a aurora: no Pro Max, sem o halo, o "Obras" fica em 4,41:1 e a
  // versão, texto solto, em 4,42:1. O laudo de leitura só cobra o portão no Mac; esta guarda vale também na CI.
  for(const tela of ['ObrasView', 'AjustesView', 'AfazeresView'])
    assert.match(ler(`app-ios/Custta/Telas/${tela}.swift`), /\.haloDoTituloDaBarra\(\)/, `${tela}: o halo atrás do título grande`);
  assert.match(ler('app-ios/Custta/Telas/AjustesView.swift'),
    /Text\(Self\.versao\)[^}]*?HaloDoTitulo\(grande: false, opacidade: HaloDoTitulo\.naBarra\)/, 'AjustesView: o halo atrás da versão');
  // O halo sobe além da versão: por cima do painel, escurecia a base do "Sair da conta" (11/255 no Pro Max).
  assert.match(ler('app-ios/Custta/Telas/AjustesView.swift'),
    /HaloDoTitulo\(grande: false, opacidade: HaloDoTitulo\.naBarra\) \}(?:\s*\/\/[^\n]*)*\s*\.zIndex\(-1\)/,
    'AjustesView: a versão e o halo atrás do painel');
});

test('ícone junto de texto cresce com a letra: o dos Label, a seta da dica de entrar, o olho da senha e o logo da conta', () => {
  // A auditoria de tipo dinâmico do Xcode só olha texto: um ícone de tamanho fixo passa por ela e vira um
  // ponto ao lado da letra grande (D7 da conferência da Tarefa 10; a legenda do gráfico e o olho, na revisão da 11;
  // o logo da conta no falta pouco, na revisão dos ajustes da 11).
  for(const f of arquivosSwift('app-ios/Custta'))
    for(const m of ler(f).matchAll(/icon: \{[^\n]*?\.frame\(width: ([^,]+), height: ([^)]+)\)/g))
      assert.doesNotMatch(`${m[1]} ${m[2]}`, /^\d|\s\d/, `${f}: ícone de Label em tamanho fixo (use @ScaledMetric)`);
  const dica = ler('app-ios/Custta/Telas/EntradaView.swift').match(/Text\("Role para entrar"\)\s*\n\s*Image\([^\n]*/);
  assert.ok(dica, 'a dica "Role para entrar" com a seta logo depois');
  assert.doesNotMatch(dica[0], /\.frame\(width: \d/, 'a seta da dica tem 1em no mockup: cresce com a letra (@ScaledMetric)');
  const olho = ler('app-ios/Custta/Identidade/Componentes.swift').match(/"Icones\/olho"\)\s*\n\s*\.resizable\(\)[^\n]*/);
  assert.ok(olho, 'o olho do campo de senha');
  assert.doesNotMatch(olho[0], /\.frame\(width: \d/, 'o olho da senha cresce com a letra do campo (@ScaledMetric)');
  const conta = ler('app-ios/Custta/Telas/EntradaView.swift').match(/Image\(systemName: "apple\.logo"\)[\s\S]*?in: \.circle\)/);
  assert.ok(conta, 'o logo da conta Apple ou Google no círculo do falta pouco');
  assert.doesNotMatch(conta[0], /\.frame\(width: \d/, 'o logo da Apple é letra (.body): o círculo e o G do Google crescem junto (@ScaledMetric)');
});

test('texto cresce com a letra: lineLimit e minimumScaleFactor só no botão do Google, no indicador da barra e no dinheiro', () => {
  // A auditoria de texto cortado do Xcode não vê dentro de um elemento que o VoiceOver lê inteiro (o cartão da
  // obra): com o nome da obra preso numa linha, ela passa na maior letra. Ficam numa linha, por decisão, o botão
  // do Google (letra travada, fora da auditoria de tipo dinâmico), o indicador de sincronização da barra, o
  // dinheiro (ValorEmDinheiro, o visor do teclado de valor, mockup da etapa 2, e o do meio do anel, mono sem a divisão em
  // centavos, que tomaria o ",38 mi" do total curto por centavos: encolhem para caber em vez de quebrar)
  // e os títulos da barra, o pequeno da obra (também o mono da etapa 4) e o da folha, e o nome da linha na barra das teclas encaixadas (cortam como o do
  // sistema, em vez de empurrar os botões). Na etapa 3, o primeiro pendente na linha dos afazeres da obra para em duas
  // linhas (quatro na maior letra), como no mockup: o texto inteiro está na tela Afazeres, e o VoiceOver o lê inteiro pela linha.
  // Na etapa 4, o nome do pedaço escolhido no meio do anel fica numa linha, com reticências, como o `.cr` do mockup: no furo,
  // em mais linhas, ele cairia no traço; o nome inteiro está na linha acesa da lista e na voz. Os números curtos do gasto por
  // mês (`NumeroCurto`: "R$ 777 mil", "R$ 1,38 mi") ficam numa linha e encolhem até 11 pt, como o `.cabe` do mockup. O número
  // do "corrigido" no Relatório (`CorrigidoNoRelatorio`) também: na maior letra, o de R$ 1 milhão quebraria no meio dos dígitos.
  const fixos = new Set(['BotaoGoogle', 'IndicadorDeSincronizacao', 'ValorEmDinheiro', 'VisorDoValor', 'TituloPequenoDaBarra',
    'TituloPequenoMono', 'TituloDaFolha', 'BarraDasTeclas', 'PrimeiroPendente', 'ValorDoMeioDoAnel', 'NomeDoMeioDoAnel',
    'NumeroCurto', 'CorrigidoNoRelatorio']);
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f);
    for(const m of t.matchAll(/\.(lineLimit|minimumScaleFactor)\(/g)){
      const dono = [...t.slice(0, m.index).matchAll(/^(?:private )?struct (\w+)/gm)].at(-1)?.[1];
      assert.ok(fixos.has(dono), `${f}: ${m[0]} em ${dono}; texto cortado se resolve deixando o texto crescer`);
    }
  }
  // Dinheiro por extenso sozinho num Text quebra na letra grande ("R$" numa linha, o número na outra): vai pelo
  // ValorEmDinheiro, que encolhe.
  for(const f of arquivosSwift('app-ios/Custta/Telas'))
    assert.doesNotMatch(ler(f), /Text\(moeda\(/, `${f}: dinheiro por extenso num Text; use o ValorEmDinheiro`);
  // E o ValorEmDinheiro fica numa linha: sem o lineLimit, num iPhone de 375 pt o valor quebra antes de encolher. Na forma
  // mono da identidade nova (etapa 4), encolhe até o R$ chegar a 11 pt; na de antes, até a metade.
  const componentes = ler('app-ios/Custta/Identidade/Componentes.swift');
  const inicio = componentes.indexOf('struct ValorEmDinheiro'), valor = componentes.slice(inicio, componentes.indexOf('\n}\n', inicio));
  assert.match(valor, /\.lineLimit\(1\)\s*\.minimumScaleFactor\(0\.5\)/, 'o ValorEmDinheiro numa linha, encolhendo até a metade');
  assert.match(valor, /\.lineLimit\(1\)\s*\.minimumScaleFactor\(medidas\.fatorMinimo\)/, 'o número mono numa linha, até o piso de 11 pt');
});

test('dica do fim do modo total: cresce com a letra e quebra linha, sem altura fixa', () => {
  // A auditoria não vê o fim da tela Orçamento no modo total na maior letra: ela diminui a letra, a lista longa encolhe para
  // cima da rolagem e a tela fica vazia (achados sem elemento; a cena dela fica a 2200 pt). As linhas do fim são as mesmas
  // da cena; só a dica não aparece em outro lugar. Que ela não corta, garante o código: letra do sistema, nenhum limite de
  // linhas (guarda acima), quebra para baixo e nenhuma altura fixa.
  const t = ler('app-ios/Custta/Telas/PecasDaTelaOrcamento.swift');
  const inicio = t.indexOf('struct DicaDoModoTotal');
  assert.ok(inicio >= 0, 'a DicaDoModoTotal');
  const dica = t.slice(inicio, t.indexOf('\n}\n', inicio));
  assert.match(dica, /Text\(dicaDoModoTotal\)\n\s*\.font\(\.footnote\)/, 'a dica na letra do sistema, que cresce');
  assert.match(dica, /\.fixedSize\(horizontal: false, vertical: true\)/, 'a dica quebra linha e cresce para baixo');
  assert.doesNotMatch(dica, /\.frame\([^)]*height|\.lineLimit|minimumScaleFactor/, 'sem altura fixa nem limite de linhas');
});

test('bloco da venda da obra: o lucro em verde e o prejuízo em âmbar, nunca no vermelho', () => {
  // O spec pede o prejuízo "em âmbar, nunca vermelho". Nenhum teste de tela vê a cor: o laudo mede só o contraste, e o
  // vermelho de antes (negativoNoVidro) também passa nele.
  const t = ler('app-ios/Custta/Telas/BlocosDaObra.swift');
  assert.match(t, /corDaNota: lucroPositivo \? \.positivoNoVidro : \.alertaNoVidro\)/, 'a nota do lucro no verde e a do prejuízo no âmbar');
  assert.doesNotMatch(t, /negativoNoVidro/, 'nada no vermelho nos blocos da obra');
});

test('seta dos blocos da obra: para no AX2 e ocupa os 20 pt do mockup na maior letra e os 14 na letra padrão', () => {
  // O .chev do mockup da etapa 4 (14 × 20 pt; 20 × 36 na letra máxima), nos blocos do Orçamento e do A pagar. Sem o teto, o
  // símbolo sai com ~27 × 46 pt na AX5, mais largo que o quadro. Nenhum teste de tela vê o símbolo, que fica fora da árvore
  // de acessibilidade (accessibilityHidden) e do laudo (foraDoLaudo).
  const t = ler('app-ios/Custta/Telas/BlocosDaObra.swift');
  const inicio = t.indexOf('struct SetaDoBloco');
  assert.ok(inicio >= 0, 'a SetaDoBloco');
  const seta = t.slice(inicio, t.indexOf('\n}\n', inicio));
  assert.match(seta, /Image\(systemName: "chevron\.right"\)\n\s*\.font\(\.body\.weight\(\.semibold\)\)\n\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)\n\s*\.frame\(width: letra\.isAccessibilitySize \? 20 : 14\)\n/,
    'a seta para no AX2 e ocupa 20 pt na letra de acessibilidade e 14 na padrão');
  assert.match(seta, /\.accessibilityHidden\(true\)\n\s*\.foraDoLaudo\(\)/, 'fora do VoiceOver e do laudo');
  const orcamento = ler('app-ios/Custta/Telas/PecasDoOrcamento.swift');
  const linha = orcamento.slice(orcamento.indexOf('struct LinhaDoOrcamento'));
  assert.match(linha.slice(0, linha.indexOf('\n}\n')), /if comSeta \{ SetaDoBloco\(\) \}/, 'o bloco do Orçamento usa a seta');
  const aPagar = t.slice(t.indexOf('private func aPagar('));
  assert.match(aPagar.slice(0, aPagar.indexOf('\n    }\n')), /SetaDoBloco\(\)/, 'o bloco do A pagar usa a seta');
});

test('bloco dos afazeres: a seta é a dos blocos do Orçamento e do A pagar', () => {
  // A mesma seta dos blocos tocáveis da obra (a SetaDoBloco, com o teto no AX2 e os 20 pt do mockup na letra máxima). Sem o
  // teto, ela sai com ~27 × 46 pt na AX5, mais larga que o quadro; nenhum teste de tela vê o símbolo, fora da árvore de
  // acessibilidade e do laudo.
  const t = ler('app-ios/Custta/Telas/AfazeresView.swift');
  const inicio = t.indexOf('struct LinhaDosAfazeresView');
  assert.ok(inicio >= 0, 'a LinhaDosAfazeresView');
  const linha = t.slice(inicio, t.indexOf('\n}\n', inicio));
  assert.match(linha, /SetaDoBloco\(\)/, 'a seta dos blocos');
  assert.doesNotMatch(linha, /chevron\.right/, 'nenhuma outra seta');
});

test('linhas da tela Orçamento: a que abre é o botão inteiro, com o quadro e o contentShape no rótulo, e a seta é a do Orçamento', () => {
  // O mesmo botão do indicador A pagar (D7 do PR 2). Com o quadro ou o contentShape fora do rótulo, o toque e o foco do
  // VoiceOver ficam só no miolo da linha (medido no "Apagar obra" da etapa 2 e no A pagar), e a folga do dedo do SwiftUI
  // esconde isso no toque. E nenhum teste de tela vê a seta, que fica fora da árvore de acessibilidade (accessibilityHidden)
  // e do laudo (foraDoLaudo).
  const t = ler('app-ios/Custta/Telas/PecasDaTelaOrcamento.swift');
  const inicio = t.indexOf('struct LinhaDeTopicoNoOrcamento');
  assert.ok(inicio >= 0, 'a LinhaDeTopicoNoOrcamento');
  const linha = t.slice(inicio, t.indexOf('\n}\n', inicio));
  const botao = linha.indexOf('Button(action: abrir) {');
  assert.ok(botao >= 0, 'a linha que abre é um Button, com o rótulo próprio');
  let fim = botao + 'Button(action: abrir) {'.length, nivel = 1;
  for(; nivel > 0 && fim < linha.length; fim++) nivel += linha[fim] === '{' ? 1 : linha[fim] === '}' ? -1 : 0;
  assert.match(linha.slice(botao, fim),
    /\.padding\(EdgeInsets\(top: 12, leading: 18, bottom: 12, trailing: 14\)\)\s*\.frame\(maxWidth: \.infinity, alignment: \.leading\)\s*\.contentShape\(\.rect\)\s*\}$/,
    'o recuo, o quadro e o contentShape dentro do rótulo, por último');
  assert.match(linha.slice(fim), /^\s*\.buttonStyle\(\.plain\)\s*\.accessibilityIdentifier\(identificador\)\n/,
    'depois do rótulo, só o estilo plano e o identificador');
  assert.match(linha, /Image\(systemName: "chevron\.right"\)\n\s*\.font\(\.body\.weight\(\.semibold\)\)\n(?:\s*\/\/.*\n)*\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)\n\s*\.frame\(width: tamanho\.isAccessibilitySize \? 18 : 9\)\n/,
    'a seta é a do Orçamento: para no AX2 e ocupa 18 pt na letra de acessibilidade e 9 na padrão');
});

test('linhas da tela Orçamento: a seta só na linha que abre, no meio da altura dela', () => {
  // Nenhum teste de tela vê a seta (accessibilityHidden e foraDoLaudo): com a condição trocada, ela apareceria também no
  // previsto sem gasto (o Acabamento e o Jardim do mockup), que não abre nada; com outro alinhamento, sairia do meio da
  // altura da linha (o .chev do mockup ocupa todas as linhas da grade).
  const t = ler('app-ios/Custta/Telas/PecasDaTelaOrcamento.swift');
  const inicio = t.indexOf('struct LinhaDeTopicoNoOrcamento');
  assert.ok(inicio >= 0, 'a LinhaDeTopicoNoOrcamento');
  const linha = t.slice(inicio, t.indexOf('\n}\n', inicio));
  assert.equal(linha.split('Image(systemName: "chevron.right")').length - 1, 1, 'uma seta só na linha');
  assert.match(linha, /\.overlay\(alignment: \.trailing\) \{\n\s*if linha\.abre \{\n\s*Image\(systemName: "chevron\.right"\)\n/,
    'a seta por cima da coluna, no meio da altura (o .trailing do overlay), e só na linha que abre');
});

test('teclado de valor: ordem do telefone, teto do núcleo, "zero zero", o valor falado a cada tecla e teclas até o AX2', () => {
  // Nenhum teste de tela vê isso: eles tocam as teclas pelo identificador (a ordem não aparece), nenhum digita além do
  // teto, o anúncio do VoiceOver não chega ao XCUITest e a auditoria não mede o limite de tamanho das teclas.
  const t = ler('app-ios/Custta/Identidade/TecladoDeValor.swift');
  const tabela = t.match(/static let linhas: \[\[TeclaDeValor\]\] = \[\n([\s\S]*?)\n {4}\]/);
  assert.ok(tabela, 'a tabela das teclas');
  const linhas = tabela[1].trim().split('\n').map(l => [...l.matchAll(/\.(?:digito\((\d)\)|(duploZero|apagar))/g)].map(m => m[1] ?? m[2]));
  assert.deepEqual(linhas, [['1', '2', '3'], ['4', '5', '6'], ['7', '8', '9'], ['duploZero', '0', 'apagar']], 'ordem do telefone, 1 2 3 em cima');
  const tocar = t.slice(t.indexOf('private func tocar('), t.indexOf('\n    }\n', t.indexOf('private func tocar(')));
  assert.match(tocar, /let novo = aplicarTecla\(centavos, tecla\)\n\s*guard novo != centavos else \{ return \}\n\s*centavos = novo\n/, 'o teto e a tecla ignorada vêm do núcleo');
  assert.match(tocar, /AccessibilityNotification\.Announcement\(fmtCentavos\(novo\)\)\.post\(\)/, 'o VoiceOver ouve o valor novo a cada tecla');
  assert.match(t, /case \.duploZero: "zero zero"/);
  assert.match(t, /TeclaDoValor\(tecla: tecla, tamanho: tamanho\) \{ tocar\(tecla\) \}\n\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)/, 'as teclas param no AX2');
  // As teclas encaixadas da folha do orçamento (etapa 3) são a mesma grade: a ordem, o teto e o anúncio valem nos dois.
  assert.match(t, /GradeDeTeclas\(centavos: \$centavos, tamanho: \.padrao\)/, 'o TecladoDeValor usa a grade');
  assert.match(ler('app-ios/Custta/Identidade/TecladoEncaixado.swift'), /GradeDeTeclas\(centavos: \$centavos, tamanho: \.encaixado\)/,
    'as teclas encaixadas usam a mesma grade');
  assert.match(t, /\.accessibilityElement\(children: \.ignore\)\n\s*\.accessibilityLabel\("Valor"\)/, 'o visor é um elemento só');
});

test('tela Orçamento: o gasto lançado pelo + dela não rola a obra por baixo', () => {
  // Nenhum teste de tela vê isso: a obra por baixo da tela Orçamento não está à vista, e o foco do VoiceOver não chega ao
  // XCUITest. Sem a condição, a lista escondida rolaria até o gasto novo e o foco do VoiceOver iria para uma linha fora da tela.
  const t = ler('app-ios/Custta/Telas/ObraView.swift');
  assert.match(t, /\.onChange\(of: folhas\.destaque\) \{ _, d in if let d, caminho\.last == \.obra\(obra\.id\) \{ mostrar\(d/,
    'a obra só mostra o gasto salvo quando está no topo do caminho');
});

test('ações da fase: gravação recusada avisa, como o apagar e as folhas', () => {
  // Nenhum teste de tela recusa a gravação no mudar: sem o alerta, a ação recusada não faria nada ao toque.
  const t = ler('app-ios/Custta/Telas/ObraView.swift');
  assert.match(t, /if resultado == \.naoCarregado \{ naoCarregado = true \}\n\s*if resultado == \.gravou \{ mudouAFase \+= 1 \}/,
    'o mudar da fase: o alerta do site antes de ver os dados, e a vibração só do que gravou');
});

test('ações da fase: a troca na mola só sem Reduzir movimento, e a vibração leve só da ação feita aqui', () => {
  // Nenhum teste de tela vê isso: o XCUITest espera a mola acabar e não sente a vibração, e a guarda de animação acima é
  // por arquivo (a ObraView já olha o Reduzir movimento ao fechar a linha arrastada).
  const t = ler('app-ios/Custta/Telas/ObraView.swift');
  const inicio = t.indexOf('private func mudar(');
  assert.ok(inicio > 0, 'a mudança da fase na ObraView');
  const mudar = t.slice(inicio, t.indexOf('\n    }\n', inicio));
  assert.match(mudar, /withAnimation\(opcoes\.reduzirMovimento \? nil : \.spring\(/, 'com Reduzir movimento, a etiqueta e as ações trocam sem mola');
  assert.match(mudar, /if resultado == \.gravou \{ mudouAFase \+= 1 \}/, 'vibra só quando a mudança foi gravada');
  assert.match(t, /\.sensoryFeedback\(\.impact\(weight: \.light\), trigger: mudouAFase\)/, 'a vibração leve, só da ação feita aqui (a de outro aparelho não vibra)');
  assert.equal(t.split('mudouAFase += 1').length - 1, 1, 'só o mudar soma: um onChange da fase vibraria também com a mudança vinda de outro aparelho');
});

test('folha da venda: gravação recusada avisa, como a folha do gasto', () => {
  // Sem o alerta, "Confirmar venda" recusado não faria nada ao toque (o achado da T29 no mudar da fase).
  const t = ler('app-ios/Custta/Telas/FolhaDaVenda.swift');
  assert.match(t, /case \.naoCarregado: naoCarregado = true/, 'antes de ver os dados, o alerta do site');
});

test('folha da obra e apagar obra: gravação recusada avisa, como as outras folhas', () => {
  // O apagar obra grava em Obras, depois de a folha descer (a linha sai com a animação à vista), e avisa pelo alerta de
  // Obras.
  const f = ler('app-ios/Custta/Telas/FolhaDaObra.swift');
  const p = ler('app-ios/Custta/Telas/PrincipalView.swift');
  const inicio = p.indexOf('case .apagar(let id):');
  assert.ok(inicio > 0, 'o apagar obra em Obras');
  const apagar = p.slice(inicio, p.indexOf('\n    }\n', inicio));
  assert.equal(f.match(/case \.naoCarregado: naoCarregado = true/g)?.length, 2, 'criar e salvar: antes de ver os dados, o alerta do site');
  assert.match(apagar, /if resultado == \.naoCarregado \{ avisoDoMais = \.naoCarregado\(modelo\.mensagemDeNaoCarregado\) \}/);
});

test('folha do orçamento: gravação recusada avisa, e tirar o orçamento leva a tela Orçamento de volta antes de a folha descer', () => {
  // A recusa de antes de ver os dados avisa dentro da folha, como nas outras. Tirar (pelo botão ou pelo "Salvar" vazio) volta
  // a tela Orçamento para a obra com a folha ainda em cima, e a folha desce no turno seguinte: no mesmo turno, a navegação
  // levaria junto a descida da folha (o achado da T34 com o gasto lançado de dentro de uma vendida). O "Tirar orçamento"
  // confirmado não grava duas vezes.
  const t = ler('app-ios/Custta/Telas/FolhaDoOrcamento.swift');
  assert.equal(t.match(/case \.naoCarregado: naoCarregado = true/g)?.length, 1, 'antes de ver os dados, o alerta do site');
  assert.match(t, /folhas\.navegar\(\.sairDoOrcamento\(rascunho\.obraId\)\)\n\s*Task \{ @MainActor in folhas\.fechar\(\) \}/,
    'a tela Orçamento volta e, no turno seguinte, a folha desce');
  assert.match(t.slice(t.indexOf('private func tirar() {')), /^private func tirar\(\) \{\n\s*guard folhas\.aberta != nil else \{ return \}\n/,
    'a guarda do toque duplo também no tirar');
  // Com Reduzir movimento, a lista vai até a linha ativa sem animar e o cursor fica parado (nenhum teste de tela vê a
  // animação: o XCUITest espera a rolagem acabar).
  assert.match(t, /if opcoes\.reduzirMovimento \{ leitor\.scrollTo\(campo, anchor: \.center\) \}\n\s*else \{ withAnimation/,
    'a rolagem até a linha ativa sem animação com Reduzir movimento');
  assert.match(t, /if opcoes\.reduzirMovimento \{\n\s*barra\(visivel: true\)/, 'o cursor parado com Reduzir movimento');
  // Com o movimento ligado, a mesma barra pisca pelo relógio e acende na metade par de cada segundo. Os testes de tela medem o
  // cursor parado, porque um print a cada ~1 s pode cair sempre no apagado: que ele acende piscando, só esta guarda vê.
  assert.match(t, /TimelineView\(\.periodic\(from: \.now, by: 0\.5\)\) \{ contexto in\n\s*barra\(visivel: Int\(contexto\.date\.timeIntervalSinceReferenceDate \* 2\) % 2 == 0\)/,
    'o cursor piscando acende na metade par de cada segundo');
});

test('folha do orçamento: o teclado físico apaga como a tecla da tela, e a linha ativa volta ao meio quando a letra muda', () => {
  // O ⌫ de um teclado de verdade chega à folha como .delete (U+0008) e o ⌦ como .deleteForward: os dois são a tecla de apagar
  // da tela. Nenhum teste de tela prova isso: o typeKey do XCTest não entrega o apagar a uma view que não é campo de texto
  // (os dígitos ele entrega, e o testTecladoFisicoDigitaNaLinhaAtiva os confere). Com a letra trocada e as teclas abertas,
  // as linhas mudam de altura e a rolagem fica onde estava: sem voltar ao meio, a linha ativa sumia da vista (e, na auditoria
  // de tipo dinâmico, os achados saíam sem elemento).
  const t = ler('app-ios/Custta/Telas/FolhaDoOrcamento.swift');
  assert.match(t, /\.onKeyPress\(keys: \[\.delete, \.deleteForward\], phases: \.down\) \{ _ in\n\s*tocar\(\.apagar, em: campo\)/,
    'o apagar do teclado físico vai para a tecla de apagar');
  assert.match(t, /\.onChange\(of: tamanho\) \{ if let ativo \{ rolar\(ate: ativo, leitor\) \} \}/,
    'a linha ativa volta ao meio quando a letra muda');
});

test('afazeres: gravação recusada avisa, em cada um dos três jeitos de gravar', () => {
  // Adicionar, marcar (meio segundo depois do toque) e apagar arrastando gravam pela tela; nenhum teste de tela recusa os
  // três. Sem o alerta, o toque recusado não faria nada (o achado da T29 no mudar da fase).
  const t = ler('app-ios/Custta/Telas/AfazeresView.swift');
  const gravacoes = t.match(/modelo\.gravar \{/g)?.length;
  assert.equal(gravacoes, 3, 'adicionar, alternar e apagar');
  assert.equal(t.match(/if resultado == \.naoCarregado \{ naoCarregado = true/g)?.length, gravacoes,
    'cada gravação: antes de ver os dados, o alerta do site');
  assert.match(t, /\.alert\(modelo\.mensagemDeNaoCarregado, isPresented: \$naoCarregado\)/, 'o alerta na própria tela');
});

test('afazeres: o + com texto longo avisa, sem ficar calado', () => {
  // O set do campo corta em 500, então nenhum teste de tela chega ao `.longo` do `adicionar()`. Se um texto longo chegasse
  // lá, sem o aviso do topo (o toast do site) o + não faria nada ao toque, e o campo ficaria cheio sem dizer por quê.
  const t = ler('app-ios/Custta/Telas/AfazeresView.swift');
  const i = t.indexOf('private func adicionar()'), j = t.indexOf('private func alternar(');
  assert.ok(i >= 0 && j > i, 'o adicionar() da AfazeresView');
  assert.match(t.slice(i, j), /case \.longo\(let mensagem\): modelo\.avisar\(mensagem\)/, 'o .longo vai ao aviso do topo');
});

test('afazeres: o + tira o texto cru que a tela guarda antes de adicionar', () => {
  // O naTela (o texto da tela quando o guardado é outro) sai no onChange da volta seguinte. Um onChange perdido numa
  // rajada o deixaria preso, e o campo mostraria o texto velho depois do +; o XCUITest espera o app ocioso e não chega lá.
  const t = ler('app-ios/Custta/Telas/AfazeresView.swift');
  assert.match(t, /Button\(action: \{ naTela = nil; adicionar\(\) \}\)/, 'o + limpa o naTela antes de adicionar');
});

test('folhas que gravam: o segundo toque de um toque duplo não grava de novo', () => {
  // A folha leva uns 0,4 s descendo depois de gravar, e o segundo toque de um toque duplo ainda chega no botão: sem a
  // guarda, o gasto entrava duas vezes (T22) e a obra nova também, com outro id. Os testes de tela do toque duplo falham
  // só às vezes sem ela; aqui, a guarda é a primeira linha da ação de cada folha.
  // A edição empurrada numa folha de origem (etapa 3) não fecha a folha: a guarda dela é a edição ainda no topo do caminho.
  const acoes = {
    'app-ios/Custta/Telas/FolhaDoGasto.swift': ['private func salvar() {', /guard !rascunho\.gravado, saida\.aberta\(folhas, gastoId: rascunho\.editado\?\.id\) else \{ return \}/],
    'app-ios/Custta/Telas/FolhaDaVenda.swift': ['private func confirmar(inicio: String, hoje: String) {', /guard folhas\.aberta != nil else \{ return \}/],
    'app-ios/Custta/Telas/FolhaDaObra.swift': ['private func salvar() {', /guard folhas\.aberta != nil else \{ return \}/],
    'app-ios/Custta/Telas/FolhaDoOrcamento.swift': ['private func salvar() {', /guard folhas\.aberta != nil else \{ return \}/],
  };
  for(const [f, [assinatura, guarda]] of Object.entries(acoes)){
    const t = ler(f);
    assert.equal(t.split(assinatura).length, 2, `${f}: ${assinatura}`);
    assert.match(t.slice(t.indexOf(assinatura) + assinatura.length), new RegExp(String.raw`^\n(?:\s*\/\/[^\n]*\n)*\s*` + guarda.source + String.raw`\n`),
                 `${f}: a guarda do toque duplo na primeira linha da ação`);
  }
  const origem = ler('app-ios/Custta/Telas/FolhaDeOrigem.swift');
  assert.match(origem, /case \.folha: folhas\.aberta != nil\n\s*case \.origem\(let origem\): origem\.editando\(gastoId\)/,
               'a guarda da edição: a folha aberta ou, na origem, a edição no topo do caminho');
  assert.match(origem, /func editando\(_ gastoId: String\?\) -> Bool \{\n\s*guard let gastoId else \{ return false \}\n\s*return caminho\.last == \.editar\(gastoId\)/);
  // O gasto lançado de dentro de uma vendida fecha a folha só no turno seguinte, e até lá ela ainda conta como aberta: a
  // marca do rascunho, ligada antes de trocar a obra por trás da folha, é a guarda (a obra em blocos alarga essa janela).
  assert.match(ler('app-ios/Custta/Telas/FolhaDoGasto.swift'),
               /rascunho\.gravado = true\n\s*folhas\.navegar\(\.trocar\(obraId\)\)\n\s*Task \{ @MainActor in folhas\.fechar \{/,
               'a marca na hora, antes da troca e do fechamento no turno seguinte');
});

test('volta à folha de origem: a trava do puxar lida no FolhaDoApp, o voltar escondido por modificador e o Z fixo por passo', () => {
  // Nenhum teste de tela vê isso. A trava do puxar lida no corpo de quem monta a pilha refaria a lista da origem a cada tecla
  // da descrição; dentro do passo ela não chega à folha (medido em 19/10), e o puxar descartaria a mudança. O voltar trocado
  // por um `if` de estrutura recriaria o passo e derrubaria o foco do teclado na primeira tecla. E a ação de escape escolhida
  // pelo rascunho trocaria o passo do mesmo jeito, ou engoliria o voltar do VoiceOver (revisão da T22).
  const passos = ler('app-ios/Custta/Telas/FolhaEmPassos.swift');
  assert.match(passos, /func folhaDoApp\(perguntar: @escaping \(\) -> Bool,/, 'o folhaDoApp recebe uma função, e não o valor');
  assert.match(passos, /let temOQuePerder = perguntar\(\)[\s\S]*?\.interactiveDismissDisabled\(temOQuePerder\)/, 'lida no corpo do próprio FolhaDoApp');
  for(const f of arquivosSwift('app-ios/Custta').filter(f => !f.endsWith('FolhaEmPassos.swift')))
    assert.doesNotMatch(ler(f), /\.interactiveDismissDisabled\(/, `${f}: a trava do puxar só no FolhaDoApp, fora da pilha`);
  // As duas folhas de origem (o A pagar e o detalhe do tópico) montam a pilha do mesmo jeito: o chevron, a borda e o puxar
  // com mudança, que só a suíte do A pagar testa, valem para as duas.
  for(const f of ['app-ios/Custta/Telas/FolhaDoAPagar.swift', 'app-ios/Custta/Telas/FolhaDoTopico.swift'])
    assert.match(ler(f), /NavigationStack\(path: \$origem\.caminho\) \{[\s\S]*?\n        \}\n(?:\s*\/\/[^\n]*\n|\s*\.[^\n]*\n)*?\s*\.folhaDoApp\(perguntar: \{ origem\.temOQuePerder \}/,
                 `${f}: o folhaDoApp em volta da pilha da origem, com a mudança lida por ele`);
  const origem = ler('app-ios/Custta/Telas/FolhaDeOrigem.swift');
  assert.match(origem, /\.navigationBarBackButtonHidden\(sujo\)\n\s*\.toolbar \{\n\s*if sujo \{\n\s*ToolbarItem\(placement: \.topBarLeading\)/,
               'o voltar do sistema sai por modificador, e o chevron entra pela barra');
  assert.equal(origem.match(/if sujo/g)?.length, 1, 'nenhum outro `if sujo`: a estrutura do passo não muda com a mudança');
  assert.match(origem, /\.gesture\(BordaQuePergunta\(ativa: sujo\)/, 'a borda que pergunta, ligada só com mudança');
  const gasto = ler('app-ios/Custta/Telas/FolhaDoGasto.swift');
  assert.match(gasto, /private var escape: EscapeDoPasso \{\n\s*if case \.origem\(let origem\) = saida \{\n\s*return \.proprio \{ if rascunho\.temOQuePerder \{ perguntandoAVolta = true \} else \{ origem\.voltar\(\) \} \}\n\s*\}\n\s*return raiz \? \.fechar : \.sistema\n\s*\}/,
               'o Z da edição: fixo pela saída e pela raiz; o rascunho só decide dentro da ação');
  assert.match(gasto, /\.passoDaFolha\(rascunho\.editado == nil \? "Novo gasto" : "Editar gasto", subtitulo: subtitulo, fechar: lado, escape: escape\)/);
});

test('folha: o R$ das linhas de dinheiro no texto do número e o degradê da folha atrás do botão de baixo', () => {
  // Na maior letra só o ValorEmDinheiro encolhe: um "R$" num Text à parte ficava maior que o número. Nas linhas da folha
  // ele vem pelo prefixo do ValorEmDinheiro (o visor do teclado tem o dele, do tamanho do número). A LinhaDeDinheiro é
  // medida por pixel no LinhaDeDinheiroTests; a linha do valor do gasto é privada da folha, e só esta guarda a vê.
  for(const f of ['app-ios/Custta/Identidade/PecasDaFolha.swift', ...arquivosSwift('app-ios/Custta/Telas')])
    assert.ok(!/Text\("R\$"\)/.test(ler(f)), `${f}: "R$" num Text à parte; use o prefixo do ValorEmDinheiro`);
  // O botão de baixo de cada folha (Salvar, Confirmar venda, Criar obra) tem atrás o degradê da folha, o .f-pe do mockup:
  // o que rola por baixo some antes de encostar nele (na maior letra, num iPhone de 375 pt, a nota da venda passava
  // cortada seca). E encosta no fundo, sem recuo embaixo: com 8, ficava 8 pt acima do mockup (784 no 18 Pro) e do Avançar
  // do teclado de valor. Com o teclado do sistema aberto (folha com campo de texto), fica 10 acima dele, o .f-pe.sobe do
  // mockup: com 0, o botão encostava no teclado. Nenhum teste de tela vê o degradê.
  const degrade = /\.background \{\s*LinearGradient\(stops: \[\.init\(color: paleta\.cor\(\.folha\), location: 0\.62\), \.init\(color: paleta\.cor\(\.folha\)\.opacity\(0\), location: 1\)\],\s*startPoint: \.bottom, endPoint: \.top\)\s*\.ignoresSafeArea\(\)/;
  let botoes = 0;
  for(const f of arquivosSwift('app-ios/Custta/Telas')){
    const t = ler(f);
    for(const m of t.matchAll(/\.safeAreaInset\(edge: \.bottom, spacing: 0\) \{/g)){
      let fim = m.index + m[0].length, nivel = 1;
      for(; nivel > 0 && fim < t.length; fim++) nivel += t[fim] === '{' ? 1 : t[fim] === '}' ? -1 : 0;
      const bloco = t.slice(m.index, fim);
      if(!bloco.includes('BotaoDaFolha(')) continue;
      botoes++;
      assert.match(bloco, degrade, `${f}: botão de baixo da folha sem o degradê da folha atrás`);
      // A folha com campo de texto tem o recuo do teclado; a sem (a venda), 0.
      const comTeclado = t.includes('TextField(');
      assert.match(bloco, comTeclado ? /\.padding\(\.bottom, foco == nil \? 0 : 10\)/ : /\.padding\(\.bottom, 0\)/,
                   `${f}: botão de baixo da folha ${comTeclado ? 'sem os 10 acima do teclado' : 'com recuo embaixo'}`);
    }
  }
  assert.ok(botoes >= 3, 'o Salvar do gasto, o Confirmar venda e o Criar obra');
});

test('campo de texto que quebra linha: o exemplo desenhado num Text, e o prompt transparente', () => {
  // O prompt do TextField fica numa linha só e corta com reticências na maior letra, mesmo com axis: .vertical ("Ex: Casa
  // Alp…" no nome da obra), e a auditoria não vê o exemplo de um campo. O campo que quebra linha desenha o exemplo num Text,
  // que quebra, e deixa o prompt transparente, só para o VoiceOver, como os campos da entrada.
  let campos = 0;
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f);
    for(const m of t.matchAll(/\bTextField\(/g)){
      let fim = m.index + m[0].length, nivel = 1;
      for(; nivel > 0 && fim < t.length; fim++) nivel += t[fim] === '(' ? 1 : t[fim] === ')' ? -1 : 0;
      const chamada = t.slice(m.index, fim);
      if(!chamada.includes('axis:')) continue;
      campos++;
      const prompt = chamada.match(/prompt: (Text\([^)]*\))\.foregroundStyle\(\.clear\)/);
      assert.ok(prompt, `${f}: campo que quebra linha com o exemplo visível no prompt`);
      assert.ok(t.split(prompt[1]).length > 2, `${f}: o exemplo ${prompt[1]} não está desenhado num Text fora do prompt`);
    }
  }
  assert.ok(campos >= 2, 'os campos da entrada e o nome da obra');
});

test('cabeçalhos dos Feitos, do A vencer e do tópico do Relatório: a seta para no AX2 e ocupa 18 pt na maior letra', () => {
  // Sem o teto, a seta sai com 27 × 46 pt na AX5, num quadro de 22, contra 20 × 30 no mockup (conferência do Verniz, PR 3
  // da etapa 3). No mockup, o "Feitos" é o cabeçalho do "A vencer", e as duas setas ficam iguais na letra de acessibilidade;
  // na padrão, a dos Feitos ocupa 14 pt e a do A vencer, a largura do símbolo, como antes. A do tópico do Relatório aponta
  // para baixo ou para cima, com as medidas dos Feitos. Nenhum teste de tela vê o símbolo, fora da árvore de acessibilidade
  // e do laudo.
  const seta = /Image\(systemName: aberto \? "chevron\.(?:down" : "chevron\.right|up" : "chevron\.down)"\)\n\s*\.font\(\.body\.weight\(\.semibold\)\)\n\s*\.foregroundStyle\(.*\)\n(?:\s*\/\/.*\n)*\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)\n\s*\.frame\(width: (?:tamanho|letra)\.isAccessibilitySize \? 18 : /.source;
  for(const [arquivo, peca, padrao] of [['app-ios/Custta/Telas/AfazeresView.swift', 'struct CabecalhoDosFeitos', '14'],
    ['app-ios/Custta/Telas/PecasDaObra.swift', 'struct LinhaDoAVencer', 'nil'],
    ['app-ios/Custta/Analise/BlocoDoTopicoNoRelatorio.swift', 'struct CabecalhoDoTopicoNoRelatorio', '14']]){
    const t = ler(arquivo);
    const inicio = t.indexOf(peca);
    assert.ok(inicio >= 0, peca);
    const cab = t.slice(inicio, t.indexOf('\n}\n', inicio));
    assert.match(cab, new RegExp(seta + padrao + '\\)\\n'), `${peca}: a seta para no AX2 e ocupa 18 pt na letra de acessibilidade`);
  }
});

test('tópico do Relatório: o cabeçalho atende pelo nome na voz, diz o que o toque faz e abre sem animar a altura', () => {
  // O XCUITest não lê o nome para a voz nem a dica do VoiceOver, e não vê o que passa no meio da animação.
  const t = ler('app-ios/Custta/Analise/BlocoDoTopicoNoRelatorio.swift');
  assert.match(t, /\.accessibilityInputLabels\(\[topico\.nome\]\)/, 'o nome para a voz');
  assert.match(t, /\.accessibilityHint\(aberto \? "Fecha os gastos" : "Mostra os gastos"\)/, 'a dica');
  // A List dá à célula a altura final na hora: com a altura animada, o bloco cresce do meio dela, e o cabeçalho tocado pula.
  for(const f of ['TelaDoRelatorio', 'BlocoDoTopicoNoRelatorio'])
    assert.doesNotMatch(ler(`app-ios/Custta/Analise/${f}.swift`), /withAnimation|withTransaction|\.transaction\b|(?<!\.opacity)\.animation\(/, `${f}: a altura do bloco não anima`);
  assert.match(t, /\.transition\(!aosPoucos \|\| opcoes\.reduzirMovimento \? \.identity\s+: \.asymmetric\(insertion: \.opacity\.animation\([^)]*\)\), removal: \.identity\)\)/,
    'só os gastos aparecem aos poucos, só no toque da pessoa, e não com Reduzir movimento');
});

test('campo de texto que quebra linha: o exemplo e o campo pelo alto, nunca pela linha de base', () => {
  // O TextField com axis: .vertical não dá a linha de base: num ZStack por .firstTextBaseline, o exemplo subia ~10 pt no
  // campo da busca e no do afazer, e o cursor ficava embaixo dele (conferência do Verniz, PR 3 da etapa 3). Pelo alto, como
  // o nome da obra, os dois começam na mesma linha, também quando o exemplo quebra na maior letra.
  let pilhas = 0;
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f);
    for(const m of t.matchAll(/ZStack\(alignment: ([^{]*)\) \{/g)){
      let fim = m.index + m[0].length, nivel = 1;
      for(; nivel > 0 && fim < t.length; fim++) nivel += t[fim] === '{' ? 1 : t[fim] === '}' ? -1 : 0;
      const corpo = t.slice(m.index, fim);
      if(!/TextField\([^]*?axis:/.test(corpo)) continue;
      pilhas++;
      assert.doesNotMatch(m[1], /firstTextBaseline/, `${f}: exemplo de campo que quebra linha pela linha de base`);
    }
  }
  assert.ok(pilhas >= 3, 'o nome da obra, a busca e o afazer');
});

test('barra: o botão de vidro (o sair, o lápis, a sincronização) sem o vidro da barra por trás', () => {
  // A barra do iOS 26 põe um fundo de vidro atrás de cada item; o círculo de vidro do sair ou do lápis ficaria vidro
  // dentro de vidro. Nenhum teste de tela vê o fundo; esta guarda liga cada peça de vidro posta na barra ao
  // .sharedBackgroundVisibility(.hidden).
  const fontes = arquivosSwift('app-ios/Custta').map(f => [f, ler(f)]);
  const deVidro = new Set();
  for(const [, t] of fontes)
    for(const m of t.matchAll(/struct (\w+)(?:<[^>]*>)?: View \{[\s\S]*?\n\}/g)) if(m[0].includes('.superficie(')) deVidro.add(m[1]);
  let itens = 0;
  for(const [f, t] of fontes){
    for(const m of t.matchAll(/ToolbarItem\([^)]*\) \{ (\w+)[ ({]/g)){
      if(!deVidro.has(m[1])) continue;
      itens++;
      const depois = t.slice(m.index + m[0].length).split('\n').slice(0, 2).join('\n');
      assert.match(depois, /\.sharedBackgroundVisibility\(\.hidden\)/, `${f}: ${m[1]} na barra com o vidro da barra por trás`);
    }
  }
  assert.ok(itens >= 4, 'o sair e a sincronização de Obras, o lápis e a sincronização da obra');
});

test('folha do gasto na letra grande: o nome da obra e o do tópico ficam embaixo do rótulo e à esquerda', () => {
  // Na letra padrão o valor fica à direita, junto da seta. Na letra grande a linha empilha, com o rótulo em cima, e o
  // mockup alinha o valor à esquerda (.f-lin .d{text-align:left} na AX5): com o .trailing fixo, o nome que quebra em
  // duas linhas mostrava a 1ª à direita, em cima da 2ª (o EstadosUITests mede a linha "Obra" por pixel).
  const t = ler('app-ios/Custta/Telas/FolhaDoGasto.swift');
  assert.match(t, /var alinhamentoDoValor: TextAlignment \{ tamanho\.isAccessibilitySize \? \.leading : \.trailing \}/);
  for(const valor of ['Text(nome)', 'Text(t?.nome ?? rascunho.topico)'])
    assert.ok(t.includes(`${valor}.foregroundStyle(paleta.cor(.texto)).multilineTextAlignment(alinhamentoDoValor)`),
      `${valor}: no alinhamento do valor`);
});

test('peças da folha na maior letra: rótulo, nota, cabeçalho dos tópicos e exemplo da descrição como no mockup', () => {
  // O mockup na AX5 (parte3.html): o rótulo da linha no secundário (também no .f-valor da letra padrão, as linhas de
  // 60 pt) e menor que o valor: no subheadline, 49 pt na AX5, e não no footnote do mockup (44 pt), que na AX1 fica nos
  // 23 pt do body da última letra comum, e a auditoria de tipo dinâmico marca o rótulo que não cresce ali. A nota e o
  // cabeçalho a 22 pt da borda (34 na letra padrão), e a nota com os 2 pt que faltam embaixo (36 pt em duas linhas de
  // 18); o exemplo da descrição quebra linha (o prompt do campo encolhia para caber numa) e o prompt fica no campo,
  // transparente, para o VoiceOver. A seta, a nota, as teclas e o botão o EstadosUITests e o GastoUITests medem.
  const pecas = ler('app-ios/Custta/Identidade/PecasDaFolha.swift');
  assert.match(pecas, /Text\(rotulo\)\n\s*\.font\(grande \? \.subheadline : nil\)\n\s*\.foregroundStyle\(paleta\.cor\(grande \|\| altura > 52 \? \.secundarioTransparente : \.texto\)\)/,
    'o rótulo da linha');
  assert.match(pecas, /\.padding\(\.bottom, 2\)\n\s*\.frame\(maxWidth: \.infinity, alignment: \.leading\)\n\s*\.padding\(\.horizontal, tamanho\.isAccessibilitySize \? 22 : 34\)/,
    'a nota');
  const gasto = ler('app-ios/Custta/Telas/FolhaDoGasto.swift');
  assert.match(gasto, /\.padding\(\.horizontal, tamanho\.isAccessibilitySize \? 22 : 34\)/, 'o cabeçalho dos tópicos');
  assert.match(gasto, /Text\("Ex: 50 sacos de cimento"\)\n\s*\.foregroundStyle\(paleta\.cor\(\.textoTerciario\)\)/, 'o exemplo, que quebra linha');
  assert.match(gasto, /prompt: Text\("Ex: 50 sacos de cimento"\)\.foregroundStyle\(\.clear\)/, 'o prompt transparente');
});

test('apagar no fim da folha: a linha inteira é o botão, no vermelho de negativo e em peso médio', () => {
  // O "Apagar obra" e o "Apagar gasto" são a única linha de um grupo sólido da folha (o .f-lin.destr do mockup): a cor é
  // o --red, que no app é .negativo (o .erroNoVidro é o da nota sobre o vidro), o peso é 500, e o toque é a linha
  // inteira. A medida e o contentShape ficam dentro do rótulo: fora dele, só o texto recebe o toque e o VoiceOver.
  let botoes = 0;
  for(const f of arquivosSwift('app-ios/Custta')){
    const t = ler(f);
    for(const m of t.matchAll(/\.accessibilityIdentifier\("apagar(?:Obra|Gasto)"\)/g)){
      botoes++;
      const inicio = t.lastIndexOf('Button', m.index);
      assert.ok(t.startsWith('Button {', inicio), `${f}: ${m[0]} sem rótulo próprio, o toque fica só no texto`);
      const abre = t.indexOf('label: {', inicio);
      let fim = abre + 'label: {'.length, nivel = 1;
      for(; nivel > 0 && fim < t.length; fim++) nivel += t[fim] === '{' ? 1 : t[fim] === '}' ? -1 : 0;
      const rotulo = t.slice(abre, fim), depois = t.slice(fim, m.index);
      assert.match(rotulo, /\.frame\(maxWidth: \.infinity, minHeight: 52\)\s*\.contentShape\(\.rect\)/, `${f}: ${m[0]} sem a linha inteira no rótulo`);
      assert.match(rotulo, /\.fontWeight\(\.medium\)/, `${f}: ${m[0]} fora do peso 500 do mockup`);
      assert.match(depois, /\.foregroundStyle\(paleta\.cor\(\.negativo\)\)/, `${f}: ${m[0]} fora do vermelho de negativo`);
    }
  }
  assert.equal(botoes, 2, 'o "Apagar obra" e o "Apagar gasto"');
});

test('gasto lançado de dentro de uma vendida: a obra troca por trás da folha, e a folha desce no turno seguinte', () => {
  // A troca da obra (o .trocar da PrincipalView) vai sem animação. No mesmo turno do fechar, essa transação valia também
  // para a folha, que sumia de uma vez em vez de descer (vídeo da revisão da T34): a troca vem primeiro, com a folha em
  // cima, e a folha fecha no turno seguinte, com a animação dela.
  const t = ler('app-ios/Custta/Telas/FolhaDoGasto.swift');
  assert.match(t, /folhas\.navegar\(\.trocar\(obraId\)\)\n\s*Task \{ @MainActor in folhas\.fechar \{ folhas\.destacar\(ids, novo: novo\) \} \}/,
    'a troca da obra e, no turno seguinte, o fechar da folha');
});

test('lista da folha de origem: as peças são filhas diretas da LazyVStack, com o fundo do grupo desenhado por peça', () => {
  // A LazyVStack só fatia filhos diretos: com o grupo do mês num VStack (o GrupoDaFolha), o grupo inteiro seria uma peça
  // só, criada de uma vez com todas as linhas (o detalhe do tópico, com a mesma lista, passa de cem gastos). Nenhum teste
  // de tela vê isso: a tela fica igual.
  const t = ler('app-ios/Custta/Telas/ListaDaOrigem.swift');
  const pecas = t.search(/ForEach\(pecas(?:DaOrigem\([^)]*\))?\) \{/);
  assert.ok(pecas > 0, 'as peças da lista num ForEach');
  let nivel = 0, abre = -1;
  for(let i = pecas - 1; i >= 0 && abre < 0; i--){
    if(t[i] === '}') nivel++;
    else if(t[i] === '{'){ if(nivel === 0) abre = i; else nivel--; }
  }
  assert.match(t.slice(0, abre), /LazyVStack\([^)]*\)\s*$/, 'o ForEach das peças direto dentro da LazyVStack');
  let fim = t.indexOf('{', pecas) + 1;
  for(let n = 1; n > 0 && fim < t.length; fim++) n += t[fim] === '{' ? 1 : t[fim] === '}' ? -1 : 0;
  assert.equal(t.slice(pecas, fim).match(/\.modifier\(FundoDoGrupo\(/g)?.length, 2, 'o fundo do grupo no cabeçalho e em cada gasto');
  // O detalhe do tópico: o cabeçalho da seção ("A vencer · 6") é uma peça fora do grupo, sem o fundo, e os cantos de cima do
  // grupo vão no primeiro gasto, pela peça (no A pagar, nunca: quem os leva é o cabeçalho do mês).
  const secao = t.slice(pecas, fim).match(/case \.secao\([^)]*\):\n([\s\S]*?)\n\s*case /);
  assert.ok(secao, 'o cabeçalho da seção do detalhe é uma peça da lista');
  assert.doesNotMatch(secao[1], /FundoDoGrupo|GrupoDaFolha/, 'o cabeçalho da seção fora do grupo, sem o fundo');
  assert.match(t.slice(pecas, fim), /case \.gasto\(let gasto\):[\s\S]*\.modifier\(FundoDoGrupo\(cima: peca\.cima, baixo: peca\.ultimo\)\)/,
               'os cantos de cima do grupo no gasto vêm da peça');
});

test('folhas de origem: cada folha monta a lista comum, sem lista própria', () => {
  // A lista da folha de origem (tocar, a volta da edição, o apagar, o foco e o anúncio) mora num lugar só, a ListaDaOrigem,
  // que o detalhe do tópico também monta: duas cópias divergiriam na primeira correção. A folha dá as peças, a linha de
  // cada gasto, o cabeçalho, o vazio e o rodapé; as peças filhas diretas da LazyVStack da lista, a guarda de cima confere.
  for(const f of ['app-ios/Custta/Telas/FolhaDoAPagar.swift', 'app-ios/Custta/Telas/FolhaDoTopico.swift']){
    const t = ler(f);
    assert.match(t, /\bListaDaOrigem\(obra: /, `${f}: a folha monta a lista comum`);
    assert.doesNotMatch(t, /\b(?:ScrollViewReader|ScrollView|LazyVStack|ForEach)\s*[({]|\bPerguntaDeApagar\(|\bfocoNaOrigem\(/,
                        `${f}: uma lista própria, fora da ListaDaOrigem`);
  }
});

test('apagar na folha de origem: a linha sai no turno seguinte ao voltar, e a linha aberta fica na Tecla', () => {
  // Nenhum teste de tela vê isso. No mesmo turno do voltar da pilha, a transação do apagar (com a mola) se misturaria à do
  // voltar, como a troca de obra sem animação fazia a folha sumir de uma vez (T34). E, dentro da folha, a linha arrastada
  // aberta fica na Tecla (o .folha .gasto.puxada do mockup), e não na Linha da folha, que é o fundo do grupo.
  const lista = ler('app-ios/Custta/Telas/ListaDaOrigem.swift');
  assert.match(lista, /case \.apagou\(let pedido\):\n\s*Task \{ @MainActor in apagar\(pedido, antes: volta\.ordem, depoisDoVoltar: true\) \}\n\s*return\n/,
               'o apagar vindo da edição, no turno seguinte ao voltar');
  assert.match(ler('app-ios/Custta/Telas/FolhaDoGasto.swift'),
               /if case \.origem\(let origem\) = saida \{ origem\.apagou\(pedido\) \} else \{ folhas\.fechar \{ folhas\.apagar\(pedido\) \} \}/,
               'na origem, a edição volta e a origem apaga; na folha do gasto, ela desce e a obra apaga');
  assert.match(ler('app-ios/Custta/Telas/LinhaArrastavel.swift'), /\.background\(x < 0 \? paleta\.cor\(naFolha \? \.tecla : \.linhaDaFolha\) : \.clear\)/,
               'a linha aberta na Tecla dentro da folha');
});

test('detalhe do tópico: sem gasto, a folha desce depois de gravar, e o "O gasto saiu desta lista." não sai', () => {
  // A folha do detalhe desce quando o tópico fica sem gasto, por qualquer caminho (apagar da edição ou arrastando, trocar o
  // tópico, outro aparelho): um onChange do estado gravado, em volta da pilha, como o da obra que some (o sheetTopico do
  // site fecha igual). Fechar antes de gravar fecharia na recusa, e o teste de tela da recusa só anda o arrastar; o anúncio,
  // nenhum teste de tela ouve. A lista comum não fecha a folha (o A pagar fica aberto, vazio, como no site), e o
  // "O gasto saiu desta lista." de um "Salvar" que tirou a última linha não sai: quem ouve já está na tela Orçamento. O
  // "Gasto apagado" e o "Compra apagada" ficam.
  const topico = ler('app-ios/Custta/Telas/FolhaDoTopico.swift');
  assert.match(topico, /private var semGasto: Bool \{ obra\.map \{ o in !o\.gastos\.contains \{ \$0\.topico == topico\.id \} \} \?\? false \}/,
               'o "sem gasto" lido da obra gravada, com o filtro do detalheDoTopico');
  assert.match(topico, /\.folhaDoApp\(perguntar: \{ origem\.temOQuePerder \}[\s\S]*?\.onChange\(of: semGasto\) \{ _, vazio in if vazio \{ folhas\.fechar\(\) \} \}/,
               'o fechar sem gasto num onChange, fora da pilha');
  assert.equal(topico.match(/folhas\.fechar\(/g)?.length, 3, 'o detalhe fecha só pelo ×, pela obra que some e sem gasto');
  assert.match(topico, /ListaDaOrigem\(obra: [^\n]*\n[^\n]*pecasDepois:[^\n]*\n\s*linha: \{ linhaDeGasto\(\$0, topicos: topicos, comTopico: false\) \}, desceSemGasto: true\)/,
               'o detalhe avisa a lista de que desce sem gasto');
  const lista = ler('app-ios/Custta/Telas/ListaDaOrigem.swift');
  assert.doesNotMatch(lista, /\bfolhas\.|Folhas\.self/, 'a lista comum não fecha a folha');
  assert.match(lista, /if desceSemGasto, depois\.isEmpty, case \.salvou = saida \{ return \}\n\s*let destino = focoNaOrigem\(saida, antes: volta\.ordem, depois: depois\)/,
               'sem gasto, a folha que desce não diz "O gasto saiu desta lista."');
  assert.doesNotMatch(ler('app-ios/Custta/Telas/FolhaDoAPagar.swift'), /desceSemGasto/, 'o A pagar fica aberto, vazio');
});

test('lista da folha de origem: os ganchos do laudo só em DEBUG e só com o argumento do teste', () => {
  // A rolagem fixa (`-custta.rolagem`) liga o `.scrollPosition`, que muda a rolagem da lista: ligada em todo Debug, os testes
  // de tela do A pagar e do detalhe rodariam uma lista diferente da de Release, e nenhum deles vê isso. Sem o argumento, ela
  // não entra (a T33 provou com os testes de tela das duas folhas e os prints com Δ = 0), e o `-custta.origem editar:<gasto>`,
  // que abre a edição já empurrada, não faz nada.
  const lista = ler('app-ios/Custta/Telas/ListaDaOrigem.swift');
  assert.match(lista, /\n\s*#if DEBUG\n\s*\/\/[^\n]*\n\s*\.rolagemFixaSoComOArgumento\(\)\n\s*#endif\n\s*\.onScrollPhaseChange/,
               'a rolagem fixa na ScrollView da lista, só em DEBUG');
  assert.doesNotMatch(lista, /RolagemFixaDoTeste\(\)/, 'a rolagem fixa sempre ligada mudaria a lista nos testes de tela');
  assert.match(ler('app-ios/Custta/Identidade/Componentes.swift'),
               /#if DEBUG\n(?:(?!#endif)[\s\S])*func rolagemFixaSoComOArgumento\(\) -> some View \{\n\s*if UserDefaults\.standard\.object\(forKey: "custta\.rolagem"\) != nil \{ modifier\(RolagemFixaDoTeste\(\)\) \} else \{ self \}\n/,
               'sem o -custta.rolagem, a lista fica sem o .scrollPosition');
  assert.match(lista, /\n\s*#if DEBUG\n\s*\.task \{ abrirAEdicaoDoTeste\(ordem: ordem\) \}\n\s*#endif\n/, 'o -custta.origem só em DEBUG');
  assert.match(lista, /guard origem\.volta == nil, let pedido = UserDefaults\.standard\.string\(forKey: "custta\.origem"\), pedido\.hasPrefix\("editar:"\),/,
               'sem o -custta.origem, nada; e a lista que volta da edição não empurra de novo');
});

test('tela Orçamento: a rolagem fixa do laudo só em DEBUG, só com o argumento do teste e sem folha aberta', () => {
  // Sem o argumento, a tela levava o gancho parado (o `.scrollPosition` e os observadores da rolagem que o Release não tem),
  // e na CI do iOS 26 o 2º arrasto nela prendeu a thread principal por 154 s ou mais (DetalheDoTopicoUITests, run
  // 45863923045). Com uma folha aberta pelo gancho, a rolagem é só da folha.
  assert.match(ler('app-ios/Custta/Telas/OrcamentoView.swift'), /\n\s*#if DEBUG\n\s*\.rolagemFixaSemFolha\(\)\n\s*#endif\n/,
               'a rolagem fixa na tela Orçamento, só em DEBUG');
  assert.match(ler('app-ios/Custta/Identidade/Componentes.swift'),
               /#if DEBUG\n(?:(?!#endif)[\s\S])*func rolagemFixaSemFolha\(\) -> some View \{\n\s*let comFolha = ProcessInfo\.processInfo\.environment\["CUSTTA_FOLHA"\] != nil\n\s*if !comFolha, UserDefaults\.standard\.object\(forKey: "custta\.rolagem"\) != nil \{ modifier\(RolagemFixaDoTeste\(\)\) \} else \{ self \}\n/,
               'sem o -custta.rolagem, ou com uma folha aberta, a tela Orçamento fica sem o .scrollPosition');
});

test('Relatório: o leitor do laço e os ganchos em arquivos inteiros de DEBUG', () => {
  // O LacoNoLog não tem chave custta.*, e a guarda dos ganchos não o vê: fora do DEBUG, ele iria no Release.
  for(const nome of ['LacoNoLog', 'GuardaDoLaco', 'GanchosDoRelatorio']){
    const t = ler(`app-ios/Custta/Analise/${nome}.swift`);
    assert.match(t, /^#if DEBUG\n/, `${nome} começa em DEBUG`);
    assert.match(t, /\n#endif\n$/, `${nome} termina no #endif`);
    assert.equal((t.match(/#if |#endif/g) || []).length, 2, `${nome} sem outro #if no meio, que abriria um pedaço fora do DEBUG`);
  }
});

test('Gráficos: o gancho do bloco no alto só em DEBUG, só com o argumento do teste e sem folha aberta', () => {
  // As cenas dos gráficos de mês no laudo param pelo bloco (`-custta.blocoNoAlto`), e não por pt: a evolução, que entrou acima
  // do gasto por mês no 2c, não mexe nas cenas dele (conselho de 09/12). Como a rolagem fixa, o gancho só existe em Debug, só
  // com o argumento do teste e nunca com uma folha na cena: no iOS 26, rolar a tela atrás da folha parou a thread principal de
  // 14 a 21 s (run 40590390423).
  const tela = ler('app-ios/Custta/Analise/TelaDosGraficos.swift');
  assert.match(tela, /\n\s*#if DEBUG\n\s*\.blocoNoAltoDoLaudo\(altoDoBlocoNoLaudo\)\n\s*#endif\n/,
               'o gancho na rolagem dos Gráficos, só em DEBUG');
  for(const bloco of ['evolucao', 'gastoPorMes']){
    assert.match(tela, new RegExp(`\\n\\s*#if DEBUG\\n\\s*\\.blocoDoLaudo\\("${bloco}", alto: \\$altoDoBlocoNoLaudo\\)\\n\\s*#endif\\n`),
                 `a medida do bloco ${bloco}, só em DEBUG`);
  }
  assert.equal((tela.match(/\.blocoDoLaudo\(/g) || []).length, 2, 'só os dois blocos têm a medida');
  const gancho = ler('app-ios/Custta/Analise/GanchoDoBloco.swift');
  assert.match(gancho, /^#if DEBUG\n/, 'o arquivo do gancho começa em DEBUG');
  assert.match(gancho, /\n#endif\n$/, 'e termina no #endif');
  assert.equal((gancho.match(/#if |#endif/g) || []).length, 2, 'sem outro #if no meio, que abriria um pedaço fora do DEBUG');
  assert.match(gancho, /let blocoNoAltoDoTeste: String\? = ProcessInfo\.processInfo\.environment\["CUSTTA_FOLHA"\] == nil\n\s*\? UserDefaults\.standard\.string\(forKey: "custta\.blocoNoAlto"\) : nil\n/,
               'sem o argumento, ou com uma folha na cena, nenhum bloco pedido');
  assert.match(gancho, /if blocoNoAltoDoTeste != nil \{ modifier\(BlocoNoAlto\(alto: alto\)\) \} else \{ self \}/,
               'sem o bloco pedido, a tela fica sem o .scrollPosition');
});

test('Gráficos: o mês aceso do teste de tela e a conta da reserva só em DEBUG', () => {
  // O teste de tela da reserva de altura acende o mês pelo gancho (`-custta.mesAceso`), sem arrasto: o XCUIElement não
  // tem increment() no iOS. Como o bloco no alto, o gancho mora no GanchoDoBloco.swift, inteiro em DEBUG, e a tela o
  // chama só em DEBUG; sem o argumento, nada muda. A conta das leituras escondidas da reserva (ReservaDaLeituraTests)
  // também é só de Debug: o Release não leva gancho de teste.
  const tela = ler('app-ios/Custta/Analise/TelaDosGraficos.swift');
  assert.match(tela, /\n\s*#if DEBUG\n\s*\.acendeOMesDoTeste\(evolucao: \$mesDaEvolucao, gastoPorMes: \$mesDoGastoPorMes\)\n\s*#endif\n/,
               'o mês aceso do teste nos Gráficos, só em DEBUG');
  const gancho = ler('app-ios/Custta/Analise/GanchoDoBloco.swift');
  assert.match(gancho, /\nlet mesAcesoPeloTeste: String\? = UserDefaults\.standard\.string\(forKey: "custta\.mesAceso"\)\n/,
               'o mês vem só do argumento do teste');
  assert.match(gancho, /guard let mes = mesAcesoPeloTeste else \{ return \}/, 'sem o argumento, nada muda');
  const base = ler('app-ios/Custta/Analise/BaseDosGraficos.swift');
  assert.match(base, /\n#if DEBUG\n(?:(?!#endif)[\s\S])*\nstruct ContaDaReserva \{(?:(?!#endif)[\s\S])*@Entry var contaDaReserva: ContaDaReserva\? = nil\n\}\n#endif\n/,
               'a conta da reserva e a chave dela, só em DEBUG');
  for(const arquivo of ['Evolucao', 'GastoPorMes']){
    const fonte = ler(`app-ios/Custta/Analise/${arquivo}.swift`);
    const usos = fonte.match(/contaDaReserva/g) || [];
    const emDebug = fonte.match(/#if DEBUG\n\s*(?:@Environment\(\\\.contaDaReserva\) private var contaDaReserva|let _ = contaDaReserva\?\.contar\("[a-zA-Z]+"\))\n\s*#endif/g) || [];
    assert.equal(usos.length, (emDebug.join('\n').match(/contaDaReserva/g) || []).length,
                 `${arquivo}: toda menção à conta da reserva dentro de um #if DEBUG`);
    assert.equal(emDebug.length, 2, `${arquivo}: a chave e a chamada`);
  }
});

test('Gráficos de mês: a grade e a linha da base fora dos prints do laudo das marcas, só em DEBUG e com o argumento', () => {
  // O laudo das marcas do gasto por mês mede cada barra contra a placa: com `-custta.gradeApagada YES`, nos dois prints, a
  // grade e a linha da base somem, como o fundo de cada pedaço do anel é a placa. Onde a barra cobre uma linha, o fundo
  // medido seria a linha (sonda de 10/12). Sem o argumento, e no Release, nada some; com ele, só as duas.
  const base = ler('app-ios/Custta/Analise/BaseDosGraficos.swift');
  assert.match(base, /\n#if DEBUG\n(?:\/\/\/[^\n]*\n)*let gradeApagadaNoLaudo = UserDefaults\.standard\.bool\(forKey: "custta\.gradeApagada"\)\n#else\nlet gradeApagadaNoLaudo = false\n#endif\n/,
               'a grade apagada só em DEBUG e só com o argumento; no Release, nunca');
  assert.match(base, /GradeDoGrafico\(divisoes: escala\.divisoes\)\n\s*\.stroke\(paleta\.cor\(\.gradeGrafico\),[^\n]*\n\s*\.opacity\(gradeApagadaNoLaudo \? 0 : 1\)\n/,
               'a grade some com o argumento');
  assert.match(ler('app-ios/Custta/Analise/GastoPorMes.swift'),
               /\.stroke\(paleta\.cor\(\.eixoGrafico\), lineWidth: 1\.5\)\n\s*\.opacity\(gradeApagadaNoLaudo \? 0 : 1\)\n/,
               'a linha da base some com o argumento');
  const usos = arquivosSwift('app-ios/Custta').flatMap(f => ler(f).match(/gradeApagadaNoLaudo/g) || []);
  assert.equal(usos.length, 4, 'o argumento apaga só a grade e a linha da base (os 2 usos e as 2 definições)');
  assert.match(ler('app-ios/CusttaUITests/Analise/MarcasDoGastoPorMes.swift'),
               /let argumentos = \[[^\]]*"-custta\.gradeApagada", "YES"\] \+ piorMomento\n/,
               'o laudo das marcas passa o argumento nos dois prints');
});

test('Gráficos de mês: o laudo das marcas conta a série da Casa Alphaville do primeiro ao último gasto da vitrine', () => {
  // A v1 data os gastos em dias a partir de hoje, e a série dela muda com o dia: o laudo das marcas conta os meses antes e
  // depois deste pelo primeiro e pelo último dia da vitrine. Se a vitrine mudar, a conta do laudo tem de mudar junto.
  const vitrine = ler('app-ios/Custta/Falsos/VitrineDaObra.swift');
  const dias = [...vitrine.matchAll(/\n\s*\("g\d+", (-?\d+), /g)].map(m => Number(m[1]));
  assert.equal(dias.length, 46, 'os 46 gastos da Casa Alphaville');
  assert.match(ler('app-ios/CusttaUITests/Analise/MarcasDoGastoPorMes.swift'),
               new RegExp(`obra == "v1" \\? Self\\.mesesDaSerie\\(primeiro: ${Math.min(...dias)}, ultimo: ${Math.max(...dias)}\\)`),
               'o primeiro e o último dia da vitrine na conta da série da v1');
});

test('Gráficos de mês: o arrasto para o fundo, e cada mês novo vibra', () => {
  // O XCUITest não sente a vibração nem vê o fundo parar (spec, "Toque e arrasto nos meses"). O arrasto segura o fundo como
  // a rolagem, do começo ao fim dele, e a vibração é a de seleção, a cada troca do mês escolhido.
  const gesto = ler('app-ios/Custta/Analise/GestoNosMeses.swift');
  assert.match(gesto, /\.gesture\(ArrastoNosMeses\(comecou: \{ pausas\?\.mudou\(\.interacting\) \}, mudou: escolher,\n\s*terminou: \{ pausas\?\.mudou\(\.idle\) \}\)\)/,
               'o fundo para no começo do arrasto e volta no fim dele');
  assert.match(gesto, /case \.began:\n\s*comecou\(\)\n\s*mudou\(context\.converter\.localLocation\.x\)\n\s*case \.changed: mudou\(context\.converter\.localLocation\.x\)\n\s*case \.ended, \.cancelled: terminou\(\)\n/,
               'o começo e o fim do arrasto chegam do pan: solto ou cancelado, o fundo volta');
  for(const arquivo of ['GastoPorMes', 'Evolucao']){
    assert.match(ler(`app-ios/Custta/Analise/${arquivo}.swift`), /\n\s*\.sensoryFeedback\(\.selection, trigger: escolhido\)\n/,
                 `${arquivo}: a vibração de seleção a cada mês novo`);
  }
});

test('Gráficos de mês: o dedo compara com a escolha lida na hora, sem depender do arrasto na VM', () => {
  // Durante o arrasto, o pan do UIKit segue com a closure de quando ele começou (GestoNosMeses.swift). O `escolher` de cada
  // bloco compara o mês sob o dedo com o mês aceso da escolha lida do binding na hora da chamada, e não com o `aceso` do
  // `body` nem com uma cópia da escolha: senão, o arrasto que termina no mês que estava aceso deixa aceso o vizinho (o
  // conserto do 4b). Os testes de tela desse arrasto passam sem provar nada quando o arrasto se perde na VM do iOS 26; esta
  // guarda não depende dela. A comparação também deixa de gravar o mês que já está aceso: o toque no mês padrão não vibra.
  const blocos = [['GastoPorMes', 'mesAceso\\(serie, escolhido: escolhido, referencia: referencia\\)'],
                  ['Evolucao', 'mesAcesoDaEvolucao\\(serie, escolhido: escolhido\\)']];
  for(const [arquivo, aceso] of blocos){
    const texto = ler(`app-ios/Custta/Analise/${arquivo}.swift`).replace(/\/\*[\s\S]*?\*\//g, '').replace(/\/\/.*$/gm, '');
    const escolher = texto.match(/let escolher: \(Int\) -> Void = \{ mes in\n([\s\S]*?)\n {8}\}\n/);
    assert.ok(escolher, `${arquivo}: o escolher do bloco`);
    assert.match(escolher[1], new RegExp(`^\\s*guard serie\\.indices\\.contains\\(mes\\) else \\{ return \\}\\s+if mes != ${aceso} \\{\\s*escolhido = serie\\[mes\\]\\.mes\\s*\\}\\s*$`),
                 `${arquivo}: o mês sob o dedo contra o aceso da escolha lida na hora, e só o mês novo vira a escolha`);
    assert.match(texto, /\baoEscolher: escolher\)/, `${arquivo}: a base recebe esse escolher`);
  }
});

test('Gráficos de mês: o VoiceOver ouve um aviso só por dado novo, o da tela', () => {
  // Com dado novo, a tela dos Gráficos avisa o VoiceOver uma vez (plano do marco 2, PR 2b). Um aviso por gráfico cortaria o outro:
  // os gráficos de mês não avisam por conta própria.
  // Os arquivos dos gráficos são os que usam as peças deles; a lista abaixo prende os que já existem, para um que deixe de
  // usá-las não sair da guarda calado. A `Mensagem` também avisa, a cada texto novo (Componentes.swift).
  const pasta = 'app-ios/Custta/Analise';
  const tela = ler(`${pasta}/TelaDosGraficos.swift`);
  assert.equal((tela.match(/AccessibilityNotification\.|UIAccessibility\.post/g) || []).length, 1, 'a tela avisa num lugar só');
  const graficos = readdirSync(join(RAIZ, pasta)).filter(a => a.endsWith('.swift') && a !== 'TelaDosGraficos.swift')
    .filter(a => /\b(BaseDoGrafico|DescritorDoGrafico|ArrastoNosMeses|GestoNosMeses)\b/.test(ler(`${pasta}/${a}`)));
  for(const arquivo of ['BaseDosGraficos', 'GastoPorMes', 'Evolucao', 'GestoNosMeses', 'DescritorDoGrafico']){
    assert.ok(graficos.includes(`${arquivo}.swift`), `${arquivo}.swift está entre os gráficos`);
  }
  for(const arquivo of graficos){
    assert.doesNotMatch(ler(`${pasta}/${arquivo}`), /AccessibilityNotification\.|UIAccessibility\.post|\bMensagem\(/,
                        `${arquivo} não avisa o VoiceOver por conta própria`);
  }
});

test('scripts dos testes locais do app: emuladores e conferência cruzada', () => {
  const s = JSON.parse(ler('package.json')).scripts;
  for(const nome of ['test:app-ios:emuladores', 'test:app-ios:cruzado']){
    assert.match(s[nome] || '', /firebase emulators:exec --config firebase\.test\.json --project demo-custta-phase2 --only firestore,auth/, nome);
  }
  assert.match(s['test:app-ios:emuladores'], /scripts\/simulador-ios\.mjs --testar CusttaTests --emuladores/);
  assert.match(s['test:app-ios:cruzado'], /tests\/app-ios\/cruzado\.mjs/);
});

test('conferência cruzada: o texto do orçamento na lista é o do site', () => {
  const site = ler('app.js'), cruzado = ler('tests/app-ios/cruzado.mjs');
  for(const [noSite, noCruzado] of [
    ['${orc.pct}% · passou ${moneyCurto(-orc.sobra)}', '${orc.pct}% · passou ${C.moneyCurto(-orc.sobra)}'],
    ['${orc.pct}% do orçamento', '${orc.pct}% do orçamento'],
  ]){
    assert.ok(site.includes(noSite), `app.js mudou o texto da lista: ${noSite}`);
    assert.ok(cruzado.includes(noCruzado), `cruzado.mjs ficou para trás de app.js: ${noCruzado}`);
  }
});

test('cursor do valor na folha do orçamento: o alto cresce com a letra e ele fica centrado no valor, sem a linha de base', () => {
  // O CursorDaLinha tem o 1,15em do .caret no em de 17 da linha, e cresce com a letra: 55 pt na AX5 (medido no Pro Max, nas
  // duas linhas). Os testes de tela medem o cursor por tinta na letra padrão, e um alto fixo passaria por todos.
  const t = ler('app-ios/Custta/Telas/FolhaDoOrcamento.swift');
  const inicio = t.indexOf('private struct CursorDaLinha');
  assert.ok(inicio >= 0, 'o CursorDaLinha');
  const corpo = t.slice(inicio, t.indexOf('\n}\n', inicio));
  assert.match(corpo, /@ScaledMetric\(relativeTo: \.body\) private var altura: CGFloat = 17 \* 1\.15\n/, 'o alto cresce com a letra: 1,15 do em de 17');
  assert.match(corpo, /\.frame\(width: 2, height: altura\)/, 'a barra de 2 pt, com esse alto');
  assert.doesNotMatch(corpo, /alignmentGuide\(\.firstTextBaseline\)/, 'centrado no valor, sem a guia da linha de base');
});

test('simulador dos testes locais: CUSTTA_SIMULADOR escolhe pelo id, e teste que falha não segura a rodada no diagnose', async () => {
  const { escolherSimulador, argumentosDoTeste } = await import(join(RAIZ, 'scripts/simulador-ios.mjs'));
  const lista = {
    'com.apple.CoreSimulator.SimRuntime.iOS-26-4': [{ udid: 'A', name: 'iPhone 17', isAvailable: true }],
    'com.apple.CoreSimulator.SimRuntime.iOS-27-0': [{ udid: 'B', name: 'iPad Pro', isAvailable: true }, { udid: 'C', name: 'iPhone 18 Pro', isAvailable: true }],
  };
  assert.equal(escolherSimulador(lista), 'C', 'sem a variável, o de sempre: o primeiro iPhone do iOS mais novo');
  assert.equal(escolherSimulador(lista, 'A'), 'A', 'cada agente no seu simulador');
  assert.throws(() => escolherSimulador(lista, 'X'), /CUSTTA_SIMULADOR=X/, 'id que não existe para, em vez de cair no simulador de outro');
  const args = argumentosDoTeste(['CusttaTests'], 'platform=iOS Simulator,id=C');
  const i = args.indexOf('-collect-test-diagnostics');
  assert.deepEqual(args.slice(i, i + 2), ['-collect-test-diagnostics', 'never'], 'sem o simctl diagnose, que segura a rodada até 10 min');
  assert.deepEqual(args.slice(args.indexOf('-destination'), args.indexOf('-destination') + 2), ['-destination', 'platform=iOS Simulator,id=C']);
  assert.ok(args.includes('-only-testing:CusttaTests'));
});

test('simulador da CI: o --ligar liga sem esperar e guarda o id para os passos seguintes; o --esperar espera o boot acabar', () => {
  const { mkdtempSync, writeFileSync, existsSync } = require('node:fs');
  const { tmpdir } = require('node:os');
  const pasta = mkdtempSync(join(tmpdir(), 'xcrun-falso-'));
  const chamadas = join(pasta, 'chamadas.txt'), ambienteDoJob = join(pasta, 'github_env'), solta = join(pasta, 'solta');
  // xcrun falso: anota cada chamada e responde à lista de simuladores com um iPhone só. O boot só acaba quando o teste o
  // solta (ou em 10 s), e anota o fim.
  writeFileSync(join(pasta, 'xcrun'), `#!/bin/sh\necho "$*" >> "${chamadas}"\nif [ "$2" = list ]; then echo '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-26-5":[{"udid":"C","name":"iPhone 17 Pro","isAvailable":true}]}}'; fi\nif [ "$2" = boot ]; then i=0; while [ ! -e "${solta}" ] && [ $i -lt 100 ]; do sleep 0.1; i=$((i + 1)); done; echo "boot acabou" >> "${chamadas}"; fi\n`, { mode: 0o755 });
  const rodar = opcao => execFileSync('node', [join(RAIZ, 'scripts/simulador-ios.mjs'), opcao],
    { encoding: 'utf8', env: { ...process.env, PATH: `${pasta}:${process.env.PATH}`, GITHUB_ENV: ambienteDoJob, CUSTTA_SIMULADOR: '' } });
  const lerChamadas = () => existsSync(chamadas) ? readFileSync(chamadas, 'utf8') : '';
  rodar('--ligar');
  // O boot sai em segundo plano: o --ligar volta com ele em curso. Com o boot síncrono, o --ligar só voltaria no fim dele.
  assert.doesNotMatch(lerChamadas(), /^boot acabou$/m, 'o --ligar volta sem esperar o boot');
  writeFileSync(solta, '');
  for(let i = 0; i < 100 && !/^boot acabou$/m.test(lerChamadas()); i++) execFileSync('sleep', ['0.05']);
  assert.match(lerChamadas(), /^simctl boot C$/m, 'liga o simulador dos testes');
  assert.match(lerChamadas(), /^boot acabou$/m, 'o boot segue em segundo plano depois que o --ligar volta');
  assert.equal(readFileSync(ambienteDoJob, 'utf8'), 'CUSTTA_SIMULADOR=C\n', 'os passos seguintes do job usam o mesmo simulador');
  const saida = rodar('--esperar');
  assert.match(lerChamadas(), /^simctl bootstatus C -b$/m, 'espera o boot acabar, e liga o simulador se o --ligar não tiver ligado');
  assert.match(saida, /Simulador C pronto em \d+ s/);
});

test('simulador da CI: o --esperar desiste no teto, com mensagem, quando o boot trava', () => {
  const { mkdtempSync, writeFileSync } = require('node:fs');
  const { tmpdir } = require('node:os');
  const { spawnSync } = require('node:child_process');
  const pasta = mkdtempSync(join(tmpdir(), 'xcrun-falso-'));
  // xcrun falso: o bootstatus trava (dorme 5 s, mais que o teto de 1 s que o teste dá).
  writeFileSync(join(pasta, 'xcrun'), `#!/bin/sh\nif [ "$2" = list ]; then echo '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-26-5":[{"udid":"C","name":"iPhone 17 Pro","isAvailable":true}]}}'; fi\nif [ "$2" = bootstatus ]; then exec sleep 5; fi\n`, { mode: 0o755 });
  const r = spawnSync('node', [join(RAIZ, 'scripts/simulador-ios.mjs'), '--esperar'],
    { encoding: 'utf8', env: { ...process.env, PATH: `${pasta}:${process.env.PATH}`, CUSTTA_SIMULADOR: '', CUSTTA_TETO_DO_BOOT: '1' } });
  assert.equal(r.status, 1, 'o passo cai no teto, em vez de segurar o job até o teto dele');
  assert.match(r.stderr, /^Simulador C: o boot não acabou em 1 s/m);
});

test('simulador da CI: o --religar desliga e espera o boot de novo, quem decide é o estado do simulador, e a falha de qualquer parte sai 1', () => {
  const { existsSync, mkdtempSync, writeFileSync } = require('node:fs');
  const { tmpdir } = require('node:os');
  const { spawnSync } = require('node:child_process');
  // xcrun falso que guarda num arquivo o estado do simulador, um por linha: cada `simctl list` lê a 1ª e, se houver outra,
  // passa a ela. Sem nada no caso, o shutdown o deixa Shutdown, e o bootstatus -b, Booted; o que o caso passa, em shell, entra
  // no lugar.
  const fica = (...estados) => `printf '%s\\n' ${estados.map(e => `'${e}'`).join(' ')} > "$PASTA/estado"`;
  const religar = ({ estado = 'Booted', lista = '', shutdown = fica('Shutdown'), bootstatus = fica('Booted'), teto = '', udid = 'C' } = {}) => {
    const pasta = mkdtempSync(join(tmpdir(), 'xcrun-falso-')), chamadas = join(pasta, 'chamadas');
    writeFileSync(join(pasta, 'estado'), `${estado}\n`);
    writeFileSync(join(pasta, 'xcrun'), `#!/bin/sh
echo "$*" >> "$PASTA/chamadas"
case "$2" in
  list) ${lista}
    printf '{"devices":{"com.apple.CoreSimulator.SimRuntime.iOS-26-5":[{"udid":"A","name":"iPhone 17","isAvailable":true,"state":"Shutdown"},{"udid":"C","name":"iPhone 17 Pro","isAvailable":true,"state":"%s"}]}}' "$(head -n 1 "$PASTA/estado")"
    if [ "$(wc -l < "$PASTA/estado")" -gt 1 ]; then tail -n +2 "$PASTA/estado" > "$PASTA/resto"; mv "$PASTA/resto" "$PASTA/estado"; fi ;;
  shutdown) ${shutdown} ;;
  bootstatus) ${bootstatus} ;;
esac
`, { mode: 0o755 });
    // O limite de 10 s é do teste: a chamada sem teto passa dele, e a religada sem prazo não sai do Shutting Down que não acaba.
    const r = spawnSync('node', [join(RAIZ, 'scripts/simulador-ios.mjs'), '--religar'], { encoding: 'utf8', timeout: 10_000,
      env: { ...process.env, PASTA: pasta, PATH: `${pasta}:${process.env.PATH}`, CUSTTA_SIMULADOR: udid, CUSTTA_TETO_DO_BOOT: teto } });
    const todas = existsSync(chamadas) ? readFileSync(chamadas, 'utf8').trim().split('\n') : [];
    return { codigo: r.status, dito: r.stdout + r.stderr, todas, mudancas: todas.filter(c => !c.startsWith('simctl list ')) };
  };
  const DESLIGA = 'simctl shutdown C', LIGA = 'simctl bootstatus C -b';
  const certo = religar();
  assert.deepEqual(certo.mudancas, [DESLIGA, LIGA], 'desliga, e só então liga de novo');
  assert.equal(certo.codigo, 0, certo.dito);
  assert.match(certo.dito, /^Simulador C desligado em \d+ s\nSimulador C pronto em \d+ s\n$/, 'os dois tempos ficam no log do job');

  // O estado decide, e não o código de saída do shutdown. Com o simulador ainda ligado, o bootstatus voltaria na hora, e a 2ª
  // rodada herdaria o testmanagerd preso sem ninguém ver.
  for(const [codigo, caso] of [[0, 'que volta sem desligar'], [149, 'que falha']]){
    const ligado = religar({ shutdown: `exit ${codigo}` });
    assert.deepEqual(ligado.mudancas, [DESLIGA], `o shutdown ${caso} para ali, sem o boot`);
    assert.equal(ligado.codigo, 1, ligado.dito);
    assert.match(ligado.dito, new RegExp(`^::error title=Simulador não religado::Simulador C: o shutdown saiu com ${codigo}, e o simulador segue Booted$`, 'm'));
  }
  const sozinho = religar({ shutdown: `${fica('Shutdown')}; exit 149` });
  assert.deepEqual(sozinho.mudancas, [DESLIGA, LIGA], 'o simulador que caiu no meio do shutdown está desligado, e segue para o boot');
  assert.equal(sozinho.codigo, 0, sozinho.dito);
  const passagem = religar({ shutdown: fica('Shutting Down', 'Shutting Down', 'Shutdown') });
  assert.deepEqual(passagem.mudancas, [DESLIGA, LIGA], 'o Shutting Down é de passagem: espera o Shutdown');
  assert.equal(passagem.codigo, 0, passagem.dito);
  const desligado = religar({ estado: 'Shutdown' });
  assert.deepEqual(desligado.mudancas, [LIGA], 'o que já estava desligado só liga: o shutdown dele seria um erro do simctl');
  assert.equal(desligado.codigo, 0, desligado.dito);
  const semBoot = religar({ bootstatus: 'exit 2' });
  assert.equal(semBoot.codigo, 1, 'o boot que falha reprova');
  assert.match(semBoot.dito, /^::error title=Simulador não religado::Simulador C: o boot falhou \(o bootstatus saiu com 2\)$/m);

  // Um prazo só, do começo do comando, para todas as chamadas do simctl: o teto do job auditoria conta com a religada inteira
  // dentro dele.
  for(const [caso, trava, frase] of [
    ['a lista', { lista: 'exec sleep 20' }, 'a lista dos simuladores não veio'],
    ['o shutdown', { shutdown: 'exec sleep 20' }, 'não desligou'],
    ['o Shutting Down', { shutdown: fica('Shutting Down') }, 'não desligou'],
  ]){
    const preso = religar({ ...trava, teto: '1' });
    assert.equal(preso.codigo, 1, `${caso} que não acaba: ${preso.dito}`);
    assert.match(preso.dito, new RegExp(`^::error title=Simulador não religado::Simulador C: ${frase} em 1 s \\(o teto do --religar\\)$`, 'm'));
  }
  const lento = religar({ shutdown: `sleep 1; ${fica('Shutdown')}`, bootstatus: `sleep 1.6; ${fica('Booted')}`, teto: '2' });
  assert.equal(lento.codigo, 1, 'o shutdown de 1 s e o boot de 1,6 s passam juntos dos 2 s');
  assert.match(lento.dito, /^::error title=Simulador não religado::Simulador C: o boot não acabou em 2 s \(o teto do --religar\)$/m);

  // O id que não está na lista para antes do shutdown: o simctl aceita "booted" e "all", e desligaria o simulador de outra rodada.
  for(const id of ['booted', 'all', 'X']){
    const outro = religar({ udid: id });
    assert.deepEqual(outro.mudancas, [], `CUSTTA_SIMULADOR=${id} não desliga nada`);
    assert.equal(outro.codigo, 1, outro.dito);
    assert.match(outro.dito, new RegExp(`^::error title=Simulador não religado::CUSTTA_SIMULADOR=${id}: nenhum simulador disponível com esse id`, 'm'));
  }

  // Sem o id, o simulador de sempre pode ser o de outra rodada do Mac. Na CI, o --ligar o guarda no ambiente do job.
  const semId = religar({ udid: '' });
  assert.deepEqual(semId.todas, [], 'sem o CUSTTA_SIMULADOR, o simctl nem é chamado');
  assert.equal(semId.codigo, 1, semId.dito);
});

test('apagar com a linha aberta: ela fecha dentro da transação do apagar, na lista da obra e na da folha de origem', () => {
  // Nenhum teste de tela vê isso. A linha sai aberta, com o "Apagar": fechar antes, fora da transação, a fazia voltar num
  // quadro e só então sair (o comentário do `apagar` de cada lista). A guarda: o `linhaAberta = nil` e o `modelo.gravar`
  // no mesmo bloco do `withAnimation`. A lista da folha de origem mora na ListaDaOrigem (na FolhaDoAPagar, até a lista
  // passar a ser uma só para as duas folhas).
  const origens = ['app-ios/Custta/Telas/ListaDaOrigem.swift', 'app-ios/Custta/Telas/FolhaDoAPagar.swift']
    .filter(f => { try { return ler(f).includes('.snappy(duration: 0.35)'); } catch { return false; } });
  assert.equal(origens.length, 1, 'o apagar da folha de origem, num arquivo só');
  for(const [f, aberta] of [['app-ios/Custta/Telas/ObraView.swift', 'linhaAberta'], [origens[0], 'origem\\.linhaAberta']]){
    const re = new RegExp(String.raw`withAnimation\(opcoes\.reduzirMovimento \? nil : \.snappy\(duration: 0\.35\)\) \{\n\s*` + aberta + String.raw` = nil\n\s*return modelo\.gravar`);
    assert.match(ler(f), re, `${f}: a linha aberta fecha na mesma transação que apaga`);
  }
});

test('anel dos Gráficos: contêiner, com o meio e o "Ver gastos" ao alcance do VoiceOver, e não um elemento só', () => {
  // O "Ver gastos" do meio do anel (2a, tarefa 5) só chega ao VoiceOver e ao Controle por Voz com o anel em .contain.
  // Nenhum teste de tela vê a troca: no iOS 27, o XCUITest acha o texto e o botão do meio também com .ignore (a mutação
  // sobreviveu à fatia 5). A lista de itens do anel, na tarefa 7, continua num contêiner (spec :392).
  const t = ler('app-ios/Custta/Analise/TelaDosGraficos.swift');
  assert.match(t, /AnelParado\([^)]*\)\n\s*\.accessibilityElement\(children: \.contain\)\n/, 'o anel é um contêiner');
});

test('lista do anel dos Gráficos: a seta para no AX2 e ocupa 18 pt na maior letra, e a linha diz o nome para a voz', () => {
  // A linha nova com seta (2a, tarefa 6) segue a do Orçamento: sem o teto, a seta sai com 27 × 46 pt na AX5 (T23 da etapa
  // 3), e o Controle por Voz chama a linha pelo nome curto, e não pelo rótulo inteiro. Nenhum teste de tela vê a seta
  // (fora da árvore de acessibilidade e do laudo) nem o nome da voz.
  const t = ler('app-ios/Custta/Analise/ListaDoAnel.swift');
  const linha = t.slice(t.indexOf('private struct LinhaDoAnel'));
  assert.match(linha, /Image\(systemName: "chevron\.right"\)\n\s*\.font\(\.body\.weight\(\.semibold\)\)\n(?:\s*\/\/.*\n)*\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)\n\s*\.frame\(width: grande \? 18 : 9\)\n/, 'a seta para no AX2 e ocupa 18 pt');
  assert.match(linha, /\.accessibilityInputLabels\(\[linha\.nome\]\)/, 'o nome para a voz');
});

test('itens do anel dos Gráficos: o toque duplo abre a folha do tópico, e o "Outros" não abre', () => {
  // O XCUITest não dispara o toque duplo do VoiceOver: o tap dele é um toque de verdade no quadro do item, que o anel
  // recebe como escolha do pedaço (2a, tarefa 7). O teste de tela vê o traço de botão; a ação e o "Outros" sem ação ficam
  // aqui.
  const t = ler('app-ios/Custta/Analise/AnelDosGraficos.swift');
  assert.match(t, /\n\s*ItensDoAnel\(pedacos: pedacos, topicos: topicos, abrir: verGastos\)\n/, 'o item abre o mesmo que o "Ver gastos"');
  // Os itens antes do meio, no mesmo ZStack: o iOS 26.5 lê os dois na ordem das vistas, sem olhar a prioridade (num
  // overlay, ou depois do meio, o meio vinha primeiro). O teste de tela só pega isso no 26.5; a guarda vale em qualquer um.
  const zstack = t.slice(t.indexOf('AnelDePedacos(pedacos: pedacos, instante: t, escolhido: escolhido)'));
  assert.ok(zstack.indexOf('ItensDoAnel(pedacos:') > 0 && zstack.indexOf('ItensDoAnel(pedacos:') < zstack.indexOf('MeioDoAnelParado('),
    'os itens vêm antes do meio no ZStack do anel');
  const itens = t.slice(t.indexOf('private struct ItensDoAnel'), t.indexOf('private struct AcaoDoItemDoAnel'));
  assert.match(itens, /\.modifier\(AcaoDoItemDoAnel\(abrir: pedaco\.outros \? nil : \{ abrir\(pedaco\) \}\)\)/, 'o "Outros" sem ação');
  const acao = t.slice(t.indexOf('private struct AcaoDoItemDoAnel'));
  assert.match(acao, /content\.accessibilityAddTraits\(\.isButton\)\.accessibilityAction\(\.default, abrir\)/, 'o toque duplo abre');
});

test('itens do anel dos Gráficos: a ordem da lista no iOS 27, que os testes de tela da CI, no iOS 26, não veem', () => {
  // O iOS 27 ordena os itens pela prioridade, comparada só pelo sinal, e, entre iguais, pela posição; o 26.5 segue a ordem
  // das vistas (2a, tarefa 7). A CI roda os testes de tela no iOS mais novo do Xcode dela, o 26: sem os grupos de três com
  // 1, 0 e -1, ou sem o contêiner só dos itens, o teste dos itens cai no 27 e passa no 26.5.
  const t = ler('app-ios/Custta/Analise/AnelDosGraficos.swift');
  const itens = t.slice(t.indexOf('private struct ItensDoAnel'), t.indexOf('private struct AcaoDoItemDoAnel'));
  assert.match(itens, /stride\(from: 0, to: tracos\.count, by: 3\)/, 'os itens em grupos de três');
  assert.match(itens, /\.accessibilitySortPriority\(Double\(1 - k\)\)/, 'os itens de cada grupo com 1, 0 e -1');
  assert.match(itens, /\.accessibilityElement\(children: \.contain\)\n\s*\.accessibilitySortPriority\(Double\(1 - n\)\)/,
    'cada grupo, um contêiner com 1, 0 e -1');
  assert.match(itens, /\.accessibilityElement\(children: \.contain\)\n\s*\.accessibilityIdentifier\("itensDoAnel"\)/,
    'um contêiner só dos itens, para os grupos não se misturarem ao meio');
});

test('dado novo nos Gráficos: o escolhido segue o tópico, e o VoiceOver ouve o resumo novo só sem folha por cima', () => {
  // O XCUITest não ouve anúncio do VoiceOver (2a, tarefa 7). Com uma folha aberta (a edição que muda o dado costuma vir
  // dela), o anúncio do anel atrás cairia em cima de quem está na folha.
  const t = ler('app-ios/Custta/Analise/TelaDosGraficos.swift');
  assert.match(t, /\.onChange\(of: gastos\) \{ antes, depois in\n\s*pedacoEscolhido = pedacoQueSegue\(pedacoEscolhido, antes: pedacosDoAnel\(antes\), depois: pedacosDoAnel\(depois\)\)\n\s*if folhas\.aberta == nil \{ AccessibilityNotification\.Announcement\(avisoDoDadoNovo\(depois, topicos: topicos\)\)\.post\(\) \}\n/,
    'o escolhido segue o tópico, e o anúncio sai só sem folha');
});

test('tela dos Gráficos: a rolagem fixa do laudo só em DEBUG, só com o argumento do teste e sem folha aberta', () => {
  // A do laudo de leitura dos Gráficos (2a, tarefa 8): a mesma da tela Orçamento, que também abre folha por cima (a do
  // tópico). Sem o argumento, nada muda; com uma folha aberta pelo gancho, a rolagem é só da folha.
  assert.match(ler('app-ios/Custta/Analise/TelaDosGraficos.swift'), /\n\s*#if DEBUG\n\s*\.rolagemFixaSemFolha\(\)\n\s*#endif\n/,
               'a rolagem fixa nos Gráficos, só em DEBUG');
});

test('tela dos Gráficos: o título nos dois prints do laudo do Fosco, só em DEBUG e só com o argumento do teste', () => {
  // O vidro Fosco da cápsula, 4 pt abaixo do título, refrata as letras dele até dentro dela (iOS 27): o print apagado tirava o
  // título e mudava o fundo das palavras da cápsula. Com o argumento, o título fica nos dois prints; sem ele, nada muda.
  assert.match(ler('app-ios/Custta/Analise/TelaDosGraficos.swift'),
               /\n\s*#if DEBUG\n(?:\s*\/\/[^\n]*\n)*\s*\.modifier\(TituloNoLaudo\(\)\)\n\s*#endif\n/,
               'o título inteiro no laudo, só em DEBUG');
  assert.match(ler('app-ios/Custta/Analise/TelaDosGraficos.swift'),
               /#if DEBUG\n(?:(?!#endif)[\s\S])*struct TituloNoLaudo: ViewModifier \{\n\s*private static let ativo = UserDefaults\.standard\.bool\(forKey: "custta\.tituloNoLaudo"\)\n/,
               'sem o -custta.tituloNoLaudo, o título segue o renderer da raiz');
  // A CI, no iOS 26, não vê a refração: só o iOS 27 cai sem o título nos dois prints.
  assert.match(ler('app-ios/CusttaUITests/Analise/LeituraDosGraficos.swift'),
               /cenaDosGraficos\("\\\(tema\), Fosco", combo \+ \["-custta\.vidro", "fosco", "-custta\.tituloNoLaudo", "YES"\]/,
               'as cenas do Fosco com o título nos dois prints');
});

test('porta dos Gráficos na obra: o bloco dos gastos por tópico abre os Gráficos, atende por "Gráficos", diz aonde leva e a seta para no AX2', () => {
  // A porta (marco 2, T8). O Controle por Voz chama o bloco pelo texto do link ("Tocar Gráficos") e pelo título, e a dica do
  // VoiceOver diz aonde ele leva, que o rótulo não diz. Os dois ficam no NavigationLink, como o nome da voz do Orçamento e do
  // A pagar. Nenhum teste de tela vê o nome da voz, a dica nem a seta (fora da árvore de acessibilidade e do laudo).
  const obra = ler('app-ios/Custta/Telas/ObraView.swift');
  const porta = obra.slice(obra.indexOf('NavigationLink(value: RotaDeObras.analise(.graficos(obra.id)))'),
                           obra.indexOf('CabecalhoDosLancamentos('));
  assert.match(porta, /^NavigationLink\(value: RotaDeObras\.analise\(\.graficos\(obra\.id\)\)\) \{\n\s*BlocoDosGastosPorTopico\(/,
    'o bloco é a porta dos Gráficos');
  assert.match(porta, /\.accessibilityInputLabels\(\["Gráficos", "Gastos por tópico"\]\)/, 'o nome para a voz');
  assert.match(porta, /\.accessibilityHint\("Abre os Gráficos"\)/, 'a dica do VoiceOver');
  const t = ler('app-ios/Custta/Telas/BlocosDaObra.swift');
  const link = t.slice(t.indexOf('private struct LinkDosGraficos'), t.indexOf('struct SetaDoBloco'));
  assert.match(link, /Image\(systemName: "chevron\.right"\)\n\s*\.font\(\.footnote\.weight\(\.semibold\)\)\n\s*\.dynamicTypeSize\(\.\.\.DynamicTypeSize\.accessibility2\)\n\s*\.frame\(width: letra\.isAccessibilitySize \? 22 : 14\)\n\s*\.accessibilityHidden\(true\)\n\s*\.foraDoLaudo\(\)/,
    'a seta do link: para no AX2, ocupa 14 pt (22 na letra de acessibilidade) e fica fora do VoiceOver e do laudo');
});
