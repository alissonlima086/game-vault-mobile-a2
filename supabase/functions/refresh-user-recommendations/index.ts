import { serve } from "https://deno.land/std@0.168.0/http/server.ts";
import { createClient } from "https://esm.sh/@supabase/supabase-js@2";

const corsHeaders = {
  "Access-Control-Allow-Origin": "*",
  "Access-Control-Allow-Headers":
    "authorization, x-client-info, apikey, content-type",
  "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(body: unknown, status = 200): Response {
  return new Response(JSON.stringify(body), {
    status,
    headers: { ...corsHeaders, "Content-Type": "application/json" },
  });
}

function gameFromRelation(value: unknown): Record<string, unknown> | null {
  if (Array.isArray(value)) {
    const first = value[0];
    return first && typeof first === "object" ? first : null;
  }
  return value && typeof value === "object"
    ? value as Record<string, unknown>
    : null;
}

function similarIdsFromGame(game: Record<string, unknown> | null): number[] {
  const rawData = game?.raw_data;
  if (!rawData || typeof rawData !== "object") return [];
  const similarGames = (rawData as Record<string, unknown>).similar_games;
  if (!Array.isArray(similarGames)) return [];
  return similarGames.filter(
    (id: unknown): id is number => typeof id === "number" && id > 0,
  );
}

function hasCover(game: Record<string, unknown>): boolean {
  if (
    typeof game.cover_url === "string" && game.cover_url.trim().length > 0
  ) {
    return true;
  }
  const cover = game.cover;
  return Boolean(
    cover && typeof cover === "object" &&
      typeof (cover as Record<string, unknown>).url === "string" &&
      ((cover as Record<string, unknown>).url as string).trim().length > 0,
  );
}

function catalogPayload(
  game: Record<string, unknown>,
): Record<string, unknown> {
  const firstReleaseDate = typeof game.first_release_date === "string"
    ? new Date(game.first_release_date)
    : null;
  return {
    id: game.id,
    name: game.name,
    cover_url: game.cover_url ?? null,
    summary: game.summary ?? null,
    storyline: game.storyline ?? null,
    rating: game.rating ?? null,
    release_year: firstReleaseDate && !Number.isNaN(firstReleaseDate.getTime())
      ? String(firstReleaseDate.getUTCFullYear())
      : "N/A",
    genres: Array.isArray(game.genres) ? game.genres : [],
    platforms: Array.isArray(game.platforms) ? game.platforms : [],
    raw_data: game,
    updated_at: new Date().toISOString(),
  };
}

serve(async (req: Request) => {
  if (req.method === "OPTIONS") {
    return new Response("ok", { headers: corsHeaders });
  }
  if (req.method !== "POST") {
    return jsonResponse({ error: "Método HTTP não permitido." }, 405);
  }

  try {
    const supabaseUrl = Deno.env.get("SUPABASE_URL");
    const anonKey = Deno.env.get("SUPABASE_ANON_KEY");
    const serviceRoleKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");
    const authorization = req.headers.get("Authorization");

    if (!supabaseUrl || !anonKey || !serviceRoleKey) {
      return jsonResponse(
        { error: "Configuração do servidor incompleta." },
        500,
      );
    }
    if (!authorization) {
      return jsonResponse({ error: "Autenticação obrigatória." }, 401);
    }

    const authClient = createClient(supabaseUrl, anonKey, {
      global: { headers: { Authorization: authorization } },
      auth: { persistSession: false },
    });
    const { data: userData, error: userError } = await authClient.auth
      .getUser();
    if (userError || !userData.user) {
      return jsonResponse({ error: "Sessão inválida." }, 401);
    }

    const userId = userData.user.id;
    const admin = createClient(supabaseUrl, serviceRoleKey, {
      auth: { persistSession: false },
    });

    const { data: libraryRows, error: libraryError } = await admin
      .from("library_entries")
      .select("game_id,is_favorite,game:games(raw_data)")
      .eq("user_id", userId);
    if (libraryError) throw libraryError;

    const rows = Array.isArray(libraryRows) ? libraryRows : [];
    const libraryIds = new Set<number>(
      rows
        .map((row: any) => row.game_id)
        .filter((id: unknown): id is number => typeof id === "number"),
    );
    const favorites = rows.filter((row: any) => row.is_favorite === true);

    if (favorites.length === 0) {
      const { error } = await admin
        .from("user_recommendations")
        .delete()
        .eq("user_id", userId);
      if (error) throw error;
      return jsonResponse({ recommendations: 0, reason: "no_favorites" });
    }

    const candidates = new Map<
      number,
      { score: number; sources: Set<number> }
    >();
    for (const favorite of favorites) {
      const favoriteId = favorite.game_id as number;
      for (
        const candidateId of similarIdsFromGame(gameFromRelation(favorite.game))
      ) {
        if (libraryIds.has(candidateId)) continue;
        const current = candidates.get(candidateId) ?? {
          score: 0,
          sources: new Set<number>(),
        };
        if (!current.sources.has(favoriteId)) {
          current.score += 1;
          current.sources.add(favoriteId);
        }
        candidates.set(candidateId, current);
      }
    }

    const rankedCandidates = [...candidates.entries()]
      .sort((a, b) => b[1].score - a[1].score || a[0] - b[0])
      .slice(0, 50);
    const candidateIds = rankedCandidates.map(([gameId]) => gameId);

    if (candidateIds.length === 0) {
      const { error } = await admin
        .from("user_recommendations")
        .delete()
        .eq("user_id", userId);
      if (error) throw error;
      return jsonResponse({ recommendations: 0, reason: "no_candidates" });
    }

    const { data: catalogRows, error: catalogError } = await admin
      .from("games")
      .select("id,cover_url,raw_data")
      .in("id", candidateIds);
    if (catalogError) throw catalogError;

    const existingIds = new Set<number>(
      (catalogRows ?? [])
        .filter((game: any) =>
          hasCover(game) ||
          (game.raw_data && typeof game.raw_data === "object" &&
            hasCover(game.raw_data as Record<string, unknown>))
        )
        .map((game: any) => game.id as number),
    );
    const missingIds = candidateIds.filter((id) => !existingIds.has(id));

    if (missingIds.length > 0) {
      const proxyResponse = await fetch(
        `${supabaseUrl}/functions/v1/igdb-proxy`,
        {
          method: "POST",
          headers: {
            "Content-Type": "application/json",
            apikey: anonKey,
            Authorization: authorization,
          },
          body: JSON.stringify({ ids: missingIds, limit: 50 }),
        },
      );
      if (!proxyResponse.ok) {
        throw new Error(`IGDB_PROXY_${proxyResponse.status}`);
      }

      const proxyData = await proxyResponse.json();
      const games = Array.isArray(proxyData)
        ? proxyData
        : Array.isArray(proxyData?.games)
        ? proxyData.games
        : [];
      const validGames = games.filter(
        (game: unknown): game is Record<string, unknown> =>
          Boolean(game) && typeof game === "object" &&
          typeof (game as Record<string, unknown>).id === "number" &&
          typeof (game as Record<string, unknown>).name === "string" &&
          hasCover(game as Record<string, unknown>),
      );
      if (validGames.length > 0) {
        const { error } = await admin
          .from("games")
          .upsert(validGames.map(catalogPayload), { onConflict: "id" });
        if (error) throw error;
        for (const game of validGames) existingIds.add(game.id as number);
      }
    }

    const generatedAt = new Date().toISOString();
    const recommendationRows = rankedCandidates
      .filter(([gameId]) => existingIds.has(gameId))
      .map(([gameId, rank]) => ({
        user_id: userId,
        game_id: gameId,
        score: rank.score,
        source_favorite_ids: [...rank.sources],
        generated_at: generatedAt,
      }));

    // Só substitui o cache depois que catálogo e candidatos foram resolvidos.
    const { error: deleteError } = await admin
      .from("user_recommendations")
      .delete()
      .eq("user_id", userId);
    if (deleteError) throw deleteError;

    if (recommendationRows.length > 0) {
      const { error: insertError } = await admin
        .from("user_recommendations")
        .insert(recommendationRows);
      if (insertError) throw insertError;
    }

    return jsonResponse({ recommendations: recommendationRows.length });
  } catch (error) {
    console.error("Falha ao atualizar recomendações:", error);
    return jsonResponse({
      error: "Não foi possível atualizar as recomendações.",
    }, 500);
  }
});
