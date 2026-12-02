import test from 'node:test';
import assert from 'node:assert/strict';
import { statusRecibo, incluirStatus, confirmarRecibos } from '../src/services/messageReceiptService.js';

const agora = new Date();
test('Recibos: estados e agregação de destinatários', () => {
  assert.equal(statusRecibo([]), 'enviada');
  assert.equal(statusRecibo([{deliveredAt:null,readAt:null}]), 'enviada');
  assert.equal(statusRecibo([{deliveredAt:agora,readAt:null}]), 'entregue');
  assert.equal(statusRecibo([{deliveredAt:agora,readAt:agora}]), 'lida');
  assert.equal(statusRecibo([{deliveredAt:agora,readAt:agora},{deliveredAt:null,readAt:null}]), 'enviada');
  assert.equal(statusRecibo([{deliveredAt:agora,readAt:agora},{deliveredAt:agora,readAt:null}]), 'entregue');
});
test('Recibos: listagem consulta somente mensagens próprias', async () => {
  const tx = {messageReceipt:{findMany: async ({where}) => {
    assert.deepEqual(where.messageId.in,['a','b']);
    return [{messageId:'a',deliveredAt:agora,readAt:agora}];
  }}};
  const mensagens = await incluirStatus(tx,{id:'eu'},[{id:'a',userId:'eu'},{id:'b',userId:'eu'},{id:'c',userId:'outro'}]);
  assert.deepEqual(mensagens.map(m=>m.status),['lida','enviada',undefined]);
});
for (const tipo of ['grupo','privado']) {
  test('Recibos: entrada inválida rejeitada em '+tipo, async () => {
    const id='00000000-0000-4000-8000-000000000041';
    for (const body of [{ids:[],status:'lida'},{ids:[id],status:'enviada'},{ids:['invalid'],status:'lida'},{ids:Array(101).fill(id),status:'entregue'}]) {
      let code;
      await confirmarRecibos(tipo)({params:{id},body},{status(n){code=n;return this;},json(b){assert.equal(b.sucesso,false);}},err=>assert.fail(String(err)));
      assert.equal(code,400);
    }
  });
}
