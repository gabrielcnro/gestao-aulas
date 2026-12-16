# Gestão de Aulas: gestor + aluno

Dois apps (`gestor.html` e `aluno.html`) sobre o mesmo banco no Supabase (gratuito).

Arquivos: `aluno.html`, `gestor.html`, `common.js`, `config.js`, `style.css`, `schema.sql`. Os seis precisam estar na mesma pasta.

## Publicar (cerca de 15 minutos)
1. Crie um projeto em supabase.com.
2. SQL Editor > New query: cole o `schema.sql` e clique em Run.
3. Authentication > Providers > Email: desligue **Confirm email** (para o aluno entrar logo após criar a conta).
4. Project Settings > API: copie a Project URL e a chave `anon public` para o `config.js`.
5. Abra `aluno.html`, crie sua conta e depois rode no SQL Editor, com o seu e-mail:
   `update profiles set role='gestor' where id=(select id from auth.users where email='SEU@EMAIL');`
6. Hospede esta pasta em Netlify, Vercel ou Cloudflare Pages (arraste a pasta). Os links ficam `.../gestor.html` e `.../aluno.html`.

## Como funciona
- **Turmas fixas:** o gestor coloca cada aluno em uma ou mais turmas (ficha do aluno, aba Alunos). O aluno fica confirmado toda semana sem precisar reservar.
- **Desmarcar:** até 2 horas antes (ajustável em Ajustes) o aluno ganha 1 crédito de reposição. Depois do prazo ele pode desmarcar, mas fica sem crédito. Antes da aula começar, pode voltar para a própria turma se a vaga ainda estiver livre.
- **Créditos:** valem 30 dias (ajustável). O aluno usa 1 crédito para repor em qualquer turma com vaga dentro do nível dele. Se desmarcar a reposição no prazo, o crédito volta. O gestor pode dar ou remover créditos na ficha do aluno.
- **Níveis:** A repõe em A, B, C e D; B em B, C e D; C em C e D; D só em D. O aluno vê todas as turmas, mas só entra nas permitidas.
- **Cancelar uma aula** (chuva, feriado): na grade, clique na aula e em "Cancelar a aula deste dia". Os alunos confirmados ganham crédito.
- **Lista de espera:** aula lotada coloca o aluno na espera. Quando alguém desmarca, o primeiro da fila sobe sozinho. Se a vaga nunca abrir, o crédito volta.
- **Evolução:** na ficha do aluno, "Nova avaliação" dá nota de 1 a 5 em cada golpe e tática, com comentário e marcação de foco. O aluno acompanha tudo na aba Evolução, com setas mostrando o que melhorou. A lista de golpes e táticas é editável em Ajustes.
- **Cadastro de alunos pelo gestor:** em Alunos > "+ Novo aluno" (nome, e-mail, WhatsApp, nível e turma). O aluno entra com o e-mail e a senha inicial **123456**, e o app obriga a criar uma senha própria no primeiro acesso. O app gera a mensagem de acesso pronta para mandar no WhatsApp. Se o aluno esquecer a senha, use "Redefinir senha (123456)" na ficha dele.
- **Aula experimental:** quem ainda não tem turma pode fazer 1 aula experimental.
- **Segurança:** o aluno só vê os próprios dados e não consegue mudar o próprio nível, créditos ou papel.

## Problemas comuns
- **"Falta configurar"**: o `config.js` ainda está com `COLE_AQUI`.
- **"Perfil não encontrado"**: o `schema.sql` não foi rodado (ou deu erro). Rode de novo.
- **Conta criada mas não entra**: o Confirm email está ligado (passo 3).
- **gestor.html diz "Sem acesso"**: falta o passo 5. Depois de rodar o comando, saia e entre de novo.

## Ainda não incluído
Pagamento online (Pix/cartão), avisos por WhatsApp ou push, prazo mínimo para cancelar, recuperação de senha pelo app.
