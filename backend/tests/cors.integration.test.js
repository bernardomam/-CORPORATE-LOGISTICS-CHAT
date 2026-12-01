import test from 'node:test';
import assert from 'node:assert/strict';

process.env.VERCEL = '1';
process.env.DATABASE_URL ||= 'postgresql://test:test@127.0.0.1:5432/test';
process.env.FRONTEND_URL = 'https://callzup-preview.example';

const { default: app } = await import('../src/server.js');

async function comServidor(callback) {
    const server = app.listen(0, '127.0.0.1');
    try {
        await new Promise((resolve, reject) => {
            server.once('listening', resolve);
            server.once('error', reject);
        });
        return await callback('http://127.0.0.1:' + server.address().port);
    } finally {
        await new Promise((resolve, reject) => {
            server.close(error => error ? reject(error) : resolve());
        });
    }
}

test('CORS aceita preflight da origem de produção cadastrada no backend', async () => {
    await comServidor(async base => {
        const response = await fetch(base + '/api/status', {
            method: 'OPTIONS',
            headers: {
                Origin: 'https://corporate-logistics-chat-w67h.vercel.app',
                'Access-Control-Request-Method': 'POST'
            }
        });

        assert.equal(response.status, 204);
        assert.equal(
            response.headers.get('access-control-allow-origin'),
            'https://corporate-logistics-chat-w67h.vercel.app'
        );
        assert.match(response.headers.get('vary') || '', /Origin/i);
    });
});

test('CORS aceita origem adicional configurada por FRONTEND_URL', async () => {
    await comServidor(async base => {
        const response = await fetch(base + '/api/status', {
            method: 'OPTIONS',
            headers: {
                Origin: 'https://callzup-preview.example',
                'Access-Control-Request-Method': 'POST'
            }
        });

        assert.equal(response.status, 204);
        assert.equal(
            response.headers.get('access-control-allow-origin'),
            'https://callzup-preview.example'
        );
    });
});

test('CORS recusa preflight de origem não autorizada', async () => {
    await comServidor(async base => {
        const response = await fetch(base + '/api/status', {
            method: 'OPTIONS',
            headers: {
                Origin: 'https://origem-nao-autorizada.example',
                'Access-Control-Request-Method': 'POST'
            }
        });

        assert.equal(response.status, 403);
        assert.equal(response.headers.get('access-control-allow-origin'), null);
        const body = await response.json();
        assert.equal(body.sucesso, false);
        assert.equal(body.mensagem, 'Origem não autorizada.');
    });
});
