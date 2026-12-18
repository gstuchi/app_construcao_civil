import XCTest

/* As leituras da análise (etapa 4) que rodam à parte do laudo-etapa4, num job só delas, o laudo-etapa4-d. O
   laudo-etapa4 chegou a 41,1 min depois do 2c (#174, run 49751997408), e o laudo do Relatório não cabe nele: a classe
   nasce no PR só de CI que abre o marco 3, com a leitura dos estados do "Vale a pena?", que saiu do
   LeituraDaAnaliseUITests sem mudar (LeituraDosEstadosDoValeAPena.swift), e recebe as do Relatório. A máquina é a do
   LeituraNoVidroUITests (`LaudoDeLeitura`). As leituras chegam aqui como `extension` desta classe, nos arquivos delas
   da pasta. */
final class OutrasLeiturasDaAnaliseUITests: XCTestCase, LaudoDeLeitura {}
