-- Application tables are accessed through the backend, not public API roles.
REVOKE ALL PRIVILEGES ON TABLE public."ChatRequest", public."Company", public."Department", public."Group", public."GroupMember", public."Message", public."MessageReaction", public."PrivateChat", public."PrivateChatMember", public."User" FROM PUBLIC, anon, authenticated;
