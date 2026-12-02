-- Recibos individuais: nenhuma confirmação retroativa inventada.
CREATE TABLE public."MessageReceipt" (
 "messageId" uuid NOT NULL REFERENCES public."Message"(id) ON DELETE CASCADE,
 "userId" uuid NOT NULL REFERENCES public."User"(id) ON DELETE CASCADE,
 "deliveredAt" timestamptz,
 "readAt" timestamptz,
 PRIMARY KEY ("messageId","userId"),
 CHECK ("readAt" IS NULL OR ("deliveredAt" IS NOT NULL AND "readAt" >= "deliveredAt"))
);
ALTER TABLE public."MessageReceipt" ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public."MessageReceipt" FROM PUBLIC, anon, authenticated, callzup_app;
GRANT SELECT ON public."MessageReceipt" TO callzup_app;
GRANT UPDATE ("deliveredAt","readAt") ON public."MessageReceipt" TO callzup_app;
CREATE POLICY receipt_select ON public."MessageReceipt" FOR SELECT TO callzup_app USING (
 EXISTS (SELECT 1 FROM public."Message" m WHERE m.id = "messageId"
 AND m."companyId" = public.callzup_empresa_atual()
 AND (m."userId" = nullif(current_setting('app.user_id',true),'')::uuid OR "MessageReceipt"."userId" = nullif(current_setting('app.user_id',true),'')::uuid))
);
CREATE POLICY receipt_update ON public."MessageReceipt" FOR UPDATE TO callzup_app USING (
 "userId" = nullif(current_setting('app.user_id',true),'')::uuid
 AND EXISTS (SELECT 1 FROM public."Message" m WHERE m.id = "messageId" AND m."companyId" = public.callzup_empresa_atual()
 AND (EXISTS (SELECT 1 FROM public."GroupMember" g WHERE g."groupId"=m."groupId" AND g."userId"="MessageReceipt"."userId" AND g."leftAt" IS NULL)
 OR EXISTS (SELECT 1 FROM public."PrivateChatMember" p WHERE p."privateChatId"=m."privateChatId" AND p."userId"="MessageReceipt"."userId")))
) WITH CHECK ("userId" = nullif(current_setting('app.user_id',true),'')::uuid);
