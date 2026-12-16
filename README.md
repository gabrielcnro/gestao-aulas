# Gestão de Aulas: Beach Tennis

App de aulas com duas telas sobre o mesmo banco no Supabase:

- **[aluno.html](aluno.html):** o aluno vê as aulas, desmarca (com crédito de reposição até 2h antes), repõe em turmas do seu nível, acompanha presença, créditos e a própria evolução.
- **[gestor.html](gestor.html):** grade semanal, chamada, turmas fixas, cadastro de alunos (senha inicial 123456), créditos, níveis A–D, avaliação de golpes e táticas, financeiro e avisos.

Banco: `schema.sql` (histórico em `supabase/migrations/`). Detalhes em [LEIA-ME.md](LEIA-ME.md).
