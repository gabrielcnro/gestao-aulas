const CFG_OK=window.CFG&&/^https:\/\//.test(CFG.URL)&&CFG.KEY&&!/COLE_AQUI/.test(CFG.KEY);
const sb=CFG_OK?supabase.createClient(CFG.URL,CFG.KEY):null;
const $=s=>document.querySelector(s);
const esc=s=>String(s??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
const DS=['dom','seg','ter','qua','qui','sex','sáb'],DIAS=['Domingo','Segunda','Terça','Quarta','Quinta','Sexta','Sábado'];
const iso=d=>d.getFullYear()+'-'+String(d.getMonth()+1).padStart(2,'0')+'-'+String(d.getDate()).padStart(2,'0');
const add=(d,n)=>{const x=new Date(d);x.setDate(x.getDate()+n);return x};
const pd=s=>new Date(s+'T12:00:00'),br=s=>pd(s).toLocaleDateString('pt-BR',{day:'2-digit',month:'2-digit'});
const hm=t=>t.slice(0,5),money=v=>Number(v).toLocaleString('pt-BR',{style:'currency',currency:'BRL'});
function toast(m){const t=$('#toast');t.textContent=m;t.hidden=false;clearTimeout(toast.h);toast.h=setTimeout(()=>t.hidden=true,3500)}
const sair=async()=>{await sb.auth.signOut();location.reload()};
const TERMOS_VERSAO='2026-12-16';   // mude a data quando alterar os Termos ou a Política: todos aceitam de novo
const SENHA_MIN=8;
const LINKS_LEGAIS=`<a href="termos.html" target="_blank">Termos de Uso</a> · <a href="privacidade.html" target="_blank">Política de Privacidade</a>`;
const traduz=m=>({'Invalid login credentials':'E-mail ou senha incorretos.','User already registered':'Já existe uma conta com esse e-mail.','Email not confirmed':'Confirme seu e-mail pelo link enviado antes de entrar.','New password should be different from the old password.':'A nova senha precisa ser diferente da atual.','Password should be at least 6 characters.':'A senha precisa ter pelo menos 6 caracteres.',[`Password should be at least ${SENHA_MIN} characters.`]:`A senha precisa ter pelo menos ${SENHA_MIN} caracteres.`}[m]||(/rate limit|too many/i.test(m)?'Muitas tentativas. Espere alguns minutos e tente de novo.':m));
const senhaFraca=s=>s.length<SENHA_MIN?`A senha precisa ter pelo menos ${SENHA_MIN} caracteres.`:/^\d+$/.test(s)||/^(.)\1+$/.test(s)||['12345678','123456789','senha123','password','qwerty123'].includes(s.toLowerCase())?'Essa senha é fácil demais de adivinhar. Misture letras e números.':'';
const aceiteHTML=`<label class="chk aceite"><input type="checkbox" name="aceite" required> <span>Li e aceito os ${LINKS_LEGAIS}.</span></label>`;

// Aviso de cookies/armazenamento (só armazenamento essencial: nenhum cookie de rastreamento).
function avisoCookies(){
 if(localStorage.getItem('aviso_cookies')===TERMOS_VERSAO)return;
 const d=document.createElement('div');d.id='aviso-cookies';d.setAttribute('role','region');d.setAttribute('aria-label','Aviso de privacidade');
 d.innerHTML=`<p><b>Privacidade:</b> este app não usa cookies de publicidade nem de rastreamento. Guardamos no seu navegador só o essencial para manter você conectado. <a href="privacidade.html#cookies" target="_blank">Saiba mais</a></p><button class="b" type="button">Entendi</button>`;
 d.querySelector('button').onclick=()=>{localStorage.setItem('aviso_cookies',TERMOS_VERSAO);d.remove()};
 document.body.appendChild(d);
}
document.addEventListener('DOMContentLoaded',avisoCookies);

function authView(app,signup,done){
 let cad=false;
 const draw=()=>{app.innerHTML=`<form class="auth"><span class="kicker">${cad?'Novo aluno':'Beach Tennis'}</span><h1>${cad?'Criar conta':'Entrar'}</h1>${cad?'<input name="nome" placeholder="Nome completo" required autocomplete="name"><input name="tel" placeholder="WhatsApp" autocomplete="tel">':''}<input name="email" type="email" placeholder="E-mail" required autocomplete="email"><input name="senha" type="password" placeholder="${cad?`Senha (mínimo ${SENHA_MIN} caracteres)`:'Senha'}" ${cad?`minlength="${SENHA_MIN}"`:''} required autocomplete="${cad?'new-password':'current-password'}">${cad?aceiteHTML:''}<p class="err" id="err"></p><button class="b">${cad?'Criar conta':'Entrar'}</button>${!cad&&signup?'<p class="hint">Primeiro acesso? Entre com o e-mail cadastrado na escola e a senha inicial que você recebeu. Esqueceu a senha? Peça à escola para redefinir.</p>':''}${signup?`<button type="button" class="g" id="alt">${cad?'Já tenho conta':'Criar conta de aluno'}</button>`:''}<p class="legal">${LINKS_LEGAIS}</p></form>`;
  if($('#alt'))$('#alt').onclick=()=>{cad=!cad;draw()};
  $('form').onsubmit=async e=>{e.preventDefault();const f=Object.fromEntries(new FormData(e.target)),btn=e.target.querySelector('.b');
   if(cad){const w=senhaFraca(f.senha);if(w)return $('#err').textContent=w}
   btn.disabled=true;
   const r=cad?await sb.auth.signUp({email:f.email,password:f.senha,options:{data:{nome:f.nome,tel:f.tel,aceite_versao:TERMOS_VERSAO}}}):await sb.auth.signInWithPassword({email:f.email,password:f.senha});
   btn.disabled=false;
   if(r.error)$('#err').textContent=traduz(r.error.message);else if(cad&&!r.data.session)$('#err').textContent='Conta criada. Confirme pelo link enviado ao seu e-mail e depois entre.';else done()}};
 draw();
}
function novaSenhaView(app,p){
 app.innerHTML=`<form class="auth" id="ns"><span class="kicker">Primeiro acesso</span><h1>Crie sua senha</h1><p class="mu">Olá, ${esc(p.nome.split(' ')[0])}! Por segurança, troque a senha inicial por uma só sua, com pelo menos ${SENHA_MIN} caracteres, misturando letras e números.</p><input name="s1" type="password" placeholder="Nova senha" minlength="${SENHA_MIN}" required autocomplete="new-password"><input name="s2" type="password" placeholder="Repita a nova senha" minlength="${SENHA_MIN}" required autocomplete="new-password">${p.aceite_versao===TERMOS_VERSAO?'':aceiteHTML}<p class="err" id="err"></p><button class="b">Salvar e entrar</button><button type="button" class="g" onclick="sair()">Sair</button></form>`;
 $('#ns').onsubmit=async e=>{e.preventDefault();const f=Object.fromEntries(new FormData(e.target)),err=$('#err'),btn=e.target.querySelector('.b');
  if(f.s1!==f.s2)return err.textContent='As duas senhas não são iguais.';
  const w=senhaFraca(f.s1);if(w)return err.textContent=w;
  btn.disabled=true;const r=await sb.auth.updateUser({password:f.s1});
  if(r.error){btn.disabled=false;return err.textContent=traduz(r.error.message)}
  const r2=await sb.rpc('senha_trocada');if(r2.error){btn.disabled=false;return err.textContent=r2.error.message}
  if(f.aceite)await sb.rpc('aceitar_termos',{p_versao:TERMOS_VERSAO});
  location.reload()};
}
function termosView(app,p){
 app.innerHTML=`<form class="auth" id="tv"><span class="kicker">${p.aceite_versao?'Atualização':'Antes de começar'}</span><h1>Termos e privacidade</h1><p class="mu">${p.aceite_versao?'Atualizamos os Termos de Uso e a Política de Privacidade.':'Para usar o app, leia e aceite os Termos de Uso e a Política de Privacidade.'} Eles explicam as regras das aulas, quais dados guardamos, por quê, e como você pode ver, corrigir ou apagar seus dados.</p>${aceiteHTML}<p class="err" id="err"></p><button class="b">Continuar</button><button type="button" class="g" onclick="sair()">Sair</button></form>`;
 $('#tv').onsubmit=async e=>{e.preventDefault();const r=await sb.rpc('aceitar_termos',{p_versao:TERMOS_VERSAO});if(r.error)return $('#err').textContent=r.error.message;location.reload()};
}
async function boot(app,{role,signup}){
 if(!sb){app.innerHTML=`<div class="auth"><h1>Falta configurar</h1><p>Preencha a URL e a chave <b>anon public</b> do Supabase no arquivo <code>config.js</code> (veja o LEIA-ME).</p></div>`;return null}
 const {data:{session}}=await sb.auth.getSession();
 if(!session){authView(app,signup,()=>location.reload());return null}
 const {data:p,error}=await sb.from('profiles').select('*').eq('id',session.user.id).single();
 if(!p){app.innerHTML=`<div class="auth"><h1>Perfil não encontrado</h1><p>${esc(error?.message||'')}</p><p>Confira se o <code>schema.sql</code> foi rodado no Supabase.</p><button class="b" onclick="sair()">Sair</button></div>`;return null}
 if(p.trocar_senha){novaSenhaView(app,p);return null}
 if(p.aceite_versao!==TERMOS_VERSAO){termosView(app,p);return null}
 if(role==='gestor'&&p?.role!=='gestor'){app.innerHTML=`<div class="auth"><h1>Sem acesso</h1><p>Esta conta não é de gestor.</p><button class="b" onclick="sair()">Sair</button></div>`;return null}
 return p;
}
// níveis, notas e horários
const NIVEIS=['A','B','C','D'],nivelOk=(aluno,turma)=>'DCBA'.indexOf(turma)<='DCBA'.indexOf(aluno);
const NOTAS=['','Iniciando','Em desenvolvimento','Regular','Bom','Ótimo'];
const dots=n=>`<span class="dots" title="${n} de 5">${[1,2,3,4,5].map(i=>`<i class="${i<=n?'on':''}"></i>`).join('')}</span>`;
const inicio=(d,ini)=>new Date(d+'T'+ini);
const hora=dt=>dt.toLocaleTimeString('pt-BR',{hour:'2-digit',minute:'2-digit'});
const quando=dt=>(iso(dt)===iso(new Date())?'hoje':iso(dt)===iso(add(new Date(),1))?'amanhã':br(iso(dt)))+' às '+hora(dt);
const TIPOS={fixo:'turma',reposicao:'reposição',experimental:'experimental',regular:'avulso'};
const ORIGENS={desmarcou:'aula desmarcada',aula_cancelada:'aula cancelada',gestor:'dado pela gestão'};
const diasAte=s=>Math.round((pd(s)-pd(iso(new Date())))/864e5);
const media=it=>it.length?(it.reduce((s,i)=>s+i.nota,0)/it.length).toLocaleString('pt-BR',{maximumFractionDigits:1}):'–';
const porHab=(its,habs)=>{const k=i=>{const h=habs.find(x=>x.id===i.habilidade_id);return h?(h.categoria==='Golpes'?0:1)*1e4+h.ordem:9e9};return [...its].sort((a,b)=>k(a)-k(b))};
