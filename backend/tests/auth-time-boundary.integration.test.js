import test from 'node:test';
import assert from 'node:assert/strict';

process.env.VERCEL = '1';
process.env.DATABASE_URL ||= 'postgresql://test:test@127.0.0.1:5432/test';
process.env.JWT_SECRET = 'callzup-integration-test-secret-at-least-32-bytes';

const jwt = (await import('jsonwebtoken')).default;
const { prisma } = await import('../src/config/prisma.js');
const { autenticarToken } = await import('../src/middlewares/authMiddleware.js');
const { sessionVersion } = await import('../src/utils/sessionVersion.js');

const segredo = process.env.JWT_SECRET;
const usuario = {
    id: '00000000-0000-4000-8000-000000000101',
    name: 'Usuário de teste',
    email: 'usuario-teste@example.invalid',
    passwordHash: 'hash-ficticio-de-teste',
    role: 'USER',
    status: 'ACTIVE',
    companyId: '00000000-0000-4000-8000-000000000201',
    departmentId: null,
    company: {
        id: '00000000-0000-4000-8000-000000000201',
        status: 'ACTIVE'
    }
};
const sessionId = '00000000-0000-4000-8000-000000000301';

async function autenticarNoHorario(t, agoraISO, emissaoISO) {
    t.mock.timers.enable({
        apis: ['Date'],
        now: new Date(agoraISO)
    });

    t.mock.method(prisma.user, 'findUnique', async () => usuario);
    t.mock.method(prisma, '$queryRaw', async () => [{ id: sessionId }]);

    const iat = Math.floor(new Date(emissaoISO).getTime() / 1000);
    const token = jwt.sign({
        sub: usuario.id,
        jti: sessionId,
        sv: sessionVersion(usuario.passwordHash, segredo),
        iat,
        exp: iat + 8 * 60 * 60
    }, segredo, { algorithm: 'HS256' });

    const resultado = { status: null, body: null, next: 0 };
    const res = {
        status(code) {
            resultado.status = code;
            return this;
        },
        json(body) {
            resultado.body = body;
            return this;
        }
    };

    await autenticarToken({
        headers: { authorization: 'Bearer ' + token }
    }, res, () => {
        resultado.next += 1;
    });

    return resultado;
}

test('Middleware nega sessão antes das 08h no horário de Brasília', async (t) => {
    const resultado = await autenticarNoHorario(
        t,
        '2026-11-24T07:59:59-03:00',
        '2026-11-24T07:00:00-03:00'
    );

    assert.equal(resultado.status, 401);
    assert.equal(resultado.next, 0);
    assert.match(resultado.body.mensagem, /horário de funcionamento/i);
});

test('Middleware permite sessão às 08h no horário de Brasília', async (t) => {
    const resultado = await autenticarNoHorario(
        t,
        '2026-11-24T08:00:00-03:00',
        '2026-11-24T08:00:00-03:00'
    );

    assert.equal(resultado.next, 1);
    assert.equal(resultado.status, null);
});

test('Middleware mantém sessão válida até 17:59:59', async (t) => {
    const resultado = await autenticarNoHorario(
        t,
        '2026-11-24T17:59:59-03:00',
        '2026-11-24T17:00:00-03:00'
    );

    assert.equal(resultado.next, 1);
    assert.equal(resultado.status, null);
});

test('Middleware encerra token ainda não expirado às 18h', async (t) => {
    const resultado = await autenticarNoHorario(
        t,
        '2026-11-24T18:00:00-03:00',
        '2026-11-24T17:00:00-03:00'
    );

    assert.equal(resultado.status, 401);
    assert.equal(resultado.next, 0);
    assert.match(resultado.body.mensagem, /horário de funcionamento/i);
});
