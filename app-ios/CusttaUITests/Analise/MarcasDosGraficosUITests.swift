import XCTest

/* As marcas dos Gráficos (etapa 4, marco 2), num job só delas, o laudo-etapa4-c. No 2b (#165), o laudo-etapa4-b
   mediu 40,2 min com as cenas de leitura do gasto por mês, e as marcas do mês o levariam de 44 a 61 min projetados,
   acima dos ~42 do plano: elas rodaram no LeituraDaAnaliseUITests (laudo-etapa4), pela regra do plano para a cena
   que sobra. O job nasce no PR só de CI que abre o 2c, com folga para a evolução: as marcas da linha vêm para cá, e
   a leitura vai a um dos laudos, pela projeção. As marcas chegam aqui como `extension` desta classe, nos arquivos
   delas da pasta, sem mudar: as do anel (MarcasDoAnel.swift), que saíram do LeituraDosGraficosUITests, e as do gasto
   por mês (MarcasDoGastoPorMes.swift), que saíram do LeituraDaAnaliseUITests. A máquina é a do LeituraNoVidroUITests
   (`LaudoDeLeitura`). */
final class MarcasDosGraficosUITests: XCTestCase, LaudoDeLeitura {}
