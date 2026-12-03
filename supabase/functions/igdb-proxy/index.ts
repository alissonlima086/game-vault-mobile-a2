// Supabase Edge Function: igdb-proxy
// Intermediador seguro para a IGDB API v4 utilizando credenciais Twitch (Client Credentials)
// Secrets esperados em Deno.env: TWITCH_CLIENT_ID e TWITCH_CLIENT_SECRET

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers": "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

interface TokenCache {
  accessToken: string;
  expiresAt: number; // timestamp em ms
}

let tokenCache: TokenCache | null = null;

/**
 * Obtém o token de acesso da Twitch via OAuth2 Client Credentials.
 * Reutiliza o token em memória enquanto estiver válido (com margem de segurança de 60s).
 */
async function getTwitchAccessToken(clientId: string, clientSecret: string): Promise<string> {
  const now = Date.now();
  if (tokenCache && now < tokenCache.expiresAt - 60000) {
    return tokenCache.accessToken;
  }

  const tokenUrl = "https://id.twitch.tv/oauth2/token";
  const params = new URLSearchParams({
    client_id: clientId,
    client_secret: clientSecret,
    grant_type: "client_credentials",
  });

  const response = await fetch(tokenUrl, {
    method: "POST",
    headers: {
      "Content-Type": "application/x-www-form-urlencoded",
    },
    body: params.toString(),
  });

  if (!response.ok) {
    const errorText = await response.text();
    console.error(`Falha na autenticação Twitch (HTTP ${response.status})`);
    throw new Error(`Falha na autenticação com a Twitch: status ${response.status}`);
  }

  const data = await response.json();
  const accessToken = data.access_token;
  const expiresIn = data.expires_in; // segundos

  if (!accessToken || typeof accessToken !== "string") {
    throw new Error("Resposta de autenticação da Twitch não contém access_token válido.");
  }

  tokenCache = {
    accessToken,
    expiresAt: now + expiresIn * 1000,
  };

  return accessToken;
}

/**
 * Sanitiza o termo de busca para evitar injeção na sintaxe APICalypse da IGDB.
 */
function sanitizeSearchQuery(query: string): string {
  return query
    .replace(/\\/g, "\\\\")
    .replace(/"/g, '\\"')
    .replace(/;/g, "")
    .trim();
}

function normalizeSearchText(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

/**
 * Normaliza a URL da capa retornada pela IGDB para formato https com alta resolução (t_cover_big).
 */
function formatCoverUrl(rawUrl?: string): string | null {
  if (!rawUrl) return null;
  let formatted = rawUrl;
  if (formatted.startsWith("//")) {
    formatted = "https:" + formatted;
  }
  return formatted.replace("t_thumb", "t_cover_big");
}

async function fetchIgdb(
  endpoint: string,
  body: string,
  clientId: string,
  accessToken: string,
): Promise<any> {
  const response = await fetch(`https://api.igdb.com/v4/${endpoint}`, {
    method: "POST",
    headers: {
      "Client-ID": clientId,
      Authorization: `Bearer ${accessToken}`,
      "Content-Type": "text/plain",
    },
    body,
  });

  if (!response.ok) {
    const errorText = await response.text();
    console.error(`Erro na consulta IGDB/${endpoint} (HTTP ${response.status}): ${errorText}`);
    throw new Error(`IGDB_${response.status}`);
  }

  return response.json();
}

function shuffle<T>(items: T[]): T[] {
  const result = [...items];
  for (let index = result.length - 1; index > 0; index--) {
    const other = Math.floor(Math.random() * (index + 1));
    [result[index], result[other]] = [result[other], result[index]];
  }
  return result;
}

serve(async (req: Request) => {
  // Tratamento de requisições de preflight CORS
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  try {
    const clientId = Deno.env.get("TWITCH_CLIENT_ID");
    const clientSecret = Deno.env.get("TWITCH_CLIENT_SECRET");

    if (!clientId || !clientSecret) {
      console.error("Secrets TWITCH_CLIENT_ID e/ou TWITCH_CLIENT_SECRET ausentes no servidor.");
      return new Response(
        JSON.stringify({
          error: "Credenciais de serviço não configuradas no servidor.",
        }),
        {
          status: 500,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    let searchQuery = "";
    let ids: number[] = [];
    let limit = 20;
    let mode = "search";
    let searchMode = "similarity";
    let contentType = "all";
    let releasePeriod = "all";
    let withCover = false;

    if (req.method === "POST") {
      try {
        const body = await req.json();
        searchQuery = body.query || body.search || "";
        mode = body.mode === "discover" ? "discover" : "search";
        searchMode = body.search_mode === "prefix" ? "prefix" : "similarity";
        const filters = body.filters && typeof body.filters === "object"
          ? body.filters
          : {};
        if (["all", "main", "additional"].includes(filters.content_type)) {
          contentType = filters.content_type;
        }
        if (["all", "released", "upcoming"].includes(filters.release_period)) {
          releasePeriod = filters.release_period;
        }
        withCover = filters.with_cover === true;
        if (Array.isArray(body.ids)) {
          ids = body.ids
            .map((v: unknown) => (typeof v === "number" ? v : parseInt(String(v), 10)))
            .filter((n: number) => !isNaN(n) && n > 0);
        }
        if (typeof body.limit === "number") {
          limit = Math.min(Math.max(body.limit, 1), 50);
        }
      } catch {
        return new Response(
          JSON.stringify({ error: "Corpo da requisição inválido. JSON esperado." }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }
    } else if (req.method === "GET") {
      const url = new URL(req.url);
      searchQuery = url.searchParams.get("query") || url.searchParams.get("search") || "";
      mode = url.searchParams.get("mode") === "discover" ? "discover" : "search";
      searchMode = url.searchParams.get("search_mode") === "prefix" ? "prefix" : "similarity";
      const requestedContentType = url.searchParams.get("content_type");
      const requestedReleasePeriod = url.searchParams.get("release_period");
      if (requestedContentType && ["all", "main", "additional"].includes(requestedContentType)) {
        contentType = requestedContentType;
      }
      if (requestedReleasePeriod && ["all", "released", "upcoming"].includes(requestedReleasePeriod)) {
        releasePeriod = requestedReleasePeriod;
      }
      withCover = url.searchParams.get("with_cover") === "true";
      const idsParam = url.searchParams.get("ids");
      if (idsParam) {
        ids = idsParam
          .split(",")
          .map((s) => parseInt(s.trim(), 10))
          .filter((n) => !isNaN(n) && n > 0);
      }
      const limitParam = url.searchParams.get("limit");
      if (limitParam) {
        const parsedLimit = parseInt(limitParam, 10);
        if (!isNaN(parsedLimit)) {
          limit = Math.min(Math.max(parsedLimit, 1), 50);
        }
      }
    } else {
      return new Response(
        JSON.stringify({ error: "Método HTTP não permitido." }),
        {
          status: 405,
          headers: { ...corsHeaders, "Content-Type": "application/json" },
        }
      );
    }

    // Obtenção do token Twitch
    const accessToken = await getTwitchAccessToken(clientId, clientSecret);

    // Descoberta não depende de um jogo-base: usa o ranking atual da própria IGDB.
    if (mode === "discover") {
      const popularity = await fetchIgdb(
        "popularity_primitives",
        `fields game_id,value; sort value desc; limit 100;`,
        clientId,
        accessToken,
      );
      const popularIds = Array.isArray(popularity)
        ? [...new Set(popularity
            .map((item: any) => item?.game_id)
            .filter((id: unknown) => typeof id === "number" && id > 0))]
        : [];

      ids = shuffle(popularIds).slice(0, Math.min(Math.max(limit * 3, 30), 80));
      if (ids.length === 0) {
        throw new Error("IGDB_DISCOVERY_EMPTY");
      }
    }

    // Validação de entrada: descoberta, lista de IDs ou busca textual
    let apicalypseBody = "";
    let prefixFallbackBody = "";
    let similaritySearchBody = "";
    if (ids.length > 0) {
      const limitedIds = ids.slice(0, 80);
      apicalypseBody = `
        where id = (${limitedIds.join(",")});
        fields id,name,summary,storyline,cover.url,genres.name,first_release_date,rating,total_rating,platforms.name,similar_games,category,version_parent;
        limit ${mode === "discover" ? limitedIds.length : limit};
      `.trim();
    } else {
      const trimmed = searchQuery.trim();
      if (!trimmed || trimmed.length < 2) {
        return new Response(
          JSON.stringify({ error: "O termo de pesquisa deve ter pelo menos 2 caracteres." }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }

      if (trimmed.length > 100) {
        return new Response(
          JSON.stringify({ error: "O termo de pesquisa não pode exceder 100 caracteres." }),
          {
            status: 400,
            headers: { ...corsHeaders, "Content-Type": "application/json" },
          }
        );
      }

      const sanitized = sanitizeSearchQuery(trimmed);
      const fetchLimit = Math.min(Math.max(limit * 2, 40), 100);
      const filters: string[] = [];
      if (contentType === "main") {
        filters.push("game_type = (0,8,9,10,11)");
      } else if (contentType === "additional") {
        filters.push("game_type = (1,2,3,4,6,7,13)");
      }
      const nowInSeconds = Math.floor(Date.now() / 1000);
      if (releasePeriod === "released") {
        filters.push(`first_release_date <= ${nowInSeconds}`);
      } else if (releasePeriod === "upcoming") {
        filters.push(`first_release_date > ${nowInSeconds}`);
      }
      if (withCover) {
        filters.push("cover != null");
      }
      if (searchMode === "prefix") {
        filters.unshift(`name ~ "${sanitized}"*`);
      }
      const whereClause = filters.length > 0
        ? `where ${filters.join(" & ")};`
        : "";
      apicalypseBody = `
        ${searchMode === "similarity" ? `search "${sanitized}";` : ""}
        fields id,name,alternative_names.name,summary,storyline,cover.url,genres.name,first_release_date,rating,rating_count,total_rating,total_rating_count,platforms.name,similar_games,category,game_type,parent_game,version_parent;
        ${whereClause}
        limit ${fetchLimit};
      `.trim();

      if (searchMode === "prefix") {
        const similarityFilters = filters
          .filter((filter) => !filter.startsWith("name ~ "));
        const similarityWhereClause = similarityFilters.length > 0
          ? `where ${similarityFilters.join(" & ")};`
          : "";
        similaritySearchBody = `
          search "${sanitized}";
          fields id,name,alternative_names.name,summary,storyline,cover.url,genres.name,first_release_date,rating,rating_count,total_rating,total_rating_count,platforms.name,similar_games,category,game_type,parent_game,version_parent;
          ${similarityWhereClause}
          limit ${fetchLimit};
        `.trim();
      }

      // A comparação de prefixo da IGDB considera pontuação literalmente.
      // Se o usuário digitar "Pathfinder w", por exemplo, o ':' presente em
      // "Pathfinder: Wrath..." impede a correspondência. Preparamos uma busca
      // mais ampla sem o último fragmento para usar somente se a primeira vier
      // vazia ou sem uma correspondência normalizada.
      if (searchMode === "prefix") {
        const fallbackPrefix = trimmed.replace(/\s+\S*$/, "").trim();
        if (fallbackPrefix.length >= 2 && fallbackPrefix !== trimmed) {
          const fallbackFetchLimit = Math.min(
            Math.max(fetchLimit * 2, 80),
            100,
          );
          const fallbackFilters = filters
            .filter((filter) => !filter.startsWith("name ~ "));
          fallbackFilters.unshift(
            `name ~ "${sanitizeSearchQuery(fallbackPrefix)}"*`,
          );
          prefixFallbackBody = `
            fields id,name,alternative_names.name,summary,storyline,cover.url,genres.name,first_release_date,rating,rating_count,total_rating,total_rating_count,platforms.name,similar_games,category,game_type,parent_game,version_parent;
            where ${fallbackFilters.join(" & ")};
            limit ${fallbackFetchLimit};
          `.trim();
        }
      }
    }

    // Consulta à IGDB API v4
    let rawGames = await fetchIgdb("games", apicalypseBody, clientId, accessToken);

    if (prefixFallbackBody) {
      const normalizedPrefix = normalizeSearchText(searchQuery);
      const matchesNormalizedPrefix = (game: any): boolean => {
        const names = [
          game?.name,
          ...(Array.isArray(game?.alternative_names)
            ? game.alternative_names.map((item: any) => item?.name)
            : []),
        ];
        return names.some((name: unknown) =>
          typeof name === "string" &&
          normalizeSearchText(name).startsWith(normalizedPrefix)
        );
      };

      const hasUsefulResult = Array.isArray(rawGames) &&
        rawGames.some(matchesNormalizedPrefix);
      if (!hasUsefulResult) {
        const fallbackGames = await fetchIgdb(
          "games",
          prefixFallbackBody,
          clientId,
          accessToken,
        );
        if (Array.isArray(fallbackGames)) {
          rawGames = fallbackGames.filter(matchesNormalizedPrefix);
        }
      }
    }

    // A busca usada pela interface é híbrida: prefixos atendem o texto ainda
    // incompleto, enquanto a similaridade encontra termos no meio do título,
    // como "darktide" em "Warhammer 40,000: Darktide".
    if (similaritySearchBody) {
      const similarityGames = await fetchIgdb(
        "games",
        similaritySearchBody,
        clientId,
        accessToken,
      );
      if (Array.isArray(similarityGames)) {
        const mergedGames = new Map<number, any>();
        for (const game of [
          ...(Array.isArray(rawGames) ? rawGames : []),
          ...similarityGames,
        ]) {
          if (game && typeof game.id === "number" && !mergedGames.has(game.id)) {
            mergedGames.set(game.id, game);
          }
        }
        rawGames = [...mergedGames.values()];
      }
    }

    // Sanitização e projeção de dados segura para o cliente
    const normalizedQuery = normalizeSearchText(searchQuery);
    const primaryGameTypes = [0, 8, 9, 10, 11];
    const formattedGames = Array.isArray(rawGames)
      ? rawGames
          .map((game: any, igdbRank: number) => ({ ...game, _igdbRank: igdbRank }))
          .filter((game: any) =>
            game &&
            game.name &&
            game.category !== 5 &&
            game.category !== 12 &&
            game.category !== 14 &&
            (mode !== "discover" || Boolean(game.cover?.url))
          )
          .sort((a: any, b: any) => {
            const matchRank = (game: any): number => {
              const names = [
                game.name,
                ...(Array.isArray(game.alternative_names)
                  ? game.alternative_names.map((item: any) => item?.name)
                  : []),
              ]
                .filter((name: unknown) => typeof name === "string")
                .map((name: string) => normalizeSearchText(name));
              if (names.some((name: string) => name === normalizedQuery)) return 0;
              if (names.some((name: string) => name.startsWith(normalizedQuery))) return 1;
              if (names.some((name: string) => name.includes(normalizedQuery))) return 2;
              return 3;
            };

            const aMatchRank = matchRank(a);
            const bMatchRank = matchRank(b);
            if (aMatchRank !== bMatchRank) return aMatchRank - bMatchRank;

            // Dentro do mesmo nível textual, jogos-base e versões completas vêm antes de DLCs.
            const aType = typeof a.game_type === "number" ? a.game_type : a.category;
            const bType = typeof b.game_type === "number" ? b.game_type : b.category;
            const aTypeRank = primaryGameTypes.includes(aType) ? 0 : 1;
            const bTypeRank = primaryGameTypes.includes(bType) ? 0 : 1;
            if (aTypeRank !== bTypeRank) return aTypeRank - bTypeRank;

            // Entre correspondências textuais equivalentes, a quantidade de
            // avaliações evita que edições obscuras apareçam antes do jogo-base.
            const aRatingCount = a.total_rating_count ?? a.rating_count ?? 0;
            const bRatingCount = b.total_rating_count ?? b.rating_count ?? 0;
            if (aRatingCount !== bRatingCount) {
              return bRatingCount - aRatingCount;
            }
            return a._igdbRank - b._igdbRank;
          })
          .slice(0, limit)
          .map((game: any) => ({
            id: game.id,
            name: game.name || "Jogo sem título",
            summary: game.summary || null,
            storyline: game.storyline || null,
            cover_url: formatCoverUrl(game.cover?.url),
            genres: Array.isArray(game.genres)
              ? game.genres.map((g: any) => g.name).filter(Boolean)
              : [],
            first_release_date: game.first_release_date
              ? new Date(game.first_release_date * 1000).toISOString()
              : null,
            rating:
              typeof game.rating === "number"
                ? Math.round(game.rating * 10) / 10
                : typeof game.total_rating === "number"
                ? Math.round(game.total_rating * 10) / 10
                : null,
            platforms: Array.isArray(game.platforms)
              ? game.platforms.map((p: any) => p.name).filter(Boolean)
              : [],
            similar_games: Array.isArray(game.similar_games)
              ? game.similar_games.filter((id: any) => typeof id === "number")
              : [],
          }))
      : [];

    return new Response(JSON.stringify(formattedGames), {
      status: 200,
      headers: { ...corsHeaders, "Content-Type": "application/json" },
    });
  } catch (error: any) {
    console.error("Erro interno no igdb-proxy:", error);
    return new Response(
      JSON.stringify({
        error: "Erro interno no servidor de consulta.",
        message: error?.message || "Erro desconhecido",
      }),
      {
        status: 500,
        headers: { ...corsHeaders, "Content-Type": "application/json" },
      }
    );
  }
});
