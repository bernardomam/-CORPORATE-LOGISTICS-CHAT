CREATE TABLE IF NOT EXISTS public."ChatRequestEmailLimit" (
 "companyId" uuid NOT NULL REFERENCES public."Company"(id),
 "requesterId" uuid NOT NULL REFERENCES public."User"(id),
 "requestedUserId" uuid NOT NULL REFERENCES public."User"(id),
 "sentAt" timestamptz,
 "leaseUntil" timestamptz,
 "attemptId" uuid,
 PRIMARY KEY ("companyId","requesterId","requestedUserId"),
 CHECK ("requesterId" <> "requestedUserId")
);
ALTER TABLE public."ChatRequestEmailLimit" ENABLE ROW LEVEL SECURITY;
REVOKE ALL ON public."ChatRequestEmailLimit" FROM PUBLIC, anon, authenticated;
GRANT SELECT, INSERT, UPDATE ON public."ChatRequestEmailLimit" TO callzup_app;
CREATE POLICY chat_email_owner ON public."ChatRequestEmailLimit" TO callzup_app
USING ("companyId" = public.callzup_empresa_atual() AND "requesterId" = public.callzup_usuario_atual() AND public.callzup_contexto_ativo())
WITH CHECK ("companyId" = public.callzup_empresa_atual() AND "requesterId" = public.callzup_usuario_atual() AND public.callzup_contexto_ativo() AND EXISTS (SELECT 1 FROM public."User" u WHERE u.id = "requestedUserId" AND u."companyId" = "ChatRequestEmailLimit"."companyId" AND u.status = 'ACTIVE'));
