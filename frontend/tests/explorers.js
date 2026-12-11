import {createFixture} from './fixture.js';
const results=[],out=document.querySelector('#results'),frames={};
window.NabtaExplorerTestResults={done:false,results};
const log=t=>out.textContent+=t+'\n';
const check=(label,value)=>{results.push({label,result:value?'PASS':'FAIL'});log((value?'PASS ':'FAIL ')+label);if(!value)throw new Error(label);};
const wait=async(fn,label='response')=>{const limit=Date.now()+45000;while(Date.now()<limit){if(await fn())return;await new Promise(r=>setTimeout(r,60));}throw new Error('Timeout: '+label);};
const d=name=>frames[name].contentDocument;
const w=name=>frames[name].contentWindow;
const idle=async name=>wait(()=>d(name)?.querySelector('.session-panel')&&!d(name).querySelector('.loading')&&!d(name).querySelector('.session-panel [role=status]'),name+' idle');
async function click(name,selector){const el=d(name).querySelector(selector);if(!el||el.disabled)throw new Error('Unavailable '+selector);el.click();await idle(name);}
async function submit(name,id){d(name).getElementById(id).requestSubmit();await idle(name);}
document.querySelector('#run').addEventListener('click',async()=>{
  document.querySelector('#run').disabled=true;
  try{
    const fixture=await createFixture(log);window.ExplorerOffline=fixture;
    const safe=/^[a-z_]+$/;
    const browserErrors=[];
    window.ExplorerErrors=browserErrors;
    const sql=async(text,args=[]) => (await fixture.query(text,args)).rows;
    function makeClient(name){
      const client=fixture.client(name);
      client.from=table=>{
        if(!safe.test(table))throw new Error('Unsafe fixture table');
        let columns='',filters=[],sort=[],from=0,to=9;
        const builder={select(c){columns=c;return builder;},eq(k,v){filters.push([k,'=',v]);return builder;},ilike(k,v){filters.push([k,'ILIKE',v]);return builder;},order(k,o){sort.push([k,o.ascending]);return builder;},range(a,b){from=a;to=b;return builder;},
          async then(resolve){
            fixture.requests.table++;
            try{
              if(!columns.split(',').every(c=>safe.test(c))||!filters.every(([c])=>safe.test(c))||!sort.every(([c])=>safe.test(c)))throw new Error('Unsafe query');
              const values=filters.map(([, ,v])=>v),where=filters.map(([c,op],i)=>`${c} ${op} $${i+1}`).join(' AND ')||'true';
              const result=await fixture.asUser(fixture.sessions[name]?.user.id,`SELECT ${columns},count(*) OVER()::integer AS __count FROM public.${table} WHERE ${where} ORDER BY ${sort.map(([c,a])=>c+(a?' ASC':' DESC')).join(',')} OFFSET ${from} LIMIT ${to-from+1}`,values);
              const count=result.rows[0]?.__count||0;resolve({data:result.rows.map(({__count,...row})=>row),count,status:200,error:null});
            }catch(error){resolve({data:null,count:null,error:{code:error.code||'XX000'},status:400});}
          }};return builder;
      };return client;
    }
    window.ExplorerClient=makeClient;
    async function mount(name,route){
      const html=(await(await fetch(route)).text()).replace('<head>','<head><base href="'+location.origin+'/">').replace(/<script src="\/vendor\/supabase-[^"]+" defer><\/script>/,
        '<script>window.supabase={createClient:()=>parent.ExplorerClient(window.name)};window.addEventListener("error",e=>parent.ExplorerErrors.push(e.message));window.addEventListener("unhandledrejection",e=>parent.ExplorerErrors.push(e.reason?.message||String(e.reason)));<\/script>');
      const frame=document.createElement('iframe');frame.name=name;frame.title=name;frames[name]=frame;frame.srcdoc=html;document.querySelector('#frames').append(frame);await idle(name);
    }
    await mount('backend','/backend/');await mount('database','/database/');
    check('Both explorers render public documentation without a session',!!d('backend').querySelector('#explorer-login')&&!!d('database').querySelector('#explorer-login'));
    check('Public reference exposes 4 RPCs, 34 commands, 16 resources and 22 entities',w('backend').NabtaSchema.rpc.length===4&&w('backend').NabtaSchema.commands.length===34&&w('backend').NabtaSchema.resources.length===16&&w('database').NabtaSchema.tables.length===22);
    const counts=(await sql("SELECT count(*)::integer AS n FROM information_schema.columns WHERE table_schema='public'"))[0].n;
    check('Generated column count matches actual isolated migrated SQL',counts===w('database').NabtaSchema.stats.columns);
    await click('backend','[data-key="command:approve_scan"]');
    check('Command documentation has a disabled control and no execution form',!d('backend').querySelector('#rpc-form')&&[...d('backend').querySelectorAll('button[disabled]')].some(b=>b.textContent.includes('Mutation')));
    const service=w('backend').NabtaExplorerTransport.create(w('backend').NabtaClient.getClient());
    const rpcBefore=fixture.requests.rpc;let blocked=false;try{await service.execute('nabta_command',{p_action:'approve_scan'});}catch(e){blocked=e.code==='42501';}
    check('Crafted command transport calls are rejected before any RPC',blocked&&fixture.requests.rpc===rpcBefore);
    for(const name of ['backend','database']){const form=d(name).querySelector('#explorer-login');form.elements.email.value='owner@offline.nabta.invalid';form.elements.password.value='offline-only';await submit(name,'explorer-login');}
    check('Both interfaces authenticate through the reused Auth infrastructure',!!d('backend').querySelector('.account')&&!!d('database').querySelector('.account'));
    await click('backend','[data-key="read:scans"]');await submit('backend','rpc-form');
    const response=JSON.parse(d('backend').querySelector('.response pre').textContent);
    check('API explorer displays real SQL scan records with response timing/status',Array.isArray(response)&&response.length===2&&d('backend').querySelector('.response-meta').textContent.includes('200'));
    fixture.sessions.backend.access_token='TOKEN_MUST_NEVER_APPEAR_IN_UI';
    const identifiers=(await sql('SELECT (SELECT min(scan_id) FROM public.scan) AS scan_id,(SELECT max(scan_id) FROM public.scan) AS followup_id,(SELECT max(plan_id) FROM public.application_plan) AS plan_id,(SELECT max(mission_id) FROM public.mission) AS mission_id'))[0];
    for(const resource of w('backend').NabtaSchema.resources){
      const id=resource.id?(resource.name==='comparison'||resource.name==='touchups'?identifiers.followup_id:identifiers[resource.id]):null;
      const actual=await service.execute('nabta_read',{p_resource:resource.name,p_id:id});
      check('Read-only transport retrieves actual SQL resource: '+resource.name,actual.status===200&&actual.data!==undefined);
    }
    const projection=await service.execute('nabta_payback',{p_spend_per_feddan:25000,p_saving_pct:20,p_workers:6,p_model:'lease_to_own'});
    check('Owner projection executes the actual read-only payback RPC',projection.status===200&&projection.data!==null);
    const recordsService=w('database').NabtaExplorerTransport.create(w('database').NabtaClient.getClient());
    for(const table of w('database').NabtaSchema.tables.filter(t=>t.records)){
      const actual=await recordsService.records(table.name);
      check('Approved dataset returns authorized SQL rows: '+table.name,actual.status===200&&actual.data.length>0&&actual.data.every(row=>!Object.hasOwn(row,'unit_price_snapshot')&&!Object.hasOwn(row,'estimated_cost')));
    }
    check('Auth passwords and access tokens never enter rendered responses',!d('backend').body.textContent.includes('TOKEN_MUST_NEVER_APPEAR_IN_UI')&&!d('backend').body.textContent.includes('offline-only'));
    const search=d('backend').querySelector('#operation-search');search.value='approve_scan';search.dispatchEvent(new (w('backend').Event)('input',{bubbles:true}));
    check('Operation search narrows the directory',d('backend').querySelectorAll('#operation-list .directory-item').length===1);
    const restoredSearch=d('backend').querySelector('#operation-search');restoredSearch.value='';restoredSearch.dispatchEvent(new (w('backend').Event)('input',{bubbles:true}));
    const role=d('backend').querySelector('#operation-role');role.value='executor';role.dispatchEvent(new (w('backend').Event)('change',{bubbles:true}));
    check('Role filter omits Owner-only budget/payment operations',!d('backend').querySelector('[data-key="read:payments"]')&&!d('backend').querySelector('[data-key="command:approve_scan"]'));
    const originalRpc=fixture.requests.rpc;await click('backend','[data-action="language"]');
    check('Arabic switches direction and preserves the active JSON response without requests',d('backend').documentElement.dir==='rtl'&&fixture.requests.rpc===originalRpc&&d('backend').querySelector('.response pre').textContent===JSON.stringify(response,null,2));
    await click('backend','[data-action="language"]');
    await click('database','[data-section="records"]');await submit('database','records-form');
    check('Database scan browsing returns actual RLS-scoped SQL rows',d('database').querySelectorAll('.records-table tbody tr').length===2);
    await click('database','[data-table="zone_reading"][data-action="table"]');await submit('database','records-form');
    check('Server pagination loads the first 10 of 48 authorized readings',d('database').querySelectorAll('.records-table tbody tr').length===10&&d('database').querySelector('.response-meta').textContent.includes('48'));
    const first=d('database').querySelector('.records-table tbody tr').textContent;await click('database','[data-action="next"]');
    check('Next page retrieves different SQL rows',first!==d('database').querySelector('.records-table tbody tr').textContent);
    await click('database','[data-action="sort"][data-column="reading_id"]');
    check('Sortable headers reset pagination and retrieve ascending IDs',d('database').querySelector('.records-table tbody tr td').textContent==='1');
    await click('database','[data-action="record"][data-index="0"]');
    check('Record details expose returned JSON and relationship links',!!d('database').querySelector('[data-action="follow"][data-table="scan"]'));
    await click('database','[data-action="follow"][data-table="scan"]');
    check('Relationship navigation queries the referenced scan',d('database').querySelector('.detail-heading h2').textContent==='scan'&&d('database').querySelectorAll('.records-table tbody tr').length===1);
    const form=d('database').querySelector('#records-form');form.elements.column.value='status';form.elements.value.value='NO_SUCH_STATUS';await submit('database','records-form');
    check('Unmatched server-side text search shows an empty state',!d('database').querySelector('.records-table')&&d('database').querySelector('.note')?.textContent.includes('No visible'));
    await click('database','[data-action="clear-filter"]');
    const beforeLang=fixture.requests.table;await click('database','[data-action="language"]');
    check('Database Arabic labels and RTL switch without a record query',d('database').documentElement.dir==='rtl'&&fixture.requests.table===beforeLang&&d('database').body.textContent.includes('دليل الجداول'));
    await click('database','[data-action="language"]');
    const tableSearch=d('database').querySelector('#table-search');tableSearch.value='nitrogen_level';tableSearch.dispatchEvent(new (w('database').Event)('input',{bubbles:true}));
    check('Schema directory is searchable by column name',d('database').querySelectorAll('.directory-item').length===1&&d('database').querySelector('.directory-item').textContent.includes('zone_reading'));
    check('Actual-schema ERD contains 22 selectable public entities',d('database').querySelectorAll('.erd svg g[data-table]').length===22);
    check('All surfaces link to application and both dedicated routes',[...d('backend').querySelectorAll('.surface-links a')].map(a=>a.getAttribute('href')).join(',')==='/,/backend/,/database/');
    const totalBefore=(await sql('SELECT count(*)::integer AS n FROM public.scan'))[0].n;
    fixture.offline.backend=true;await submit('backend','rpc-form');
    check('Connection failure shows a safe read error and clears the old response',d('backend').querySelector('.error')?.textContent.includes('Connection unavailable')&&!d('backend').querySelector('.response pre'));
    fixture.offline.backend=false;
    // Actual SQL tests bypass UI controls and exercise the existing server boundaries.
    async function denied(label,statement,args=[],user=fixture.ids.owner,expected='42501'){
      let error;try{await fixture.asUser(user,statement,args);}catch(e){error=e;}
      check(label,error?.code===expected);
    }
    for(const table of ['scan','application_plan','mission','zone_reading'])await denied('Direct authenticated DELETE is denied: '+table,`DELETE FROM public.${table}`);
    await denied('Private receipt reads are denied','SELECT * FROM nabta_private.rpc_request');
    await denied('Auth account reads are denied','SELECT * FROM auth.users');
    await denied('Protected plan cost columns cannot be directly selected','SELECT estimated_cost FROM public.application_plan');
    await denied('Executor cannot read payments via RPC',"SELECT public.nabta_read('payments',NULL)",[],fixture.ids.executor);
    await denied('Unknown read resources and SQL-like input are rejected',"SELECT public.nabta_read('scan; DELETE FROM scan',NULL)",[],fixture.ids.owner,'22023');
    await denied('Cross-farm/out-of-scope record IDs return not found',"SELECT public.nabta_read('plan',999999)",[],fixture.ids.owner,'P0002');
    await fixture.query("INSERT INTO public.farm(farm_name,location,total_feddans,segment,soil_type,irrigation_method) VALUES('Other farm','Test',1,'medium','sandy','drip')");
    const visible=await fixture.asUser(fixture.ids.owner,"SELECT count(*)::integer AS n FROM public.farm WHERE farm_name='Other farm'");check('Existing RLS hides another farm from a crafted direct query',visible.rows[0].n===0);
    await fixture.query('UPDATE public.profiles SET is_active=false WHERE user_id=$1',[fixture.ids.owner]);
    await click('backend','[data-action="logout"]');await click('database','[data-action="logout"]');
    const inactive=d('database').querySelector('#explorer-login');inactive.elements.email.value='owner@offline.nabta.invalid';inactive.elements.password.value='offline-only';await submit('database','explorer-login');
    check('Inactive account is denied live access and shows an error',!!d('database').querySelector('.error')&&!d('database').querySelector('.account'));
    await fixture.query('UPDATE public.profiles SET is_active=true WHERE user_id=$1',[fixture.ids.owner]);
    const anon=fixture.client('anonymous');const deniedRpc=await anon.rpc('nabta_context',{});check('Unauthenticated live request is rejected',deniedRpc.status===401&&!deniedRpc.data);
    check('Browsing and security attempts leave operational records unchanged',(await sql('SELECT count(*)::integer AS n FROM public.scan'))[0].n===totalBefore&&fixture.calls.length===0);
    check('No browser exceptions or promise rejections occurred',browserErrors.length===0);
    window.NabtaExplorerTestResults={done:true,ok:true,results};log('DONE: '+results.length+' PASS. No hosted requests.');
  }catch(error){log('ERROR '+error.message);window.NabtaExplorerTestResults={done:true,ok:false,results,error:error.message};}
});
