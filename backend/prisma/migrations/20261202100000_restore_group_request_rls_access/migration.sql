-- Restore least-privilege group request access required by the RLS service.
GRANT SELECT, INSERT ON public."GroupRequest" TO callzup_app;
GRANT UPDATE (status,"reviewedById","reviewedAt","groupId") ON public."GroupRequest" TO callzup_app;
