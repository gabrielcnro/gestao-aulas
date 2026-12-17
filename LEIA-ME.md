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
- **Painel:** o aluno abre o app na aba Início, com a próxima aula e a contagem regressiva, créditos, presença, sequência, média, o foco do professor e as conquistas. O gestor abre no Painel, com as aulas de hoje, a ocupação da semana, as mensalidades do mês e quem precisa de atenção (faltas, créditos vencendo, pedidos LGPD).
- **Evolução com gráficos:** radar de golpes e de táticas (atual × anterior) e linha da média geral ao longo do tempo.
- **Marca:** nome, logo e cor ficam no bloco `ESCOLA` do `config.js` (`marca`, `logo`, `cor`). O ícone do app no celular está na pasta `icons/`.
- **Torneios:** na aba Torneios do gestor, crie torneios nos formatos Rei/Rainha da praia (individual, grupos de 4 ou 5), Super 8 (exatamente 8 jogadores, todos jogam com todos, classificação por games) ou grupos + mata-mata (duplas escolhidas pelo aluno ou sorteadas). O aluno joga a categoria do próprio nível ou as acima. O app sorteia os jogos, você lança os placares, gera o mata-mata e encerra; os pontos vão para o ranking anual por categoria (campeão 100, vice 70, 3º 50…), se o torneio valer ranking.
- **Lembretes no celular:** o aluno ativa em Início ou Conta. Ele recebe: aula de amanhã (18h da véspera), vaga liberada na lista de espera, crédito vencendo em 3 dias, aula cancelada, avisos novos e torneios. No iPhone, só com o app adicionado à Tela de Início. O envio usa a função `supabase/functions/push` e um agendamento a cada minuto no banco.
- **Aula experimental:** quem ainda não tem turma pode fazer 1 aula experimental.
- **Segurança:** o aluno só vê os próprios dados e não consegue mudar o próprio nível, créditos ou papel.

## Segurança, cookies e LGPD
- **Dados da escola:** preencha o bloco `ESCOLA` no `config.js` (nome, CNPJ ou CPF, cidade/UF e e-mail de privacidade). Esses dados aparecem na Política de Privacidade e nos Termos de Uso. Enquanto estiverem vazios, os documentos mostram "[a preencher]".
- **Atualizações:** depois de mudar `common.js`, `config.js` ou `style.css`, aumente o número `?v=` nas linhas de cima dos arquivos .html, para o navegador não misturar versão antiga com nova.
- **Documentos:** `privacidade.html` (Política de Privacidade) e `termos.html` (Termos de Uso). Quando mudar um deles, aumente `TERMOS_VERSAO` em `common.js` para todos aceitarem de novo.
- **Aceite:** no cadastro e no primeiro acesso, o aluno precisa aceitar os Termos e a Política. A data e a versão aceitas ficam registradas.
- **Cookies:** o app não usa cookies de rastreamento nem de publicidade. Ele guarda só o login no navegador (armazenamento local), o que é necessário para funcionar. Um aviso explica isso no primeiro acesso.
- **Sem terceiros no navegador:** a biblioteca do Supabase e as fontes ficam na pasta `vendor/`, sem chamadas ao Google Fonts ou a CDNs. Uma política de segurança (CSP) impede o site de carregar qualquer coisa de fora.
- **Direitos do aluno (aba Conta):** corrigir nome e WhatsApp, trocar a senha, baixar todos os seus dados (arquivo JSON) e pedir a exclusão da conta.
- **Pedido de exclusão:** aparece em destaque na aba Alunos do gestor. Responda em até 15 dias com "Excluir conta e dados" na ficha. Os pagamentos ficam guardados sem o nome do aluno (obrigação fiscal).
- **Senhas:** mínimo de 8 caracteres e senhas óbvias são recusadas (a senha inicial 123456 só vale até o primeiro acesso).
- Os textos legais são uma boa base, mas vale a revisão de um advogado.

## Problemas comuns
- **"Falta configurar"**: o `config.js` ainda está com `COLE_AQUI`.
- **"Perfil não encontrado"**: o `schema.sql` não foi rodado (ou deu erro). Rode de novo.
- **Conta criada mas não entra**: o Confirm email está ligado (passo 3).
- **gestor.html diz "Sem acesso"**: falta o passo 5. Depois de rodar o comando, saia e entre de novo.

## Ainda não incluído
Pagamento online (Pix/cartão), avisos por WhatsApp ou push, recuperação de senha pelo app.
