-- Reconcile previously deployed production RLS fixes.
ALTER POLICY callzup_private_chat_member_update ON public."PrivateChat"
USING ("companyId" = public.callzup_empresa_atual() AND public.callzup_participa_chat_privado(id))
WITH CHECK ("companyId" = public.callzup_empresa_atual() AND public.callzup_participa_chat_privado(id));
DROP POLICY IF EXISTS callzup_message_admin_group_read ON public."Message";
CREATE POLICY callzup_message_admin_group_read ON public."Message" FOR SELECT TO callzup_app
USING ("companyId" = public.callzup_empresa_atual() AND "groupId" IS NOT NULL AND "privateChatId" IS NULL
AND public.callzup_admin_ativo() AND EXISTS (SELECT 1 FROM public."Group" g WHERE g.id = "Message"."groupId" AND g."companyId" = public.callzup_empresa_atual() AND g.status = 'ACTIVE'));
