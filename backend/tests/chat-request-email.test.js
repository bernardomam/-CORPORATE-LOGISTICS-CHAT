import test from 'node:test';
import assert from 'node:assert/strict';
import { notificarSolicitacao } from '../src/services/chatRequestEmail.js';

const env = { SMTP_HOST: 'smtp.gmail.com', SMTP_PORT: '465', SMTP_USER: 'sender@example.com', SMTP_PASS: 'test-only', NOTIFICATION_EMAIL: 'admin@example.com' };
const solicitacao = { id: 'test-id', requester: { name: 'Pessoa A' }, requestedUser: { name: 'Pessoa B' }, createdAt: '2026-12-02T15:00:00Z' };

test('uses configured recipient and committed request names', async () => {
    let closed = false;
    const status = await notificarSolicitacao(solicitacao, { env, criarTransporte: options => {
        assert.equal(options.secure, true);
        assert.equal(options.port, 465);
        return { close() { closed = true; }, async sendMail(message) {
            assert.equal(message.to, env.NOTIFICATION_EMAIL);
            assert.match(message.text, /Solicitante: Pessoa A/);
            assert.match(message.text, /Destinatário: Pessoa B/);
            assert.ok(!message.text.includes(env.SMTP_PASS));
            return { accepted: [env.NOTIFICATION_EMAIL] };
        } };
    } });
    assert.equal(status, 'enviado');
    assert.equal(closed, true);
});
test('missing configuration does not attempt SMTP', async () => {
    assert.equal(await notificarSolicitacao(solicitacao, { env: {}, criarTransporte: () => assert.fail() }), 'indisponivel');
});
test('SMTP failure is reported without throwing', async () => {
    assert.equal(await notificarSolicitacao(solicitacao, { env, criarTransporte: () => ({ close() {}, async sendMail() { throw new Error('SMTP failure'); } }) }), 'falhou');
});
