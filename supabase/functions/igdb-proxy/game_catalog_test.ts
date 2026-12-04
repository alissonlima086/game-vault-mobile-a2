import { handleCatalog } from "./game_catalog.ts";

Deno.test("catálogo envia filtros, ordenação e paginação à IGDB", async () => {
  const originalFetch = globalThis.fetch;
  let query = "";
  globalThis.fetch = (_url, init) => {
    query = String(init?.body);
    return Promise.resolve(Response.json([{
      id: 42,
      name: "Exemplo",
      game_type: 8,
      total_rating: 81.09,
    }]));
  };
  try {
    const games = await handleCatalog(
      { genres: [5], sort: "rating", limit: 24, offset: 48 },
      "client",
      "token",
    );
    for (
      const clause of [
        "genres = (5)",
        "sort total_rating desc;",
        "limit 24;",
        "offset 48;",
      ]
    ) {
      if (!query.includes(clause)) throw new Error(`Consulta sem ${clause}`);
    }
    if (games[0]?.game_type !== 8 || games[0]?.rating !== 81.1) {
      throw new Error("Tipo e nota do jogo devem vir da IGDB");
    }
  } finally {
    globalThis.fetch = originalFetch;
  }
});

Deno.test("catálogo termina ao alcançar o limite de resultados", async () => {
  const games = await handleCatalog({ offset: 5000 }, "client", "token");
  if (games.length !== 0) throw new Error("Esperado fim da paginação");
});
