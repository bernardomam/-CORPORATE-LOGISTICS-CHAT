import { test, expect } from '@playwright/test';

for (const tipo of ['grupo','privada']) {
  test('Indicadores e confirmações no navegador: '+tipo, async ({browser}) => {
    const sender={id:'00000000-0000-4000-8000-000000000001',name:'Remetente',email:'sender@example.invalid',role:'USER'};
    const recipient={id:'00000000-0000-4000-8000-000000000002',name:'Destinatario',email:'recipient@example.invalid',role:'USER'};
    const id='00000000-0000-4000-8000-000000000003';
    const messageId='00000000-0000-4000-8000-000000000004';
    const base=tipo==='grupo'?'/api/group-messages/'+id:'/api/private-chats/'+id;
    const list=base+(tipo==='grupo'?'':'/messages');
    let status='enviada';
    const calls=[];
    async function open(user,readEnabled){
      const context=await browser.newContext();
      const page=await context.newPage();
      await page.clock.setFixedTime(new Date('2026-12-02T15:00:00Z'));
      await page.addInitScript(({user,readEnabled})=>{
        sessionStorage.setItem('callzup_usuario',JSON.stringify(user));
        sessionStorage.setItem('callzup_token','fixture-token');
        window.__allowReceiptRead=readEnabled;
        document.hasFocus=()=>window.__allowReceiptRead;
      },{user,readEnabled});
      await page.route('**/api/**',async route=>{
        const req=route.request(),path=new URL(req.url()).pathname;
        let data={sucesso:true};
        if(path===list && req.method()==='GET') data.mensagens=[{id:messageId,userId:sender.id,sender,content:'Mensagem de teste',type:'TEXT',createdAt:'2026-12-02T15:00:00Z',status:user.id===sender.id?status:undefined,reactions:[]}];
        else if(path===base+'/receipts' && req.method()==='POST'){
          const body=req.postDataJSON();calls.push({user:user.id,...body});
          if(user.id!==recipient.id || !body.ids.includes(messageId)) return route.fulfill({status:403,json:{sucesso:false}});
          if(body.status==='lida'||status==='enviada') status=body.status;
          data.confirmados=[messageId];
        } else if(path==='/api/private-chats') data.conversas=[{id,members:[{user:sender},{user:recipient}]}];
        else if(path==='/api/my-groups') data.grupos=[{id,name:'Grupo CI'}];
        else return route.fulfill({status:404,json:{sucesso:false}});
        await route.fulfill({json:data});
      });
      await page.goto('http://127.0.0.1:3000/chat/'+id+'?tipo='+tipo);
      return {context,page};
    }
    const a=await open(sender,true);
    try {
      await expect(a.page.getByLabel('Enviada',{exact:true})).toHaveText('✓');
      const b=await open(recipient,false);
      try {
        await expect(b.page.getByText('Mensagem de teste',{exact:true})).toBeVisible();
        await expect.poll(()=>status).toBe('entregue');
        await expect(a.page.getByLabel('Entregue',{exact:true})).toHaveText('✓✓',{timeout:15000});
        expect(calls.some(c=>c.status==='lida')).toBe(false);
        await b.page.evaluate(()=>{window.__allowReceiptRead=true;window.dispatchEvent(new Event('focus'));});
        await expect.poll(()=>status).toBe('lida');
        const tick=a.page.getByLabel('Lida',{exact:true});
        await expect(tick).toHaveText('✓✓',{timeout:15000});
        await expect(tick).toHaveClass(/text-sky-300/);
        await a.page.reload();
        await expect(a.page.getByLabel('Lida',{exact:true})).toHaveText('✓✓');
        expect(calls.every(c=>c.user===recipient.id)).toBe(true);
      } finally {await b.context.close();}
    } finally {await a.context.close();}
  });
}
