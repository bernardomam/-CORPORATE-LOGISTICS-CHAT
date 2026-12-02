-- Test-only security snapshot from callzup-testes; apply after prisma db push.
SET check_function_bodies = false;
CREATE SCHEMA IF NOT EXISTS callzup_internal;
CREATE OR REPLACE FUNCTION callzup_internal.normalize_message_receipt()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
 NEW."deliveredAt" := COALESCE(OLD."deliveredAt", CASE WHEN NEW."deliveredAt" IS NOT NULL OR NEW."readAt" IS NOT NULL THEN statement_timestamp() END);
 NEW."readAt" := COALESCE(OLD."readAt", CASE WHEN NEW."readAt" IS NOT NULL THEN statement_timestamp() END);
 RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION callzup_internal.snapshot_message_recipients()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
 INSERT INTO public."MessageReceipt" ("messageId","userId")
 SELECT NEW.id, u.id FROM public."User" u
 WHERE u."companyId"=NEW."companyId" AND u.status='ACTIVE' AND u.id<>NEW."userId"
 AND (EXISTS (SELECT 1 FROM public."GroupMember" g WHERE g."groupId"=NEW."groupId" AND g."userId"=u.id AND g."leftAt" IS NULL)
 OR EXISTS (SELECT 1 FROM public."PrivateChatMember" p WHERE p."privateChatId"=NEW."privateChatId" AND p."userId"=u.id))
 ON CONFLICT DO NOTHING;
 RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION callzup_internal.validate_group_request_link()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
IF NEW."groupId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."Group" g WHERE g.id=NEW."groupId" AND g."companyId"=NEW."companyId") THEN
RAISE EXCEPTION 'Grupo de solicitacao invalido' USING ERRCODE='23514';
END IF;
RETURN NEW;
END $function$
;
CREATE OR REPLACE FUNCTION callzup_internal.validate_message_links()
 RETURNS trigger
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
BEGIN
IF NOT EXISTS (SELECT 1 FROM public."User" u WHERE u.id=NEW."userId" AND u."companyId"=NEW."companyId") OR
(NEW."groupId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."Group" g WHERE g.id=NEW."groupId" AND g."companyId"=NEW."companyId")) OR
(NEW."privateChatId" IS NOT NULL AND NOT EXISTS (SELECT 1 FROM public."PrivateChat" c WHERE c.id=NEW."privateChatId" AND c."companyId"=NEW."companyId")) OR
(NEW."replyToId" IS NOT NULL AND (NEW."replyToId"=NEW.id OR NOT EXISTS (SELECT 1 FROM public."Message" m WHERE m.id=NEW."replyToId" AND m."companyId"=NEW."companyId" AND m."groupId" IS NOT DISTINCT FROM NEW."groupId" AND m."privateChatId" IS NOT DISTINCT FROM NEW."privateChatId"))) THEN
RAISE EXCEPTION 'Relacionamento de mensagem invalido' USING ERRCODE='23514';
END IF;
RETURN NEW;
END $function$
;
CREATE OR REPLACE FUNCTION public.callzup_admin_ativo()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT public.callzup_contexto_ativo()
    AND EXISTS (
        SELECT 1
        FROM public."User" u
        WHERE u.id::text =
            current_setting('app.user_id', true)
          AND u."companyId"::text =
            current_setting('app.company_id', true)
          AND u.role = 'IT_ADMIN'
          AND u.status = 'ACTIVE'
    );
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_contexto_ativo()
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT EXISTS (
        SELECT 1
        FROM public."User" u
        JOIN public."Company" c
          ON c.id = u."companyId"
        WHERE u.id::text =
            current_setting('app.user_id', true)
          AND u."companyId"::text =
            current_setting('app.company_id', true)
          AND u.status = 'ACTIVE'
          AND c.status = 'ACTIVE'
    );
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_empresa_atual()
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT NULLIF(
        current_setting('app.company_id', true),
        ''
    )::uuid;
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_participa_chat_privado(p_chat_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
    SELECT EXISTS (
        SELECT 1
        FROM public."PrivateChat" pc
        JOIN public."PrivateChatMember" pcm
          ON pcm."privateChatId" = pc.id
        WHERE pc.id = p_chat_id
          AND pc."companyId" = public.callzup_empresa_atual()
          AND pcm."userId" = public.callzup_usuario_atual()
    );
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_pode_ver_grupo(p_group_id uuid)
 RETURNS boolean
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$ SELECT EXISTS (SELECT 1 FROM public."Group" g JOIN public."User" u ON u.id=public.callzup_usuario_atual() AND u."companyId"=g."companyId" AND u.status='ACTIVE' WHERE g.id=p_group_id AND g."companyId"=public.callzup_empresa_atual() AND (u.role='IT_ADMIN' OR EXISTS (SELECT 1 FROM public."GroupMember" gm WHERE gm."groupId"=g.id AND gm."userId"=u.id AND gm."leftAt" IS NULL))) $function$
;
CREATE OR REPLACE FUNCTION public.callzup_proteger_chat_privado()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
    IF current_user = 'callzup_app' THEN

        IF NOT public.callzup_contexto_ativo() THEN
            RAISE EXCEPTION 'Contexto nao autorizado'
                USING ERRCODE = '42501';
        END IF;

        IF (
            NEW.status IS DISTINCT FROM OLD.status
            OR NEW."pairKey" IS DISTINCT FROM OLD."pairKey"
        ) AND NOT public.callzup_admin_ativo() THEN

            RAISE EXCEPTION 'Alteracao exclusiva da TI'
                USING ERRCODE = '42501';

        END IF;

    END IF;

    RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_proteger_pairkey_chat()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
    IF NEW."pairKey" IS DISTINCT FROM OLD."pairKey" THEN
        IF NOT EXISTS (
            SELECT 1
            FROM public."User" u
            WHERE u.id = public.callzup_usuario_atual()
              AND u."companyId" = OLD."companyId"
              AND u.role = 'IT_ADMIN'
              AND u.status = 'ACTIVE'
        ) THEN
            RAISE EXCEPTION
                'Somente administradores de TI podem alterar pairKey'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_proteger_status_chat()
 RETURNS trigger
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
BEGIN
    IF NEW.status IS DISTINCT FROM OLD.status THEN
        IF NOT EXISTS (
            SELECT 1
            FROM public."User" u
            WHERE u.id = public.callzup_usuario_atual()
              AND u."companyId" = OLD."companyId"
              AND u.role = 'IT_ADMIN'
              AND u.status = 'ACTIVE'
        ) THEN
            RAISE EXCEPTION 'Somente administradores de TI podem alterar o status da conversa'
                USING ERRCODE = '42501';
        END IF;
    END IF;

    RETURN NEW;
END;
$function$
;
CREATE OR REPLACE FUNCTION public.callzup_usuario_atual()
 RETURNS uuid
 LANGUAGE sql
 STABLE
 SET search_path TO ''
AS $function$
    SELECT NULLIF(
        current_setting('app.user_id', true),
        ''
    )::uuid;
$function$
;
ALTER TABLE public."AuthAttempt" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."AuthSession" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."ChatRequest" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Company" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Department" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Group" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."GroupMember" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."GroupRequest" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."Message" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."MessageReaction" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."MessageReceipt" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."PrivateChat" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."PrivateChatMember" ENABLE ROW LEVEL SECURITY;
ALTER TABLE public."User" ENABLE ROW LEVEL SECURITY;
CREATE POLICY callzup_chat_request_insert ON public."ChatRequest" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("companyId" = callzup_empresa_atual()) AND ("requesterId" = callzup_usuario_atual()) AND ("requestedUserId" <> callzup_usuario_atual()) AND (status = 'PENDING'::"ChatRequestStatus") AND ("reviewedById" IS NULL) AND ("reviewedAt" IS NULL) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = "ChatRequest"."requestedUserId") AND (u."companyId" = callzup_empresa_atual()) AND (u.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_chat_request_select ON public."ChatRequest" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (callzup_usuario_atual() IS NOT NULL) AND (("requesterId" = callzup_usuario_atual()) OR ("requestedUserId" = callzup_usuario_atual()) OR (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus")))))));
CREATE POLICY callzup_chat_request_update ON public."ChatRequest" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (status = 'PENDING'::"ChatRequestStatus") AND ("requesterId" <> callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK ((("companyId" = callzup_empresa_atual()) AND (status = ANY (ARRAY['APPROVED'::"ChatRequestStatus", 'REJECTED'::"ChatRequestStatus"])) AND ("reviewedById" = callzup_usuario_atual()) AND ("reviewedAt" IS NOT NULL)));
CREATE POLICY callzup_company_select ON public."Company" AS PERMISSIVE FOR SELECT TO callzup_app USING (((id = callzup_empresa_atual()) AND (callzup_usuario_atual() IS NOT NULL)));
CREATE POLICY callzup_company_update ON public."Company" AS PERMISSIVE FOR UPDATE TO callzup_app USING (((id = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = callzup_empresa_atual()) AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK (((id = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = callzup_empresa_atual()) AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_contexto_ativo ON public."ChatRequest" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."Company" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."Department" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."Group" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."GroupMember" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."GroupRequest" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."Message" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."MessageReaction" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."PrivateChat" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."PrivateChatMember" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_contexto_ativo ON public."User" AS RESTRICTIVE FOR ALL TO callzup_app USING (callzup_contexto_ativo()) WITH CHECK (callzup_contexto_ativo());
CREATE POLICY callzup_department_insert ON public."Department" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = "Department"."companyId") AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "Company" c
  WHERE ((c.id = "Department"."companyId") AND (c.status = 'ACTIVE'::"CompanyStatus")))) AND ((char_length(btrim(name)) >= 1) AND (char_length(btrim(name)) <= 150))));
CREATE POLICY callzup_department_select ON public."Department" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (callzup_usuario_atual() IS NOT NULL)));
CREATE POLICY callzup_department_update ON public."Department" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = "Department"."companyId") AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "Company" c
  WHERE ((c.id = "Department"."companyId") AND (c.status = 'ACTIVE'::"CompanyStatus")))))) WITH CHECK ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = "Department"."companyId") AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "Company" c
  WHERE ((c.id = "Department"."companyId") AND (c.status = 'ACTIVE'::"CompanyStatus")))) AND ((char_length(btrim(name)) >= 1) AND (char_length(btrim(name)) <= 150))));
CREATE POLICY callzup_group_insert ON public."Group" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = callzup_empresa_atual()) AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_group_member_insert ON public."GroupMember" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK (((EXISTS ( SELECT 1
   FROM ("Group" g
     JOIN "User" u ON ((u.id = "GroupMember"."userId")))
  WHERE ((g.id = "GroupMember"."groupId") AND (g."companyId" = callzup_empresa_atual()) AND (g.status = 'ACTIVE'::"GroupStatus") AND (u."companyId" = g."companyId") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_group_member_select ON public."GroupMember" AS PERMISSIVE FOR SELECT TO callzup_app USING (callzup_pode_ver_grupo("groupId"));
CREATE POLICY callzup_group_member_update ON public."GroupMember" AS PERMISSIVE FOR UPDATE TO callzup_app USING (((EXISTS ( SELECT 1
   FROM "Group" g
  WHERE ((g.id = "GroupMember"."groupId") AND (g."companyId" = callzup_empresa_atual())))) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK (((EXISTS ( SELECT 1
   FROM "Group" g
  WHERE ((g.id = "GroupMember"."groupId") AND (g."companyId" = callzup_empresa_atual())))) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_group_select ON public."Group" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (callzup_admin_ativo() OR callzup_pode_ver_grupo(id))));
CREATE POLICY callzup_group_update ON public."Group" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = callzup_empresa_atual()) AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = callzup_usuario_atual()) AND (u."companyId" = callzup_empresa_atual()) AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_message_admin_group_read ON public."Message" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND ("groupId" IS NOT NULL) AND ("privateChatId" IS NULL) AND callzup_admin_ativo() AND (EXISTS ( SELECT 1
   FROM "Group" g
  WHERE ((g.id = "Message"."groupId") AND (g."companyId" = callzup_empresa_atual()) AND (g.status = 'ACTIVE'::"GroupStatus"))))));
CREATE POLICY callzup_message_insert ON public."Message" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("companyId" = callzup_empresa_atual()) AND ("userId" = callzup_usuario_atual()) AND ((("groupId" IS NOT NULL) AND ("privateChatId" IS NULL) AND (EXISTS ( SELECT 1
   FROM ("Group" g
     JOIN "GroupMember" gm ON ((gm."groupId" = g.id)))
  WHERE ((g.id = "Message"."groupId") AND (g."companyId" = callzup_empresa_atual()) AND (g.status = 'ACTIVE'::"GroupStatus") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL))))) OR (("privateChatId" IS NOT NULL) AND ("groupId" IS NULL) AND (EXISTS ( SELECT 1
   FROM ("PrivateChat" pc
     JOIN "PrivateChatMember" pcm ON ((pcm."privateChatId" = pc.id)))
  WHERE ((pc.id = "Message"."privateChatId") AND (pc."companyId" = callzup_empresa_atual()) AND (pc.status = 'ACTIVE'::"PrivateChatStatus") AND (pcm."userId" = callzup_usuario_atual()))))))));
CREATE POLICY callzup_message_reaction_delete ON public."MessageReaction" AS PERMISSIVE FOR DELETE TO callzup_app USING ((("userId" = callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReaction"."messageId") AND ((m."groupId" IS NULL) OR (EXISTS ( SELECT 1
           FROM "GroupMember" gm
          WHERE ((gm."groupId" = m."groupId") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL))))))))));
CREATE POLICY callzup_message_reaction_insert ON public."MessageReaction" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("userId" = callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReaction"."messageId") AND ((m."groupId" IS NULL) OR (EXISTS ( SELECT 1
           FROM "GroupMember" gm
          WHERE ((gm."groupId" = m."groupId") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL))))))))));
CREATE POLICY callzup_message_reaction_select ON public."MessageReaction" AS PERMISSIVE FOR SELECT TO callzup_app USING ((EXISTS ( SELECT 1
   FROM "Message" m
  WHERE (m.id = "MessageReaction"."messageId"))));
CREATE POLICY callzup_message_reaction_update ON public."MessageReaction" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("userId" = callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReaction"."messageId") AND ((m."groupId" IS NULL) OR (EXISTS ( SELECT 1
           FROM "GroupMember" gm
          WHERE ((gm."groupId" = m."groupId") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL)))))))))) WITH CHECK ((("userId" = callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReaction"."messageId") AND ((m."groupId" IS NULL) OR (EXISTS ( SELECT 1
           FROM "GroupMember" gm
          WHERE ((gm."groupId" = m."groupId") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL))))))))));
CREATE POLICY callzup_message_select ON public."Message" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND ((("groupId" IS NOT NULL) AND (EXISTS ( SELECT 1
   FROM "GroupMember" gm
  WHERE ((gm."groupId" = "Message"."groupId") AND (gm."userId" = callzup_usuario_atual()) AND (gm."leftAt" IS NULL))))) OR (("privateChatId" IS NOT NULL) AND (EXISTS ( SELECT 1
   FROM "PrivateChatMember" pcm
  WHERE ((pcm."privateChatId" = "Message"."privateChatId") AND (pcm."userId" = callzup_usuario_atual()))))))));
CREATE POLICY callzup_message_update ON public."Message" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("userId" = callzup_usuario_atual()) AND ("companyId" = callzup_empresa_atual()))) WITH CHECK ((("userId" = callzup_usuario_atual()) AND ("companyId" = callzup_empresa_atual())));
CREATE POLICY callzup_private_chat_insert ON public."PrivateChat" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((("companyId" = callzup_empresa_atual()) AND ("createdById" = callzup_usuario_atual()) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_private_chat_member_insert ON public."PrivateChatMember" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK (((EXISTS ( SELECT 1
   FROM ("PrivateChat" pc
     JOIN "User" u ON ((u.id = "PrivateChatMember"."userId")))
  WHERE ((pc.id = "PrivateChatMember"."privateChatId") AND (pc."companyId" = callzup_empresa_atual()) AND (u."companyId" = pc."companyId") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_private_chat_member_self_select ON public."PrivateChatMember" AS PERMISSIVE FOR SELECT TO callzup_app USING ((callzup_participa_chat_privado("privateChatId") OR (EXISTS ( SELECT 1
   FROM ("PrivateChat" pc
     JOIN "User" admin ON ((admin.id = callzup_usuario_atual())))
  WHERE ((pc.id = "PrivateChatMember"."privateChatId") AND (pc."companyId" = callzup_empresa_atual()) AND (admin."companyId" = pc."companyId") AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus"))))));
CREATE POLICY callzup_private_chat_member_update ON public."PrivateChat" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND callzup_participa_chat_privado(id))) WITH CHECK ((("companyId" = callzup_empresa_atual()) AND callzup_participa_chat_privado(id)));
CREATE POLICY callzup_private_chat_select ON public."PrivateChat" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (callzup_participa_chat_privado(id) OR (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus")))))));
CREATE POLICY callzup_private_chat_update ON public."PrivateChat" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (EXISTS ( SELECT 1
   FROM "User" admin
  WHERE ((admin.id = callzup_usuario_atual()) AND (admin."companyId" = callzup_empresa_atual()) AND (admin.role = 'IT_ADMIN'::"UserRole") AND (admin.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK (("companyId" = callzup_empresa_atual()));
CREATE POLICY callzup_user_insert ON public."User" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK ((callzup_admin_ativo() AND ("companyId" = callzup_empresa_atual()) AND (status = 'ACTIVE'::"UserStatus") AND (("departmentId" IS NULL) OR (EXISTS ( SELECT 1
   FROM "Department" d
  WHERE ((d.id = "User"."departmentId") AND (d."companyId" = "User"."companyId")))))));
CREATE POLICY callzup_user_select ON public."User" AS PERMISSIVE FOR SELECT TO callzup_app USING ((("companyId" = callzup_empresa_atual()) AND (callzup_usuario_atual() IS NOT NULL)));
CREATE POLICY callzup_user_update ON public."User" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((callzup_admin_ativo() AND ("companyId" = callzup_empresa_atual()))) WITH CHECK ((callzup_admin_ativo() AND ("companyId" = callzup_empresa_atual()) AND ((id <> callzup_usuario_atual()) OR ((role = 'IT_ADMIN'::"UserRole") AND (status = 'ACTIVE'::"UserStatus"))) AND (("departmentId" IS NULL) OR (EXISTS ( SELECT 1
   FROM "Department" d
  WHERE ((d.id = "User"."departmentId") AND (d."companyId" = "User"."companyId")))))));
CREATE POLICY group_request_insert ON public."GroupRequest" AS PERMISSIVE FOR INSERT TO callzup_app WITH CHECK (((("companyId")::text = current_setting('app.company_id'::text, true)) AND (("requesterId")::text = current_setting('app.user_id'::text, true)) AND (status = 'PENDING'::"ChatRequestStatus") AND ("reviewedById" IS NULL) AND ("groupId" IS NULL) AND ("reviewedAt" IS NULL) AND ((cardinality("memberIds") >= 1) AND (cardinality("memberIds") <= 500)) AND ("requesterId" = ANY ("memberIds")) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE ((u.id = "GroupRequest"."requesterId") AND (u."companyId" = "GroupRequest"."companyId") AND (u.status = 'ACTIVE'::"UserStatus")))) AND (EXISTS ( SELECT 1
   FROM "Company" c
  WHERE ((c.id = "GroupRequest"."companyId") AND (c.status = 'ACTIVE'::"CompanyStatus")))) AND (NOT (EXISTS ( SELECT 1
   FROM unnest("GroupRequest"."memberIds") m(id)
  WHERE (NOT (EXISTS ( SELECT 1
           FROM "User" u
          WHERE ((u.id = m.id) AND (u."companyId" = "GroupRequest"."companyId") AND (u.status = 'ACTIVE'::"UserStatus"))))))))));
CREATE POLICY group_request_select ON public."GroupRequest" AS PERMISSIVE FOR SELECT TO callzup_app USING (((("companyId")::text = current_setting('app.company_id'::text, true)) AND ((("requesterId")::text = current_setting('app.user_id'::text, true)) OR (EXISTS ( SELECT 1
   FROM "User" u
  WHERE (((u.id)::text = current_setting('app.user_id'::text, true)) AND (u."companyId" = "GroupRequest"."companyId") AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))))));
CREATE POLICY group_request_update ON public."GroupRequest" AS PERMISSIVE FOR UPDATE TO callzup_app USING (((("companyId")::text = current_setting('app.company_id'::text, true)) AND (status = 'PENDING'::"ChatRequestStatus") AND (("requesterId")::text <> current_setting('app.user_id'::text, true)) AND (EXISTS ( SELECT 1
   FROM "User" u
  WHERE (((u.id)::text = current_setting('app.user_id'::text, true)) AND (u."companyId" = "GroupRequest"."companyId") AND (u.role = 'IT_ADMIN'::"UserRole") AND (u.status = 'ACTIVE'::"UserStatus")))))) WITH CHECK (((("companyId")::text = current_setting('app.company_id'::text, true)) AND (("reviewedById")::text = current_setting('app.user_id'::text, true)) AND (status = ANY (ARRAY['APPROVED'::"ChatRequestStatus", 'REJECTED'::"ChatRequestStatus"]))));
CREATE POLICY receipt_select ON public."MessageReceipt" AS PERMISSIVE FOR SELECT TO callzup_app USING ((EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReceipt"."messageId") AND (m."companyId" = callzup_empresa_atual()) AND ((m."userId" = (NULLIF(current_setting('app.user_id'::text, true), ''::text))::uuid) OR ("MessageReceipt"."userId" = (NULLIF(current_setting('app.user_id'::text, true), ''::text))::uuid))))));
CREATE POLICY receipt_update ON public."MessageReceipt" AS PERMISSIVE FOR UPDATE TO callzup_app USING ((("userId" = (NULLIF(current_setting('app.user_id'::text, true), ''::text))::uuid) AND (EXISTS ( SELECT 1
   FROM "Message" m
  WHERE ((m.id = "MessageReceipt"."messageId") AND (m."companyId" = callzup_empresa_atual()) AND ((EXISTS ( SELECT 1
           FROM "GroupMember" g
          WHERE ((g."groupId" = m."groupId") AND (g."userId" = "MessageReceipt"."userId") AND (g."leftAt" IS NULL)))) OR (EXISTS ( SELECT 1
           FROM "PrivateChatMember" p
          WHERE ((p."privateChatId" = m."privateChatId") AND (p."userId" = "MessageReceipt"."userId")))))))))) WITH CHECK (("userId" = (NULLIF(current_setting('app.user_id'::text, true), ''::text))::uuid));
CREATE TRIGGER callzup_proteger_chat_privado BEFORE UPDATE ON public."PrivateChat" FOR EACH ROW EXECUTE FUNCTION callzup_proteger_chat_privado();
CREATE TRIGGER callzup_proteger_pairkey_chat_trigger BEFORE UPDATE OF "pairKey" ON public."PrivateChat" FOR EACH ROW EXECUTE FUNCTION callzup_proteger_pairkey_chat();
CREATE TRIGGER callzup_proteger_status_chat_trigger BEFORE UPDATE OF status ON public."PrivateChat" FOR EACH ROW EXECUTE FUNCTION callzup_proteger_status_chat();
CREATE TRIGGER normalize_message_receipt BEFORE UPDATE ON public."MessageReceipt" FOR EACH ROW EXECUTE FUNCTION callzup_internal.normalize_message_receipt();
CREATE TRIGGER snapshot_message_recipients AFTER INSERT ON public."Message" FOR EACH ROW EXECUTE FUNCTION callzup_internal.snapshot_message_recipients();
CREATE TRIGGER validate_group_request_link BEFORE INSERT OR UPDATE OF "groupId", "companyId" ON public."GroupRequest" FOR EACH ROW EXECUTE FUNCTION callzup_internal.validate_group_request_link();
CREATE TRIGGER validate_message_links BEFORE INSERT OR UPDATE OF "companyId", "userId", "groupId", "privateChatId", "replyToId" ON public."Message" FOR EACH ROW EXECUTE FUNCTION callzup_internal.validate_message_links();
ALTER TABLE "Message" ADD CONSTRAINT "Message_one_conversation_check" CHECK ((num_nonnulls("groupId", "privateChatId") = 1));
ALTER TABLE "MessageReceipt" ADD CONSTRAINT "MessageReceipt_check" CHECK ((("readAt" IS NULL) OR (("deliveredAt" IS NOT NULL) AND ("readAt" >= "deliveredAt"))));
GRANT DELETE ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ON TABLE public."Department" TO callzup_app;
GRANT INSERT ON TABLE public."Group" TO callzup_app;
GRANT INSERT ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ON TABLE public."Message" TO callzup_app;
GRANT INSERT ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT ON TABLE public."User" TO callzup_app;
GRANT SELECT ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ON TABLE public."Company" TO callzup_app;
GRANT SELECT ON TABLE public."Department" TO callzup_app;
GRANT SELECT ON TABLE public."Group" TO callzup_app;
GRANT SELECT ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ON TABLE public."Message" TO callzup_app;
GRANT SELECT ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT ON TABLE public."MessageReceipt" TO callzup_app;
GRANT SELECT ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."Department" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."Group" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ("companyId") ON TABLE public."User" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."Department" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."Group" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ("createdAt") ON TABLE public."User" TO callzup_app;
GRANT INSERT ("createdById") ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ("departmentId") ON TABLE public."User" TO callzup_app;
GRANT INSERT ("groupId") ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT ("groupId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("groupId") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("joinedAt") ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT ("joinedAt") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT ("leftAt") ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT ("memberIds") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("messageId") ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT ("pairKey") ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ("passwordHash") ON TABLE public."User" TO callzup_app;
GRANT INSERT ("privateChatId") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("privateChatId") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT ("replyToId") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("requestedUserId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("requesterId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("requesterId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("reviewedAt") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("reviewedAt") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("reviewedById") ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT ("reviewedById") ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT ("updatedAt") ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT ("updatedAt") ON TABLE public."User" TO callzup_app;
GRANT INSERT ("userId") ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT ("userId") ON TABLE public."Message" TO callzup_app;
GRANT INSERT ("userId") ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT ("userId") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT (content) ON TABLE public."Message" TO callzup_app;
GRANT INSERT (email) ON TABLE public."User" TO callzup_app;
GRANT INSERT (emoji) ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT (id) ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT (id) ON TABLE public."Department" TO callzup_app;
GRANT INSERT (id) ON TABLE public."Group" TO callzup_app;
GRANT INSERT (id) ON TABLE public."GroupMember" TO callzup_app;
GRANT INSERT (id) ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT (id) ON TABLE public."Message" TO callzup_app;
GRANT INSERT (id) ON TABLE public."MessageReaction" TO callzup_app;
GRANT INSERT (id) ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT (id) ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT INSERT (id) ON TABLE public."User" TO callzup_app;
GRANT INSERT (name) ON TABLE public."Department" TO callzup_app;
GRANT INSERT (name) ON TABLE public."Group" TO callzup_app;
GRANT INSERT (name) ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT (name) ON TABLE public."User" TO callzup_app;
GRANT INSERT (role) ON TABLE public."User" TO callzup_app;
GRANT INSERT (status) ON TABLE public."ChatRequest" TO callzup_app;
GRANT INSERT (status) ON TABLE public."Group" TO callzup_app;
GRANT INSERT (status) ON TABLE public."GroupRequest" TO callzup_app;
GRANT INSERT (status) ON TABLE public."PrivateChat" TO callzup_app;
GRANT INSERT (status) ON TABLE public."User" TO callzup_app;
GRANT INSERT (type) ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."Department" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."Group" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ("companyId") ON TABLE public."User" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."Company" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."Department" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."Group" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ("createdAt") ON TABLE public."User" TO callzup_app;
GRANT SELECT ("createdById") ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ("deliveredAt") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT SELECT ("departmentId") ON TABLE public."User" TO callzup_app;
GRANT SELECT ("groupId") ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT ("groupId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("groupId") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("joinedAt") ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT ("joinedAt") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT SELECT ("leftAt") ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT ("memberIds") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("messageId") ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT ("messageId") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT SELECT ("pairKey") ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ("privateChatId") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("privateChatId") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT SELECT ("readAt") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT SELECT ("replyToId") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("requestedUserId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("requesterId") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("requesterId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("reviewedAt") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("reviewedAt") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("reviewedById") ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT ("reviewedById") ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT ("updatedAt") ON TABLE public."Company" TO callzup_app;
GRANT SELECT ("updatedAt") ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT ("updatedAt") ON TABLE public."User" TO callzup_app;
GRANT SELECT ("userId") ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT ("userId") ON TABLE public."Message" TO callzup_app;
GRANT SELECT ("userId") ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT ("userId") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT SELECT ("userId") ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT SELECT (content) ON TABLE public."Message" TO callzup_app;
GRANT SELECT (email) ON TABLE public."User" TO callzup_app;
GRANT SELECT (emoji) ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT (id) ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT (id) ON TABLE public."Company" TO callzup_app;
GRANT SELECT (id) ON TABLE public."Department" TO callzup_app;
GRANT SELECT (id) ON TABLE public."Group" TO callzup_app;
GRANT SELECT (id) ON TABLE public."GroupMember" TO callzup_app;
GRANT SELECT (id) ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT (id) ON TABLE public."Message" TO callzup_app;
GRANT SELECT (id) ON TABLE public."MessageReaction" TO callzup_app;
GRANT SELECT (id) ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT (id) ON TABLE public."PrivateChatMember" TO callzup_app;
GRANT SELECT (id) ON TABLE public."User" TO callzup_app;
GRANT SELECT (name) ON TABLE public."Company" TO callzup_app;
GRANT SELECT (name) ON TABLE public."Department" TO callzup_app;
GRANT SELECT (name) ON TABLE public."Group" TO callzup_app;
GRANT SELECT (name) ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT (name) ON TABLE public."User" TO callzup_app;
GRANT SELECT (role) ON TABLE public."User" TO callzup_app;
GRANT SELECT (status) ON TABLE public."ChatRequest" TO callzup_app;
GRANT SELECT (status) ON TABLE public."Company" TO callzup_app;
GRANT SELECT (status) ON TABLE public."Group" TO callzup_app;
GRANT SELECT (status) ON TABLE public."GroupRequest" TO callzup_app;
GRANT SELECT (status) ON TABLE public."PrivateChat" TO callzup_app;
GRANT SELECT (status) ON TABLE public."User" TO callzup_app;
GRANT SELECT (type) ON TABLE public."Message" TO callzup_app;
GRANT UPDATE ("deliveredAt") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT UPDATE ("departmentId") ON TABLE public."User" TO callzup_app;
GRANT UPDATE ("groupId") ON TABLE public."GroupRequest" TO callzup_app;
GRANT UPDATE ("leftAt") ON TABLE public."GroupMember" TO callzup_app;
GRANT UPDATE ("pairKey") ON TABLE public."PrivateChat" TO callzup_app;
GRANT UPDATE ("readAt") ON TABLE public."MessageReceipt" TO callzup_app;
GRANT UPDATE ("reviewedAt") ON TABLE public."ChatRequest" TO callzup_app;
GRANT UPDATE ("reviewedAt") ON TABLE public."GroupRequest" TO callzup_app;
GRANT UPDATE ("reviewedById") ON TABLE public."ChatRequest" TO callzup_app;
GRANT UPDATE ("reviewedById") ON TABLE public."GroupRequest" TO callzup_app;
GRANT UPDATE ("updatedAt") ON TABLE public."Company" TO callzup_app;
GRANT UPDATE ("updatedAt") ON TABLE public."PrivateChat" TO callzup_app;
GRANT UPDATE ("updatedAt") ON TABLE public."User" TO callzup_app;
GRANT UPDATE (content) ON TABLE public."Message" TO callzup_app;
GRANT UPDATE (email) ON TABLE public."User" TO callzup_app;
GRANT UPDATE (emoji) ON TABLE public."MessageReaction" TO callzup_app;
GRANT UPDATE (name) ON TABLE public."Company" TO callzup_app;
GRANT UPDATE (name) ON TABLE public."Department" TO callzup_app;
GRANT UPDATE (name) ON TABLE public."Group" TO callzup_app;
GRANT UPDATE (name) ON TABLE public."User" TO callzup_app;
GRANT UPDATE (role) ON TABLE public."User" TO callzup_app;
GRANT UPDATE (status) ON TABLE public."ChatRequest" TO callzup_app;
GRANT UPDATE (status) ON TABLE public."Group" TO callzup_app;
GRANT UPDATE (status) ON TABLE public."GroupRequest" TO callzup_app;
GRANT UPDATE (status) ON TABLE public."PrivateChat" TO callzup_app;
GRANT UPDATE (status) ON TABLE public."User" TO callzup_app;
GRANT USAGE ON SCHEMA public TO callzup_app;
REVOKE ALL ON SCHEMA callzup_internal FROM PUBLIC;
REVOKE ALL ON ALL FUNCTIONS IN SCHEMA callzup_internal FROM PUBLIC;
