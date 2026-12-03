import nodemailer from 'nodemailer';

export async function notificarSolicitacao(solicitacao, { env = process.env, criarTransporte = nodemailer.createTransport } = {}) {
    const { SMTP_HOST, SMTP_PORT, SMTP_USER, SMTP_PASS, NOTIFICATION_EMAIL } = env;
    if (SMTP_HOST !== 'smtp.gmail.com' || SMTP_PORT !== '465' || !SMTP_USER || !SMTP_PASS || !NOTIFICATION_EMAIL) {
        return 'indisponivel';
    }
    const emailValido = /^[^\s@,;<>]+@[^\s@,;<>]+\.[^\s@,;<>]+$/;
    if (!emailValido.test(SMTP_USER) || !emailValido.test(NOTIFICATION_EMAIL)) return 'indisponivel';
    let transporte;
    try {
        transporte = criarTransporte({
            host: SMTP_HOST, port: 465, secure: true,
            auth: { user: SMTP_USER, pass: SMTP_PASS },
            connectionTimeout: 5000, greetingTimeout: 5000, socketTimeout: 8000,
            tls: { minVersion: 'TLSv1.2' }
        });
        const resultado = await transporte.sendMail({
            from: { name: 'CallZUP', address: SMTP_USER },
            to: NOTIFICATION_EMAIL,
            subject: 'CallZUP - Nova solicitação de conversa privada',
            text: [
                'Uma nova solicitação de conversa privada aguarda aprovação da TI.',
                '',
                'Solicitante: ' + solicitacao.requester.name,
                'Destinatário: ' + solicitacao.requestedUser.name,
                'Data: ' + new Date(solicitacao.createdAt).toLocaleString('pt-BR', { timeZone: 'America/Sao_Paulo' }),
                'Referência: ' + solicitacao.id,
                '',
                'Acesse o painel administrativo do CallZUP para analisar a solicitação.',
                'https://corporate-logistics-chat-w67h.vercel.app'
            ].join('\n'),
            disableFileAccess: true,
            disableUrlAccess: true
        });
        return resultado.accepted?.length === 1 ? 'enviado' : 'falhou';
    } catch {
        // Never log SMTP credentials, employee names or raw provider responses.
        console.warn('CallZUP: falha na notificação SMTP de solicitação.');
        return 'falhou';
    } finally {
        transporte?.close();
    }
}
