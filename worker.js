export default {
  async fetch(request, env) {
    var url = new URL(request.url);
    if (url.pathname !== "/api/pedidos") return new Response("Not Found", { status: 404 });

    if (request.method === "OPTIONS") {
      return new Response(null, {
        status: 204,
        headers: {
          "Access-Control-Allow-Origin": "*",
          "Access-Control-Allow-Headers": "Content-Type",
          "Access-Control-Allow-Methods": "GET, POST, DELETE, OPTIONS"
        }
      });
    }

    if (request.method === "GET") {
      var pedidos = await env.PEDIDOS_KV.get("fila", "json");
      return respostaJson(pedidos || []);
    }

    if (request.method === "POST") {
      var pedido;
      try {
        pedido = await request.json();
      } catch (e) {
        return respostaJson({ erro: "JSON inválido." }, 400);
      }
      if (!pedido || !pedido.id || !pedido.numero || !Array.isArray(pedido.itens)) {
        return respostaJson({ erro: "Pedido inválido." }, 400);
      }

      var fila = await env.PEDIDOS_KV.get("fila", "json") || [];
      if (!Array.isArray(fila)) fila = [];
      if (!fila.some(function(p){ return p.id === pedido.id; })) {
        fila.push(pedido);
        await env.PEDIDOS_KV.put("fila", JSON.stringify(fila));
      }
      return respostaJson({ recebido: true });
    }

    if (request.method === "DELETE") {
      var corpo;
      try {
        corpo = await request.json();
      } catch (e) {
        return respostaJson({ erro: "JSON inválido." }, 400);
      }
      var ids = corpo && Array.isArray(corpo.ids) ? corpo.ids : [];
      var atual = await env.PEDIDOS_KV.get("fila", "json") || [];
      if (!Array.isArray(atual)) atual = [];
      var restantes = atual.filter(function(p){ return !ids.includes(p.id); });
      await env.PEDIDOS_KV.put("fila", JSON.stringify(restantes));
      return respostaJson({ removidos: true });
    }

    return respostaJson({ erro: "Método não permitido." }, 405);
  }
};

function respostaJson(dados, status) {
  return new Response(JSON.stringify(dados), {
    status: status || 200,
    headers: {
      "Content-Type": "application/json; charset=utf-8",
      "Cache-Control": "no-store"
    }
  });
}
