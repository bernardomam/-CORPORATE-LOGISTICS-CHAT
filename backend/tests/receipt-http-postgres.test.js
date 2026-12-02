import test from 'node:test';
import assert from 'node:assert/strict';
import { randomUUID } from 'node:crypto';
import express from 'express';
import jwt from 'jsonwebtoken';
import { prisma } from '../src/config/prisma.js';
import { sessionVersion } from '../src/utils/sessionVersion.js';
import groups from '../src/routes/groupMessageRoutes.js';
import privates from '../src/routes/privateChatRoutes.js';

test('HTTP + Prisma + PostgreSQL RLS: group and private receipts', async t => {
  assert.equal(process.env.DATABASE_URL,'postgresql://postgres:ci@127.0.0.1:5432/receipt_ci');
  assert.equal(process.env.USAR_CONEXAO_RLS,'true');
  const company = await prisma.company.create({data:{name:'CI'}});
  const users = await Promise.all(['sender','recipient','outsider'].map(name=>prisma.user.create({data:{name,email:name+'@example.invalid',passwordHash:'fixture',companyId:company.id}})));
  const [sender,recipient,outsider]=users;
  const group=await prisma.group.create({data:{name:'CI group',companyId:company.id,members:{create:[{userId:sender.id},{userId:recipient.id}]}}});
  const chat=await prisma.privateChat.create({data:{companyId:company.id,createdById:sender.id,members:{create:[{userId:sender.id},{userId:recipient.id}]}}});
  const sessions=await Promise.all(users.map(u=>prisma.authSession.create({data:{id:randomUUID(),userId:u.id,expiresAt:new Date(Date.now()+86400000)}})));
  t.mock.timers.enable({apis:['Date'],now:new Date('2026-12-02T15:00:00Z')});
  const tokens=users.map((u,i)=>jwt.sign({sub:u.id,sv:sessionVersion(u.passwordHash,process.env.JWT_SECRET),jti:sessions[i].id},process.env.JWT_SECRET,{expiresIn:'1h'}));
  const app=express();app.use(express.json());app.use('/api/group-messages',groups);app.use('/api/private-chats',privates);
  app.use((err,req,res,next)=>{console.error(err);res.status(err.status||500).json({error:err.message});});
  const server=app.listen(0,'127.0.0.1');
  await new Promise(resolve=>server.once('listening',resolve));
  t.after(async()=>{t.mock.timers.reset();await new Promise(resolve=>server.close(resolve));await prisma.$disconnect();});
  async function request(path,user,method='GET',body,expected=200){
    const response=await fetch('http://127.0.0.1:'+server.address().port+path,{method,headers:{Authorization:'Bearer '+tokens[user],'Content-Type':'application/json'},...(body?{body:JSON.stringify(body)}:{})});
    const json=await response.json();assert.equal(response.status,expected,JSON.stringify(json));return json;
  }
  for(const [base,list] of [['/api/group-messages/'+group.id,''],['/api/private-chats/'+chat.id,'/messages']]){
    const path=base+list;
    const sent=await request(path,0,'POST',{content:'CI receipt'},201);
    const id=sent.dados.id;
    const status=async()=> (await request(path,0)).mensagens.find(m=>m.id===id).status;
    assert.equal(await status(),'enviada');
    await request(base+'/receipts',2,'POST',{ids:[id],status:'lida'},403);
    assert.deepEqual((await request(base+'/receipts',0,'POST',{ids:[id],status:'lida'})).confirmados,[]);
    assert.deepEqual((await request(base+'/receipts',1,'POST',{ids:[id],status:'entregue'})).confirmados,[id]);
    assert.equal(await status(),'entregue');
    assert.deepEqual((await request(base+'/receipts',1,'POST',{ids:[id],status:'lida'})).confirmados,[id]);
    assert.equal(await status(),'lida');
    const before=await prisma.messageReceipt.findUnique({where:{messageId_userId:{messageId:id,userId:recipient.id}}});
    await request(base+'/receipts',1,'POST',{ids:[id],status:'lida'});
    const after=await prisma.messageReceipt.findUnique({where:{messageId_userId:{messageId:id,userId:recipient.id}}});
    assert.deepEqual(after,before);assert.ok(after.readAt>=after.deliveredAt);
  }
});
