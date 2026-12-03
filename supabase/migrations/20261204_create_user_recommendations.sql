-- Recomendações personalizadas calculadas a partir dos jogos favoritos.
CREATE TABLE IF NOT EXISTS public.user_recommendations (
    user_id UUID NOT NULL REFERENCES auth.users(id) ON DELETE CASCADE,
    game_id INTEGER NOT NULL REFERENCES public.games(id) ON DELETE CASCADE,
    score INTEGER NOT NULL CHECK (score > 0),
    source_favorite_ids INTEGER[] NOT NULL DEFAULT '{}',
    generated_at TIMESTAMPTZ NOT NULL DEFAULT now(),
    PRIMARY KEY (user_id, game_id)
);

CREATE INDEX IF NOT EXISTS idx_user_recommendations_user_score
    ON public.user_recommendations(user_id, score DESC, generated_at DESC);

ALTER TABLE public.user_recommendations ENABLE ROW LEVEL SECURITY;

DROP POLICY IF EXISTS "Usuário lê apenas as próprias recomendações"
    ON public.user_recommendations;
CREATE POLICY "Usuário lê apenas as próprias recomendações"
    ON public.user_recommendations
    FOR SELECT
    TO authenticated
    USING (auth.uid() = user_id);

-- A escrita fica restrita à Edge Function, que utiliza a service role.
