import { fetchIgdb, parsePositiveIds } from "./igdb_client.ts";

function igdbImage(imageId: unknown, size: string): string | null {
  return typeof imageId === "string" && /^[a-z0-9]+$/i.test(imageId)
    ? `https://images.igdb.com/igdb/image/upload/${size}/${imageId}.jpg`
    : null;
}

export async function handleDetails(
  gameId: number,
  clientId: string,
  accessToken: string,
) {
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
  const companies = Array.isArray(game.involved_companies)
    ? game.involved_companies
    : [];
  const companyNames = (role: "developer" | "publisher") => [
    ...new Set(
      companies
        .filter((c: any) => c?.[role] === true && c?.company?.name)
        .map((c: any) => c.company.name as string),
    ),
  ];

  const collection = Array.isArray(game.collections)
    ? game.collections[0]
    : null;
  const beat = Array.isArray(beats) ? beats[0] : null;
  const seconds = (
    v: unknown,
  ) => (typeof v === "number" && v > 0 ? Math.round(v) : null);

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
        .filter((v: any) =>
          typeof v?.video_id === "string" && /^[\w-]{6,20}$/.test(v.video_id)
        )
        .map((v: any) => ({ id: v.video_id, name: v.name || "Vídeo" }))
      : [],
    series: collection?.name
      ? {
        name: collection.name,
        game_ids: parsePositiveIds(collection.games, 40).filter((id) =>
          id !== gameId
        ),
      }
      : null,
    websites: Array.isArray(game.websites)
      ? game.websites.map((w: any) => w?.url).filter((u: unknown) =>
        typeof u === "string" && u.startsWith("https://")
      )
      : [],
    rating_count: typeof game.total_rating_count === "number"
      ? game.total_rating_count
      : 0,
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
