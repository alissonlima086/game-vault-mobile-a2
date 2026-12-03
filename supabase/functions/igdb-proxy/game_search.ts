export interface GameSearchFilters {
  contentType: "all" | "main" | "additional";
  releasePeriod: "all" | "released" | "upcoming";
}

export interface HybridSearchQueries {
  prefix: string;
  similarity: string;
  broaderPrefix?: string;
}

const GAME_FIELDS = [
  "id",
  "name",
  "alternative_names.name",
  "summary",
  "storyline",
  "cover.url",
  "genres.name",
  "first_release_date",
  "rating",
  "rating_count",
  "total_rating",
  "total_rating_count",
  "platforms.name",
  "similar_games",
  "category",
  "game_type",
  "parent_game",
  "version_parent",
].join(",");

function sanitizeSearchQuery(query: string): string {
  return query
    .replace(/\\/g, "\\\\")
    .replace(/"/g, '\\"')
    .replace(/;/g, "")
    .trim();
}

export function normalizeSearchText(value: string): string {
  return value
    .normalize("NFD")
    .replace(/[\u0300-\u036f]/g, "")
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, " ")
    .trim();
}

function buildFilterExpressions(filters: GameSearchFilters): string[] {
  const expressions: string[] = [];
  if (filters.contentType === "main") {
    expressions.push("game_type = (0,8,9,10,11)");
  } else if (filters.contentType === "additional") {
    expressions.push("game_type = (1,2,3,4,6,7,13)");
  }

  const nowInSeconds = Math.floor(Date.now() / 1000);
  if (filters.releasePeriod === "released") {
    expressions.push(`first_release_date <= ${nowInSeconds}`);
  } else if (filters.releasePeriod === "upcoming") {
    expressions.push(`first_release_date > ${nowInSeconds}`);
  }
  return expressions;
}

function whereClause(expressions: string[]): string {
  return expressions.length > 0 ? `where ${expressions.join(" & ")};` : "";
}

export function buildHybridSearchQueries(
  query: string,
  limit: number,
  filters: GameSearchFilters,
): HybridSearchQueries {
  const sanitized = sanitizeSearchQuery(query);
  const fetchLimit = Math.min(Math.max(limit * 2, 40), 100);
  const sharedFilters = buildFilterExpressions(filters);
  const prefixFilters = [`name ~ "${sanitized}"*`, ...sharedFilters];

  const result: HybridSearchQueries = {
    prefix: `
      fields ${GAME_FIELDS};
      ${whereClause(prefixFilters)}
      limit ${fetchLimit};
    `.trim(),
    similarity: `
      search "${sanitized}";
      fields ${GAME_FIELDS};
      ${whereClause(sharedFilters)}
      limit ${fetchLimit};
    `.trim(),
  };

  // A IGDB trata pontuação literalmente no prefixo. Uma consulta mais ampla
  // permite encontrar "Pathfinder: Wrath" quando o texto é "Pathfinder w".
  const broaderText = query.replace(/\s+\S*$/, "").trim();
  if (broaderText.length >= 2 && broaderText !== query) {
    const broaderLimit = Math.min(Math.max(fetchLimit * 2, 80), 100);
    const broaderFilters = [
      `name ~ "${sanitizeSearchQuery(broaderText)}"*`,
      ...sharedFilters,
    ];
    result.broaderPrefix = `
      fields ${GAME_FIELDS};
      ${whereClause(broaderFilters)}
      limit ${broaderLimit};
    `.trim();
  }

  return result;
}

export function buildGamesByIdsQuery(ids: number[], limit: number): string {
  return `
    where id = (${ids.join(",")});
    fields ${GAME_FIELDS};
    limit ${limit};
  `.trim();
}

function gameNames(game: any): string[] {
  return [
    game?.name,
    ...(Array.isArray(game?.alternative_names)
      ? game.alternative_names.map((item: any) => item?.name)
      : []),
  ].filter((name: unknown): name is string => typeof name === "string");
}

export function matchesNormalizedPrefix(game: any, query: string): boolean {
  const normalizedQuery = normalizeSearchText(query);
  return gameNames(game).some((name) =>
    normalizeSearchText(name).startsWith(normalizedQuery)
  );
}

export function mergeUniqueGames(...groups: any[][]): any[] {
  const games = new Map<number, any>();
  for (const game of groups.flat()) {
    if (game && typeof game.id === "number" && !games.has(game.id)) {
      games.set(game.id, game);
    }
  }
  return [...games.values()];
}

function formatCoverUrl(rawUrl?: string): string | null {
  if (!rawUrl) return null;
  const url = rawUrl.startsWith("//") ? `https:${rawUrl}` : rawUrl;
  return url.replace("t_thumb", "t_cover_big");
}

export function formatGames(
  rawGames: any[],
  query: string,
  limit: number,
  requireCover = false,
): Record<string, unknown>[] {
  const normalizedQuery = normalizeSearchText(query);
  const primaryGameTypes = [0, 8, 9, 10, 11];

  const matchRank = (game: any): number => {
    if (!normalizedQuery) return 3;
    const names = gameNames(game).map(normalizeSearchText);
    if (names.some((name) => name === normalizedQuery)) return 0;
    if (names.some((name) => name.startsWith(normalizedQuery))) return 1;
    if (names.some((name) => name.includes(normalizedQuery))) return 2;
    return 3;
  };

  return rawGames
    .map((game, igdbRank) => ({ ...game, _igdbRank: igdbRank }))
    .filter((game) =>
      game?.name &&
      game.category !== 5 &&
      game.category !== 12 &&
      game.category !== 14 &&
      (!requireCover || Boolean(game.cover?.url))
    )
    .sort((a, b) => {
      const rankDifference = matchRank(a) - matchRank(b);
      if (rankDifference !== 0) return rankDifference;

      const aType = typeof a.game_type === "number" ? a.game_type : a.category;
      const bType = typeof b.game_type === "number" ? b.game_type : b.category;
      const typeDifference = (primaryGameTypes.includes(aType) ? 0 : 1) -
        (primaryGameTypes.includes(bType) ? 0 : 1);
      if (typeDifference !== 0) return typeDifference;

      const ratingDifference = (b.total_rating_count ?? b.rating_count ?? 0) -
        (a.total_rating_count ?? a.rating_count ?? 0);
      return ratingDifference !== 0
        ? ratingDifference
        : a._igdbRank - b._igdbRank;
    })
    .slice(0, limit)
    .map((game) => ({
      id: game.id,
      name: game.name || "Jogo sem título",
      summary: game.summary || null,
      storyline: game.storyline || null,
      cover_url: formatCoverUrl(game.cover?.url),
      genres: Array.isArray(game.genres)
        ? game.genres.map((genre: any) => genre.name).filter(Boolean)
        : [],
      first_release_date: game.first_release_date
        ? new Date(game.first_release_date * 1000).toISOString()
        : null,
      rating: typeof game.rating === "number"
        ? Math.round(game.rating * 10) / 10
        : typeof game.total_rating === "number"
        ? Math.round(game.total_rating * 10) / 10
        : null,
      platforms: Array.isArray(game.platforms)
        ? game.platforms.map((platform: any) => platform.name).filter(Boolean)
        : [],
      similar_games: Array.isArray(game.similar_games)
        ? game.similar_games.filter((id: any) => typeof id === "number")
        : [],
    }));
}
