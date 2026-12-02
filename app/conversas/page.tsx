
"use client";

import { useCallback, useEffect, useRef, useState } from "react";
import Link from "next/link";
import ChatCliente from "../chat/[id]/ChatCliente";
import AvatarContato from "../comp/AvatarContato";
import BarraInferior from "../comp/BarraInferior";
import { useAuth } from "../contextos/AuthContext";
import { api } from "../lib/api";

type UltimaMensagem = {
  content?: string;
  type?: string;
  userId?: string;
  createdAt?: string;
  sender?: { name?: string };
};

function horarioUltimaMensagem(data?: string) {
  if (!data) return "";
  const instante = new Date(data);
  if (Number.isNaN(instante.getTime())) return "";
  const fuso = "America/Sao_Paulo";
  const dia = new Intl.DateTimeFormat("pt-BR", { timeZone: fuso });
  if (dia.format(instante) === dia.format(new Date())) {
    return new Intl.DateTimeFormat("pt-BR", { timeZone: fuso, hour: "2-digit", minute: "2-digit", hourCycle: "h23" }).format(instante);
  }
  return dia.format(instante);
}

function previaMensagem(mensagem?: UltimaMensagem) {
  if (!mensagem) return "Nenhuma mensagem";
  if (mensagem.type === "IMAGE") return "📷 Foto";
  if (mensagem.type === "FILE") return "📎 Documento PDF";
  return mensagem.content || "Mensagem";
}

function compararAtividade(a: { ultima?: UltimaMensagem }, b: { ultima?: UltimaMensagem }) {
  return (Date.parse(b.ultima?.createdAt || "") || 0) - (Date.parse(a.ultima?.createdAt || "") || 0);
}

type Participante = {
  id: string;
  nome: string;
  foto?: string;
  cargo?: string;
  setor?: string;
  role?: "USER" | "IT_ADMIN";
};

type Membro = {
  userId?: string;
  user?: {
    id: string;
    name: string;
    role: "USER" | "IT_ADMIN";
    avatarUrl?: string | null;
    jobTitle?: string | null;
    department?: {
      name?: string;
    } | null;
  };
};

type ConversaBackend = {
  id: string | number;
  members?: Membro[];
  unreadCount?: number;
  messages?: UltimaMensagem[];
};

type RespostaConversas = {
  sucesso?: boolean;
  mensagem?: string;
  conversas?: ConversaBackend[];
};

type Conversa = {
  id: string;
  participante: Participante;
  tipo: "privada" | "grupo";
  participantes?: Participante[];
  unreadCount: number;
  ultima?: UltimaMensagem;
};

export default function ConversasPage() {
  const { usuario, token } = useAuth();

  const [busca, setBusca] = useState("");
  const [filtro, setFiltro] = useState<"Todas" | "Não lidas" | "Grupos" | "Privadas">("Todas");
  const requisicao = useRef(0);
  const ocupada = useRef(false);
  const [conversas, setConversas] = useState<Conversa[]>([]);
  const [conversaSelecionada, setConversaSelecionada] = useState<string | null>(null);
  const [carregando, setCarregando] = useState(true);
  const [erro, setErro] = useState("");

  const carregarConversas = useCallback(async () => {
    if (!token || !usuario?.id) {
      setConversas([]);
      setCarregando(false);
      return;
    }

    if (ocupada.current) return;
    ocupada.current = true;
    const seq = ++requisicao.current;
    try {
      setErro("");

      const [privadas, grupos] = await Promise.all([
        api("/api/private-chats", { method: "GET", token }),
        api("/api/my-groups", { method: "GET", token }),
      ]);
      const dados = privadas as RespostaConversas | ConversaBackend[];
      const respostaGrupos = grupos as { sucesso?: boolean; grupos?: { id: string; name: string; unreadCount?: number; messages?: UltimaMensagem[]; members?: { user: { id: string; name: string } }[] }[] };
      if (respostaGrupos.sucesso === false || !Array.isArray(respostaGrupos.grupos)) throw new Error("Não foi possível carregar os grupos.");

      if (!Array.isArray(dados) && dados?.sucesso === false) {
        throw new Error(
          dados.mensagem || "Não foi possível carregar as conversas."
        );
      }

      const lista = Array.isArray(dados) ? dados : dados.conversas;

      if (!Array.isArray(lista)) {
        throw new Error("O servidor retornou uma resposta inesperada.");
      }

      const conversasFormatadas: Conversa[] = lista
        .map((conversa): Conversa | null => {
          const membros = Array.isArray(conversa.members)
            ? conversa.members
            : [];

          const outroMembro = membros.find(
            (membro) =>
              membro.user?.id &&
              membro.user.id !== usuario.id
          );

          if (!outroMembro?.user) {
            return null;
          }

          return {
            id: String(conversa.id),
            tipo: "privada",
            unreadCount: conversa.unreadCount ?? 0,
            ultima: conversa.messages?.[0],
            participante: {
  id: outroMembro.user.id,
  nome: outroMembro.user.name,
  foto: outroMembro.user.avatarUrl ?? undefined,
  cargo: outroMembro.user.jobTitle ?? undefined,
  setor: outroMembro.user.department?.name ?? undefined,
  role: outroMembro.user.role,
},
          };
        })
        .filter(
          (conversa): conversa is Conversa =>
            conversa !== null
        );

      conversasFormatadas.push(...respostaGrupos.grupos.map((g): Conversa => ({
        id: String(g.id), tipo: "grupo", unreadCount: g.unreadCount ?? 0, ultima: g.messages?.[0],
        participante: { id: String(g.id), nome: g.name },
        participantes: (g.members ?? []).map(m => ({ id: m.user.id, nome: m.user.name })),
      })));
      if (seq !== requisicao.current) return;
      setConversas(conversasFormatadas.sort(compararAtividade));

      setConversaSelecionada((selecionada) =>
        selecionada &&
        conversasFormatadas.some((c) => c.id === selecionada)
          ? selecionada
          : null
      );
    } catch (error) {
      if (seq !== requisicao.current) return;
      setErro(
        error instanceof Error
          ? error.message
          : "Erro ao carregar as conversas."
      );
    } finally {
      if (seq === requisicao.current) { ocupada.current = false; setCarregando(false); }
    }
  }, [token, usuario?.id]);

  useEffect(() => {
    setConversas([]);
    setConversaSelecionada(null);
    setCarregando(true);
    carregarConversas();
    const atualizar = () => { if (document.visibilityState === "visible") void carregarConversas(); };
    const timer = window.setInterval(atualizar, 4000);
    window.addEventListener("focus", atualizar);
    document.addEventListener("visibilitychange", atualizar);
    return () => { ++requisicao.current; ocupada.current = false; window.clearInterval(timer); window.removeEventListener("focus", atualizar); document.removeEventListener("visibilitychange", atualizar); };
  }, [carregarConversas]);

  const lista = conversas.filter((conversa) =>
    (filtro === "Todas" || (filtro === "Não lidas" && conversa.unreadCount > 0) || (filtro === "Grupos" && conversa.tipo === "grupo") || (filtro === "Privadas" && conversa.tipo === "privada")) && conversa.participante.nome
      .toLowerCase()
      .includes(busca.toLowerCase())
  );

  const conversaAtual = conversas.find(
    (conversa) => conversa.id === conversaSelecionada
  );

  return (
    <main className="min-h-screen bg-slate-50 md:pl-56">
      <div className="flex min-h-screen w-full pb-20 md:h-screen md:pb-0">
        <section className="w-full border-r border-slate-200 bg-white md:h-full md:w-[380px] md:shrink-0">
          <header className="border-b border-slate-100 px-5 pb-5 pt-7">
            <div className="flex items-center justify-between gap-3">
              <div>
                <h1 className="text-2xl font-extrabold text-slate-800">
                  Conversas
                </h1>

                <p className="mt-1 text-sm text-slate-400">
                  Grupos e conversas privadas
                </p>
              </div>

              <button
                type="button"
                onClick={carregarConversas}
                disabled={carregando}
                title="Atualizar conversas"
                aria-label="Atualizar conversas"
                className="flex h-10 w-10 shrink-0 items-center justify-center rounded-xl border border-slate-200 text-slate-500 transition hover:bg-indigo-50 hover:text-indigo-600 disabled:opacity-40"
              >
                <svg
                  width="19"
                  height="19"
                  viewBox="0 0 24 24"
                  fill="none"
                  stroke="currentColor"
                  strokeWidth="2"
                  strokeLinecap="round"
                  strokeLinejoin="round"
                  className={carregando ? "animate-spin" : ""}
                >
                  <path d="M20 7v5h-5" />
                  <path d="M4 17v-5h5" />
                  <path d="M5.6 9a7 7 0 0 1 11.5-2L20 12" />
                  <path d="M4 12l2.9 5a7 7 0 0 0 11.5-2" />
                </svg>
              </button>
            </div>

            <label className="mt-5 flex items-center gap-2 rounded-xl bg-slate-100 px-3 py-3 transition focus-within:ring-2 focus-within:ring-indigo-200">
              <svg
                width="18"
                height="18"
                viewBox="0 0 24 24"
                fill="none"
                stroke="currentColor"
                strokeWidth="2"
              >
                <circle cx="11" cy="11" r="7" />
                <path d="m20 20-3.5-3.5" />
              </svg>

              <input
                value={busca}
                onChange={(e) => setBusca(e.target.value)}
                placeholder="Buscar conversas..."
                className="w-full bg-transparent text-sm text-slate-800 outline-none placeholder:text-slate-400"
              />
            </label>
            <div className="mt-4 flex flex-wrap gap-2" aria-label="Filtrar conversas">
              {(["Todas", "Não lidas", "Grupos", "Privadas"] as const).map(f => (
                <button key={f} type="button" aria-pressed={filtro === f} onClick={() => setFiltro(f)} className={`rounded-full px-3 py-1.5 text-xs font-semibold ${filtro === f ? "bg-indigo-100 text-indigo-700" : "bg-slate-100 text-slate-600"}`}>
                  {f}{f === "Não lidas" ? ` (${conversas.filter(c => c.unreadCount > 0).length})` : ""}
                </button>
              ))}
            </div>
          </header>

          {carregando && conversas.length === 0 && (
            <p className="px-5 py-10 text-center text-sm text-slate-400">
              Carregando conversas...
            </p>
          )}

          {!carregando && erro && conversas.length === 0 && (
            <div className="px-5 py-10 text-center">
              <p className="text-sm text-red-500">{erro}</p>
              <button
                type="button"
                onClick={carregarConversas}
                className="mt-3 text-sm font-bold text-indigo-600 hover:text-indigo-800"
              >
                Tentar novamente
              </button>
            </div>
          )}

          {erro && conversas.length > 0 && (
            <p className="px-5 py-3 text-center text-xs text-red-500">
              Não foi possível atualizar. Exibindo a última lista carregada.
            </p>
          )}

          {!carregando && !erro && conversas.length === 0 && (
            <p className="px-5 py-10 text-center text-sm text-slate-400">
              Você ainda não possui conversas.
            </p>
          )}

          {conversas.length > 0 && (
            <>
              <ul>
                {lista.map((conversa) => {
                  const nome = conversa.participante.nome;

                  return (
                    <li key={conversa.id}>
                      <Link
                        href={`/chat/${encodeURIComponent(conversa.id)}?tipo=${conversa.tipo}`}
                        className="flex items-center gap-3 border-b border-slate-100 px-4 py-3 transition hover:bg-slate-50 active:bg-indigo-50 md:hidden"
                      >
                        <AvatarContato id={conversa.tipo === "privada" ? conversa.participante.id : undefined} nome={nome} className="flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-indigo-100 text-base font-bold text-indigo-700" />

                        <div className="min-w-0 flex-1">
                          <div className="flex items-baseline justify-between gap-2">
                            <p className="min-w-0 truncate text-[15px] font-semibold text-slate-800">{nome}</p>
                            <span className="shrink-0 text-[11px] text-slate-500">{horarioUltimaMensagem(conversa.ultima?.createdAt)}</span>
                            {conversa.unreadCount > 0 && <span aria-label={`${conversa.unreadCount} mensagens não lidas`} className="shrink-0 rounded-full bg-emerald-600 px-2 py-0.5 text-xs font-bold text-white">{conversa.unreadCount}</span>}
                          </div>
                          <p className="mt-1 truncate text-sm text-slate-500">{conversa.ultima?.userId === usuario?.id && conversa.ultima ? "Você: " : ""}{previaMensagem(conversa.ultima)}</p>
                          <p className="mt-0.5 truncate text-[11px] text-slate-400">{conversa.tipo === "grupo" ? "Grupo" : conversa.participante.setor || "Setor não informado"}</p>
                        </div>
                      </Link>

                      <button
                        type="button"
                        onClick={() => setConversaSelecionada(conversa.id)}
                        className={`hidden w-full items-center gap-3 border-b border-slate-100 px-4 py-3 text-left transition hover:bg-slate-50 active:bg-indigo-50 md:flex ${
                          conversaSelecionada === conversa.id
                            ? "bg-indigo-50"
                            : ""
                        }`}
                      >
                        <AvatarContato id={conversa.tipo === "privada" ? conversa.participante.id : undefined} nome={nome} className="flex h-14 w-14 shrink-0 items-center justify-center rounded-full bg-indigo-100 text-base font-bold text-indigo-700" />

                        <div className="min-w-0 flex-1">
                          <div className="flex items-baseline justify-between gap-2">
                            <p className="min-w-0 truncate text-[15px] font-semibold text-slate-800">{nome}</p>
                            <span className="shrink-0 text-[11px] text-slate-500">{horarioUltimaMensagem(conversa.ultima?.createdAt)}</span>
                            {conversa.unreadCount > 0 && <span aria-label={`${conversa.unreadCount} mensagens não lidas`} className="shrink-0 rounded-full bg-emerald-600 px-2 py-0.5 text-xs font-bold text-white">{conversa.unreadCount}</span>}
                          </div>
                          <p className="mt-1 truncate text-sm text-slate-500">{conversa.ultima?.userId === usuario?.id && conversa.ultima ? "Você: " : ""}{previaMensagem(conversa.ultima)}</p>
                          <p className="mt-0.5 truncate text-[11px] text-slate-400">{conversa.tipo === "grupo" ? "Grupo" : conversa.participante.setor || "Setor não informado"}</p>
                        </div>
                      </button>
                    </li>
                  );
                })}
              </ul>

              {lista.length === 0 && (
                <p className="px-5 py-10 text-center text-sm text-slate-400">
                  Nenhuma conversa encontrada para essa busca.
                </p>
              )}
            </>
          )}
        </section>

        <section className="hidden min-w-0 flex-1 bg-slate-50 md:flex md:h-full">
          {conversaAtual ? (
            <ChatCliente
              key={conversaAtual.id}
              id={conversaAtual.id}
              tipoConversa={conversaAtual.tipo}
              nomeGrupo={conversaAtual.tipo === "grupo" ? conversaAtual.participante.nome : undefined}
              embutido
              onVoltar={() => setConversaSelecionada(null)}
              participantes={conversaAtual.tipo === "grupo" ? conversaAtual.participantes : [conversaAtual.participante]}
            />
          ) : (
            <div className="flex flex-1 items-center justify-center">
              <div className="max-w-md px-8 text-center">
                <div className="mx-auto flex h-24 w-24 items-center justify-center rounded-3xl bg-indigo-100 text-indigo-600">
                  <svg
                    width="48"
                    height="48"
                    viewBox="0 0 24 24"
                    fill="none"
                    stroke="currentColor"
                    strokeWidth="1.4"
                  >
                    <path d="M21 11.5a8.4 8.4 0 0 1-.9 3.8 8.5 8.5 0 0 1-7.6 4.7 8.4 8.4 0 0 1-3.8-.9L3 21l1.9-5.7a8.4 8.4 0 0 1-.9-3.8A8.5 8.5 0 0 1 8.7 3.9a8.4 8.4 0 0 1 3.8-.9h.5a8.5 8.5 0 0 1 8 8z" />
                  </svg>
                </div>

                <h2 className="mt-7 text-2xl font-bold text-slate-800">
                  Bem-vindo ao callZUP
                </h2>

                <p className="mt-3 text-sm leading-6 text-slate-500">
                  Selecione uma conversa ao lado para começar a se comunicar com sua equipe.
                </p>

                <div className="mx-auto mt-7 h-1 w-16 rounded-full bg-indigo-500" />
              </div>
            </div>
          )}
        </section>
      </div>

      <BarraInferior ativo="Conversas" />
    </main>
  );
}
