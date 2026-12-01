# Plano de Testes e Rastreabilidade dos Requisitos do A3 — CallZUP

**Documento:** Plano de testes, matriz de rastreabilidade e registro de defeitos  
**Issue principal:** [#15 — [SQA] Coordenar plano de testes e rastreabilidade dos requisitos do A3](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/15)  
**Defeito relacionado:** [#85 — [BUG] Falha no deploy da Vercel — conflito de TypeScript entre frontend e backend](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/85)  
**Requisitos de referência:** [CallZUP Projeto A3 — Requisitos e Diagramas](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/blob/main/docs/markdown/CallZUP_Projeto_A3_Requisitos_e_Diagramas.md)  
**Versão do documento:** 1.0  
**Data de elaboração:** 01/12/2026

---

## 1. Objetivo

Definir como os requisitos funcionais e não funcionais do A3 serão verificados antes das entregas do CallZUP. Este documento relaciona objetivos, requisitos, casos de teste e defeitos, descreve cenários positivos e negativos e estabelece como registrar evidências, aprovar resultados e executar regressões.

O plano atende ao escopo registrado na Issue #15. A Issue #85 é usada como exemplo concreto de defeito relacionado à hospedagem na Vercel e ao requisito OE11/RNF09.

**Importante:** este documento especifica testes e registra evidências que já constam nas issues. Ele não afirma que todos os testes foram executados. Casos sem evidência de execução permanecem como **Não executados**.

## 2. Escopo baseado no A3

O objetivo geral OG01 descreve um aplicativo de comunicação corporativa para uso interno por empresa, com mensagens de texto, compartilhamento de PDF e JPEG, gerenciamento pela Equipe de TI, indicadores obrigatórios de entrega e leitura, isolamento de dados entre empresas e acesso permitido das 8h às 18h, com encerramento automático da sessão às 18h.

O plano considera os dois perfis funcionais definidos no A3:

- **Equipe de TI:** operações administrativas previstas nos requisitos.
- **Usuário Comum:** uso dos recursos de comunicação, sem privilégios administrativos.

Também considera o RNF07: o sistema não deve oferecer mensagens de áudio, chamadas de áudio ou chamadas de vídeo.

### 2.1 Prioridade de testes

A ordem inicial de execução segue a prioridade descrita na Issue #15:

1. Autenticação por horário, isolamento entre empresas e permissões da Equipe de TI.
2. Mensagens, indicadores de entrega/leitura e compartilhamento de PDF/JPEG.
3. Desativação de contas sem exclusão definitiva.
4. Hospedagem na Vercel e validação do build/deployment, incluindo a regressão do defeito #85.
5. Revisão de usabilidade conforme identidade visual e design system definidos pela equipe.

## 3. Estratégia e condições de teste

### 3.1 Ambientes

Os testes funcionais devem ser executados em ambiente de desenvolvimento ou homologação/Preview, com dados controlados. A publicação em Production deve ser validada após aprovação da equipe e conforme o processo de release do projeto.

Para testes de horário, usar um ambiente de teste com relógio/configuração controlada, quando disponível. Registrar o fuso horário e a configuração efetivamente usada. Não alterar o relógio de produção para simular os limites.

### 3.2 Massa de dados

Preparar, sem utilizar dados pessoais reais:

- Empresa A e Empresa B, ambas isoladas.
- Um usuário de Equipe de TI para cada empresa.
- Usuários comuns associados às respectivas empresas.
- Grupos de teste, incluindo ao menos um grupo de nível hierárquico específico.
- Arquivos de teste PDF, JPEG, Word e Excel.
- Mensagens de teste enviadas entre usuários da mesma empresa e tentativas de acesso cruzado.

Os usuários, grupos e arquivos devem ser identificados como dados fictícios/de teste. O A3 não define nomes, tamanhos máximos de arquivos nem volume de mensagens; esses limites não são inventados neste plano.

### 3.3 Resultado de cada caso

| Estado | Significado |
|---|---|
| Não executado | Caso definido, ainda sem evidência de execução. |
| Aprovado | Resultado esperado observado e evidência anexada. |
| Reprovado | Resultado diferente do esperado; abrir ou relacionar uma issue de defeito. |
| Bloqueado | Não foi possível executar por dependência, ambiente ou acesso. Requer motivo registrado. |

Um caso só pode ser marcado como **Aprovado** quando houver evidência identificável, como captura, log, resultado de requisição, relatório de teste ou link para execução automatizada.

## 4. Casos de teste — cenários positivos e negativos

Os casos abaixo são especificações de teste elaboradas a partir dos requisitos do A3. Salvo o registro histórico do defeito #85, os casos estão **Não executados** até que a equipe anexe evidências.

| ID | Requisito(s) | Cenário | Procedimento resumido | Resultado esperado | Estado atual |
|---|---|---|---|---|---|
| CT-01 | OE04, RF01, RNF02 | Positivo — cadastro | Autenticar como Equipe de TI e cadastrar usuário vinculado à própria empresa. | Usuário criado e associado à empresa correta. | Não executado |
| CT-02 | RF02, RNF02 | Positivo — consulta/gestão | Como Equipe de TI, consultar e gerenciar usuários cadastrados. | Operações permitidas à TI funcionam e respeitam o vínculo empresarial. | Não executado |
| CT-03 | OE04, RF03, RNF08 | Positivo e negativo — desativação | TI desativa uma conta; em seguida, tentar autenticar com a conta desativada e verificar o registro administrativo. | Conta fica desativada, não é excluída definitivamente e não pode continuar acessando o sistema. | Não executado |
| CT-04 | OE05, RF04, RF05, RNF02 | Positivo e negativo — grupos | TI cria/edita grupo e associa usuários; Usuário Comum tenta executar as mesmas operações administrativas. | TI consegue administrar grupos e associações; Usuário Comum não recebe permissão administrativa. | Não executado |
| CT-05 | OE07, RNF02 | Positivo e negativo — perfis | Verificar os perfis funcionais disponíveis e tentar acessar uma função administrativa com Usuário Comum. | Existem os perfis Equipe de TI e Usuário Comum previstos no A3; o Usuário Comum não acessa funções exclusivas da TI. | Não executado |
| CT-06 | OE01, RF06, OG01 | Positivo e negativo — mensagens | Enviar mensagem de texto entre usuários da mesma empresa e tentar repetir entre empresas diferentes. | Mensagem interna é enviada/recebida; a tentativa entre empresas é bloqueada. | Não executado |
| CT-07 | OE02, RF07, RNF05 | Positivo — PDF | Enviar e receber um arquivo PDF permitido entre usuários da mesma empresa. | PDF é aceito e compartilhado no contexto da empresa. | Não executado |
| CT-08 | OE02, RF08, RNF05 | Positivo — JPEG | Enviar e receber uma imagem JPEG permitida entre usuários da mesma empresa. | JPEG é aceito e compartilhado no contexto da empresa. | Não executado |
| CT-09 | OE02, RF09, RNF05 | Negativo — formatos proibidos | Tentar enviar arquivos Word e Excel e outros formatos não autorizados pelo requisito. | O sistema recusa os formatos não permitidos. | Não executado |
| CT-10 | OE03, RF10, RNF06 | Positivo — entrega | Enviar mensagem e verificar o indicador de entrega no fluxo correspondente. | O status de entrega é exibido. | Não executado |
| CT-11 | OE03, RF11, RNF06 | Positivo — leitura | Enviar mensagem, abrir/visualizar no destinatário e verificar o status no remetente. | O status de leitura/visualização é exibido. | Não executado |
| CT-12 | OE03, RF12, RNF06 | Negativo — desativação de indicadores | Como Usuário Comum, procurar/tentar desativar os indicadores de entrega e leitura. | Não existe opção que permita ao usuário desativar esses indicadores. | Não executado |
| CT-13 | OE06, RF13, RNF02 | Positivo e negativo — redefinição de senha | TI altera/redefine senha de um usuário; Usuário Comum tenta executar a operação administrativa para outro usuário. | Somente a Equipe de TI pode alterar ou redefinir senha de usuário. | Não executado |
| CT-14 | OE06, RF14 | Positivo — envio de acesso | TI aciona o envio dos dados de acesso por e-mail para usuário de teste. | O sistema executa o envio previsto pelo requisito ao endereço associado ao usuário. | Não executado |
| CT-15 | OE09, RF15, RNF03 | Negativo — fora da janela | Tentar novo login antes das 8h e após as 18h, usando o horário configurado no ambiente. | Novos logins são bloqueados fora da janela permitida. | Não executado |
| CT-16 | OE09, RF15, RNF03 | Positivo — dentro da janela | Tentar login em horário permitido, entre 8h e 18h, com credenciais válidas. | Autenticação é permitida se as credenciais e o vínculo empresarial forem válidos. | Não executado |
| CT-17 | OE09, RF16, RNF04 | Positivo — encerramento automático | Manter sessão de teste autenticada até o limite das 18h. | Sessão é encerrada automaticamente ao atingir 18h. | Não executado |
| CT-18 | OE08, RF17, RNF01 | Negativo — isolamento entre empresas | Autenticar como usuário da Empresa A e tentar acessar usuários, grupos, mensagens e arquivos da Empresa B, inclusive por referências/URLs de teste. Repetir no sentido inverso. | Acesso cruzado é negado; dados de outra empresa não são expostos. | Não executado |
| CT-19 | RNF07 | Negativo — escopo não permitido | Inspecionar a interface e os recursos disponíveis para identificar opções de mensagens de áudio, chamadas de áudio ou chamadas de vídeo. | O produto não oferece esses recursos, conforme o escopo do A3. | Não executado |
| CT-20 | OE11, RNF09 | Positivo/negativo — build e Vercel | Executar o build definido pelo projeto e publicar em Preview; verificar os logs e a associação ao commit. Após aprovação, validar Production. | Build concluído sem erros e deployment Vercel correspondente ao commit aprovado. | Falha histórica registrada; correção não comprovada |
| CT-21 | OE10, RNF10 | Revisão — usabilidade | Revisar interface conforme identidade visual e design system definidos pela equipe; registrar problemas e aprovação. | Interface atende aos critérios visuais e de usabilidade acordados pela equipe. | Não executado |

**Observações:**

- Para CT-15, CT-16 e CT-17, registrar os horários de execução, o fuso horário e a configuração de relógio utilizada.
- Para CT-18, registrar as empresas e contas fictícias usadas, sem expor dados sensíveis.
- Para CT-20, \`READY\` na Vercel não substitui os testes funcionais. O deployment precisa ser associado ao commit correto e acompanhado das evidências de build e validação.
- Para CT-21, o A3 atribui à equipe a definição de identidade visual e design system; não foram inventados limites numéricos de usabilidade.

## 5. Matriz de rastreabilidade

A matriz demonstra onde cada objetivo e requisito é verificado. Um vínculo com caso de teste significa que o requisito está coberto pelo plano, não que o teste já foi executado.

### 5.1 Objetivos gerais e específicos

| Origem | Objetivo resumido | Caso(s) relacionado(s) |
|---|---|---|
| OG01 | Comunicação corporativa, arquivos PDF/JPEG, gestão TI, indicadores, isolamento e horário de acesso. | CT-01 a CT-20 |
| OE01 | Mensagens de texto entre usuários da mesma empresa. | CT-06 |
| OE02 | Compartilhar PDF/JPEG e recusar Word/Excel. | CT-07, CT-08, CT-09 |
| OE03 | Indicadores obrigatórios de entrega e leitura. | CT-10, CT-11, CT-12 |
| OE04 | TI cadastra, consulta, gerencia e desativa contas. | CT-01, CT-02, CT-03 |
| OE05 | TI cria e gerencia grupos. | CT-04 |
| OE06 | TI altera/redefine senhas e envia dados de acesso por e-mail. | CT-13, CT-14 |
| OE07 | Perfis funcionais Equipe de TI e Usuário Comum. | CT-05 |
| OE08 | Isolamento entre empresas. | CT-06, CT-18 |
| OE09 | Autenticação entre 8h e 18h e encerramento às 18h. | CT-15, CT-16, CT-17 |
| OE10 | Interface corporativa conforme design system da equipe. | CT-21 |
| OE11 | Hospedagem na Vercel. | CT-20 |

### 5.2 Requisitos funcionais

| Requisito | Caso(s) de teste |
|---|---|
| RF01 — TI cadastra usuários vinculados à empresa. | CT-01 |
| RF02 — TI consulta e gerencia usuários. | CT-02 |
| RF03 — TI desativa contas sem exclusão definitiva. | CT-03 |
| RF04 — TI cria, edita e gerencia grupos. | CT-04 |
| RF05 — TI associa usuários a grupos. | CT-04 |
| RF06 — Usuários enviam e recebem mensagens de texto na própria empresa. | CT-06 |
| RF07 — Envio e recebimento de PDF. | CT-07 |
| RF08 — Envio e recebimento de JPEG. | CT-08 |
| RF09 — Bloqueio de formatos não permitidos, incluindo Word e Excel. | CT-09 |
| RF10 — Exibição do status de entrega. | CT-10 |
| RF11 — Exibição do status de leitura/visualização. | CT-11 |
| RF12 — Indicadores ativos, sem desativação pelo usuário. | CT-12 |
| RF13 — Somente TI altera/redefine senha de usuário. | CT-13 |
| RF14 — TI envia dados de acesso por e-mail. | CT-14 |
| RF15 — Bloqueio de autenticação fora do horário configurado, das 8h às 18h. | CT-15, CT-16 |
| RF16 — Encerramento automático de sessões às 18h. | CT-17 |
| RF17 — Autenticação/autorização respeitam a empresa do usuário. | CT-18 |

### 5.3 Requisitos não funcionais

| Requisito | Caso(s) de teste |
|---|---|
| RNF01 — Isolamento entre empresas. | CT-18 |
| RNF02 — Privilégios administrativos exclusivos da TI. | CT-01, CT-02, CT-04, CT-05, CT-13 |
| RNF03 — Janela de utilização das 8h às 18h. | CT-15, CT-16 |
| RNF04 — Encerramento automático de sessão às 18h. | CT-17 |
| RNF05 — Somente PDF e JPEG são aceitos. | CT-07, CT-08, CT-09 |
| RNF06 — Indicadores de entrega e leitura não podem ser desabilitados. | CT-10, CT-11, CT-12 |
| RNF07 — Não oferecer áudio, chamadas de áudio ou vídeo. | CT-19 |
| RNF08 — Desativação de contas sem exclusão definitiva. | CT-03 |
| RNF09 — Hospedagem na Vercel. | CT-20 |
| RNF10 — Usabilidade e interface conforme identidade visual/design system da equipe. | CT-21 |

## 6. Registro do defeito relacionado — Issue #85

### 6.1 Identificação

| Campo | Registro |
|---|---|
| ID do defeito | DEF-DEP-001 |
| Issue | [#85 — Falha no deploy da Vercel — conflito de TypeScript entre frontend e backend](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/85) |
| Prioridade registrada | Alta |
| Área registrada | Frontend / Configuração |
| Responsáveis na issue | \`joaovictorlordelo-dev\` e \`joaogabriel2405\` |
| Requisito relacionado | OE11 / RNF09 |
| Caso de teste relacionado | CT-20 |
| Estado GitHub consultado | Closed |
| Estado da validação SQA | Não comprovada integralmente |

### 6.2 Descrição da ocorrência

Durante um deployment do CallZUP na Vercel, o processo de build falhou na etapa de verificação do TypeScript.

Erro registrado na descrição da issue:

\`\`\`text
backend/prisma7.config.ts(2,30): error TS2307
Failed to type check.
\`\`\`

O comentário de revisão SQA da Issue #85 complementa que o log do deployment identificou:

\`\`\`text
backend/prisma7.config.ts(2,30): error TS2307:
Cannot find module 'prisma/config' or its corresponding type declarations.
\`\`\`

### 6.3 Evidências registradas na Issue #85

- Versão analisada: \`84d10a56855a14fc7a8e230ef3c143238ab5182d\`.
- Deployment observado: \`dpl_ADfNMEdZuaqfyQh7cJuCsT8Z6Dne\`.
- Estado observado: \`ERROR\`.
- O \`tsconfig.json\` da raiz incluía \`**/*.ts\`, alcançando arquivos do backend durante a verificação do frontend.
- O \`package.json\` da raiz não declarava Prisma; a dependência estava no pacote separado do backend.
- O comentário da revisão registra que a proposta de ajuste precisava ser validada pela equipe.
- O próprio comentário informa que não foi executado build local naquela revisão e pede evidência de \`npm run build\` e de novo deployment concluídos com sucesso.

Links das evidências de código citadas na issue:

- [tsconfig.json na versão analisada](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/blob/84d10a56855a14fc7a8e230ef3c143238ab5182d/tsconfig.json)
- [package.json da raiz na versão analisada](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/blob/84d10a56855a14fc7a8e230ef3c143238ab5182d/package.json)
- [Comentário de revisão SQA na Issue #85](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/85#issuecomment-6931081799)

### 6.4 Interpretação para o plano de testes

O erro é relevante para OE11/RNF09, porque impediu a conclusão do build/deployment observado na Vercel. Ele não representa, por si só, uma falha funcional de mensagens, permissões ou isolamento entre empresas.

A Issue #85 está marcada como **Closed** no GitHub consultado, porém o texto da issue mantém pendentes os itens de execução bem-sucedida de \`npm run build\` e Pull Request de revisão, e os critérios de aceitação não apresentam evidência anexada de aprovação. Portanto, o encerramento da issue não será tratado neste plano como comprovação de aprovação SQA.

**Evidência ainda necessária para aprovar CT-20:**

1. Saída completa de \`npm run build\` executado no projeto frontend, sem erro.
2. Pull Request com a correção revisada e aprovada pelo Tech Lead.
3. Novo deployment Vercel associado ao commit corrigido, com estado \`READY\`.
4. Registro de URL, branch, commit e horário do deployment.
5. Validação do ambiente publicado, com resultado dos testes e evidências anexadas.

Até que esses registros sejam apresentados, CT-20 permanece **Falha histórica registrada; correção não comprovada**.

## 7. Registro de evidências de teste

Cada execução deve gerar um registro com, no mínimo:

| Campo | Conteúdo esperado |
|---|---|
| ID do caso | Ex.: CT-18. |
| Data e horário | Data, horário e fuso utilizados. |
| Ambiente | Desenvolvimento, Preview ou Production. |
| Versão | Branch e hash do commit. |
| Massa de teste | Identificadores fictícios de empresas, usuários ou arquivos. |
| Procedimento | Passos executados. |
| Resultado esperado | Resultado descrito no caso de teste. |
| Resultado observado | O que realmente ocorreu. |
| Estado | Aprovado, Reprovado, Bloqueado ou Não executado. |
| Evidência | Link para captura, log, relatório ou execução automatizada. |
| Responsável | Pessoa que executou e, quando aplicável, pessoa que revisou. |
| Defeito relacionado | Número da issue aberta quando houver divergência. |

### 7.1 Padrão de identificação

Sugestão de nomes para manter os registros organizados:

- Captura: \`CT-18_YYYY-MM-DD_ambiente.png\`
- Log: \`CT-20_YYYY-MM-DD_build.log\`
- Relatório: \`SQA-ciclo-N_YYYY-MM-DD.md\`

As evidências devem ser armazenadas no local aprovado pelo time, vinculadas ao caso de teste e sem incluir senhas, tokens ou dados pessoais reais.

## 8. Critérios de aprovação e abertura de defeitos

Um caso pode ser aprovado quando:

- O procedimento foi executado no ambiente identificado.
- O resultado observado corresponde ao resultado esperado.
- A evidência está acessível e vinculada ao caso.
- Não há defeito impeditivo aberto para aquele requisito.

Quando o resultado divergir do esperado:

1. Marcar o caso como Reprovado.
2. Abrir uma issue do tipo Bug (ou relacionar uma issue já existente, evitando duplicidade).
3. Informar requisito e caso de teste afetados.
4. Registrar ambiente, commit, passos para reproduzir, resultado esperado, resultado observado e evidência.
5. Definir prioridade, área e responsável.
6. Após correção, executar novamente o caso e os testes de regressão relacionados.
7. Só marcar como aprovado depois de anexar a nova evidência.

O encerramento administrativo de uma issue, sem evidência de teste, não substitui a aprovação SQA.

## 9. Rotina de regressão

Antes de cada entrega candidata:

1. Confirmar o commit e o ambiente que serão testados.
2. Executar primeiro os casos críticos de autenticação/horário (CT-15 a CT-17), isolamento entre empresas (CT-18) e permissões (CT-01 a CT-05 e CT-13).
3. Executar comunicação, anexos e indicadores (CT-06 a CT-12).
4. Verificar escopo funcional e usabilidade (CT-19 e CT-21) quando houver alterações relacionadas.
5. Validar build e publicação (CT-20) para alterações de configuração, integração ou release.
6. Registrar resultados e abrir/atualizar defeitos.
7. Repetir os casos impactados depois de cada correção.
8. Encaminhar ao Tech Lead, SQA e PO o resumo da execução antes da entrega.

Uma alteração em autenticação exige reexecução dos casos de horário, sessão, permissões e isolamento. Uma alteração em mensagens ou arquivos exige reexecução dos casos de comunicação, formatos e indicadores. Uma alteração de configuração/build exige reexecução de CT-20.

## 10. Situação documental em relação à Issue #15

A Issue #15 apresenta os seguintes critérios de aceite. Este documento contribui para a documentação dos cenários e do rastreamento do defeito, mas não comprova que todos os testes funcionais foram executados.

| Critério da Issue #15 | Situação após este documento |
|---|---|
| Requisitos do A3 possuem casos de teste associados. | Matriz e casos CT-01 a CT-21 definidos; execução ainda precisa de evidências. |
| Cenários positivos e negativos estão documentados. | Cenários positivos e negativos especificados neste plano. |
| Evidências e defeitos ficam registrados. | Defeito histórico #85 e sua evidência foram rastreados; evidências dos demais testes ainda precisam ser anexadas pela equipe. |
| Fluxos críticos são executados em regressão antes da entrega. | Rotina de regressão definida; cada ciclo deve registrar a execução. |

**Conclusão:** o plano e a matriz estão documentados. Os testes não executados, as evidências ausentes e a validação final do defeito #85 devem continuar visíveis como pendências até serem verificados pelo SQA e pela equipe.

---

## 11. Referências

- [Issue #15 — Plano de testes e rastreabilidade dos requisitos do A3](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/15)
- [Issue #85 — Falha no deploy da Vercel — conflito de TypeScript entre frontend e backend](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/85)
- [Comentário de revisão SQA da Issue #85](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/85#issuecomment-6931081799)
- [Documento A3 — Requisitos e Diagramas](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/blob/main/docs/markdown/CallZUP_Projeto_A3_Requisitos_e_Diagramas.md)
