BEGIN;
ALTER TABLE public."Message" ADD CONSTRAINT "Message_one_conversation_check" CHECK (num_nonnulls("groupId","privateChatId")=1);
CREATE FUNCTION callzup_internal.validate_message_links() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
IF NOT EXISTS (SELECT 1 FROM public."User" u WHERE u.id=NEW."userId" AND u."companyId"=NEW."companyId") OR
(NEW."groupId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."Group" g WHERE g.id=NEW."groupId" AND g."companyId"=NEW."companyId")) OR
(NEW."privateChatId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."PrivateChat" c WHERE c.id=NEW."privateChatId" AND c."companyId"=NEW."companyId")) OR
(NEW."replyToId" IS NOT NULL AND (NEW."replyToId"=NEW.id OR NOT EXISTS (SELECT 1 FROM public."Message" m WHERE m.id=NEW."replyToId" AND m."companyId"=NEW."companyId" AND m."groupId" IS NOT DISTINCT FROM NEW."groupId" AND m."privateChatId" IS NOT DISTINCT FROM NEW."privateChatId"))) THEN
RAISE EXCEPTION 'Relacionamento de mensagem invalido' USING ERRCODE='23514';
END IF;
RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION callzup_internal.validate_message_links() FROM PUBLIC, anon, authenticated, callzup_app;
CREATE TRIGGER validate_message_links BEFORE INSERT OR UPDATE OF "companyId","userId","groupId","privateChatId","replyToId" ON public."Message" FOR EACH ROW EXECUTE FUNCTION callzup_internal.validate_message_links();
CREATE FUNCTION callzup_internal.validate_group_request_link() RETURNS trigger LANGUAGE plpgsql SECURITY DEFINER SET search_path='' AS $$
BEGIN
IF NEW."groupId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."Group" g WHERE g.id=NEW."groupId" AND g."companyId"=NEW."companyId") THEN
RAISE EXCEPTION 'Grupo de solicitacao invalido' USING ERRCODE='23514';
END IF;
RETURN NEW;
END $$;
REVOKE ALL ON FUNCTION callzup_internal.validate_group_request_link() FROM PUBLIC, anon, authenticated, callzup_app;
CREATE TRIGGER validate_group_request_link BEFORE INSERT OR UPDATE OF "groupId","companyId" ON public."GroupRequest" FOR EACH ROW EXECUTE FUNCTION callzup_internal.validate_group_request_link();
COMMIT;
