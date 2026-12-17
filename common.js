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
const sair=async()=>{try{await desativarPush()}catch(e){}await sb.auth.signOut();location.reload()};
const TERMOS_VERSAO='2026-12-17';   // mude a data quando alterar os Termos ou a Política: todos aceitam de novo
const SENHA_MIN=8;
const LINKS_LEGAIS=`<a href="termos.html" target="_blank">Termos de Uso</a> · <a href="privacidade.html" target="_blank">Política de Privacidade</a>`;
const traduz=m=>({'Invalid login credentials':'E-mail ou senha incorretos.','User already registered':'Já existe uma conta com esse e-mail.','Email not confirmed':'Confirme seu e-mail pelo link enviado antes de entrar.','New password should be different from the old password.':'A nova senha precisa ser diferente da atual.','Password should be at least 6 characters.':'A senha precisa ter pelo menos 6 caracteres.',[`Password should be at least ${SENHA_MIN} characters.`]:`A senha precisa ter pelo menos ${SENHA_MIN} caracteres.`}[m]||(/rate limit|too many/i.test(m)?'Muitas tentativas. Espere alguns minutos e tente de novo.':m));
const senhaFraca=s=>s.length<SENHA_MIN?`A senha precisa ter pelo menos ${SENHA_MIN} caracteres.`:/^\d+$/.test(s)||/^(.)\1+$/.test(s)||['12345678','123456789','senha123','password','qwerty123'].includes(s.toLowerCase())?'Essa senha é fácil demais de adivinhar. Misture letras e números.':'';
const aceiteHTML=`<label class="chk aceite"><input type="checkbox" name="aceite" required> <span>Li e aceito os ${LINKS_LEGAIS}.</span></label>`;

// ---------- Marca da escola ----------
const ESC=window.CFG?.ESCOLA||{};
const MARCA=(ESC.marca||ESC.nome||'').trim();
(()=>{const c=(ESC.cor||'').trim();if(/^#[0-9a-f]{6}$/i.test(c)){const r=document.documentElement.style,[R,G,B]=[1,3,5].map(i=>parseInt(c.slice(i,i+2),16));r.setProperty('--ac',c);r.setProperty('--acg',`rgba(${R},${G},${B},.14)`)}})();
const marcaHTML=sub=>`<span class="brand">${ESC.logo?`<img src="${esc(ESC.logo)}" alt="">`:'<i></i>'}<span class="bn">${esc(MARCA||sub)}${MARCA?`<small>${esc(sub)}</small>`:''}</span></span>`;

// Aviso de cookies/armazenamento (só armazenamento essencial: nenhum cookie de rastreamento).
function avisoCookies(){
 if(localStorage.getItem('aviso_cookies')===TERMOS_VERSAO)return;
 const d=document.createElement('div');d.id='aviso-cookies';d.setAttribute('role','region');d.setAttribute('aria-label','Aviso de privacidade');
 d.innerHTML=`<p><b>Privacidade:</b> este app não usa cookies de publicidade nem de rastreamento. Guardamos no seu navegador só o essencial para manter você conectado. <a href="privacidade.html#cookies" target="_blank">Saiba mais</a></p><button class="b" type="button">Entendi</button>`;
 d.querySelector('button').onclick=()=>{localStorage.setItem('aviso_cookies',TERMOS_VERSAO);d.remove()};
 document.body.appendChild(d);
}
document.addEventListener('DOMContentLoaded',avisoCookies);

function authView(app,signup,done,role){
 const G=role==='gestor';
 let cad=false;
 const draw=()=>{app.innerHTML=`<form class="auth">${ESC.logo?`<img class="auth-logo" src="${esc(ESC.logo)}" alt="">`:'<i class="auth-ball"></i>'}<span class="kicker">${cad?'Novo aluno':esc(MARCA||'Beach Tennis')}</span>${G?'<span class="area-g">Área do gestor</span>':''}<h1>${cad?'Criar conta':G?'Entrar na gestão':'Entrar'}</h1>${cad?'<input name="nome" placeholder="Nome completo" required autocomplete="name"><input name="tel" placeholder="WhatsApp" autocomplete="tel">':''}<input name="email" type="email" placeholder="E-mail" required autocomplete="email"><input name="senha" type="password" placeholder="${cad?`Senha (mínimo ${SENHA_MIN} caracteres)`:'Senha'}" ${cad?`minlength="${SENHA_MIN}"`:''} required autocomplete="${cad?'new-password':'current-password'}">${cad?aceiteHTML:''}<p class="err" id="err"></p><button class="b">${cad?'Criar conta':'Entrar'}</button>${!cad&&signup?'<p class="hint">Primeiro acesso? Entre com o e-mail cadastrado na escola e a senha inicial que você recebeu. Esqueceu a senha? Peça à escola para redefinir.</p>':''}${signup?`<button type="button" class="g" id="alt">${cad?'Já tenho conta':'Criar conta de aluno'}</button>`:''}<p class="legal">${LINKS_LEGAIS}</p><a class="troca-area" href="${G?'aluno.html':'gestor.html'}">${G?'Sou aluno →':'Área do gestor →'}</a></form>`;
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
 if(!session){authView(app,signup,()=>location.reload(),role);return null}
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


// ---------- Gráficos (SVG próprio, sem bibliotecas externas) ----------
// Radar: eixos = itens avaliados; séries = avaliação atual (cor de destaque) e anterior (cinza, contexto).
function radar(eixos,atual,anterior){
 const n=eixos.length;if(n<3)return '';
 const W=420,H=320,cx=W/2,cy=H/2+2,R=100,pt=(i,v)=>{const a=-Math.PI/2+i*2*Math.PI/n;return[cx+Math.cos(a)*R*v/5,cy+Math.sin(a)*R*v/5]};
 const poly=vs=>vs.map((v,i)=>pt(i,v||0).map(x=>x.toFixed(1)).join(',')).join(' ');
 let g='';
 for(let k=1;k<=5;k++)g+=`<polygon points="${poly(Array(n).fill(k))}" class="rg${k===5?' out':''}"/>`;
 for(let i=0;i<n;i++){const[x,y]=pt(i,5),[lx,ly]=pt(i,6.1),anc=Math.abs(lx-cx)<8?'middle':lx>cx?'start':'end';
  g+=`<line x1="${cx}" y1="${cy}" x2="${x.toFixed(1)}" y2="${y.toFixed(1)}" class="rg"/><text x="${lx.toFixed(1)}" y="${(ly+4).toFixed(1)}" text-anchor="${anc}" class="rl">${quebra(eixos[i]).map((t,j,a)=>`<tspan x="${lx.toFixed(1)}" dy="${j?13:-(a.length-1)*6.5}">${esc(t)}</tspan>`).join('')}</text>`}
 if(anterior)g+=`<polygon points="${poly(anterior)}" class="ra"/>`;
 g+=`<polygon points="${poly(atual)}" class="rc"/>`;
 atual.forEach((v,i)=>{if(!v)return;const[x,y]=pt(i,v),a=anterior?.[i];g+=`<g class="rh"><circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="10" class="hit"/><circle cx="${x.toFixed(1)}" cy="${y.toFixed(1)}" r="4" class="rp"/><title>${esc(eixos[i])}: ${v} de 5${a?` (antes: ${a})`:''}</title></g>`});
 return `<svg viewBox="0 0 ${W} ${H}" class="radar" role="img" aria-label="Gráfico de radar das notas">${g}</svg>`;
}
const quebra=t=>{if(t.length<=14)return[t];const ws=t.split(' ');let best=[t],m=1e9;for(let i=1;i<ws.length;i++){const a=ws.slice(0,i).join(' '),b=ws.slice(i).join(' '),d=Math.max(a.length,b.length);if(d<m){m=d;best=[a,b]}}return best};
// Linha da média geral ao longo das avaliações.
function linha(pts){
 if(pts.length<2)return '';
 const W=340,H=150,l=28,r=14,t=16,b=28,x=i=>l+i*(W-l-r)/(pts.length-1),y=v=>t+(5-v)*(H-t-b)/4;
 let g='';for(let k=1;k<=5;k++)g+=`<line x1="${l}" x2="${W-r}" y1="${y(k)}" y2="${y(k)}" class="rg"/><text x="${l-8}" y="${y(k)+4}" text-anchor="end" class="rl">${k}</text>`;
 g+=`<polyline points="${pts.map((p,i)=>x(i).toFixed(1)+','+y(p.v).toFixed(1)).join(' ')}" class="ln"/>`;
 const step=Math.ceil(pts.length/6);
 pts.forEach((p,i)=>{g+=`<g class="rh"><circle cx="${x(i)}" cy="${y(p.v)}" r="12" class="hit"/><circle cx="${x(i)}" cy="${y(p.v)}" r="4.5" class="rp"/><title>${p.d}: média ${p.v.toLocaleString('pt-BR',{maximumFractionDigits:1})}</title></g>`;
  if(i%step===0||i===pts.length-1)g+=`<text x="${x(i)}" y="${H-8}" text-anchor="middle" class="rl">${p.d}</text>`});
 const u=pts[pts.length-1];g+=`<text x="${x(pts.length-1)}" y="${y(u.v)-10}" text-anchor="end" class="rv">${u.v.toLocaleString('pt-BR',{maximumFractionDigits:1})}</text>`;
 return `<svg viewBox="0 0 ${W} ${H}" class="linha" role="img" aria-label="Evolução da média geral">${g}</svg>`;
}
const mediaN=it=>it.length?it.reduce((s,i)=>s+i.nota,0)/it.length:0;

// ---------- Conquistas ----------
// pas: aulas passadas (confirmadas, não canceladas), da mais recente para a mais antiga.
function sequencia(pas){let n=0;for(const m of pas){if(m.presente===true)n++;else if(m.presente===false)break}return n}
function conquistas(pas,avals){
 const pres=pas.filter(m=>m.presente).length,seq=sequencia(pas),[u,a]=avals,top=u?.avaliacao_itens.some(i=>i.nota===5);
 let melhor=0;for(let i=0;i<avals.length-1;i++)melhor=Math.max(melhor,mediaN(avals[i].avaliacao_itens)-mediaN(avals[i+1].avaliacao_itens));
 return [
  {ic:'🎾',t:'Primeira aula',d:'Fez a primeira aula',ok:pres>=1},
  {ic:'🔟',t:'10 aulas',d:'Presente em 10 aulas',ok:pres>=10,p:[pres,10]},
  {ic:'🏖️',t:'25 aulas',d:'Presente em 25 aulas',ok:pres>=25,p:[pres,25]},
  {ic:'🏆',t:'50 aulas',d:'Presente em 50 aulas',ok:pres>=50,p:[pres,50]},
  {ic:'🔥',t:'Sequência de 5',d:'5 aulas seguidas sem faltar',ok:seq>=5,p:[seq,5]},
  {ic:'⚡',t:'Sequência de 10',d:'10 aulas seguidas sem faltar',ok:seq>=10,p:[seq,10]},
  {ic:'📋',t:'Primeira avaliação',d:'Recebeu a primeira avaliação do professor',ok:avals.length>=1},
  {ic:'📈',t:'Evoluiu',d:'Média subiu de uma avaliação para outra',ok:melhor>0},
  {ic:'⭐',t:'Nota máxima',d:'Tirou 5 em algum golpe ou tática',ok:!!top}];
}
const conqHTML=cs=>`<div class="conq">${cs.map(c=>`<div class="cq${c.ok?' ok':''}" title="${esc(c.d)}"><span class="ci">${c.ic}</span><b>${c.t}</b><small>${c.ok?'conquistada':c.p?`${Math.min(c.p[0],c.p[1])} de ${c.p[1]}`:esc(c.d)}</small></div>`).join('')}</div>`;

// ---------- Notificações no celular ----------
const PUSH_OK=()=>'serviceWorker' in navigator&&'PushManager' in window&&'Notification' in window&&!!CFG.PUSH_PUBLICA;
const EH_IOS=/iphone|ipad|ipod/i.test(navigator.userAgent)||(navigator.platform==='MacIntel'&&navigator.maxTouchPoints>1);
const instalado=()=>matchMedia('(display-mode: standalone)').matches||navigator.standalone===true;
const b64u=s=>{const p='='.repeat((4-s.length%4)%4),b=atob((s+p).replace(/-/g,'+').replace(/_/g,'/'));return Uint8Array.from(b,c=>c.charCodeAt(0))};
// 'ativo' | 'inativo' | 'negado' | 'ios' (iPhone fora da Tela de Início) | 'nao' (navegador sem suporte)
async function pushEstado(){
 if(!PUSH_OK())return EH_IOS&&!instalado()?'ios':'nao';
 if(Notification.permission==='denied')return 'negado';
 const reg=await navigator.serviceWorker.getRegistration();const s=reg&&await reg.pushManager.getSubscription();
 if(s&&Notification.permission==='granted'){const{data}=await sb.from('push_inscricoes').select('id').eq('endpoint',s.endpoint);return data?.length?'ativo':'inativo'}
 return 'inativo';
}
async function ativarPush(uid){
 const reg=await navigator.serviceWorker.register('sw.js');await navigator.serviceWorker.ready;
 if(await Notification.requestPermission()!=='granted')throw new Error('Você não permitiu as notificações. Libere nas configurações do navegador e tente de novo.');
 const s=await reg.pushManager.getSubscription()||await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:b64u(CFG.PUSH_PUBLICA)});
 const j=s.toJSON();await sb.from('push_inscricoes').delete().eq('endpoint',j.endpoint);
 const{error}=await sb.from('push_inscricoes').insert({user_id:uid,endpoint:j.endpoint,p256dh:j.keys.p256dh,auth:j.keys.auth});if(error)throw error;
}
async function desativarPush(){
 if(!('serviceWorker' in navigator))return;const reg=await navigator.serviceWorker.getRegistration();const s=reg&&await reg.pushManager.getSubscription();
 if(s){await sb.from('push_inscricoes').delete().eq('endpoint',s.endpoint);await s.unsubscribe()}
}
const PUSH_TXT={ios:'No iPhone, os lembretes só funcionam com o app na Tela de Início: toque em Compartilhar (□↑), depois em "Adicionar à Tela de Início", e abra o app por esse ícone.',
 nao:'Este navegador não recebe notificações. Use o Chrome ou o Safari atualizados.',
 negado:'As notificações estão bloqueadas para este site. Libere nas configurações do navegador (cadeado ao lado do endereço) e volte aqui.'};

// ---------- Torneios ----------
const FORMATOS={rei:'Rei/Rainha da praia',super8:'Super 8',grupos:'Grupos + mata-mata'};
const individual=t=>t.formato!=='grupos';
const podeTorneio=(nivel,cat)=>cat==='Livre'||'DCBA'.indexOf(cat)>='DCBA'.indexOf(nivel);
const curto=n=>{const p=(n||'?').trim().split(/\s+/);return p.length>1?p[0]+' '+p[p.length-1][0]+'.':p[0]};
const nomeDupla=i=>i?(curto(i.j1_nome)+(i.j2?' / '+curto(i.j2_nome):' (sem parceiro)')):'—';
const LETRA=g=>'ABCDEFGHIJKLMNOP'[g-1]||g;
const ptsInd=p=>p===1?100:p===2?70:p===3?50:p===4?40:p<=8?25:p<=16?15:10;
const fmtData=d=>`${DIAS[pd(d).getDay()].slice(0,3).toLowerCase()}, ${br(d)}`;
function faseNome(r,R){const f=R-r;return f===0?'Final':f===1?'Semifinal':f===2?'Quartas de final':f===3?'Oitavas de final':`${r}ª fase`}
// Classificação dos grupos. Rei: vitórias > saldo > games. Super 8: games > saldo > vitórias. Grupos: vitórias > saldo > games.
function tabelaGrupos(t,d){
 const ind=individual(t),grupos={};
 d.inscricoes.forEach(i=>{if(i.grupo==null)return;(grupos[i.grupo]=grupos[i.grupo]||[]).push({id:ind?i.j1:i.id,nome:ind?i.j1_nome:nomeDupla(i),grupo:i.grupo,insc:i,J:0,V:0,GP:0,GC:0})});
 d.jogos.filter(j=>j.fase==='grupo'&&j.placar_a!=null&&j.placar_b!=null).forEach(j=>{
  const conta=(ids,pa,pb)=>ids.forEach(id=>{const x=(grupos[j.grupo]||[]).find(e=>e.id===id);if(x){x.J++;x.GP+=pa;x.GC+=pb;if(pa>pb)x.V++}});
  conta(ind?[j.a1,j.a2]:[j.insc_a],j.placar_a,j.placar_b);conta(ind?[j.b1,j.b2]:[j.insc_b],j.placar_b,j.placar_a)});
 const key=t.formato==='super8'?x=>[x.GP,x.GP-x.GC,x.V]:x=>[x.V,x.GP-x.GC,x.GP];
 const cmp=(a,b)=>{const ka=key(a),kb=key(b);for(let k=0;k<3;k++)if(kb[k]!==ka[k])return kb[k]-ka[k];return a.nome.localeCompare(b.nome)};
 Object.values(grupos).forEach(g=>g.sort(cmp));
 return{grupos,cmp};
}
function torneioHTML(t,d,{gestor=false,eu=null}={}){
 const ind=individual(t),nm={},insc={};d.inscricoes.forEach(i=>{nm[i.j1]=i.j1_nome;if(i.j2)nm[i.j2]=i.j2_nome;insc[i.id]=i});
 const R=Math.max(0,...d.jogos.filter(j=>j.fase==='mata').map(j=>j.rodada));
 const souEu=i=>!!(eu&&i&&(i.j1===eu||i.j2===eu));
 const lado=(j,s)=>{if(ind)return [j[s+'1'],j[s+'2']].filter(Boolean).map(u=>`<span class="${u===eu?'eu':''}">${esc(curto(nm[u]))}</span>`).join(' / ');
  const i=insc[j['insc_'+s]];return i?`<span class="${souEu(i)?'eu':''}">${esc(nomeDupla(i))}</span>`:`<span class="mu">${j.fase==='mata'&&j.rodada===1?'folga':'a definir'}</span>`};
 const meu=j=>eu&&(ind?[j.a1,j.a2,j.b1,j.b2].includes(eu):[j.insc_a,j.insc_b].some(x=>souEu(insc[x])));
 const jogo=j=>{const fe=j.placar_a!=null&&j.placar_b!=null,pronto=ind||(j.insc_a&&j.insc_b);
  const meio=gestor&&pronto&&t.status==='andamento'?`<span class="pl"><input type="number" min="0" max="99" inputmode="numeric" data-pa="${j.id}" value="${j.placar_a??''}" aria-label="Games lado A"><b>×</b><input type="number" min="0" max="99" inputmode="numeric" data-pb="${j.id}" value="${j.placar_b??''}" aria-label="Games lado B"><button class="g" data-sj="${j.id}">${fe?'✓':'OK'}</button></span>`
   :`<span class="placar">${fe?`${j.placar_a} × ${j.placar_b}`:pronto?'vs':''}</span>`;
  return `<div class="jogo${meu(j)?' meu':''}"><span class="lado${fe&&j.placar_a>j.placar_b?' win':''}">${lado(j,'a')}</span>${meio}<span class="lado lb${fe&&j.placar_b>j.placar_a?' win':''}">${lado(j,'b')}</span></div>`};
 let h='';
 if(t.status==='encerrado'){
  const cl=[...d.inscricoes].filter(i=>i.colocacao).sort((a,b)=>a.colocacao-b.colocacao),md=['🥇','🥈','🥉'];
  h+=`<div class="podio">${cl.filter(i=>i.colocacao<=3).map(i=>`<div class="pd p${i.colocacao}${souEu(i)?' eu':''}"><span>${md[i.colocacao-1]}</span><b>${esc(ind?curto(i.j1_nome):nomeDupla(i))}</b><small>${i.colocacao}º lugar${t.ranking?` · ${i.pontos} pts`:''}</small></div>`).join('')}</div>`;
  if(cl.length>3)h+=`<details class="li hist"><summary><b>Classificação completa</b></summary>${cl.map(i=>`<div class="row${souEu(i)?' eu':''}"><span class="mono">${i.colocacao}º</span><span>${esc(ind?i.j1_nome:nomeDupla(i))}</span><span class="sp"></span>${t.ranking?`<span class="mono">${i.pontos} pts</span>`:''}</div>`).join('')}</details>`;
 }
 const{grupos}=tabelaGrupos(t,d),gs=Object.keys(grupos).map(Number).sort((a,b)=>a-b);
 if(R){h+=`<h3>Mata-mata</h3>`;for(let r=1;r<=R;r++)h+=`<div class="rod">${faseNome(r,R)}</div>`+d.jogos.filter(j=>j.fase==='mata'&&j.rodada===r).sort((a,b)=>a.ordem-b.ordem).map(jogo).join('')}
 gs.forEach(g=>{
  const tb=grupos[g],jg=d.jogos.filter(j=>j.fase==='grupo'&&j.grupo===g),rods=[...new Set(jg.map(j=>j.rodada))].sort((a,b)=>a-b);
  h+=`<h3>${gs.length>1||t.formato==='grupos'?'Grupo '+LETRA(g):'Classificação'}</h3><div class="tbl-w"><table class="tbl tt"><tr><th>#</th><th>${ind?'Jogador':'Dupla'}</th><th title="Jogos">J</th><th title="Vitórias">V</th><th title="Saldo de games">SG</th><th title="Games pró">GP</th></tr>${tb.map((x,k)=>`<tr class="${(ind?x.id===eu:souEu(x.insc))?'eu':''}"><td class="mono">${k+1}</td><td>${esc(ind?x.nome:x.nome)}</td><td class="mono">${x.J}</td><td class="mono">${x.V}</td><td class="mono">${x.GP-x.GC>0?'+':''}${x.GP-x.GC}</td><td class="mono">${x.GP}</td></tr>`).join('')}</table></div>`;
  h+=`<details class="jogos-g"${t.status==='andamento'?' open':''}><summary>Jogos ${gs.length>1||t.formato==='grupos'?'do grupo '+LETRA(g):''} (${jg.filter(j=>j.placar_a!=null).length}/${jg.length})</summary>${rods.map(r=>`<div class="rod">Rodada ${r}</div>`+jg.filter(j=>j.rodada===r).sort((a,b)=>a.ordem-b.ordem).map(jogo).join('')).join('')}</details>`;
 });
 if(!gs.length&&!R)h+='<p class="mu">Os jogos aparecem aqui quando a organização fechar as inscrições.</p>';
 return h;
}
const rankingHTML=(rk,eu)=>rk.length?`<div class="tbl-w"><table class="tbl tt"><tr><th>#</th><th>Jogador</th><th>Torneios</th><th>Pontos</th></tr>${rk.map((r,k)=>`<tr class="${r.user_id===eu?'eu':''}"><td class="mono">${k===0?'🥇':k===1?'🥈':k===2?'🥉':k+1}</td><td>${esc(r.nome)} <span class="nv">${r.nivel}</span></td><td class="mono">${r.torneios}</td><td class="mono"><b>${r.pontos}</b></td></tr>`).join('')}</table></div>`:'<p class="mu">Ainda não há pontos nesta categoria neste ano.</p>';

// ---------- Barra de navegação (abas com ícones, barra inferior no celular, avatar) ----------
const ICO={
 inicio:'<path d="M3 10.5 12 3l9 7.5"/><path d="M5 9.5V21h14V9.5"/><path d="M10 21v-6h4v6"/>',
 aulas:'<rect x="3" y="4.5" width="18" height="16.5" rx="2"/><path d="M3 9.5h18M8 2.5v4M16 2.5v4"/>',
 minhas:'<rect x="3" y="4.5" width="18" height="16.5" rx="2"/><path d="M3 9.5h18M8 2.5v4M16 2.5v4"/><path d="m9 15 2 2 4-4"/>',
 torneios:'<path d="M8 3.5h8V9a4 4 0 0 1-8 0z"/><path d="M8 5.5H5a3 3 0 0 0 3.2 4.4M16 5.5h3a3 3 0 0 1-3.2 4.4"/><path d="M12 13v4M8.5 21h7M10 17h4v4h-4z"/>',
 evo:'<path d="m3 17 6-6 4 4 8-8"/><path d="M15 7h6v6"/>',
 avisos:'<path d="M6 8a6 6 0 0 1 12 0c0 7 3 9 3 9H3s3-2 3-9"/><path d="M10.3 21a1.94 1.94 0 0 0 3.4 0"/>',
 conta:'<circle cx="12" cy="8" r="4"/><path d="M4 21a8 8 0 0 1 16 0"/>',
 painel:'<rect x="3" y="3" width="7" height="9" rx="1.5"/><rect x="14" y="3" width="7" height="5" rx="1.5"/><rect x="14" y="12" width="7" height="9" rx="1.5"/><rect x="3" y="16" width="7" height="5" rx="1.5"/>',
 grade:'<rect x="3" y="4.5" width="18" height="16.5" rx="2"/><path d="M3 9.5h18M8 2.5v4M16 2.5v4M7.5 13.5h.01M12 13.5h.01M16.5 13.5h.01M7.5 17h.01M12 17h.01"/>',
 alunos:'<circle cx="9" cy="8" r="4"/><path d="M2 21a7 7 0 0 1 14 0"/><path d="M16 4.1a4 4 0 0 1 0 7.8M22 21a7 7 0 0 0-4-6.3"/>',
 fin:'<rect x="3" y="6" width="18" height="14" rx="2"/><path d="M3 10.5h18M16 15h2"/><path d="M6 6V5a2 2 0 0 1 2-2h9"/>',
 aj:'<path d="M4 6h9M17 6h3M4 12h3M11 12h9M4 18h11M19 18h1"/><circle cx="15" cy="6" r="2"/><circle cx="9" cy="12" r="2"/><circle cx="17" cy="18" r="2"/>',
 mais:'<rect x="3" y="3" width="7" height="7" rx="1.5"/><rect x="14" y="3" width="7" height="7" rx="1.5"/><rect x="3" y="14" width="7" height="7" rx="1.5"/><rect x="14" y="14" width="7" height="7" rx="1.5"/>',
 sair:'<path d="M9 21H5a2 2 0 0 1-2-2V5a2 2 0 0 1 2-2h4"/><path d="m16 17 5-5-5-5M21 12H9"/>'
};
const ico=k=>`<svg viewBox="0 0 24 24" aria-hidden="true" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" stroke-linejoin="round">${ICO[k]||''}</svg>`;
const badge=n=>n>0?`<b class="bd">${n>9?'9+':n}</b>`:'';
// itens: [chave, nome, contador]; fixos: chaves da barra inferior; extra: botões do menu do avatar
function navHTML({sub,itens,tab,fixos,nome,email,desk,extra=''}){
 const it=k=>itens.find(i=>i[0]===k);
 const mais=itens.filter(i=>!fixos.includes(i[0]));
 const nMais=mais.reduce((s,i)=>s+(i[2]||0),0),noMais=mais.some(i=>i[0]===tab);
 const ini=(nome||'?').trim().split(/\s+/).map(p=>p[0]).slice(0,2).join('').toUpperCase();
 return `<header>${marcaHTML(sub)}
 <nav class="tabs" aria-label="Seções">${itens.filter(i=>desk.includes(i[0])).map(([k,t,n])=>`<button class="tab ${tab===k?'on':''}" data-t="${k}"${tab===k?' aria-current="page"':''}>${ico(k)}<span>${t}</span>${badge(n)}</button>`).join('')}</nav>
 <div class="avw"><button class="av" data-menu aria-haspopup="true" aria-expanded="false" title="${esc(nome||'')}">${esc(ini)}</button>
  <div class="menu" hidden><div class="mh"><b>${esc(nome||'')}</b><small>${esc(email||'')}</small></div>${extra}<button class="mi" onclick="sair()">${ico('sair')}Sair</button></div></div></header>
 <nav class="bbar" aria-label="Seções">${fixos.map(k=>{const[,t,n]=it(k);return `<button class="${tab===k?'on':''}" data-t="${k}">${ico(k)}<span>${t}</span>${badge(n)}</button>`}).join('')}<button class="${noMais?'on':''}" data-mais aria-expanded="false">${ico('mais')}<span>Mais</span>${badge(nMais)}</button></nav>
 <div class="sheet" hidden>${mais.map(([k,t,n])=>`<button class="mi ${tab===k?'on':''}" data-t="${k}">${ico(k)}<span>${t}</span>${badge(n)}</button>`).join('')}</div>`;
}
document.addEventListener('click',e=>{
 const m=document.querySelector('.menu'),s=document.querySelector('.sheet');
 const bm=e.target.closest('[data-menu]'),bs=e.target.closest('[data-mais]');
 if(bm||bs){e.stopImmediatePropagation();const el=bm?m:s,o=bm?s:m;
  if(o)o.hidden=true;el.hidden=!el.hidden;
  document.querySelectorAll('[data-menu],[data-mais]').forEach(b=>b.setAttribute('aria-expanded',String(b===(bm||bs)&&!el.hidden)));return}
 if(m&&!m.hidden&&!e.target.closest('.menu'))m.hidden=true;
 if(s&&!s.hidden&&!e.target.closest('.sheet'))s.hidden=true;
},true);
document.addEventListener('keydown',e=>{if(e.key==='Escape')document.querySelectorAll('.menu,.sheet').forEach(x=>x.hidden=true)});
