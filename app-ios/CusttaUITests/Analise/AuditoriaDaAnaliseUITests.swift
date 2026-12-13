import XCTest

/* As auditorias de acessibilidade das telas da análise (etapa 4, marco 2), no arquivo delas: o PR que só mexe na análise
   as roda nos jobs da etapa 4, sem as auditorias do resto do app (spec, "Portões por superfície"). A máquina é a do
   AuditoriaUITests (`AuditoriaDeTela`): o que fica de fora e por quê está lá. As auditorias chegam aqui como
   `extension` desta classe, nos arquivos delas da pasta. As do "Vale a pena?" rodam à parte, no
   OutrasAuditoriasDaAnaliseUITests (auditoria-etapa4-b). */
final class AuditoriaDaAnaliseUITests: XCTestCase, AuditoriaDeTela {}
