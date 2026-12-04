-- Comunidade: estatísticas agregadas e avaliações públicas por jogo.
--
-- A biblioteca continua privada (RLS por usuário). O que sai dela são:
--   1. contagens agregadas por status (sem identificar ninguém);
--   2. avaliações/anotações que o próprio usuário marcou como públicas
--      (library_entries.is_public = true, padrão false).

ALTER TABLE public.library_entries
    ADD COLUMN IF NOT EXISTS is_public BOOLEAN NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS idx_library_entries_game_public
    ON public.library_entries(game_id, updated_at DESC)
    WHERE is_public = true;

-- Estatísticas agregadas do jogo.
CREATE OR REPLACE FUNCTION public.game_community_stats(p_game_id INTEGER)
RETURNS TABLE (
    want_count BIGINT,
    playing_count BIGINT,
    played_count BIGINT,
    owned_count BIGINT,
    review_count BIGINT,
    avg_rating NUMERIC
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT
        count(*) FILTER (WHERE status = 'wishlist'),
        count(*) FILTER (WHERE status = 'playing'),
        count(*) FILTER (WHERE status = 'completed'),
        count(*) FILTER (WHERE status = 'owned'),
        count(*) FILTER (
            WHERE is_public
              AND (user_rating IS NOT NULL OR nullif(btrim(notes), '') IS NOT NULL)
        ),
        round(avg(user_rating), 1)
    FROM public.library_entries
    WHERE game_id = p_game_id;
$$;

-- Avaliações públicas do jogo (mais recentes primeiro).
CREATE OR REPLACE FUNCTION public.game_public_reviews(
    p_game_id INTEGER,
    p_limit INTEGER DEFAULT 20,
    p_offset INTEGER DEFAULT 0
)
RETURNS TABLE (
    user_id UUID,
    display_name TEXT,
    avatar_url TEXT,
    user_rating INTEGER,
    notes TEXT,
    status TEXT,
    updated_at TIMESTAMPTZ
)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path = public
AS $$
    SELECT
        le.user_id,
        coalesce(
            nullif(btrim(u.raw_user_meta_data ->> 'full_name'), ''),
            nullif(btrim(u.raw_user_meta_data ->> 'name'), ''),
            nullif(btrim(u.raw_user_meta_data ->> 'user_name'), ''),
            'Jogador'
        ),
        coalesce(
            u.raw_user_meta_data ->> 'avatar_url',
            u.raw_user_meta_data ->> 'picture'
        ),
        le.user_rating,
        nullif(btrim(le.notes), ''),
        le.status,
        le.updated_at
    FROM public.library_entries le
    JOIN auth.users u ON u.id = le.user_id
    WHERE le.game_id = p_game_id
      AND le.is_public
      AND (le.user_rating IS NOT NULL OR nullif(btrim(le.notes), '') IS NOT NULL)
    ORDER BY le.updated_at DESC
    LIMIT least(greatest(p_limit, 1), 50)
    OFFSET greatest(p_offset, 0);
$$;

REVOKE ALL ON FUNCTION public.game_community_stats(INTEGER) FROM PUBLIC;
REVOKE ALL ON FUNCTION public.game_public_reviews(INTEGER, INTEGER, INTEGER) FROM PUBLIC;
GRANT EXECUTE ON FUNCTION public.game_community_stats(INTEGER) TO anon, authenticated;
GRANT EXECUTE ON FUNCTION public.game_public_reviews(INTEGER, INTEGER, INTEGER) TO anon, authenticated;
