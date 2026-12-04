import { fetchIgdb, parsePositiveIds } from "./igdb_client.ts";

function formatCoverUrl(rawUrl?: string): string | null {
  if (!rawUrl) return null;
  let formatted = rawUrl;
  if (formatted.startsWith("//")) {
    formatted = "https:" + formatted;
  }
  return formatted.replace("t_thumb", "t_cover_big");
}

const MAIN_GAME_TYPES = "0,8,9,10,11";
const CATALOG_SORTS = ["popularity", "rating", "newest", "name"];

function toYear(value: unknown): number | null {
  const n = typeof value === "number" ? value : parseInt(String(value), 10);
  return Number.isInteger(n) && n >= 1950 && n <= 2100 ? n : null;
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
    rating: typeof game.total_rating === "number"
      ? Math.round(game.total_rating * 10) / 10
      : null,
    platforms: Array.isArray(game.platforms)
      ? game.platforms.map((p: any) => p.name).filter(Boolean)
      : [],
    similar_games: [],
    game_type: gameType,
  };
}

export async function handleFilterOptions(
  clientId: string,
  accessToken: string,
) {
  const load = async (endpoint: string) => {
    const rows = await fetchIgdb(
      endpoint,
      `fields id,name; sort name asc; limit 500;`,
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

  return {
    genres,
    platforms,
    themes,
    game_modes: gameModes,
    perspectives,
    languages,
  };
}

export async function handleCatalog(
  body: Record<string, unknown>,
  clientId: string,
  accessToken: string,
) {
  const offset = typeof body.offset === "number" && Number.isFinite(body.offset)
    ? Math.max(Math.floor(body.offset), 0)
    : 0;
  if (offset >= 5000) return [];
  const requestedLimit =
    typeof body.limit === "number" && Number.isFinite(body.limit)
      ? Math.floor(body.limit)
      : 24;
  const limit = Math.min(Math.max(requestedLimit, 1), 50, 5000 - offset);
  const sort =
    typeof body.sort === "string" && CATALOG_SORTS.includes(body.sort)
      ? body.sort
      : "popularity";

  const where: string[] = [`game_type = (${MAIN_GAME_TYPES})`, "cover != null"];
  const genres = parsePositiveIds(body.genres);
  const platforms = parsePositiveIds(body.platforms);
  const themes = parsePositiveIds(body.themes);
  const gameModes = parsePositiveIds(body.game_modes);
  const perspectives = parsePositiveIds(body.perspectives);
  const languages = parsePositiveIds(body.languages);
  if (genres.length) where.push(`genres = (${genres.join(",")})`);
  if (platforms.length) where.push(`platforms = (${platforms.join(",")})`);
  if (themes.length) where.push(`themes = (${themes.join(",")})`);
  if (gameModes.length) where.push(`game_modes = (${gameModes.join(",")})`);
  if (perspectives.length) {
    where.push(`player_perspectives = (${perspectives.join(",")})`);
  }
  if (languages.length) {
    where.push(`language_supports.language = (${languages.join(",")})`);
  }

  const yearFrom = toYear(body.year_from);
  const yearTo = toYear(body.year_to);
  if (yearFrom !== null) {
    where.push(
      `first_release_date >= ${Math.floor(Date.UTC(yearFrom, 0, 1) / 1000)}`,
    );
  }
  if (yearTo !== null) {
    where.push(
      `first_release_date <= ${
        Math.floor(Date.UTC(yearTo, 11, 31, 23, 59, 59) / 1000)
      }`,
    );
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
