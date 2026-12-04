// Supabase Edge Function: proxy seguro para a IGDB API v4.
// Secrets esperados: TWITCH_CLIENT_ID e TWITCH_CLIENT_SECRET.

import { serve } from "https://deno.land/std@0.168.0/http/server.ts";

import {
  fetchIgdb,
  getTwitchAccessToken,
  parsePositiveIds,
} from "./igdb_client.ts";
import { handleCatalog, handleFilterOptions } from "./game_catalog.ts";
import { handleDetails } from "./game_details.ts";
import {
  buildGamesByIdsQuery,
  buildHybridSearchQueries,
  formatGames,
  GameSearchFilters,
  matchesNormalizedPrefix,
  mergeUniqueGames,
} from "./game_search.ts";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, GET, OPTIONS",
};

type ProxyMode =
  | "search"
  | "discover"
  | "catalog"
  | "filter_options"
  | "details";

interface ProxyRequest {
  query: string;
  ids: number[];
  limit: number;
  mode: ProxyMode;
  catalogInput?: Record<string, unknown>;
  gameId?: number;
  filters: GameSearchFilters;
}

function jsonResponse(data: unknown, status = 200): Response {
  return new Response(JSON.stringify(data), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function clampLimit(value: unknown): number {
  const parsed = typeof value === "number"
    ? value
    : Number.parseInt(String(value), 10);
  return Number.isFinite(parsed) ? Math.min(Math.max(parsed, 1), 50) : 20;
}

function parseIds(value: unknown): number[] {
  const values = Array.isArray(value)
    ? value
    : typeof value === "string"
    ? value.split(",")
    : [];
  return values
    .map((item) =>
      typeof item === "number" ? item : Number.parseInt(String(item).trim(), 10)
    )
    .filter((id) => Number.isFinite(id) && id > 0);
}

function parseFilters(value: unknown): GameSearchFilters {
  const raw = value && typeof value === "object"
    ? value as Record<string, unknown>
    : {};
  const contentType = ["all", "main", "additional"].includes(
      String(raw.content_type),
    )
    ? raw.content_type as GameSearchFilters["contentType"]
    : "all";
  const releasePeriod = ["all", "released", "upcoming"].includes(
      String(raw.release_period),
    )
    ? raw.release_period as GameSearchFilters["releasePeriod"]
    : "all";
  return { contentType, releasePeriod };
}

function parsePostMode(value: unknown): ProxyMode {
  switch (value) {
    case "discover":
    case "catalog":
    case "filter_options":
    case "details":
      return value;
    default:
      return "search";
  }
}

async function parseRequest(req: Request): Promise<ProxyRequest> {
  if (req.method === "POST") {
    const body = await req.json();
    return {
      query: String(body.query ?? body.search ?? ""),
      ids: parseIds(body.ids),
      limit: clampLimit(body.limit),
      mode: parsePostMode(body.mode),
      catalogInput: body,
      gameId: parsePositiveIds([body.game_id], 1)[0],
      filters: parseFilters(body.filters),
    };
  }

  if (req.method === "GET") {
    const url = new URL(req.url);
    return {
      query: url.searchParams.get("query") ?? url.searchParams.get("search") ??
        "",
      ids: parseIds(url.searchParams.get("ids")),
      limit: clampLimit(url.searchParams.get("limit") ?? 20),
      mode: url.searchParams.get("mode") === "discover" ? "discover" : "search",
      filters: parseFilters({
        content_type: url.searchParams.get("content_type"),
        release_period: url.searchParams.get("release_period"),
      }),
    };
  }

  throw new Error("METHOD_NOT_ALLOWED");
}

function shuffle<T>(items: T[]): T[] {
  const result = [...items];
  for (let index = result.length - 1; index > 0; index--) {
    const other = Math.floor(Math.random() * (index + 1));
    [result[index], result[other]] = [result[other], result[index]];
  }
  return result;
}

async function discoverGameIds(
  limit: number,
  clientId: string,
  accessToken: string,
): Promise<number[]> {
  const popularity = await fetchIgdb(
    "popularity_primitives",
    "fields game_id,value; sort value desc; limit 100;",
    clientId,
    accessToken,
  );
  const popularIds = [
    ...new Set<number>(
      popularity
        .map((item) => item?.game_id)
        .filter((id): id is number => typeof id === "number" && id > 0),
    ),
  ];
  return shuffle(popularIds).slice(0, Math.min(Math.max(limit * 3, 30), 80));
}

async function executeHybridSearch(
  query: string,
  limit: number,
  filters: GameSearchFilters,
  clientId: string,
  accessToken: string,
): Promise<any[]> {
  const queries = buildHybridSearchQueries(query, limit, filters);
  const [initialPrefixGames, similarityGames] = await Promise.all([
    fetchIgdb("games", queries.prefix, clientId, accessToken),
    fetchIgdb("games", queries.similarity, clientId, accessToken),
  ]);

  let prefixGames = initialPrefixGames;
  const hasUsefulPrefix = prefixGames.some((game) =>
    matchesNormalizedPrefix(game, query)
  );
  if (!hasUsefulPrefix && queries.broaderPrefix) {
    const broaderGames = await fetchIgdb(
      "games",
      queries.broaderPrefix,
      clientId,
      accessToken,
    );
    prefixGames = broaderGames.filter((game) =>
      matchesNormalizedPrefix(game, query)
    );
  }

  return mergeUniqueGames(prefixGames, similarityGames);
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }

  if (req.method !== "POST" && req.method !== "GET") {
    return jsonResponse({ error: "Método HTTP não permitido." }, 405);
  }

  try {
    let input: ProxyRequest;
    try {
      input = await parseRequest(req);
    } catch {
      return jsonResponse({
        error: "Corpo da requisição inválido. JSON esperado.",
      }, 400);
    }

    const trimmedQuery = input.query.trim();
    if (input.mode === "search" && input.ids.length === 0) {
      if (trimmedQuery.length < 2) {
        return jsonResponse(
          { error: "O termo de pesquisa deve ter pelo menos 2 caracteres." },
          400,
        );
      }
      if (trimmedQuery.length > 100) {
        return jsonResponse(
          { error: "O termo de pesquisa não pode exceder 100 caracteres." },
          400,
        );
      }
    }

    if (input.mode === "details" && input.gameId === undefined) {
      return jsonResponse({ error: "game_id inválido." }, 400);
    }

    const clientId = Deno.env.get("TWITCH_CLIENT_ID");
    const clientSecret = Deno.env.get("TWITCH_CLIENT_SECRET");
    if (!clientId || !clientSecret) {
      console.error("Secrets Twitch ausentes no servidor.");
      return jsonResponse(
        { error: "Credenciais de serviço não configuradas no servidor." },
        500,
      );
    }

    const accessToken = await getTwitchAccessToken(clientId, clientSecret);

    if (input.mode === "catalog") {
      return jsonResponse(
        await handleCatalog(input.catalogInput ?? {}, clientId, accessToken),
      );
    }

    if (input.mode === "filter_options") {
      return jsonResponse(await handleFilterOptions(clientId, accessToken));
    }

    if (input.mode === "details" && input.gameId !== undefined) {
      const details = await handleDetails(input.gameId, clientId, accessToken);
      return details === null
        ? jsonResponse({ error: "Jogo não encontrado." }, 404)
        : jsonResponse(details);
    }

    if (input.mode === "search" && input.ids.length === 0) {
      const games = await executeHybridSearch(
        trimmedQuery,
        input.limit,
        input.filters,
        clientId,
        accessToken,
      );
      return jsonResponse(formatGames(games, trimmedQuery, input.limit));
    }

    const ids = input.mode === "discover"
      ? await discoverGameIds(input.limit, clientId, accessToken)
      : input.ids.slice(0, 80);
    if (ids.length === 0) {
      if (input.mode === "discover") throw new Error("IGDB_DISCOVERY_EMPTY");
      return jsonResponse([]);
    }

    const query = buildGamesByIdsQuery(
      ids,
      input.mode === "discover" ? ids.length : input.limit,
    );
    const games = await fetchIgdb("games", query, clientId, accessToken);
    return jsonResponse(
      formatGames(games, "", input.limit, input.mode === "discover"),
    );
  } catch (error) {
    console.error("Erro interno no igdb-proxy:", error);
    return jsonResponse(
      {
        error: "Erro interno no servidor de consulta.",
        message: error instanceof Error ? error.message : "Erro desconhecido",
      },
      500,
    );
  }
});
