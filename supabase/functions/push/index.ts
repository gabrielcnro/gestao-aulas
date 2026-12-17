// Envia as notificações da fila para os celulares (Web Push).
// Chamada pelo banco a cada minuto (public.disparar_notificacoes), com o cabeçalho x-segredo.
// Segredos da função (Supabase > Edge Functions > Secrets): VAPID_PUBLICA, VAPID_PRIVADA, PUSH_SEGREDO.
import webpush from "npm:web-push@3.6.7";
import { createClient } from "npm:@supabase/supabase-js@2";

const SITE = "https://gabrielcnro.github.io/gestao-aulas/";
webpush.setVapidDetails(SITE, Deno.env.get("VAPID_PUBLICA")!, Deno.env.get("VAPID_PRIVADA")!);
const sb = createClient(Deno.env.get("SUPABASE_URL")!, Deno.env.get("SUPABASE_SERVICE_ROLE_KEY")!, { auth: { persistSession: false } });

Deno.serve(async (req) => {
  if (req.headers.get("x-segredo") !== Deno.env.get("PUSH_SEGREDO")) return new Response("não autorizado", { status: 401 });
  const { data: fila, error } = await sb.rpc("pegar_fila");
  if (error) return Response.json({ erro: error.message }, { status: 500 });
  let enviados = 0, falhas = 0;
  const vencidos: string[] = [];
  await Promise.all((fila ?? []).map(async (n: any) => {
    try {
      await webpush.sendNotification(
        { endpoint: n.endpoint, keys: { p256dh: n.p256dh, auth: n.auth } },
        JSON.stringify({ titulo: n.titulo, corpo: n.corpo, url: n.url }),
        { TTL: 60 * 60 * 12, urgency: "high" },
      );
      enviados++;
    } catch (e: any) {
      falhas++;
      if (e?.statusCode === 404 || e?.statusCode === 410) vencidos.push(n.push_id);   // aparelho desativou: apaga
    }
  }));
  if (vencidos.length) await sb.from("push_inscricoes").delete().in("id", vencidos);
  return Response.json({ enviados, falhas, removidos: vencidos.length });
});
