-- 1. Remove a trava de 1 ficha ativa por aluno
ALTER TABLE public.fichas_treino DROP CONSTRAINT IF EXISTS uq_ficha_ativa_por_aluno;
DROP INDEX IF EXISTS public.uq_ficha_ativa_por_aluno;

-- 2. Suporte a dia da semana opcional e ordenação das fichas
ALTER TABLE public.fichas_treino
  ADD COLUMN IF NOT EXISTS dia_semana text CHECK (
    dia_semana IS NULL OR dia_semana IN (
      'domingo', 'segunda', 'terca', 'quarta', 'quinta', 'sexta', 'sabado'
    )
  ),
  ADD COLUMN IF NOT EXISTS ordem smallint NOT NULL DEFAULT 1;

-- 3. Suporte a registro real de carga no histórico (para Evolução de Cargas)
ALTER TABLE public.historico_execucoes
  ADD COLUMN IF NOT EXISTS carga_realizada numeric(6,2),
  ADD COLUMN IF NOT EXISTS series_concluidas smallint;

-- 4. Atualiza GRANTs para incluir as novas colunas
GRANT INSERT (aluno_id, professor_id, titulo, ativa, dia_semana, ordem)
  ON TABLE public.fichas_treino TO authenticated;
GRANT UPDATE (titulo, ativa, dia_semana, ordem)
  ON TABLE public.fichas_treino TO authenticated;

GRANT INSERT (
  aluno_id, ficha_id, exercicio_id, nome_exercicio,
  data_execucao, feedback_fadiga, carga_realizada, series_concluidas
) ON TABLE public.historico_execucoes TO authenticated;
