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

CREATE INDEX "MessageReceipt_userId_idx" ON public."MessageReceipt" ("userId");
-- Internal trigger only; snapshot recipients at message creation, including attachments.
CREATE SCHEMA IF NOT EXISTS callzup_internal;
REVOKE ALL ON SCHEMA callzup_internal FROM PUBLIC, anon, authenticated;
CREATE FUNCTION callzup_internal.snapshot_message_recipients() RETURNS trigger
LANGUAGE plpgsql SECURITY DEFINER SET search_path = '' AS $$
BEGIN
 INSERT INTO public."MessageReceipt" ("messageId","userId")
 SELECT NEW.id, u.id FROM public."User" u
 WHERE u."companyId"=NEW."companyId" AND u.status='ACTIVE' AND u.id<>NEW."userId"
 AND (EXISTS (SELECT 1 FROM public."GroupMember" g WHERE g."groupId"=NEW."groupId" AND g."userId"=u.id AND g."leftAt" IS NULL)
 OR EXISTS (SELECT 1 FROM public."PrivateChatMember" p WHERE p."privateChatId"=NEW."privateChatId" AND p."userId"=u.id))
 ON CONFLICT DO NOTHING;
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION callzup_internal.snapshot_message_recipients() FROM PUBLIC, anon, authenticated, callzup_app;
CREATE TRIGGER snapshot_message_recipients AFTER INSERT ON public."Message"
FOR EACH ROW EXECUTE FUNCTION callzup_internal.snapshot_message_recipients();
-- Preserve first acknowledgement and prevent client-supplied timestamps.
CREATE FUNCTION callzup_internal.normalize_message_receipt() RETURNS trigger
LANGUAGE plpgsql SET search_path = '' AS $$
BEGIN
 NEW."deliveredAt" := COALESCE(OLD."deliveredAt", CASE WHEN NEW."deliveredAt" IS NOT NULL OR NEW."readAt" IS NOT NULL THEN statement_timestamp() END);
 NEW."readAt" := COALESCE(OLD."readAt", CASE WHEN NEW."readAt" IS NOT NULL THEN statement_timestamp() END);
 RETURN NEW;
END;
$$;
REVOKE ALL ON FUNCTION callzup_internal.normalize_message_receipt() FROM PUBLIC, anon, authenticated;
CREATE TRIGGER normalize_message_receipt BEFORE UPDATE ON public."MessageReceipt"
FOR EACH ROW EXECUTE FUNCTION callzup_internal.normalize_message_receipt();
