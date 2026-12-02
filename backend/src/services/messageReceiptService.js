import { executarComContextoRLS } from '../config/rlsContext.js';
const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;
export function statusRecibo(recibos) {
    if (!recibos.length) return 'enviada';
    if (recibos.every(r => r.readAt)) return 'lida';
    if (recibos.every(r => r.deliveredAt)) return 'entregue';
    return 'enviada';
}
export async function incluirStatus(tx, usuario, mensagens) {
    const ids = mensagens.filter(m => m.userId === usuario.id).map(m => m.id);
    const recibos = ids.length ? await tx.messageReceipt.findMany({where:{messageId:{in:ids}},select:{messageId:true,deliveredAt:true,readAt:true}}) : [];
    const porMensagem = new Map();
    for (const r of recibos) {
        if (!porMensagem.has(r.messageId)) porMensagem.set(r.messageId, []);
        porMensagem.get(r.messageId).push(r);
    }
    return mensagens.map(m => ({...m,status:m.userId === usuario.id ? statusRecibo(porMensagem.get(m.id) || []) : undefined}));
}
export function confirmarRecibos(tipo) {
    return async (req,res,next) => {
        try {
            const { ids, status } = req.body || {};
            if (!uuid.test(req.params.id) || !Array.isArray(ids) || !ids.length || ids.length > 100 || ids.some(id => typeof id !== 'string' || !uuid.test(id)) || !['entregue','lida'].includes(status)) {
                return res.status(400).json({sucesso:false,mensagem:'Confirmação inválida.'});
            }
            const usuario = req.user;
            const confirmados = await executarComContextoRLS(usuario, async tx => {
                const grupo = tipo === 'grupo';
                const where = {id:req.params.id,companyId:usuario.companyId,status:'ACTIVE',members:{some:{userId:usuario.id,...(grupo?{leftAt:null}:{})}}};
                const conversa = grupo ? await tx.group.findFirst({where,select:{id:true}}) : await tx.privateChat.findFirst({where,select:{id:true}});
                if (!conversa) throw Object.assign(new Error('Conversa não autorizada.'),{status:403});
                const agora = new Date();
                const filtro = {userId:usuario.id,messageId:{in:ids},message:{companyId:usuario.companyId,userId:{not:usuario.id},...(grupo?{groupId:conversa.id}:{privateChatId:conversa.id})}};
                await tx.messageReceipt.updateMany({
                    where:{...filtro,...(status==='lida'?{readAt:null}:{deliveredAt:null})},
                    data:status==='lida'?{deliveredAt:agora,readAt:agora}:{deliveredAt:agora}
                });
                const recibos = await tx.messageReceipt.findMany({where:{...filtro,...(status==='lida'?{readAt:{not:null}}:{deliveredAt:{not:null}})},select:{messageId:true}});
                return recibos.map(r => r.messageId);
            });
            return res.json({sucesso:true,confirmados});
        } catch(error) { return next(error); }
    };
}
