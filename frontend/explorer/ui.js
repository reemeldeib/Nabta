(() => {
  'use strict';
  const S=window.NabtaSchema,L=window.NabtaI18n,T=window.ExplorerText,$=s=>document.querySelector(s);
  const esc=x=>String(x??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const json=x=>JSON.stringify(x,null,2),page=document.body.dataset.explorer;
  const client=window.NabtaClient.getClient(),auth=window.NabtaAuth.create(client),service=window.NabtaExplorerTransport.create(client);
  let epoch=0;
  const state={busy:false,checking:true,context:null,error:'',search:'',kind:'all',role:'all',operation:'context',request:'{}',response:null,
    table:'scan',section:'columns',tableSearch:'',records:null,record:null,column:'',value:'',page:0,size:10,sort:'scan_id',ascending:false};
  const button=(action,label,attrs='')=>`<button type="button" data-action="${action}" ${attrs}>${esc(T(label))}</button>`;
  const number=n=>L.number(n);
  function operations(){return [
    {key:'context',name:'nabta_context',kind:'read',description:T('Own verified profile and current assignments.'),roles:['owner','manager','operator','executor'],parameters:[],example:{}},
    ...S.resources.map(r=>({...r,key:'read:'+r.name,name:'nabta_read · '+r.name,kind:'read',parameters:[{name:'p_resource',type:'text',required:true,description:r.description},{name:'p_id',type:'bigint string',required:!!r.id,description:r.id||'Unused for list resources.'}],example:{p_resource:r.name,p_id:r.id?'REPLACE_WITH_AUTHORIZED_ID':null}})),
    {key:'payback',name:'nabta_payback',kind:'read',roles:['owner'],description:T('Projection values are assumptions, not realized savings.'),parameters:[['p_spend_per_feddan','numeric','0..1,000,000; default 25,000'],['p_saving_pct','numeric','0..100; default 20'],['p_workers','integer','0..1000; default 6'],['p_model','text','lease_to_own or operating_lease']].map(([name,type,description])=>({name,type,description,required:false})),example:{p_spend_per_feddan:25000,p_saving_pct:20,p_workers:6,p_model:'lease_to_own'}},
    ...S.commands.map(c=>({...c,key:'command:'+c.name,name:'nabta_command · '+c.name,kind:'command'}))];}
  const current=()=>operations().find(x=>x.key===state.operation),meta=()=>S.tables.find(x=>x.name===state.table);
  const code=value=>`<pre dir="ltr"><code>${esc(value)}</code></pre>`;
  function authPanel(){
    if(state.checking)return `<div class="note" role="status">${T('Checking session…')}</div>`;
    if(state.context){const p=state.context.profile;return `<div class="account"><span class="avatar">${esc(p.full_name.slice(0,1))}</span><div><strong>${esc(p.full_name)}</strong><small>${esc(T(p.role))} · ${esc(p.farm_id??'—')}</small></div>${button('logout','Sign out')}</div><p class="muted">${T('Existing accounts retain their normal application permissions. This explorer sends only read requests.')}</p>`;}
    return `<h2>${T('Sign in to query live data')}</h2><p class="muted">${T('Documentation is public. Live queries require an existing active Nabta account. Credentials are never displayed in responses.')}</p><form id="explorer-login"><label>${T('Email address')}<input name="email" type="email" autocomplete="username" required></label><label>${T('Password')}<span class="password-field"><input name="password" type="password" autocomplete="current-password" required>${button('password','Show','aria-pressed="false"')}</span></label><button class="primary" type="submit">${T('Sign in')}</button></form>`;
  }
  function parameterTable(parameters){if(!parameters.length)return `<p class="muted">${T('No parameters.')}</p>`;return `<div class="table-scroll"><table><thead><tr>${['Name','Type','Required','Description'].map(k=>`<th>${T(k)}</th>`).join('')}</tr></thead><tbody>${parameters.map(p=>`<tr><td><code>${esc(p.name)}</code></td><td>${esc(p.type)}</td><td>${T(p.required?'Required':'Optional')}</td><td>${esc(p.description)}</td></tr>`).join('')}</tbody></table></div>`;}
  function backend(){
    const all=operations(),visible=all.filter(o=>(state.kind==='all'||o.kind===state.kind)&&(state.role==='all'||o.roles.includes(state.role))&&[o.name,o.description,...o.parameters.map(p=>p.name)].join(' ').toLowerCase().includes(state.search.toLowerCase()));
    const op=current(),fn=op.kind==='command'?'nabta_command':op.key==='context'?'nabta_context':op.key==='payback'?'nabta_payback':'nabta_read',signature=S.rpc.find(r=>r.name===fn);
    return `<aside class="directory"><h2>${T('Public RPCs')}</h2><label>${T('Search operations')}<input id="operation-search" type="search" value="${esc(state.search)}"></label><div class="filter-grid"><select id="operation-kind" aria-label="${T('All operations')}">${[['all','All operations'],['read','Read requests'],['command','Commands · documentation only']].map(([v,k])=>`<option value="${v}" ${state.kind===v?'selected':''}>${T(k)}</option>`).join('')}</select><select id="operation-role" aria-label="${T('All roles')}">${['all','owner','manager','operator','executor'].map(v=>`<option value="${v}" ${state.role===v?'selected':''}>${T(v==='all'?'All roles':v)}</option>`).join('')}</select></div><div id="operation-list">${visible.map(o=>`<button class="directory-item ${o.key===op.key?'selected':''}" data-action="operation" data-key="${o.key}"><span class="tag ${o.kind}">${T(o.kind==='read'?'Read':'Command')}</span><code>${esc(o.name)}</code></button>`).join('')||`<p>${T('Search returned no operations.')}</p>`}</div></aside>
    <section class="detail"><div class="detail-heading"><span class="eyebrow">POST /rest/v1/rpc/${op.kind==='command'?'nabta_command':op.key==='context'?'nabta_context':op.key==='payback'?'nabta_payback':'nabta_read'}</span><h2>${esc(op.name)}</h2><p>${esc(op.description)}</p><div class="tags">${op.roles.map(r=>`<span class="tag">${T(r)}</span>`).join('')}</div><p class="muted">${T('Access is limited to the listed roles and the caller’s farm; Executor records are assignment-scoped.')}</p></div>
    ${code(fn+'('+signature.parameters+') → '+signature.returns)}<h3>${T('Parameters')}</h3>${parameterTable(op.kind==='command'?[{name:'p_action',type:'text',required:true,description:'Allowlisted command kind.'},{name:'p_request_key',type:'uuid',required:true,description:'New UUID per logical mutation; same UUID/payload on retry.'},{name:'p_payload',type:'jsonb',required:true,description:'Fields below; unknown fields, role/farm overrides and computed totals are rejected.'},...op.parameters]:op.parameters)}
    <h3>${T('Example request')}</h3>${code(json(op.example))}<p class="muted">${T('Select existing IDs from the Database records tab. Examples are illustrative and are never executed automatically.')}</p>
    ${op.kind==='command'?`<div class="notice">${T('Commands are documented for the application workflow. They cannot be executed here.')}</div><button disabled>${T('Mutation execution disabled')}</button>`:
    `<form id="rpc-form"><label for="request-json">${T('Request JSON')}</label><textarea id="request-json" name="request" dir="ltr" spellcheck="false" rows="7">${esc(state.request)}</textarea><p class="muted">${T('Do not paste passwords, API secrets or access tokens into request JSON. The SDK handles authentication privately.')}</p><button class="primary" type="submit" ${!state.context?'disabled':''}>${T('Run read request')}</button></form><p class="muted">${T('Latest 100 for list RPCs. Use Database records for paginated history.')}</p>`}
    <section class="response" aria-live="polite"><h3>${T('Actual response')}</h3>${state.response?`<div class="response-meta"><span>${T('HTTP status')}: ${esc(state.response.status||'—')}</span><span>${T('Duration')}: ${number(state.response.duration||0)} ${T('ms')}</span></div>${code(json(state.response.data))}`:`<p>${T('No request executed.')}</p>`}</section></section>`;
  }
  function columns(t){return `<p>${T('Technical reference (English)')}</p><div class="table-scroll"><table><thead><tr>${['Name','Type','Nullable','Default / generated'].map(k=>`<th>${T(k)}</th>`).join('')}</tr></thead><tbody>${t.columns.map(c=>`<tr><td><code>${esc(c.name)}</code>${t.primary.includes(c.name)?'<span class="tag">PK</span>':''}</td><td><code>${esc(c.type)}</code></td><td>${T(c.nullable?'Yes':'No')}</td><td><code>${esc(c.identity?'GENERATED ALWAYS AS IDENTITY':c.generated?'GENERATED: '+c.default_value:c.default_value||'—')}</code></td></tr>`).join('')}</tbody></table></div>`;}
  function relationships(t){
    const incoming=S.tables.flatMap(other=>other.constraints.filter(c=>c.type==='f'&&c.references.replace(/^public\./,'')===t.name).map(c=>({other:other.name,c})));
    return `<h3>${T('Foreign keys')}</h3>${t.constraints.filter(c=>c.type==='f').map(c=>`<div class="relation">${code(c.definition)}${S.tables.some(x=>x.name===c.references.replace(/^public\./,''))?button('table',c.references,`data-table="${esc(c.references.replace(/^public\./,''))}"`):'<span class="muted">External Auth identity · no record access</span>'}</div>`).join('')}<h3>${T('Related tables')}</h3>${incoming.map(x=>button('table',x.other+' · '+x.c.columns.join(', '),`data-table="${x.other}"`)).join('')}`;
  }
  function records(t){
    if(!t.records)return `<div class="notice">${T('Live records are not enabled for this table.')}</div>`;
    const data=state.records,cols=t.projection;
    return `<p class="muted">${T('Only explicitly selected columns are queried. RLS filters rows by farm, role and assignment. Protected finance fields are excluded from table browsing.')}</p>
    <form id="records-form" class="record-filters"><label>${T('Filter column')}<select name="column"><option value="">—</option>${cols.map(c=>`<option ${c===state.column?'selected':''}>${c}</option>`).join('')}</select></label><label>${T('Filter value')}<input name="value" maxlength="200" value="${esc(state.value)}"></label><label>${T('Page size')}<select name="size">${[10,25,50].map(n=>`<option ${state.size===n?'selected':''}>${n}</option>`).join('')}</select></label><button class="primary" type="submit" ${!state.context?'disabled':''}>${T('Load records')}</button>${button('clear-filter','Clear filter')}</form>
    ${!state.context?`<p>${T('Sign in before running a live query.')}</p>`:!data?`<p>${T('No request executed.')}</p>`:
      `<div class="response-meta"><span>${T('Visible rows')}: ${number(data.count??data.data.length)}</span><span>${T('HTTP status')}: ${data.status}</span><span>${number(data.duration)} ${T('ms')}</span></div>
      ${data.data.length?`<p class="muted">${T('Select a record to inspect its full returned JSON and follow related IDs.')}</p><div class="table-scroll"><table class="records-table"><thead><tr>${cols.map(c=>`<th><button data-action="sort" data-column="${c}" title="${T(state.ascending?'Sort descending':'Sort ascending')}">${c}${state.sort===c?(state.ascending?' ↑':' ↓'):''}</button></th>`).join('')}<th>${T('Inspect')}</th></tr></thead><tbody>${data.data.map((r,i)=>`<tr>${cols.map(c=>`<td>${esc(r[c]==null?'—':typeof r[c]==='object'?JSON.stringify(r[c]):r[c])}</td>`).join('')}<td>${button('record','Inspect',`data-index="${i}"`)}</td></tr>`).join('')}</tbody></table></div>`:`<div class="note">${T('No visible records match this query. A clean farm can have no operations yet.')}</div>`}
      <div class="pagination">${button('previous','Previous',state.page===0?'disabled':'')}<span>${T('Page')} ${number(state.page+1)}</span>${button('next','Next',data.count!=null?(state.page*state.size+data.data.length>=data.count?'disabled':''):(data.data.length<state.size?'disabled':''))}</div>`}
    ${state.record?`<section><h3>${T('Record details')}</h3>${code(json(state.record))}<div class="tags">${t.constraints.filter(c=>c.type==='f'&&S.tables.some(x=>x.name===c.references.replace(/^public\./,'')&&x.records)).map(c=>{
      const id=state.record[c.columns[0]];return id!=null?button('follow',c.references+' #'+id,`data-table="${c.references.replace(/^public\./,'')}" data-column="${c.target_columns[0]}" data-value="${esc(id)}"`):'';
    }).join('')}</div></section>`:''}`;
  }
  function database(){
    const t=meta(),list=S.tables.filter(t=>[t.name,t.purpose,...t.columns.map(c=>c.name)].join(' ').toLowerCase().includes(state.tableSearch.toLowerCase()));
    const content=state.section==='columns'?columns(t):state.section==='relationships'?relationships(t):state.section==='constraints'?`<h3>${T('Indexes')}</h3>${t.indexes.map(i=>code(i.definition)).join('')}<h3>${T('Indexes and constraints')}</h3>${t.constraints.map(c=>code(c.name+'\n'+c.definition)).join('')}`:state.section==='policies'?`<div class="notice">${T('RLS enabled')}: ${T(t.rls?'Yes':'No')}</div>${t.policies.map(p=>`<h3>${esc(p.name)} · ${esc(p.cmd)}</h3>${code(json(p))}`).join('')}`:records(t);
    return `<aside class="directory"><h2>${T('Table directory')}</h2><label>${T('Search tables and columns')}<input id="table-search" type="search" value="${esc(state.tableSearch)}"></label>${list.map(x=>`<button class="directory-item ${x.name===t.name?'selected':''}" data-action="table" data-table="${x.name}"><code>${x.name}</code><small>${T(x.records?'Live records enabled':'Schema only')}</small></button>`).join('')||T('No matching tables.')}</aside>
    <section class="detail"><div class="detail-heading"><span class="eyebrow">public.${t.name}</span><h2>${esc(t.name)}</h2><p>${esc(t.purpose)}</p><span class="tag">${T('Primary key')}: ${esc(t.primary.join(', '))}</span> <span class="tag">${number(t.columns.length)} ${T('Columns')}</span></div>
    <nav class="section-tabs" aria-label="Table sections">${[['columns','Columns'],['relationships','Relationships'],['constraints','Indexes and constraints'],['policies','RLS policies'],['records','Records']].map(([id,label])=>`<button data-action="section" data-section="${id}" ${id===state.section?'aria-current="page"':''}>${T(label)}</button>`).join('')}</nav>${content}</section>`;
  }
  function render(){
    const focused=document.activeElement?.id,sel=document.activeElement?.selectionStart;
    document.documentElement.lang=L.language;document.documentElement.dir=L.direction;
    document.title='Nabta · '+T(page==='backend'?'Backend API explorer':'Database explorer');
    $('#explorer').innerHTML=`<header class="explorer-header"><a class="brand-link" href="/">N<span>A</span>BTA<small>FROM FIELD TO EVIDENCE</small></a><nav class="surface-links" aria-label="Nabta interfaces"><a data-surface="app" href="/">Application</a><a data-surface="backend" href="/backend/" ${page==='backend'?'aria-current="page"':''}>Backend API</a><a data-surface="database" href="/database/" ${page==='database'?'aria-current="page"':''}>Database</a></nav><button data-action="language" data-a="language" class="language" aria-label="Language">${L.language==='en'?'عربي':'EN'}</button></header>
    <main class="explorer-main"><section class="intro"><div><span class="eyebrow">NABTA / ${page.toUpperCase()} <span class="tag">${T('Read-only workspace')}</span></span><h1>${T(page==='backend'?'Explore the system behind the field.':'From stored evidence to every relationship.')}</h1><p>${T('Hardware is simulated; authentication and stored operations are functional.')}</p></div><div class="session-panel">${authPanel()}</div></section>
    ${state.error?`<div class="error" role="alert">${esc(T(state.error.message||state.error))}${state.error.code?` <code>${T('SQLSTATE')}: ${esc(state.error.code)}</code>`:''}${state.error.status?` · ${T('HTTP status')}: ${state.error.status}`:''}</div>`:''}
    ${state.busy?`<div role="status" class="loading">${T('Loading…')}</div>`:''}
    <section class="architecture"><div><span class="eyebrow">${T(page==='backend'?'API architecture':'Migration reference')}</span><h2>${page==='backend'?T('Browser → Supabase Auth → PostgreSQL RPC → scoped records'):T('Schema documentation is generated from repository migrations, not live database introspection. Live records are fetched separately using your account.')}</h2><p>${T(page==='backend'?'Identity comes from the verified session. Trusted profiles determine role, farm and assignments. RLS and checked RPCs enforce access.':'All public entities; Auth and private ledger records are not browsable.')}</p></div><div class="stats">${(page==='backend'?[['rpc','Public RPCs'],['commands','Command kinds'],['resources','Read resources']]:[['tables','Tables'],['columns','Columns'],['foreignKeys','Foreign keys'],['indexes','Indexes'],['policies','Policies']]).map(([key,label])=>`<div><strong>${number(S.stats[key])}</strong><span>${T(label)}</span></div>`).join('')}</div></section>
    ${page==='database'?`<details class="erd"><summary>${T('Entity relationship diagram')}</summary><p>${T('Select an entity to inspect its schema. Scroll inside the diagram to explore all entities.')}</p><div class="diagram-scroll" dir="ltr">${window.ExplorerDiagram(S,esc)}</div></details>`:''}
    <div class="workspace">${page==='backend'?backend():database()}</div><footer><p>${T('No arbitrary SQL, private schema browsing or mutation console is provided.')}</p><details><summary>${T('Migration files')}</summary>${S.sources.map(s=>`<p><code>${esc(s.file)}</code><small class="source-hash">SHA256 ${s.sha256}</small></p>`).join('')}</details></footer></main>`;
    if(state.busy)$('#explorer').querySelectorAll('form button,form input,form select,form textarea,[data-action="logout"],[data-action="operation"],[data-action="table"],[data-action="section"],[data-action="sort"],[data-action="follow"],[data-action="next"],[data-action="previous"]').forEach(el=>el.disabled=true);
    const input=focused&&document.getElementById(focused);if(input){input.focus();if(sel!=null&&['text','search'].includes(input.type))input.setSelectionRange(sel,sel);}
    window.dispatchEvent(new Event('nabta:language'));
  }
  async function task(fn){
    if(state.busy)return;const version=epoch;state.busy=true;state.error='';render();
    try{const commit=await fn();if(version===epoch&&commit)commit();}
      catch(error){if(version===epoch){state.error=error;if(['28000','PGRST301','42501'].includes(error.code)){state.response=null;state.records=null;state.record=null;if(error.code!=='42501')state.context=null;}}}
    finally{if(version===epoch){state.busy=false;render();$('.error')?.scrollIntoView({block:'nearest'});}}
  }
  async function connect(){
    const version=++epoch;state.checking=true;state.response=null;state.records=null;state.record=null;render();
    try{const session=await auth.restore();if(version!==epoch)return;
      const result=session?await service.context():null;if(version===epoch)state.context=result?.data||null;
    }catch(error){if(version===epoch){state.context=null;state.error=error;}}
    finally{if(version===epoch){state.checking=false;state.busy=false;render();}}
  }
  function selectTable(name){
    const table=S.tables.find(t=>t.name===name);if(!table)return;
    state.table=name;state.records=null;state.record=null;state.page=0;state.sort=table.primary[0];state.column='';state.value='';state.error='';render();
  }
  async function loadRecords(){state.records=null;state.record=null;await task(async()=>{const result=await service.records(state.table,{page:state.page,size:state.size,sort:state.sort,ascending:state.ascending,column:state.column,value:state.value});return ()=>{state.records=result;state.record=null;};});}
  document.addEventListener('submit',async event=>{
    const form=event.target;if(!['explorer-login','rpc-form','records-form'].includes(form.id))return;event.preventDefault();if(!form.reportValidity()||state.busy)return;
    if(form.id==='explorer-login'){
      let password=form.elements.password.value;const email=form.elements.email.value;form.elements.password.value='';
      await task(async()=>{await auth.login(email,password);password='';const result=await service.context();return ()=>{state.context=result.data;state.response=null;state.records=null;};});password='';return;
    }
    if(!state.context){state.error='Sign in before running a live query.';render();return;}
    if(form.id==='rpc-form'){
      state.request=form.elements.request.value;state.response=null;
      await task(async()=>{let args;try{args=JSON.parse(state.request);}catch{throw new Error(T('Invalid JSON. Check the request syntax.'));}
        const op=current(),name=op.key==='context'?'nabta_context':op.key==='payback'?'nabta_payback':'nabta_read';
        if(op.kind!=='read')throw new Error('Mutation execution disabled');
        const result=await service.execute(name,args);return ()=>{state.response=result;};});
    }else{state.column=form.elements.column.value;state.value=form.elements.value.value;state.size=Number(form.elements.size.value);state.page=0;await loadRecords();}
  });
  document.addEventListener('input',event=>{const el=event.target;
    if(el.id==='operation-search'){state.search=el.value;render();}if(el.id==='table-search'){state.tableSearch=el.value;render();}if(el.id==='request-json')state.request=el.value;
  });
  document.addEventListener('change',event=>{if(event.target.id==='operation-kind'){state.kind=event.target.value;render();}if(event.target.id==='operation-role'){state.role=event.target.value;render();}});
  document.addEventListener('click',async event=>{
    const target=event.target.closest('[data-action],svg [data-table]');if(!target||target.disabled)return;
    const action=target.dataset.action;
    if(action==='language'){
      const login=$('#explorer-login'),draft=login?{email:login.elements.email.value,password:login.elements.password.value,type:login.elements.password.type}:null;
      const filter=$('#records-form');if(filter){state.column=filter.elements.column.value;state.value=filter.elements.value.value;state.size=Number(filter.elements.size.value);}
      L.setLanguage(L.language==='en'?'ar':'en');render();if(draft&&$('#explorer-login')){const form=$('#explorer-login');form.elements.email.value=draft.email;form.elements.password.value=draft.password;form.elements.password.type=draft.type;}return;
    }
    if(state.busy)return;
    if(action==='password'){const input=$('#explorer-login [name="password"]');input.type=input.type==='password'?'text':'password';target.textContent=T(input.type==='text'?'Hide':'Show');target.setAttribute('aria-pressed',String(input.type==='text'));return;}
    if(action==='logout'){++epoch;state.context=null;state.response=null;state.records=null;state.record=null;state.error='';render();try{await auth.logout();}catch(e){state.error=e;render();}return;}
    if(action==='operation'){state.operation=target.dataset.key;state.request=json(current().example);state.response=null;state.error='';render();return;}
    if(action==='table'||(!action&&target.dataset.table)){selectTable(target.dataset.table);$('.detail')?.scrollIntoView({block:'start'});return;}
    if(action==='section'){state.section=target.dataset.section;state.record=null;render();return;}
    if(action==='record'){state.record=state.records.data[Number(target.dataset.index)];render();return;}
    if(action==='clear-filter'){state.column='';state.value='';state.page=0;state.records=null;state.record=null;render();return;}
    if(action==='sort'){state.ascending=state.sort===target.dataset.column?!state.ascending:true;state.sort=target.dataset.column;state.page=0;await loadRecords();return;}
    if(action==='next'||action==='previous'){state.page+=action==='next'?1:-1;await loadRecords();return;}
    if(action==='follow'){selectTable(target.dataset.table);state.column=target.dataset.column;state.value=target.dataset.value;state.section='records';await loadRecords();}
  });
  document.addEventListener('keydown',e=>{if((e.key==='Enter'||e.key===' ')&&e.target.matches('svg [data-table]')){e.preventDefault();e.target.dispatchEvent(new MouseEvent('click',{bubbles:true}));}});
  auth.listen((event,session)=>{if(event==='SIGNED_OUT'){++epoch;state.busy=false;state.context=null;state.response=null;state.records=null;state.record=null;render();}else if(event==='SIGNED_IN'&&!state.busy&&session?.user.id!==state.context?.profile.user_id)connect();});
  window.addEventListener('pagehide',()=>{++epoch;});
  window.addEventListener('pageshow',event=>{if(event.persisted)connect();});
  render();connect();
})();
