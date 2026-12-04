interface TokenCache {
  accessToken: string;
  expiresAt: number;
}

let tokenCache: TokenCache | null = null;

export async function getTwitchAccessToken(
  clientId: string,
  clientSecret: string,
): Promise<string> {
  const now = Date.now();
  if (tokenCache && now < tokenCache.expiresAt - 60_000) {
    return tokenCache.accessToken;
  }

  const params = new URLSearchParams({
    client_id: clientId,
    client_secret: clientSecret,
    grant_type: "client_credentials",
  });
  const response = await fetch("https://id.twitch.tv/oauth2/token", {
    method: "POST",
    headers: { "Content-Type": "application/x-www-form-urlencoded" },
    body: params.toString(),
  });

  if (!response.ok) {
    console.error(`Falha na autenticação Twitch (HTTP ${response.status})`);
    throw new Error(`TWITCH_${response.status}`);
  }

  const data = await response.json();
  if (!data.access_token || typeof data.access_token !== "string") {
    throw new Error("Resposta da Twitch sem access_token válido.");
  }

  tokenCache = {
    accessToken: data.access_token,
    expiresAt: now + data.expires_in * 1000,
  };
  return tokenCache.accessToken;
}

export async function fetchIgdb(
  endpoint: string,
  body: string,
  clientId: string,
  accessToken: string,
): Promise<any[]> {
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
    console.error(
      `Erro na consulta IGDB/${endpoint} (HTTP ${response.status}): ${errorText}`,
    );
    throw new Error(`IGDB_${response.status}`);
  }

  const data = await response.json();
  return Array.isArray(data) ? data : [];
}

export function parsePositiveIds(value: unknown, max = 30): number[] {
  if (!Array.isArray(value)) return [];
  return value
    .map((v: unknown) => (typeof v === "number" ? v : Number(v)))
    .filter((n: number) => Number.isSafeInteger(n) && n > 0)
    .slice(0, max);
}
