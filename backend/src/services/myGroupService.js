
import { executarComContextoRLS } from '../config/rlsContext.js';

// ==========================================
// TRATAMENTO DE ERROS
// ==========================================

function criarErro(mensagem, status = 400) {
    const error = new Error(mensagem);
    error.status = status;
    return error;
}

// ==========================================
// VALIDAR USUÁRIO
// ==========================================

function validarUsuario(usuario) {
    if (
        !usuario ||
        typeof usuario.id !== 'string' ||
        !usuario.id.trim() ||
        typeof usuario.companyId !== 'string' ||
        !usuario.companyId.trim()
    ) {
        throw criarErro(
            'Usuário não identificado ou empresa não informada.',
            401
        );
    }
}

// ==========================================
// LISTAR MEUS GRUPOS
// ==========================================

export async function listarMeusGrupos(usuario) {
    validarUsuario(usuario);

    return executarComContextoRLS(
        usuario,
        async (tx) => {
            const conversas = await tx.group.findMany({
            where: {
                companyId: usuario.companyId,
                status: 'ACTIVE',
                members: {
                    some: {
                        userId: usuario.id,
                        leftAt: null
                    }
                }
            },
            select: {
                id: true,
                name: true,
                status: true,
                createdAt: true,
                messages: {
                    where: { companyId: usuario.companyId },
                    orderBy: [{ createdAt: 'desc' }, { id: 'desc' }],
                    take: 1,
                    select: { id: true, content: true, type: true, userId: true, createdAt: true, sender: { select: { name: true } } }
                },
                members: {
                    where: {
                        leftAt: null,
                        user: {
                            status: 'ACTIVE'
                        }
                    },
                    select: {
                        user: {
                            select: {
                                id: true,
                                name: true
                            }
                        }
                    }
                }
            },
            orderBy: {
                name: 'asc'
            }
        });
            if (!conversas.length) return conversas;
            const campo = 'groupId';
            const contagens = await tx.message.groupBy({
                by: [campo],
                where: { companyId: usuario.companyId, [campo]: { in: conversas.map(c => c.id) }, userId: { not: usuario.id }, receipts: { some: { userId: usuario.id, readAt: null } } },
                _count: { _all: true }
            });
            const porId = new Map(contagens.map(c => [c[campo], c._count._all]));
            return conversas.map(c => ({ ...c, unreadCount: porId.get(c.id) ?? 0 }));
        }
    );
}
