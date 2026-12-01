# Vercel Functions e Supabase — validação e limitações do backend CallZUP

**Escopo:** pontos “Pendente validar/ajustar” da [Issue #99](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/99)  
**Data da revisão:** 01/12/2026  
**Repositório:** `bernardomam/-CORPORATE-LOGISTICS-CHAT`

Este documento registra o que foi conferido no código, no GitHub Actions, nas evidências de PR e nos metadados/consultas somente de leitura do Supabase. Ele diferencia implementação no repositório, testes automatizados, evidência declarada pela equipe e validação ainda dependente de acesso ao ambiente real.

## 1. Arquitetura conferida no repositório

A estrutura atual mantém o Next.js como frontend e Express como backend:

- O frontend está no projeto Vercel `corporate-logistics-chat-w67h`.
- O backend está no projeto Vercel `corporate-logistics-chat-mo7z`, com Root Directory `backend`, conforme comentários automáticos da integração Vercel nas PRs.
- `backend/api/index.js` exporta a aplicação Express de `backend/src/server.js`.
- `backend/vercel.json` encaminha as requisições do deployment backend para `/api/index.js`.
- `backend/src/server.js` exporta o Express e só abre uma porta local quando `VERCEL !== '1'`.
- `next.config.ts` configura rewrite de `/api/:path*` para o backend definido por `NEXT_PUBLIC_API_URL`; em produção, o fallback de código aponta para `https://corporate-logistics-chat-mo7z.vercel.app`.
- O commit `acba385` alterou chamadas do frontend para caminhos relativos `/api/...`, usando o proxy/rewrite da origem do frontend. Isso reduz a necessidade de chamadas cross-origin feitas diretamente pelo navegador.

Referências: [backend/api/index.js](../api/index.js), [backend/server.js](../src/server.js), [backend/vercel.json](../vercel.json), [next.config.ts](../../next.config.ts), [commit acba385](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/commit/acba385547362410fd649c63852a34f98f29c5a8).

## 2. Prisma, PostgreSQL e pool de conexões

### 2.1 Variáveis e responsabilidade

| Variável | Uso identificado no código | Observação de segurança |
|---|---|---|
| `DATABASE_URL` | Cria o Prisma Client usado pelo backend padrão, incluindo consultas iniciais de autenticação e validação de sessão. | Segredo server-side; nunca usar prefixo `NEXT_PUBLIC_`. |
| `APP_DATABASE_URL` | Cria o Prisma Client separado destinado às operações com contexto RLS. | Deve ser uma conexão distinta das conexões administrativas. |
| `DIRECT_URL` | Usada pela configuração do Prisma para tarefas de migração quando fornecida. | Não deve ser confundida com a conexão de runtime da aplicação. |
| `USAR_CONEXAO_RLS` | Quando exatamente `true`, `rlsContext.js` usa o Prisma Client da role restrita; nos demais casos, o código retorna o cliente padrão. | Sua ativação em produção precisa ser confirmada e acompanhada de testes end-to-end. |
| `JWT_SECRET` | Assina e valida os tokens JWT. | Segredo exclusivamente server-side, com o mínimo de 32 bytes conforme o código/documentação. |
| `FRONTEND_URL` | Lista origens adicionais autorizadas pelo CORS do Express, separadas por vírgulas. | Configurar apenas as origens efetivamente utilizadas. |

Os valores dessas variáveis não são registrados neste documento nem em issues. A inspeção do código não permite descobrir o valor guardado no painel Vercel.

### 2.2 Geração do Prisma e compilação

O `backend/package.json` possui o script `postinstall`:

```bash
prisma generate && tsc --project tsconfig.build.json
```

A configuração `backend/prisma.config.ts` torna `DIRECT_URL` opcional para geração do Prisma Client; operações de migração continuam dependendo da URL direta configurada. O `tsconfig.build.json` compila o cliente gerado de `src/generated/prisma` para `dist/generated/prisma`, caminho importado por `src/config/prisma.js`.

O workflow GitHub Actions executa `npm run postinstall` com URLs PostgreSQL fictícias de teste e, portanto, verifica geração e compilação sem acessar o banco real ou aplicar migrações. A execução mais recente está registrada em [Backend tests — run #107](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/actions/runs/46749815008), concluída com os jobs unit e integration em success.

### 2.3 Pooler Supabase

O código PrismaPg limita o pool de cada instância a `max: 1`, com `idleTimeoutMillis: 3000` e `connectionTimeoutMillis: 10000`. Esse limite é coerente com a necessidade de evitar a criação de muitos pools por instâncias serverless.

Para runtime serverless, a documentação Supabase recomenda usar o pooler em **Transaction mode** quando a aplicação abre conexões curtas ou escala horizontalmente. A conexão direta ou o modo Session ficam reservados aos fluxos que realmente precisem de recursos de sessão e às tarefas administrativas/migrações, conforme a necessidade.

O código RLS define `app.user_id` e `app.company_id` com `set_config(..., true)` dentro de uma transação Prisma. O terceiro argumento `true` torna os valores locais à transação; não se deve substituir esse padrão por configurações de sessão que pressuponham uma conexão persistente quando houver Transaction Pooler.

Referências oficiais:
- [Supabase — Connecting to Postgres](https://supabase.com/docs/guides/database/connecting-to-postgres)
- [Supabase — Serverless and connection pooling](https://supabase.com/docs/guides/database/connecting-to-postgres/serverless-drivers)

## 3. Evidência de RLS no projeto Supabase

Foi consultado o projeto Supabase de produção associado ao CallZUP por meio de consultas somente de leitura em 01/12/2026:

- Estado do projeto: `ACTIVE_HEALTHY`.
- PostgreSQL: versão 17.12.
- Histórico Prisma: 18 migrações concluídas; a mais recente observada foi `20261126123000_group_rls_create`.
- A role `callzup_app` existe, pode fazer login, não é superuser e não possui `BYPASSRLS`.
- As 12 tabelas centrais consultadas — `AuthSession`, `ChatRequest`, `Company`, `Department`, `Group`, `GroupMember`, `GroupRequest`, `Message`, `MessageReaction`, `PrivateChat`, `PrivateChatMember` e `User` — estavam com RLS habilitado.
- A role `callzup_app` não possui privilégio de leitura da coluna `User.passwordHash`.
- A role possui políticas RLS associadas nas tabelas consultadas.

**Limite da comprovação:** a conexão usada pela ferramenta de consulta SQL é administrativa (`postgres`), não a conexão do runtime Vercel. Portanto, esses resultados demonstram que o projeto possui role, permissões e políticas configuradas, mas não provam que o backend publicado esteja usando `APP_DATABASE_URL` com `USAR_CONEXAO_RLS=true`. A própria Issue #99 contém uma confirmação anterior de que a validação do RLS efetivo em produção permanecia pendente.

O código `backend/src/config/rlsContext.js` realiza verificações defensivas quando o modo RLS está ativo: confere `current_user`, `session_user`, ausência de superuser e BYPASSRLS, `row_security = on`, RLS das tabelas protegidas e o vínculo do usuário/empresa ativos. Essa proteção de código não substitui a comprovação de que as variáveis de produção selecionam esse cliente.

**Não ativar ou alterar a conexão RLS de produção sem confirmar as variáveis, a role e a execução dos testes de leitura/escrita.** Esta revisão não modificou schema, migrações, senhas, roles nem dados do Supabase.

## 4. Autenticação e regra de horário comercial

O código da branch `main` contém a regra de horário em `backend/src/utils/horarioFuncionamento.js`, no fuso `America/Sao_Paulo`:

- 07:59:59 — acesso negado.
- 08:00:00 — início permitido.
- 17:59:59 — ainda permitido.
- 18:00:00 — acesso negado e sessão encerrada.

O serviço de autenticação verifica a janela antes de emitir token. O middleware também verifica o horário e o limite da sessão em cada requisição autenticada; um token ainda não expirado não deve continuar autorizando operações após as 18h.

Foram adicionados testes de integração do middleware em `backend/tests/auth-time-boundary.integration.test.js`, cobrindo os quatro limites acima com um token válido de teste e banco simulado. Esses testes não usam contas reais.

A Issue #91 registra a história dessa correção. O merge da PR #130 inclui alterações em `authMiddleware.js`, `authService.js` e `horarioFuncionamento.js`. O resultado do workflow deve ser consultado antes de considerar a cobertura automatizada aprovada.

## 4.1 Resultado da execução automatizada — 01/12/2026

O workflow [Backend tests — run #107](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/actions/runs/46749815008), executado no commit `e41898bfa550771255dba13b91817f5d07f25a42`, terminou com os jobs `unit` e `integration` em **success**.

No job de integração:
- `npm run postinstall` concluiu, gerando Prisma Client 7.10.1 e executando `tsc --project tsconfig.build.json` sem erro.
- Os 16 testes do comando de integração passaram, com 0 falhas.
- Foram aprovados os seis casos da regra de sessão, incluindo bloqueio às 18h mesmo com JWT ainda não expirado.
- Foram aprovados os três cenários de preflight CORS.
- Também passaram os seis testes existentes de horário de mensagens e o teste de inicialização/health da API.

No job unitário, `npm run test:unit` e a verificação sintática dos arquivos JavaScript terminaram com sucesso.

**Limites deste resultado:** o job usa URLs PostgreSQL fictícias e não conecta ao banco Supabase de produção. O teste de startup valida `/api/health` no servidor local iniciado pelo teste; ele não demonstra que o endpoint público Vercel `/api/status` esteja ativo ou ligado ao PostgreSQL real. Os testes de autenticação, CRUD, grupos, mensagens e isolamento entre empresas com contas reais continuam condicionados a um ambiente de teste com tokens e IDs próprios.

## 5. CORS e integração frontend-backend

O backend aceita:
- a origem de produção configurada explicitamente em `server.js`;
- origens adicionais cadastradas em `FRONTEND_URL`;
- origens locais de desenvolvimento quando `NODE_ENV !== 'production'`.

O middleware responde a preflight `OPTIONS` com HTTP 204 para origem permitida e HTTP 403 para origem não autorizada. Foram adicionados testes em `backend/tests/cors.integration.test.js` para a origem de produção, uma origem adicional configurada e uma origem não autorizada.

Como o frontend passou a usar o proxy/rewrite de mesma origem em `/api`, o navegador normalmente chama o domínio do frontend e o rewrite encaminha ao backend. CORS ainda precisa estar correto para ferramentas, consumidores externos ou qualquer fluxo que chame diretamente o domínio do backend.

A configuração efetiva de `FRONTEND_URL` no painel Vercel não foi lida nesta revisão; o teste verifica o comportamento do código com uma origem fornecida pelo próprio teste.

## 6. Limitações de Vercel Functions, realtime e arquivos

### 6.1 Estado e conexões persistentes

As funções serverless podem escalar horizontalmente, ser recicladas e não garantem que duas requisições sucessivas sejam atendidas pela mesma instância. Não armazenar estado de sessão da aplicação apenas em memória local da Function.

Na revisão do backend não foi identificado servidor WebSocket próprio ou dependência de Socket.IO/ws. As rotas atuais de comunicação utilizam HTTP e persistência no PostgreSQL/Supabase. Portanto, presença em tempo real, broadcast ou conexões persistentes não devem ser presumidos como implementados.

A documentação atual da Vercel informa suporte a WebSockets em Functions, mas a conexão fica associada à instância apenas durante a duração máxima da Function; conexões futuras não têm garantia de cair na mesma instância. Se o produto implementar presença/broadcast, deve prever reconexão, estado compartilhado e/ou serviço externo apropriado, em vez de manter estado somente em memória.

### 6.2 Operações demoradas

Requisições síncronas devem ser curtas. Tarefas longas, repetidas ou com possibilidade de ultrapassar a duração configurada da Function devem ser movidas para um mecanismo de fila/worker ou serviço apropriado. A duração máxima e os recursos efetivos dependem do plano e da configuração do projeto.

### 6.3 Upload de anexos

O código atual:
- aceita somente PDF e JPEG;
- valida tipo MIME e assinatura básica do conteúdo;
- limita o arquivo a 4 MiB;
- grava e recupera objetos pelo Supabase Storage, não pelo filesystem local da Function;
- vincula o caminho do objeto à empresa e valida participação na conversa antes de liberar o anexo.

A Vercel documenta um limite padrão de payload de 4,5 MB para Functions. O limite de 4 MiB aplicado pela rota fica abaixo desse limite padrão. Não aumentar o tamanho aceito sem revisar os limites do runtime, memória, latência e custo. Embora a Vercel documente uma modalidade de payload maior com configuração e recursos específicos, ela não está comprovada como habilitada no projeto.

Referências oficiais:
- [Vercel — Function limitations](https://vercel.com/docs/functions/limitations)
- [Vercel — Function payload too large](https://vercel.com/docs/errors/function_payload_too_large)
- [Vercel — WebSocket support and limitations](https://vercel.com/kb/guide/do-vercel-serverless-functions-support-websocket-connections)

## 7. Reconciliação das branches e PRs

A branch de backup da PR #106 não deve ser mesclada:

- PR #106: fechada sem merge; continha 355 arquivos alterados e divergência significativa em relação à `main`.
- PR #107: mesclada; integrou o backend à `main` preservando a estrutura do frontend.
- PR #129: mesclada; adicionou ajustes de RLS, Prisma e documentação.
- PR #130: mesclada; consolidou a checagem de horário para sessões e a redefinição de senha pela TI.
- PR #138: mesclada; consolidou funcionalidades de backend, segurança e manutenção.
- Commit `acba385`: integrou o frontend e a API via proxy de mesma origem.

A estratégia correta é continuar a partir da `main` atual e abrir PRs pequenos a partir dela. A PR #106 é apenas um backup histórico, não uma base de integração.

## 8. Situação dos pontos da Issue #99 nesta revisão

| Ponto auditado | Situação registrada |
|---|---|
| Endpoint público e conexão PostgreSQL pela Vercel | **Pendente de comprovação independente.** A conexão Vercel disponível nesta revisão não teve permissão para listar/inspecionar os projetos/deployments; a consulta pública de `/api/status` não retornou resposta HTTP verificável. A Issue #99 contém relato do responsável de funcionamento em produção em 27/11, mas isso não equivale a uma verificação feita nesta revisão. |
| Variáveis, pooler e role efetiva do runtime | **Parcial.** Código, role, RLS, grants e histórico de migrações foram inspecionados. Falta conferir os nomes/ambientes das variáveis guardadas no painel e provar que o runtime Vercel conecta como `callzup_app`. |
| Reconciliação da PR #106 | **Concluído.** PR #106 fechada sem merge; integração posterior ocorreu pelas PRs #107, #129, #130 e #138. |
| Build Prisma e TypeScript | **Concluído em CI.** O run #107 executou `npm run postinstall` (`prisma generate` + `tsc --project tsconfig.build.json`) sem erro. Isso não é uma migração de banco. |
| Testes reais de autenticação, isolamento, CRUD, grupos, mensagens, CORS e deploy | **Parcial.** Há evidências históricas de testes locais e CI; os testes HTTP com contas reais dependem de `API_TEST_URL`, tokens e IDs de teste que não foram fornecidos ao runner. A validação end-to-end em produção permanece pendente. |
| Regra de 08h–18h em operações autenticadas | **Implementada e aprovada em CI.** O run #107 aprovou os seis testes de sessão, incluindo 07:59:59, 08:00, 17:59:59 e 18:00, com middleware usando a função compartilhada. A validação end-to-end em Production permanece pendente. |
| Limitações de realtime, arquivos e Functions | **Documentado** nesta seção. |

## 9. Procedimento final de validação operacional

Quando o responsável com acesso ao workspace Vercel confirmar as permissões, concluir apenas estas verificações operacionais:

1. No projeto `corporate-logistics-chat-mo7z`, confirmar que Root Directory é `backend`, branch de produção é a branch acordada e o deployment de produção aponta para o commit aprovado.
2. Confirmar que `DATABASE_URL`, `DIRECT_URL`, `JWT_SECRET`, `FRONTEND_URL`, `SUPABASE_URL` e a chave de Storage adequada estão no ambiente correto e não são variáveis públicas. Verificar também `APP_DATABASE_URL` e `USAR_CONEXAO_RLS` antes de marcar RLS efetivo como aprovado.
3. Conferir o host/porta/modo da connection string: runtime serverless deve usar o pooler apropriado; migrations usam conexão direta quando exigido. Nunca publicar a string ou o segredo na issue.
4. Consultar `https://corporate-logistics-chat-mo7z.vercel.app/api/status` em ambiente autorizado e registrar status HTTP e JSON, confirmando `bancoDeDados: "Conectado"`.
5. Executar testes autenticados com contas fictícias de duas empresas: login, sessão, permissões TI/usuário, CRUD, grupos, mensagens, anexos, aprovação/rejeição de solicitações e tentativas de acesso cruzado. Registrar cada request/response sem tokens ou dados pessoais.
6. Validar o domínio do frontend e, se houver consumo cross-origin direto, conferir o preflight CORS com a origem real.
7. Confirmar que o deployment de produção corresponde ao commit aprovado e repetir os fluxos críticos depois da publicação.

Até a conclusão desses passos, não declarar o backend, RLS efetivo e os fluxos end-to-end como independentemente validados nesta revisão.

O resultado CI #107 foi concluído em 01/12/2026: jobs unit e integration em success; integração com 16 testes aprovados e 0 falhas. Ver [execução do GitHub Actions](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/actions/runs/46749815008).
