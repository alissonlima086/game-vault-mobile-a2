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

const EXTENDED_MODES = ["catalog", "filter_options", "details"];
const MAIN_GAME_TYPES = "0,8,9,10,11";
const CATALOG_SORTS = ["popularity", "rating", "newest", "name"];

/** Converte uma lista vinda do cliente em IDs inteiros positivos (evita injeção na query). */
function toIdList(value: unknown, max = 30): number[] {
  if (!Array.isArray(value)) return [];
  return value
    .map((v: unknown) => (typeof v === "number" ? v : parseInt(String(v), 10)))
    .filter((n: number) => Number.isInteger(n) && n > 0)
    .slice(0, max);
}

function toYear(value: unknown): number | null {
  const n = typeof value === "number" ? value : parseInt(String(value), 10);
  return Number.isInteger(n) && n >= 1950 && n <= 2100 ? n : null;
}

function igdbImage(imageId: unknown, size: string): string | null {
  return typeof imageId === "string" && /^[a-z0-9]+$/i.test(imageId)
    ? `https://images.igdb.com/igdb/image/upload/${size}/${imageId}.jpg`
    : null;
}

/** Projeção de um jogo para o cliente (catálogo). */
function formatCatalogGame(game: any) {
  const gameType = typeof game.game_type === "number" ? game.game_type : null;
  return {
    id: game.id,
    name: game.name || "Jogo sem título",
    summary: game.summary || null,
    storyline: null,
    cover_url: formatCoverUrl(game.cover?.url),
    genres: Array.isArray(game.genres)
      ? game.genres.map((g: any) => g.name).filter(Boolean)
      : [],
    first_release_date: game.first_release_date
      ? new Date(game.first_release_date * 1000).toISOString()
      : null,
    rating:
      typeof game.total_rating === "number"
        ? Math.round(game.total_rating * 10) / 10
        : null,
    platforms: Array.isArray(game.platforms)
      ? game.platforms.map((p: any) => p.name).filter(Boolean)
      : [],
    similar_games: [],
    game_type: gameType,
  };
}

async function handleFilterOptions(clientId: string, accessToken: string) {
  const load = async (endpoint: string, extraFields = "") => {
    const rows = await fetchIgdb(
      endpoint,
      `fields id,name${extraFields}; sort name asc; limit 500;`,
      clientId,
      accessToken,
    );
    return Array.isArray(rows)
      ? rows
          .filter((r: any) => r && typeof r.id === "number" && r.name)
          .map((r: any) => ({ id: r.id, name: r.name }))
      : [];
  };

  const [genres, platforms, themes, gameModes, perspectives, languages] =
    await Promise.all([
      load("genres"),
      load("platforms"),
      load("themes"),
      load("game_modes"),
      load("player_perspectives"),
      load("languages"),
    ]);

  return { genres, platforms, themes, game_modes: gameModes, perspectives, languages };
}

async function handleCatalog(body: any, clientId: string, accessToken: string) {
  const limit = Math.min(Math.max(typeof body.limit === "number" ? body.limit : 24, 1), 50);
  const offset = Math.min(Math.max(typeof body.offset === "number" ? Math.floor(body.offset) : 0, 0), 5000);
  const sort = CATALOG_SORTS.includes(body.sort) ? body.sort : "popularity";

  const where: string[] = [`game_type = (${MAIN_GAME_TYPES})`, "cover != null"];
  const genres = toIdList(body.genres);
  const platforms = toIdList(body.platforms);
  const themes = toIdList(body.themes);
  const gameModes = toIdList(body.game_modes);
  const perspectives = toIdList(body.perspectives);
  const languages = toIdList(body.languages);
  if (genres.length) where.push(`genres = (${genres.join(",")})`);
  if (platforms.length) where.push(`platforms = (${platforms.join(",")})`);
  if (themes.length) where.push(`themes = (${themes.join(",")})`);
  if (gameModes.length) where.push(`game_modes = (${gameModes.join(",")})`);
  if (perspectives.length) where.push(`player_perspectives = (${perspectives.join(",")})`);
  if (languages.length) where.push(`language_supports.language = (${languages.join(",")})`);

  const yearFrom = toYear(body.year_from);
  const yearTo = toYear(body.year_to);
  if (yearFrom !== null) {
    where.push(`first_release_date >= ${Math.floor(Date.UTC(yearFrom, 0, 1) / 1000)}`);
  }
  if (yearTo !== null) {
    where.push(`first_release_date <= ${Math.floor(Date.UTC(yearTo, 11, 31, 23, 59, 59) / 1000)}`);
  }

  let sortClause = "sort total_rating_count desc";
  if (sort === "rating") {
    where.push("total_rating_count >= 10");
    sortClause = "sort total_rating desc";
  } else if (sort === "newest") {
    where.push(`first_release_date <= ${Math.floor(Date.now() / 1000)}`);
    sortClause = "sort first_release_date desc";
  } else if (sort === "name") {
    sortClause = "sort name asc";
  } else {
    where.push("total_rating_count > 0");
  }

  const rows = await fetchIgdb(
    "games",
    `fields id,name,summary,cover.url,genres.name,first_release_date,total_rating,platforms.name,game_type;
     where ${where.join(" & ")};
     ${sortClause};
     limit ${limit};
     offset ${offset};`,
    clientId,
    accessToken,
  );

  return Array.isArray(rows)
    ? rows.filter((g: any) => g && g.name).map(formatCatalogGame)
    : [];
}

async function handleDetails(gameId: number, clientId: string, accessToken: string) {
  const [rows, beats] = await Promise.all([
    fetchIgdb(
      "games",
      `fields involved_companies.developer,involved_companies.publisher,involved_companies.company.name,
         game_modes.name,themes.name,player_perspectives.name,screenshots.image_id,
         videos.video_id,videos.name,collections.name,collections.games,websites.url,
         total_rating_count,language_supports.language.name;
       where id = ${gameId}; limit 1;`,
      clientId,
      accessToken,
    ),
    // O tempo de jogo é opcional: falhar aqui não pode derrubar a tela de detalhes.
    fetchIgdb(
      "game_time_to_beats",
      `fields hastily,normally,completely,count; where game_id = ${gameId}; limit 1;`,
      clientId,
      accessToken,
    ).catch(() => []),
  ]);

  const game = Array.isArray(rows) ? rows[0] : null;
  if (!game) return null;

  const names = (list: any): string[] =>
    Array.isArray(list) ? list.map((x: any) => x?.name).filter(Boolean) : [];
  const companies = Array.isArray(game.involved_companies) ? game.involved_companies : [];
  const companyNames = (role: "developer" | "publisher") => [
    ...new Set(
      companies
        .filter((c: any) => c?.[role] === true && c?.company?.name)
        .map((c: any) => c.company.name as string),
    ),
  ];

  const collection = Array.isArray(game.collections) ? game.collections[0] : null;
  const beat = Array.isArray(beats) ? beats[0] : null;
  const seconds = (v: unknown) => (typeof v === "number" && v > 0 ? Math.round(v) : null);

  return {
    developers: companyNames("developer"),
    publishers: companyNames("publisher"),
    game_modes: names(game.game_modes),
    themes: names(game.themes),
    perspectives: names(game.player_perspectives),
    languages: names(game.language_supports?.map((l: any) => l?.language)),
    screenshots: Array.isArray(game.screenshots)
      ? game.screenshots
          .map((s: any) => igdbImage(s?.image_id, "t_screenshot_big"))
          .filter(Boolean)
      : [],
    videos: Array.isArray(game.videos)
      ? game.videos
          .filter((v: any) => typeof v?.video_id === "string" && /^[\w-]{6,20}$/.test(v.video_id))
          .map((v: any) => ({ id: v.video_id, name: v.name || "Vídeo" }))
      : [],
    series: collection?.name
      ? {
          name: collection.name,
          game_ids: toIdList(collection.games, 40).filter((id) => id !== gameId),
        }
      : null,
    websites: Array.isArray(game.websites)
      ? game.websites.map((w: any) => w?.url).filter((u: unknown) => typeof u === "string" && u.startsWith("https://"))
      : [],
    rating_count: typeof game.total_rating_count === "number" ? game.total_rating_count : 0,
    time_to_beat: beat
      ? {
          hastily: seconds(beat.hastily),
          normally: seconds(beat.normally),
          completely: seconds(beat.completely),
          count: typeof beat.count === "number" ? beat.count : 0,
        }
      : null,
  };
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
    let extendedBody: any = {};

    if (req.method === "POST") {
      try {
        const body = await req.json();
        searchQuery = body.query || body.search || "";
        mode = body.mode === "discover" ? "discover" : "search";
        if (EXTENDED_MODES.includes(body.mode)) {
          mode = body.mode;
          extendedBody = body;
        }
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

    const jsonHeaders = { ...corsHeaders, "Content-Type": "application/json" };
    if (mode === "filter_options") {
      return new Response(JSON.stringify(await handleFilterOptions(clientId, accessToken)), {
        status: 200,
        headers: jsonHeaders,
      });
    }
    if (mode === "catalog") {
      return new Response(JSON.stringify(await handleCatalog(extendedBody, clientId, accessToken)), {
        status: 200,
        headers: jsonHeaders,
      });
    }
    if (mode === "details") {
      const gameId = toIdList([extendedBody.game_id], 1)[0];
      if (!gameId) {
        return new Response(JSON.stringify({ error: "game_id inválido." }), {
          status: 400,
          headers: jsonHeaders,
        });
      }
      const details = await handleDetails(gameId, clientId, accessToken);
      return new Response(JSON.stringify(details ?? {}), {
        status: details ? 200 : 404,
        headers: jsonHeaders,
      });
    }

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
    }

    // Consulta à IGDB API v4
    const rawGames = await fetchIgdb("games", apicalypseBody, clientId, accessToken);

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

            // Preserva a similaridade calculada pela IGDB; quantidade de votos só desempata.
            if (a._igdbRank !== b._igdbRank) return a._igdbRank - b._igdbRank;
            return (b.total_rating_count ?? b.rating_count ?? 0) -
              (a.total_rating_count ?? a.rating_count ?? 0);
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
