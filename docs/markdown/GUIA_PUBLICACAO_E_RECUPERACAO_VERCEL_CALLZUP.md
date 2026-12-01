# Guia de publicação e recuperação na Vercel — CallZUP

**Documento:** Procedimento operacional de deploy e recuperação  
**Referência:** GitHub Issue [#19 — [LIDERANÇA][DEPLOY] Organizar entregas da equipe e publicação na Vercel](https://github.com/bernardomam/-CORPORATE-LOGISTICS-CHAT/issues/19)  
**Repositório:** `bernardomam/-CORPORATE-LOGISTICS-CHAT`  
**Projeto Vercel esperado:** `corporate-logistics-chat`  
**Versão deste documento:** 1.0  
**Data:** 01/12/2026

---

## 1. Objetivo

Registrar um procedimento repetível para preparar, publicar, validar e recuperar o CallZUP na Vercel. O objetivo é reduzir falhas durante as entregas, manter o histórico de cada publicação e permitir que a equipe retorne a uma versão estável quando uma atualização causar problemas.

Este documento atende ao critério pendente da Issue #19: **“Instruções de publicação e recuperação estão documentadas.”** Ele não substitui a validação técnica de cada deploy.

## 2. Escopo e situação técnica registrada

A revisão da branch `main` anotada na Issue #19 em **26/11/2026**, commit `73035bc`, registra o seguinte:

- Aplicação Express preparada para exportação/publicação na Vercel.
- Rotas `/api/health` e `/api/status` implementadas.
- CORS configurável.
- Permanecia pendente verificar o deploy, a conexão com o repositório e a execução dos testes.

A captura da Issue #19 também mostra como concluídos os critérios de organização do backlog, rotina de acompanhamento, configuração/publicação da aplicação e verificação dos fluxos críticos. Entretanto, a observação da revisão de 26/11 informa que a validação do deploy e da conexão ainda precisava ser feita. Portanto, o estado real deve ser confirmado no painel Vercel e por testes na URL publicada antes de considerar a publicação integralmente validada.

> **Nota de acesso:** na consulta ao contexto Vercel disponível durante a elaboração deste documento, a equipe `callzup` foi localizada, mas nenhum projeto vinculado apareceu; a busca pelo nome `corporate-logistics-chat` também não retornou projeto. Isso pode ser uma questão de conta, equipe ou permissão. Não prova, isoladamente, que o projeto inexista em outro workspace. A equipe deve confirmar que está usando a conta e o escopo corretos.

## 3. Ambientes de publicação

A Vercel trabalha, por padrão, com ambientes distintos:

| Ambiente | Uso no fluxo do CallZUP |
|---|---|
| Local / Development | Desenvolvimento e testes realizados na máquina do desenvolvedor. |
| Preview | Validação de alterações antes de disponibilizá-las aos usuários. Normalmente é criado para pushes em branches que não são a branch de produção e para pull requests. |
| Production | Versão publicada no domínio de produção do projeto. É atualizada a partir da branch configurada como branch de produção. |

**Atenção:** o nome exato da branch de produção e o domínio oficial do CallZUP precisam ser confirmados em *Project Settings* na Vercel. Não se deve presumir que a branch seja `main` apenas por ela aparecer na revisão da Issue #19.

## 4. Pré-requisitos antes de publicar

Antes de iniciar uma entrega, o responsável pelo deploy deve confirmar:

1. A equipe está no workspace correto da Vercel e possui permissão para acessar o projeto.
2. O projeto Vercel está conectado ao repositório `bernardomam/-CORPORATE-LOGISTICS-CHAT`.
3. A branch de produção configurada na Vercel corresponde à estratégia adotada pelo time.
4. O diretório raiz do projeto, o preset de framework e as configurações de build correspondem à estrutura real do repositório.
5. As variáveis de ambiente necessárias estão cadastradas nos ambientes corretos (Preview e Production, quando aplicável).
6. As origens permitidas de CORS correspondem aos endereços realmente utilizados em cada ambiente.
7. As alterações foram revisadas e os testes definidos pela equipe foram executados.

### 4.1 Variáveis de ambiente e credenciais

A lista e os nomes das variáveis devem ser obtidos do código e da configuração efetiva do projeto. Este documento não presume nomes de variáveis que não aparecem na Issue #19.

- Cadastrar valores no painel da Vercel em *Project Settings → Environment Variables*.
- Separar valores de Preview e Production quando forem diferentes.
- Após alterar variáveis, gerar um novo deployment para que a nova configuração seja aplicada ao build.
- Manter tokens, senhas, chaves e credenciais somente no painel seguro da Vercel ou no gerenciador de segredos aprovado pela equipe.
- Não enviar arquivos `.env`, `.env.local`, tokens ou valores secretos para o GitHub, issues, pull requests ou logs.
- Não copiar valores secretos para este documento. Registrar apenas o nome da variável, o ambiente em que é usada e o responsável por mantê-la.

## 5. Procedimento padrão de publicação

### 5.1 Preparação da entrega

1. O desenvolvedor conclui a alteração em uma branch de trabalho.
2. Executa localmente os testes aplicáveis e verifica se a aplicação inicia corretamente.
3. Abre um pull request para a branch de integração/produção definida pelo time.
4. O responsável pela revisão verifica o código, os critérios de aceite, as dependências e possíveis impactos em configurações ou variáveis de ambiente.
5. A equipe confirma que a Vercel está vinculada ao repositório e à branch corretos.

### 5.2 Deploy de Preview

1. Enviar os commits para a branch de trabalho ou atualizar o pull request.
2. A integração Git da Vercel deve iniciar um deployment de Preview automaticamente, desde que esteja configurada e autorizada.
3. Acessar o projeto na Vercel e abrir **Deployments**.
4. Localizar o deployment correspondente ao commit e confirmar branch, hash do commit, horário, ambiente e estado.
5. Aguardar o estado `READY`. Estados como `ERROR`, `CANCELED`, `QUEUED` ou `BUILDING` não representam uma publicação pronta para validação.
6. Abrir a URL de Preview e executar os testes da seção 6.
7. Registrar a evidência no pull request ou na issue: URL, commit, resultado dos testes e responsável pela validação.

### 5.3 Publicação em Production

1. Confirmar aprovação do pull request e sucesso dos testes de Preview.
2. Fazer merge para a branch configurada como branch de produção.
3. A integração Git da Vercel deve iniciar o deployment de Production automaticamente.
4. Em **Deployments**, confirmar que o deployment está identificado como Production e corresponde ao commit aprovado.
5. Aguardar `READY` e conferir a URL/domínio de produção.
6. Reexecutar os testes essenciais na URL de produção.
7. Registrar o resultado da publicação e comunicar a equipe.

**Importante:** o estado `READY` confirma que a Vercel concluiu o processo de deployment. Ele, sozinho, não comprova que login, chat, permissões ou demais fluxos do produto estão funcionando. Essa confirmação depende dos testes pós-publicação.

## 6. Validação pós-deploy

A revisão de 26/11 registra que as rotas abaixo já estavam implementadas. A resposta esperada e o contrato JSON de cada rota devem ser conferidos no código atual; não se deve presumir campos ou mensagens que não estejam documentados nele.

### 6.1 Endpoints de verificação

Substitua `<URL_DO_AMBIENTE>` pela URL de Preview ou pelo domínio de Production que está sendo validado:

```bash
curl -i https://<URL_DO_AMBIENTE>/api/health
curl -i https://<URL_DO_AMBIENTE>/api/status
```

Verificar para cada chamada:

- A rota responde pela URL do ambiente testado.
- O código HTTP e o corpo correspondem ao contrato implementado no projeto.
- Não há erro inesperado nos logs da aplicação.
- A resposta não expõe credenciais, tokens ou informações sensíveis.

### 6.2 CORS

1. Consultar no código qual configuração controla as origens permitidas.
2. Conferir se a origem do frontend daquele ambiente está autorizada.
3. Fazer uma requisição a partir da origem autorizada e validar o comportamento no navegador.
4. Confirmar que origens não autorizadas não recebem permissão indevida.
5. Repetir a verificação em Preview e Production quando as origens forem diferentes.

### 6.3 Fluxos do produto

Executar a lista de fluxos críticos mantida pelo time de desenvolvimento/SQA. No mínimo, registrar quais cenários foram executados, resultado, ambiente e responsável. A lista definitiva de fluxos e os dados de teste devem vir dos critérios de aceite do CallZUP; este guia não declara que esses testes foram executados.

### 6.4 Registro de evidências

Para cada publicação, registrar:

| Informação | O que registrar |
|---|---|
| Data e horário | Momento da publicação, com fuso horário. |
| Ambiente | Preview ou Production. |
| Branch | Branch que originou o deployment. |
| Commit | Hash completo ou abreviado do commit publicado. |
| Estado Vercel | READY, ERROR, CANCELED ou outro estado exibido. |
| URL | URL de Preview ou domínio de Production. |
| Testes | Endpoints, fluxos e resultado de cada validação. |
| Responsáveis | Pessoa que publicou e pessoa que validou. |
| Ocorrências | Erros encontrados, ação tomada e link para issue, se houver. |

## 7. Tratamento de falhas

### 7.1 Build ou deployment com estado ERROR

1. Não promover o deployment com falha para Production.
2. Abrir o deployment na Vercel e consultar os *Build Logs*.
3. Identificar a primeira falha relevante, em vez de tratar apenas a última mensagem do log.
4. Conferir, conforme o erro, dependências, versão de runtime, diretório raiz, comando de build e variáveis necessárias.
5. Corrigir o problema em uma branch de trabalho.
6. Abrir/atualizar o pull request e aguardar um novo Preview.
7. Repetir os testes antes de liberar a alteração.
8. Registrar a causa e a correção no pull request ou em uma issue técnica.

### 7.2 Problema depois de publicar em Production

Exemplos: endpoint essencial indisponível, erro generalizado de aplicação, falha em fluxo crítico ou regressão que impeça o uso normal.

1. Avisar o Tech Lead, PO e SQA e registrar o horário, URL, commit e sintomas observados.
2. Interromper novas publicações até entender o impacto.
3. Consultar os logs de runtime e identificar o deployment associado ao problema.
4. Se a versão anterior estável for conhecida e elegível, executar rollback pelo painel Vercel ou pela CLI, conforme as permissões do projeto.
5. Após o rollback, validar novamente `/api/health`, `/api/status` e os fluxos críticos na URL de Production.
6. Registrar qual deployment foi restaurado e anexar as evidências dos testes.
7. Investigar a causa, corrigir em uma branch e validar em Preview antes de uma nova publicação.

### 7.3 Rollback pelo painel Vercel

1. Abrir o workspace e o projeto corretos.
2. Acessar **Deployments** e localizar o deployment estável que será restaurado.
3. Conferir o ambiente, o commit e a URL antes de executar a ação.
4. Utilizar a ação de rollback disponível para o deployment elegível e confirmar a operação.
5. Aguardar a conclusão e verificar qual deployment está servindo o domínio de produção.
6. Executar novamente os testes da seção 6.

A disponibilidade do rollback depende do plano e da elegibilidade do deployment. A documentação da Vercel informa que, no plano Hobby, o rollback instantâneo fica limitado ao deployment imediatamente anterior; planos Pro e Enterprise têm opções mais amplas para deployments elegíveis.

**Atenção após rollback:** a Vercel informa que o rollback instantâneo pode reutilizar um deployment anterior sem reconstruí-lo. Portanto, alterações feitas posteriormente nas variáveis de ambiente não são necessariamente incorporadas ao deployment restaurado. Além disso, o rollback pode desativar a atribuição automática de domínios para novos deployments. Depois da recuperação, a equipe deve verificar a configuração de domínio/produção e reativar o fluxo normal promovendo o deployment adequado, quando necessário.

### 7.4 Comandos CLI de referência (uso opcional)

Os comandos abaixo são referências da Vercel CLI. Só devem ser executados por alguém autenticado no workspace correto e com o projeto devidamente vinculado. Não executar comandos de produção sem confirmar projeto, equipe, commit e ambiente.

```bash
# Consultar deployments recentes
vercel ls

# Inspecionar um deployment específico
vercel inspect <URL_DO_DEPLOYMENT>

# Consultar logs do deployment
vercel logs <URL_DO_DEPLOYMENT>

# Fazer rollback para o deployment de produção anterior
vercel rollback
```

Para a rotina normal do CallZUP, deve-se priorizar o fluxo de Preview e Production integrado ao GitHub, caso a conexão esteja ativa. O uso da CLI é uma alternativa operacional, não uma confirmação de que ela já esteja configurada no repositório.

## 8. Responsabilidades sugeridas no processo

| Papel | Responsabilidade no deploy |
|---|---|
| Tech Lead | Coordenar a entrega, confirmar responsáveis e dependências, acompanhar o deployment e decidir o encaminhamento técnico em caso de falha. |
| Desenvolvedor responsável | Preparar a alteração, executar testes locais, corrigir problemas e fornecer informações técnicas do commit. |
| SQA | Executar/registrar os testes de Preview e pós-deploy conforme os critérios de aceite. |
| PO | Acompanhar a entrega e validar se o resultado atende ao escopo acordado. |

A atribuição nominal de responsáveis deve ser feita em cada issue ou pull request, de acordo com a equipe disponível.

## 9. Checklist de publicação

### Antes do deploy

- [ ] Repositório e workspace Vercel corretos.
- [ ] Branch de produção confirmada.
- [ ] Configurações de build e diretório raiz conferidos.
- [ ] Variáveis de ambiente configuradas para o ambiente correto.
- [ ] Revisão de código concluída.
- [ ] Testes aplicáveis executados.

### Preview

- [ ] Deployment associado ao commit correto.
- [ ] Estado `READY` confirmado.
- [ ] `/api/health` validado.
- [ ] `/api/status` validado.
- [ ] CORS validado.
- [ ] Fluxos críticos testados pelo time.
- [ ] Evidências registradas no pull request/issue.

### Production

- [ ] Merge aprovado para a branch de produção.
- [ ] Deployment de Production associado ao commit aprovado.
- [ ] Estado `READY` confirmado.
- [ ] Domínio de produção conferido.
- [ ] Endpoints e fluxos críticos revalidados.
- [ ] Resultado comunicado e registrado.

### Recuperação

- [ ] Deployment estável identificado antes do rollback.
- [ ] Rollback executado por pessoa autorizada.
- [ ] URL de produção e endpoints revalidados.
- [ ] Logs e causa do incidente registrados.
- [ ] Fluxo automático de publicação revisado após rollback.
- [ ] Correção preparada e testada em Preview.

## 10. Informações que a equipe ainda precisa completar

Para tornar este procedimento totalmente específico ao ambiente atual do CallZUP, registrar no repositório ou no painel da equipe:

- [ ] URL oficial de Production.
- [ ] Nome exato da equipe/workspace Vercel e confirmação de acesso dos responsáveis.
- [ ] Confirmação do vínculo entre Vercel e `bernardomam/-CORPORATE-LOGISTICS-CHAT`.
