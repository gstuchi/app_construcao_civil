import XCTest

/* As marcas dos Gráficos (etapa 4, marco 2), num job só delas, o laudo-etapa4-c. No 2b (#165), o laudo-etapa4-b
   mediu 40,2 min com as cenas de leitura do gasto por mês, e as marcas do mês o levariam de 44 a 61 min projetados,
   acima dos ~42 do plano: elas rodaram no LeituraDaAnaliseUITests (laudo-etapa4), pela regra do plano para a cena
   que sobra. O job nasce no PR só de CI que abre o 2c, com folga para a evolução: as marcas da linha vêm para cá, e
   a leitura vai a um dos laudos, pela projeção. As marcas chegam aqui como `extension` desta classe, nos arquivos
   delas da pasta, sem mudar: as do anel (MarcasDoAnel.swift), que saíram do LeituraDosGraficosUITests, e as do gasto
   por mês (MarcasDoGastoPorMes.swift), que saíram do LeituraDaAnaliseUITests. A máquina é a do LeituraNoVidroUITests
   (`LaudoDeLeitura`).
   As marcas da linha da evolução (2c) moram no MarcasDaEvolucao.swift. O tempo do job: 13,8 min no 1º push do 2c
   (#170, run 49227158865), sem elas. As 8 cenas levam 159 s no Mac (iOS 27, 14/12). Pela razão CI/Mac da leitura do
   gasto por mês no 2b (2,7, a maior das duas), elas somam ~7 min na CI, e o job iria de 13,8 a ~21 min, dentro dos
   ~45 de cada job da etapa 4 (spec, linha 288). */
final class MarcasDosGraficosUITests: XCTestCase, LaudoDeLeitura {}
