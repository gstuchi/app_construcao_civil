/* Simulador para os testes do app nativo (app-ios/). Os nomes dos iPhones mudam de um Xcode
   para outro, então o destino não fica fixo no workflow nem nos scripts.

   node scripts/simulador-ios.mjs                         imprime o destino do xcodebuild
   node scripts/simulador-ios.mjs --ligar                 liga o simulador sem esperar (na CI, logo depois do checkout) e
       grava o id no GITHUB_ENV, para os passos seguintes do job usarem o mesmo simulador
   node scripts/simulador-ios.mjs --esperar               espera o boot acabar, até 10 min (e liga o simulador, se estiver desligado)
   node scripts/simulador-ios.mjs --religar               desliga o simulador e espera o boot de novo, 10 min ao todo: o teste
       seguinte não herda os processos do simulador (na CI, antes dos testes refeitos do job auditoria). Pede o CUSTTA_SIMULADOR
   node scripts/simulador-ios.mjs --testar <alvo>... [--emuladores]
       roda `xcodebuild test -only-testing:<alvo>` (ex.: CusttaTests). Com --emuladores, passa
       CUSTTA_EMULADORES=1 aos testes (os que dependem dos emuladores do Firebase deixam de
       pular). Assina para o simulador, como o Xcode faz: sem assinatura o app não tem
       entitlements e o Firebase Auth falha no keychain (erro -34018).

   CUSTTA_SIMULADOR=<udid> escolhe o simulador (um por pessoa ou agente, para duas rodadas não
   disputarem o mesmo); sem ela, o primeiro iPhone do iOS mais novo instalado. */
import { execFileSync, spawn, spawnSync } from 'node:child_process';
import { appendFileSync, realpathSync } from 'node:fs';
import path from 'node:path';
import { setTimeout as pausa } from 'node:timers/promises';
import { fileURLToPath } from 'node:url';
import { comando } from './testes-repetidos.mjs';

const RAIZ = path.resolve(path.dirname(fileURLToPath(import.meta.url)), '..');

const argumentosDaLista = ['simctl', 'list', 'devices', 'available', '-j'];

/** Udid do simulador dos testes (CUSTTA_SIMULADOR ou o de sempre). */
export function udidDoSimulador(){
  const lista = JSON.parse(execFileSync('xcrun', argumentosDaLista, { encoding: 'utf8' })).devices;
  return escolherSimulador(lista, process.env.CUSTTA_SIMULADOR);
}

/** "platform=iOS Simulator,id=…" do simulador dos testes (CUSTTA_SIMULADOR ou o de sempre). */
export function destinoDoSimulador(){
  return `platform=iOS Simulator,id=${udidDoSimulador()}`;
}

/** Argumentos do `xcrun` para ligar e desligar o simulador e para esperar o boot acabar. O `bootstatus -b` também liga o
    simulador, se o `--ligar` não tiver ligado. */
export const argumentosDoBoot = udid => ['simctl', 'boot', udid];
export const argumentosDoDesligamento = udid => ['simctl', 'shutdown', udid];
export const argumentosDaEspera = udid => ['simctl', 'bootstatus', udid, '-b'];

/** Udid do simulador, na lista do `simctl list devices -j`: o `udid` pedido, se existir; sem ele, o
    primeiro iPhone do iOS mais novo. Um id que não existe para, em vez de cair no simulador de outro. */
export function escolherSimulador(lista, udid){
  if(udid){
    if(Object.values(lista).flat().some(d => d.udid === udid && d.isAvailable !== false)) return udid;
    throw new Error(`CUSTTA_SIMULADOR=${udid}: nenhum simulador disponível com esse id (xcrun simctl list devices)`);
  }
  const versao = runtime => (/iOS-(\d+)-(\d+)/.exec(runtime) || []).slice(1).map(Number);
  const runtimes = Object.keys(lista).filter(r => /SimRuntime\.iOS-/.test(r))
    .sort((a, b) => { const [x1, y1] = versao(a), [x2, y2] = versao(b); return x2 - x1 || y2 - y1; });
  for(const runtime of runtimes){
    const iphone = lista[runtime].find(d => d.isAvailable !== false && d.name.startsWith('iPhone'));
    if(iphone) return iphone.udid;
  }
  throw new Error('nenhum iPhone no simulador: instale um runtime de iOS no Xcode (Settings > Components)');
}

/** O teto do boot na CI, em segundos: 10 min, ou o CUSTTA_TETO_DO_BOOT. */
const tetoDoBoot = () => Number(process.env.CUSTTA_TETO_DO_BOOT) || 600;

/** Desliga o simulador e espera o boot dele de novo, para o teste seguinte não herdar os processos do simulador: no #170, duas
    auditorias de contraste ficaram presas no testmanagerd, e o runner do xcodebuild seguinte não inicializou (run 49408932266,
    2ª tentativa). Quem decide é o estado do simulador, e não o código de saída do shutdown: com ele ainda ligado, o bootstatus
    voltaria na hora, com os mesmos processos. Um prazo só, do começo ao fim, cobre todas as chamadas do simctl. */
async function religar(udid){
  if(!udid) throw new Error('o --religar pede o CUSTTA_SIMULADOR: sem ele, poderia desligar o simulador de outra rodada');
  const inicio = Date.now(), teto = tetoDoBoot();
  const segundos = desde => Math.round((Date.now() - desde) / 1000);
  // Cada chamada recebe o que resta do prazo, no mínimo 1 ms: no Node, timeout 0 é sem teto. `seEstourar` é o que a mensagem
  // diz quando o prazo acaba nela.
  const simctl = (args, seEstourar, stdio = 'inherit') => {
    const r = spawnSync('xcrun', args, { encoding: 'utf8', stdio, timeout: Math.max(1, inicio + teto * 1000 - Date.now()) });
    if(r.error?.code === 'ETIMEDOUT') throw new Error(`Simulador ${udid}: ${seEstourar} em ${teto} s (o teto do --religar)`);
    if(r.error) throw r.error;
    return r;
  };
  const estado = seEstourar => {
    const lista = JSON.parse(simctl(argumentosDaLista, seEstourar, ['ignore', 'pipe', 'inherit']).stdout).devices;
    return Object.values(lista).flat().find(d => d.udid === udid)?.state;
  };
  const antes = estado('a lista dos simuladores não veio');
  // O simctl aceita "booted" e "all" no lugar do id, e desligaria o simulador de outra rodada.
  if(!antes) throw new Error(`CUSTTA_SIMULADOR=${udid}: nenhum simulador disponível com esse id (xcrun simctl list devices)`);
  if(antes === 'Shutdown') console.log(`Simulador ${udid} já estava desligado`);
  else{
    const { status } = simctl(argumentosDoDesligamento(udid), 'não desligou');
    let agora = estado('não desligou');
    while(agora === 'Shutting Down'){ await pausa(250); agora = estado('não desligou'); }
    if(agora !== 'Shutdown') throw new Error(`Simulador ${udid}: o shutdown saiu com ${status}, e o simulador segue ${agora}`);
    console.log(`Simulador ${udid} desligado em ${segundos(inicio)} s`);
  }
  const ligou = Date.now();
  const { status } = simctl(argumentosDaEspera(udid), 'o boot não acabou');
  if(status !== 0) throw new Error(`Simulador ${udid}: o boot falhou (o bootstatus saiu com ${status})`);
  console.log(`Simulador ${udid} pronto em ${segundos(ligou)} s`);
}

/** Argumentos do `xcodebuild test` só dos alvos pedidos. Sem os diagnósticos de teste que falha: o
    `simctl diagnose` que eles disparam segura a rodada até 10 min. */
export function argumentosDoTeste(alvos, destino){
  return ['test', '-project', 'app-ios/Custta.xcodeproj', '-scheme', 'Custta', '-destination', destino,
    '-skipMacroValidation', '-skipPackagePluginValidation', '-onlyUsePackageVersionsFromResolvedFile',
    '-collect-test-diagnostics', 'never', ...alvos.map(a => `-only-testing:${a}`)];
}

/** xcodebuild test só dos alvos pedidos. `env` chega ao processo do teste (prefixo TEST_RUNNER_).
    Assíncrono de propósito: quem chama pode atender pedidos do teste enquanto ele roda. */
export function testarNoSimulador(alvos, env = {}){
  const ambiente = { ...process.env };
  for(const [k, v] of Object.entries(env)) ambiente[`TEST_RUNNER_${k}`] = v;
  const args = argumentosDoTeste(alvos, destinoDoSimulador());
  return new Promise((resolve, reject) => spawn('xcodebuild', args, { cwd: RAIZ, stdio: 'inherit', env: ambiente })
    .on('error', reject)
    .on('exit', c => c === 0 ? resolve() : reject(new Error(`xcodebuild test falhou (${alvos.join(', ')})`))));
}

if(process.argv[1] && realpathSync(process.argv[1]) === fileURLToPath(import.meta.url)){
  const args = process.argv.slice(2);
  try{
    if(args[0] === '--testar'){
      await testarNoSimulador(args.slice(1).filter(a => !a.startsWith('--')), args.includes('--emuladores') ? { CUSTTA_EMULADORES: '1' } : {});
    }else if(args[0] === '--ligar'){
      // Na CI, o boot sai de dentro do xcodebuild test. Ligado lá, o simulador recém-ligado instalava em 37 s e abria o
      // runner em 70 s, e o xcodebuild segurou a 1ª abertura do app além do prazo de 60 s do XCTest (runs 45892167230 e
      // 46038573604). Agora o --esperar espera o boot acabar antes do xcodebuild test, e o simulador assenta durante a
      // compilação do Debug, que é o xcodebuild test que faz. O ganho é esse, e não tempo: o boot segue no caminho do job, e
      // só no app e no unidade ele corre junto de uma compilação, a do Release.
      const udid = udidDoSimulador();
      spawn('xcrun', argumentosDoBoot(udid), { detached: true, stdio: 'ignore' }).unref();
      if(process.env.GITHUB_ENV) appendFileSync(process.env.GITHUB_ENV, `CUSTTA_SIMULADOR=${udid}\n`);
      console.log(`Ligando o simulador ${udid} em segundo plano`);
    }else if(args[0] === '--esperar'){
      // Teto de 10 min: um boot que trave seguraria o job até o teto dele, de 45 a 100 min. O 1º boot na VM da CI levou ~6 min
      // no PR #59, e o do Mac leva de 7 a 13 s. CUSTTA_TETO_DO_BOOT (em segundos) muda o teto.
      const udid = udidDoSimulador(), inicio = Date.now(), teto = tetoDoBoot();
      try{
        execFileSync('xcrun', argumentosDaEspera(udid), { stdio: 'inherit', timeout: teto * 1000 });
      }catch(erro){
        throw erro.code === 'ETIMEDOUT' ? new Error(`Simulador ${udid}: o boot não acabou em ${teto} s (o teto do --esperar)`) : erro;
      }
      console.log(`Simulador ${udid} pronto em ${Math.round((Date.now() - inicio) / 1000)} s`);
    }else if(args[0] === '--religar'){
      await religar(process.env.CUSTTA_SIMULADOR);
    }else{
      console.log(destinoDoSimulador());
    }
  }catch(erro){
    // Na CI, a falha da religada vai para a anotação do job, que sem ela só diria "Process completed with exit code 1".
    if(args[0] === '--religar') console.log(comando('error', 'Simulador não religado', erro.message));
    else console.error(erro.message);
    process.exit(1);
  }
}
