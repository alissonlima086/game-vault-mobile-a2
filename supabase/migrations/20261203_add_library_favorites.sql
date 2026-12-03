-- Favorito pessoal do usuário para cada jogo de sua biblioteca.
ALTER TABLE public.library_entries
    ADD COLUMN IF NOT EXISTS is_favorite BOOLEAN NOT NULL DEFAULT false;

CREATE INDEX IF NOT EXISTS idx_library_entries_user_favorite
    ON public.library_entries(user_id, is_favorite)
    WHERE is_favorite = true;
