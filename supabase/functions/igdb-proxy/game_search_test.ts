import {
  buildHybridSearchQueries,
  formatGames,
  matchesNormalizedPrefix,
  mergeUniqueGames,
} from "./game_search.ts";

Deno.test("busca híbrida sempre cria consultas de prefixo e similaridade", () => {
  const queries = buildHybridSearchQueries("darktide", 20, {
    contentType: "main",
    releasePeriod: "released",
  });

  if (!queries.prefix.includes('name ~ "darktide"*')) {
    throw new Error("Consulta por prefixo não foi criada.");
  }
  if (!queries.similarity.includes('search "darktide";')) {
    throw new Error("Consulta por similaridade não foi criada.");
  }
  if (!queries.prefix.includes("game_type = (0,8,9,10,11)")) {
    throw new Error("Filtro de tipo não foi aplicado.");
  }
});

Deno.test("comparação normalizada ignora a pontuação do título", () => {
  const game = { name: "Pathfinder: Wrath of the Righteous" };
  if (!matchesNormalizedPrefix(game, "Pathfinder w")) {
    throw new Error("Prefixo normalizado deveria encontrar o título.");
  }
});

Deno.test("mesclagem remove duplicatas e preserva a ordem das fontes", () => {
  const games = mergeUniqueGames(
    [{ id: 1, name: "Warframe" }],
    [{ id: 1, name: "Duplicado" }, { id: 2, name: "Darktide" }],
  );

  if (games.length !== 2 || games[0].name !== "Warframe") {
    throw new Error("Mesclagem de resultados inválida.");
  }
});

Deno.test("ranking prioriza igualdade e mantém jogos sem capa na pesquisa", () => {
  const games = formatGames(
    [
      { id: 1, name: "Warframe Mobile", category: 0 },
      { id: 2, name: "Warframe", category: 0 },
    ],
    "warframe",
    20,
  );

  if (games.length !== 2 || games[0].id !== 2) {
    throw new Error("Ranking textual ou filtro de capa está incorreto.");
  }
});
