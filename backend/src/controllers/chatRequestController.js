import { randomUUID } from 'node:crypto';
import { executarComContextoRLS } from '../config/rlsContext.js';
import { notificarSolicitacao } from '../services/chatRequestEmail.js';
import {
    solicitarConversa,
    listarSolicitacoes,
    aprovarSolicitacao,
    rejeitarSolicitacao
} from '../services/chatRequestService.js';

// ==========================================
// RESPOSTAS DE ERRO
// ==========================================

function responderErro(res, status, mensagem) {
    return res.status(status).json({
        sucesso: false,
        mensagem
    });
}

function tratarErro(res, error, operacao) {
    if (error?.code === 'P2002') {
        return responderErro(
            res,
            409,
            'Solicitação ou conversa duplicada.'
        );
    }

    if (
        Number.isInteger(error?.status) &&
        error.status >= 400 &&
        error.status < 500
    ) {
        return responderErro(
            res,
            error.status,
            error.message
        );
    }

    console.error(
        `Erro interno ao ${operacao}:`,
        error
    );

    return responderErro(
        res,
        500,
        `Erro interno ao ${operacao}.`
    );
}

// ==========================================
// SOLICITAR CONVERSA
// POST /
// ==========================================

export async function solicitar(req, res) {
    try {
        const requestedUserId = req.body?.requestedUserId;

        const solicitacao = await solicitarConversa(
            req.user,
            requestedUserId
        );

        const attemptId = randomUUID();
        const company = req.user.companyId;
        const requester = req.user.id;
        const target = solicitacao.requestedUser.id;
        const reserved = await executarComContextoRLS(req.user, tx => tx.$queryRaw`
            INSERT INTO public."ChatRequestEmailLimit" AS l
                ("companyId", "requesterId", "requestedUserId", "leaseUntil", "attemptId")
            VALUES (${company}::uuid, ${requester}::uuid, ${target}::uuid, now() + interval '2 minutes', ${attemptId}::uuid)
            ON CONFLICT ("companyId", "requesterId", "requestedUserId") DO UPDATE
            SET "leaseUntil" = EXCLUDED."leaseUntil", "attemptId" = EXCLUDED."attemptId"
            WHERE (l."sentAt" IS NULL OR l."sentAt" <= now() - interval '24 hours')
              AND (l."leaseUntil" IS NULL OR l."leaseUntil" <= now())
            RETURNING "attemptId"
        `);
        if (!reserved.length) {
            return responderErro(res, 429, 'Solicitação já enviada ou em andamento. Aguarde 24 horas após o último envio bem-sucedido ou tente novamente após o envio em andamento.');
        }
        const notificacaoEmail = await notificarSolicitacao({ ...solicitacao, createdAt: new Date() });
        await executarComContextoRLS(req.user, tx => tx.$executeRaw`
            UPDATE public."ChatRequestEmailLimit"
            SET "sentAt" = CASE WHEN ${notificacaoEmail} = 'enviado' THEN now() ELSE "sentAt" END,
                "leaseUntil" = NULL, "attemptId" = NULL
            WHERE "companyId" = ${company}::uuid AND "requesterId" = ${requester}::uuid
              AND "requestedUserId" = ${target}::uuid AND "attemptId" = ${attemptId}::uuid
        `);
        return res.status(201).json({
            sucesso: true,
            mensagem: notificacaoEmail === 'enviado' ? 'Solicitação enviada por e-mail à TI!' : 'Não foi possível confirmar o envio do e-mail.',
            solicitacao,
            notificacaoEmail
        });

    } catch (error) {
        return tratarErro(
            res,
            error,
            'solicitar conversa'
        );
    }
}

// ==========================================
// LISTAR SOLICITAÇÕES
// GET /
// ==========================================

export async function listar(req, res) {
    try {
        const solicitacoes = await listarSolicitacoes(
            req.user
        );

        return res.status(200).json({
            sucesso: true,
            total: solicitacoes.length,
            solicitacoes
        });

    } catch (error) {
        return tratarErro(
            res,
            error,
            'listar solicitações'
        );
    }
}

// ==========================================
// APROVAR SOLICITAÇÃO
// PATCH /:id/aprovar
// ==========================================

export async function aprovar(req, res) {
    try {
        const resultado = await aprovarSolicitacao(
            req.user,
            req.params.id
        );

        return res.status(200).json({
            sucesso: true,
            mensagem: 'Solicitação aprovada com sucesso!',
            ...resultado
        });

    } catch (error) {
        return tratarErro(
            res,
            error,
            'aprovar solicitação'
        );
    }
}

// ==========================================
// REJEITAR SOLICITAÇÃO
// PATCH /:id/rejeitar
// ==========================================

export async function rejeitar(req, res) {
    try {
        const solicitacao = await rejeitarSolicitacao(
            req.user,
            req.params.id
        );

        return res.status(200).json({
            sucesso: true,
            mensagem: 'Solicitação rejeitada com sucesso!',
            solicitacao
        });

    } catch (error) {
        return tratarErro(
            res,
            error,
            'rejeitar solicitação'
        );
    }
}