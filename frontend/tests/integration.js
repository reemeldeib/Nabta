import { createFixture } from './fixture.js';
import { checkLanguages } from './language.js';
const results=[], output=document.querySelector('#results'), frames={};
window.NabtaTestResults={done:false,results};
const log=text=>{output.textContent+=text+'\n';};
const assert=(label,passed)=>{results.push({label,result:passed?'PASS':'FAIL'});log(`${passed?'PASS':'FAIL'} ${label}`);if(!passed)throw new Error(label);};
const delay=ms=>new Promise(resolve=>setTimeout(resolve,ms));
async function wait(fn,label='page response',timeout=45000){const until=Date.now()+timeout;while(Date.now()<until){if(await fn())return;await delay(70);}throw new Error('Timed out: '+label);}
const doc=role=>frames[role].contentDocument;
const language=(role,value)=>{if(frames[role].contentWindow.NabtaI18n.language!==value)doc(role).querySelector(`[data-a="language"][data-v="${value}"]`).click();};
const text=role=>doc(role).querySelector('#scr')?.innerText||'';
async function idle(role,allowError=false){
  await wait(()=>doc(role)?.querySelector('[data-a="refresh"]')&&!doc(role).querySelector('[data-a="refresh"]').disabled,role+' idle');
  if(!allowError&&doc(role).querySelector('.error'))throw new Error(role+': '+doc(role).querySelector('.error').textContent);
}
async function click(role,selector){const el=doc(role).querySelector(selector);if(!el||el.disabled)throw new Error('Unavailable '+role+' '+selector);el.click();await idle(role);}
async function refresh(role){await click(role,'[data-a="refresh"]');}
async function tab(role,name){await click(role,`[data-a="tab"][data-v="${name}"]`);}
async function choose(role,kind,id){const select=doc(role).querySelector(`[data-select="${kind}"]`);if(!select)throw new Error('Missing selector '+kind);select.value=String(id);if(!select.value)throw new Error('Record missing from selector');select.dispatchEvent(new frames[role].contentWindow.Event('change',{bubbles:true}));await idle(role);}
function findForm(role,action,match={}){return [...doc(role).querySelectorAll(`form[data-command="${action}"]`)].find(form=>Object.entries(match).every(([k,v])=>String(form.elements.namedItem(k)?.value)===String(v)));}
async function submit(role,action,values={},match={}){
  const form=findForm(role,action,match);if(!form)throw new Error(`Missing ${role} form ${action}`);
  let details=form.closest('details');if(details)details.open=true;
  for(const [key,value] of Object.entries(values)){
    if(key==='item_ids'){for(const el of form.querySelectorAll('[name="item_ids"]'))el.checked=value.map(String).includes(el.value);continue;}
    const el=form.elements.namedItem(key);if(!el)throw new Error('Missing field '+key);
    if(el.type==='checkbox')el.checked=Boolean(value);else el.value=String(value);
  }
  if(form.querySelector('fieldset')?.disabled)throw new Error('Disabled form '+action);
  if(!form.reportValidity())throw new Error('Invalid form '+action+': '+[...form.elements].filter(x=>x.validity&&!x.validity.valid).map(x=>x.name).join(','));
  form.requestSubmit();await idle(role);
}
const future=()=>{const date=new Date(Date.now()+3600000);return new Date(date.getTime()-date.getTimezoneOffset()*60000).toISOString().slice(0,16);};
async function mount(role,html){
  const previous=frames[role],frame=document.createElement('iframe');frame.name=role;frame.title=role+' isolated test';frames[role]=frame;
  if(previous)previous.replaceWith(frame);else document.querySelector('#frames').append(frame);
  frame.srcdoc=html;await wait(()=>doc(role)?.querySelector('#login-form')||doc(role)?.querySelector('.tabs'),role+' mount');
}
async function login(role,password='offline-only'){
  await wait(()=>doc(role).querySelector('#login-form'),role+' login form');
  const form=doc(role).querySelector('#login-form');form.elements.email.value=`${role}@offline.nabta.invalid`;form.elements.password.value=password;form.requestSubmit();
  if(password==='offline-only')await idle(role);
  else await wait(()=>doc(role).querySelector('.error'),role+' credential error');
}
document.querySelector('#run').addEventListener('click',async()=>{
  document.querySelector('#run').disabled=true;output.textContent='Preparing isolated database…\n';
  try{
    const fixture=await createFixture(log);window.NabtaOffline=fixture;
    const q=async(sql,args=[]) => (await fixture.query(sql,args)).rows;
    const scalar=async(sql,args=[])=>Object.values((await q(sql,args))[0])[0];
    const count=table=>scalar(`SELECT count(*) FROM public.${table}`);
    let html=await(await fetch('/index.html')).text();
    html=html.replace('<head>','<head><base href="'+location.origin+'/">')
      .replace(/<script src="vendor\/supabase-[^"]+" defer><\/script>/,'<script>window.supabase={createClient:()=>parent.NabtaOffline.client(window.name)};window.confirm=()=>true;window.addEventListener("offline",e=>{if(e.isTrusted)e.stopImmediatePropagation()});window.addEventListener("error",e=>parent.NabtaOffline.errors.push({fn:"browser",message:e.message}));window.addEventListener("unhandledrejection",e=>parent.NabtaOffline.errors.push({fn:"browser-promise",message:e.reason?.message||String(e.reason)}));<\/script>');
    for(const role of ['owner','manager','operator','executor'])await mount(role,html);
    const firstPassword=doc('owner').querySelector('[name="password"]');firstPassword.value='offline-only';doc('owner').querySelector('[data-a="password"]').click();
    assert('Password visibility control works',firstPassword.type==='text');doc('owner').querySelector('[data-a="password"]').click();
    await login('owner','wrong-offline-password');assert('Invalid credentials show feedback without entering the app',!doc('owner').querySelector('.tabs')&&text('owner').includes('incorrect'));
    for(const role of ['owner','manager','operator','executor']){
      await login(role);assert(role+' authenticated dashboard uses trusted role',!!doc(role).querySelector('.tabs')&&!doc(role).querySelector('[data-a="who"]'));
    }
    const pages={owner:['home','farm','budget','payback','report'],manager:['home','crops','map','review','report'],operator:['scan','map','plan','run','report'],executor:['today','tank','help']};
    for(const [role,names] of Object.entries(pages)){
      for(const name of names)await tab(role,name);
      assert(role+' permitted pages render authorized snapshots',!doc(role).querySelector('.error'));
    }
    await checkLanguages({fixture,frames,html,mount,idle,tab,assert,wait});
    const actor=(await q('SELECT user_id,farm_id,role,is_active FROM public.profiles WHERE user_id=$1',[fixture.ids.operator]))[0];
    let completeRequest;const memory=new Map();
    const service=frames.operator.contentWindow.NabtaApi.create({rpc:(fn)=>fn==='nabta_context'?Promise.resolve({data:{profile:actor},error:null,status:200}):new Promise(resolve=>{completeRequest=resolve;})},
      {getItem:key=>memory.get(key)||null,setItem:(key,value)=>memory.set(key,value),removeItem:key=>memory.delete(key)});
    await service.context();const first=service.command('create_plan',{scan_id:'101'}),duplicate=service.command('create_plan',{scan_id:'101'});
    assert('API single-flight deduplicates identical in-flight commands',first===duplicate);
    let blocked=false;try{await service.command('create_plan',{scan_id:'102'});}catch{blocked=true;}
    assert('API does not silently accept a different concurrent command',blocked);completeRequest({data:{plan_id:101},error:null,status:200});await first;
    assert('Executor navigation excludes financial/planning tabs',[...doc('executor').querySelectorAll('.tabs [data-a]')].map(x=>x.dataset.v).join(',')==='today,tank,help');
    await click('executor','[data-a="language"][data-v="ar"]');assert('Executor Arabic control changes direction and navigation',doc('executor').querySelector('#scr').dir==='rtl'&&text('executor').includes('اليوم'));await click('executor','[data-a="language"][data-v="en"]');
    await mount('owner',html);await idle('owner');assert('Session restoration reloads trusted context',!!doc('owner').querySelector('.tabs'));
    await tab('owner','payback');assert('Owner projection comes from backend and is labelled',text('owner').includes('Financial projection')&&text('owner').includes('Payment records'));
    await tab('manager','crops');
    const farm=await scalar("SELECT farm_id FROM public.farm WHERE demo_key='delta-farm-phase4'");
    const block=await scalar("SELECT block_id FROM public.block WHERE farm_id=$1 AND block_code='B'",[farm]);
    const existing=await scalar("SELECT planting_id FROM public.planting WHERE block_id=$1 AND status='active'",[block]);
    await submit('manager','end_planting',{}, {planting_id:existing});
    const tomato=await scalar("SELECT crop_id FROM public.crop WHERE crop_name='Tomatoes'");
    const stageDay=doc('manager').defaultView.NabtaViews.day(-42);
    await submit('manager','set_planting',{crop_id:tomato,season:'Offline integration',planting_date:stageDay,growth_reference_date:stageDay},{block_id:block});
    assert('Planting form persists a derived flowering stage',await scalar("SELECT growth_stage='flowering' FROM public.planting WHERE block_id=$1 AND status='active'",[block]));
    const drone=await scalar("SELECT machine_id FROM public.machine WHERE serial_no='DEMO-DRONE-001'");
    const robot=await scalar("SELECT machine_id FROM public.machine WHERE serial_no='DEMO-ROBOT-002'");
    await tab('operator','scan');
    const beforeScan=await count('scan');fixture.drops.schedule_scan=2;
    const schedule=findForm('operator','schedule_scan');schedule.closest('details').open=true;
    schedule.elements.drone_id.value=String(drone);schedule.elements.executor_id.value=fixture.ids.executor;schedule.elements.scheduled_at.value=future();schedule.requestSubmit();schedule.requestSubmit();
    await wait(()=>text('operator').includes('Previous request needs confirmation'),'pending request');await idle('operator',true);
    assert('Double submit plus lost response creates one scan',Number(await count('scan'))===Number(beforeScan)+1);
    const requestCalls=fixture.calls.filter(x=>x.action==='schedule_scan');
    assert('Automatic retries reuse the same UUID and payload',requestCalls.length===2&&requestCalls[0].key===requestCalls[1].key&&requestCalls[0].payload===requestCalls[1].payload);
    await mount('operator',html);await idle('operator');
    assert('Uncertain request survives reload',text('operator').includes('Previous request needs confirmation'));
    const pendingCalls=fixture.calls.length;language('operator','ar');
    assert('Arabic pending-request banner retains the uncertain command without resubmitting',text('operator').includes('يحتاج الطلب السابق')&&fixture.calls.length===pendingCalls);language('operator','en');
    await click('operator','[data-a="retry"]');
    assert('Receipt replay after reload does not duplicate scan',Number(await count('scan'))===Number(beforeScan)+1&&!text('operator').includes('Previous request needs confirmation'));
    assert('Unapproved scan has no launch control',!findForm('operator','launch_scan'));
    const source=await scalar('SELECT max(scan_id) FROM public.scan');
    await submit('operator','schedule_scan',{drone_id:drone,executor_id:fixture.ids.executor,scheduled_at:future(),scan_type:'routine'},{scan_type:'initial'});
    const waitingScan=await scalar('SELECT max(scan_id) FROM public.scan');
    async function approvePrepareScan(id){
      await tab('owner','home');await refresh('owner');
      const approval=findForm('owner','approve_scan',{scan_id:id});
      approval.querySelector('button[type="submit"]').focus();approval.querySelector('button[type="submit"]').click();await idle('owner');
      assert('Clicking Approve persists preparing and refreshes the Owner decision',await scalar("SELECT status='preparing' AND approved_by=$2 FROM public.scan WHERE scan_id=$1",[id,fixture.ids.owner])&&!findForm('owner','approve_scan',{scan_id:id}));
      await tab('executor','today');await refresh('executor');await choose('executor','scan',id);
      const tasks=await q('SELECT task_id FROM public.task_checklist WHERE scan_id=$1 ORDER BY sequence_no',[id]);
      assert('Drone readiness is disabled until actual preparation completes',findForm('executor','ready_scan').querySelector('fieldset').disabled);
      for(const task of tasks)await submit('executor','complete_task',{}, {task_id:task.task_id});
      await submit('executor','ready_scan',{}, {scan_id:id});
      await tab('operator','scan');await refresh('operator');await choose('operator','scan',id);await submit('operator','launch_scan',{}, {scan_id:id});
    }
    async function completeScan(id,recovery=false){
      await submit('operator','step_scan',{}, {scan_id:id});
      if(recovery){
        const saved=await scalar('SELECT count(*) FROM public.zone_reading WHERE scan_id=$1',[id]);
        await mount('operator',html);await idle('operator');
        assert('Scan progress survives page reload without invented readings',Number(await scalar('SELECT count(*) FROM public.zone_reading WHERE scan_id=$1',[id]))===Number(saved)&&Number(saved)===4);
      }
      if(recovery){
        await click('operator','[data-a="auto-scan"]');
        language('operator','ar');language('operator','en');
        await wait(()=>scalar("SELECT status='completed' FROM public.scan WHERE scan_id=$1",[id]),'automatic backend scan steps');await idle('operator');
        assert('Automatic scan stepping stops at stored completion',!doc('operator').querySelector('form[data-command="step_scan"]'));
        assert('Changing language during automatic scan steps preserves backend simulation progress',Number(await scalar('SELECT count(*) FROM public.zone_reading WHERE scan_id=$1',[id]))===24);
      }else for(let n=0;n<12;n++){
        if(await scalar("SELECT status='completed' FROM public.scan WHERE scan_id=$1",[id]))break;
        await submit('operator','step_scan',{}, {scan_id:id});
      }
      assert('Backend scan completes all 24 persisted zones',Number(await scalar('SELECT count(*) FROM public.zone_reading WHERE scan_id=$1',[id]))===24);
    }
    await approvePrepareScan(source);
    await refresh('owner');
    for(const page of ['home','budget']){
      await tab('owner',page);
      assert('Owner '+page+' identifies the occupied drone and blocks conflicting approval',findForm('owner','approve_scan',{scan_id:waitingScan}).querySelector('fieldset').disabled&&text('owner').includes(`occupied by scan #${source}`));
    }
    language('owner','ar');
    assert('Occupied-drone guidance is translated without enabling approval',text('owner').includes('هذه الطائرة مشغولة')&&findForm('owner','approve_scan',{scan_id:waitingScan}).querySelector('fieldset').disabled);language('owner','en');
    const ownerService=frames.owner.contentWindow.NabtaApi.create(frames.owner.contentWindow.NabtaClient.getClient());await ownerService.context();
    let conflict;try{await ownerService.command('approve_scan',{scan_id:waitingScan});}catch(error){conflict=error;}
    assert('Stale approval race explains drone occupancy and clears the rejected request',conflict?.code==='23505'&&conflict.message.includes('already preparing or running another scan')&&!ownerService.pending());
    assert('Rejected conflicting approval preserves the pending request and approval fields',await scalar("SELECT status='pending_approval' AND approved_by IS NULL AND approved_at IS NULL FROM public.scan WHERE scan_id=$1",[waitingScan]));
    await choose('operator','scan',waitingScan);
    assert('Operator waiting scan explains the blockage and offers the active scan',!!doc('operator').querySelector(`[data-a="open-scan"][data-v="${source}"]`));
    await click('operator',`[data-a="open-scan"][data-v="${source}"]`);
    assert('Operator active-scan link opens the existing scan without creating another',doc('operator').querySelector('[data-select="scan"]').value===String(source)&&!!findForm('operator','step_scan',{scan_id:source}));
    await completeScan(source,true);
    await refresh('owner');
    assert('Approval is enabled again after the occupied drone completes its scan',!findForm('owner','approve_scan',{scan_id:waitingScan}).querySelector('fieldset').disabled);
    await approvePrepareScan(waitingScan);await completeScan(waitingScan);
    await choose('operator','scan',source);
    await tab('operator','map');assert('Map displays stored readings, not gray fabricated coverage',!doc('operator').querySelector('.map .l9'));
    const basePlans=await count('application_plan');const create=findForm('operator','create_plan');create.requestSubmit();create.requestSubmit();await idle('operator');
    assert('Duplicate create-plan clicks create one draft',Number(await count('application_plan'))===Number(basePlans)+1);
    let plan=await scalar('SELECT max(plan_id) FROM public.application_plan');
    const nitrogen=await scalar("SELECT product_id FROM public.product WHERE nutrient='N'");
    const potassium=await scalar("SELECT product_id FROM public.product WHERE nutrient='K'");
    const zoneRows=await q("SELECT zone_id,zone_code FROM public.zone WHERE farm_id=$1 AND zone_code IN('B1','B2','B3') ORDER BY zone_code",[farm]);
    async function addItems(id,three=true){
      await tab('operator','map');await choose('operator','plan',id);await choose('operator','scan',source);
      for(const [index,z] of (three?zoneRows:zoneRows.slice(0,1)).entries())await submit('operator','add_plan_item',{zone_id:z.zone_id,product_id:index===1?potassium:nitrogen,rate:10,tank_no:1});
      await tab('operator','plan');
    }
    await addItems(plan);
    const rateForm=findForm('operator','update_plan_item'), item=rateForm.elements.item_id.value;
    const oldCalls=fixture.calls.length;rateForm.elements.rate.value='-1';rateForm.requestSubmit();await delay(80);
    assert('Invalid numeric rate does not issue a command',fixture.calls.length===oldCalls);
    rateForm.elements.rate.value='10';await submit('operator','submit_plan');
    await tab('manager','review');await refresh('manager');await choose('manager','plan',plan);
    const forbidden=doc('manager').createElement('form');forbidden.dataset.command='approve_budget';forbidden.innerHTML='<input name="plan_id" value="'+plan+'">';doc('manager').querySelector('.bd').append(forbidden);
    const beforeUnauthorized=fixture.calls.length;forbidden.requestSubmit();await idle('manager',true);
    assert('Injected unauthorized approval is rejected before RPC',fixture.calls.length===beforeUnauthorized&&!!doc('manager').querySelector('.error'));
    await refresh('manager');const returned=findForm('manager','review_plan',{approved:'false'});returned.elements.reason.value='Please revise the proposed plan.';language('manager','ar');
    assert('Manager Arabic review retains the original reason text',findForm('manager','review_plan',{approved:'false'}).elements.reason.value==='Please revise the proposed plan.');
    await submit('manager','review_plan',{}, {approved:'false'});language('manager','en');
    assert('Manager return reason is persisted',await scalar("SELECT rejection_note='Please revise the proposed plan.' AND status='revision_required' FROM public.application_plan WHERE plan_id=$1",[plan]));
    const predecessor=plan;await tab('operator','plan');await refresh('operator');await choose('operator','plan',plan);await submit('operator','revise_plan');plan=await scalar('SELECT max(plan_id) FROM public.application_plan');
    assert('Revision creates a separate empty draft and preserves predecessor',Number(await scalar('SELECT count(*) FROM public.plan_item WHERE plan_id=$1',[plan]))===0&&Number(await scalar('SELECT parent_plan_id FROM public.application_plan WHERE plan_id=$1',[plan]))===Number(predecessor));
    await addItems(plan);
    async function approvePlan(id){
      await submit('operator','submit_plan');await tab('manager','review');await refresh('manager');await choose('manager','plan',id);await submit('manager','review_plan',{}, {approved:'true'});
      assert('Manager sign-off still requires Owner approval',await scalar("SELECT status='pending_owner_approval' FROM public.application_plan WHERE plan_id=$1",[id]));
      await tab('owner','budget');await refresh('owner');await choose('owner','plan',id);language('owner','ar');await submit('owner','approve_budget');language('owner','en');
      assert('Owner Arabic approval keeps canonical SQL status and authorization',await scalar("SELECT status='approved' AND approved_by=$2 FROM public.application_plan WHERE plan_id=$1",[id,fixture.ids.owner]));
    }
    await approvePlan(plan);
    async function createPrepareMission(id,firstOnly=false){
      await tab('operator','plan');await refresh('operator');await choose('operator','plan',id);
      await submit('operator','create_mission',{robot_id:robot,executor_id:fixture.ids.executor});
      const job=await scalar('SELECT max(mission_id) FROM public.mission'), items=await q('SELECT item_id FROM public.plan_item WHERE plan_id=$1 ORDER BY sequence_no',[id]);
      await submit('operator','assign_items',{item_ids:(firstOnly?items.slice(0,1):items).map(x=>x.item_id)});
      await tab('executor','today');await refresh('executor');await choose('executor','mission',job);
      const tasks=await q('SELECT task_id FROM public.task_checklist WHERE mission_id=$1 ORDER BY sequence_no',[job]);
      for(const t of tasks)await submit('executor','complete_task',{}, {task_id:t.task_id});
      await tab('executor','tank');assert('Executor receives no product price or budget input',!doc('executor').querySelector('[name="rate"],[name="unit_price"]'));
      language('executor','ar');await submit('executor','load_tank',{safety_confirmed:true});language('executor','en');await tab('executor','today');await submit('executor','ready_mission');
      await tab('operator','run');await refresh('operator');await choose('operator','mission',job);await submit('operator','start_mission');return job;
    }
    const job=await createPrepareMission(plan);language('operator','ar');await submit('operator','step_mission');language('operator','en');
    const beforeReloadMass=await scalar('SELECT sum(applied_quantity_kg) FROM public.application_record WHERE mission_id=$1',[job]);
    await mount('operator',html);await idle('operator');await tab('operator','run');await choose('operator','mission',job);
    assert('Mission reload restores stored progress without applying another dose',Number(await scalar('SELECT sum(applied_quantity_kg) FROM public.application_record WHERE mission_id=$1',[job]))===Number(beforeReloadMass));
    await submit('operator','raise_alert',{alert_type:'nozzle_blockage'});
    await tab('executor','help');await refresh('executor');const incident=await scalar("SELECT max(alert_id) FROM public.alert WHERE mission_id=$1 AND status='open'",[job]);
    await submit('executor','resolve_alert',{reason:'Nozzle inspected and cleaned.',correction_confirmed:true},{alert_id:incident});
    assert('Executor correction does not silently resume mission',await scalar("SELECT status='paused' FROM public.mission WHERE mission_id=$1",[job]));
    await tab('operator','run');await refresh('operator');await submit('operator','resume_mission');
    for(let n=0;n<40;n++){
      const status=await scalar('SELECT status FROM public.mission WHERE mission_id=$1',[job]);if(status==='completed')break;
      if(status==='paused'){
        await tab('executor','tank');await refresh('executor');await submit('executor','load_tank',{safety_confirmed:true});
        await tab('executor','help');const alert=await scalar("SELECT max(alert_id) FROM public.alert WHERE mission_id=$1 AND status='open'",[job]);
        await submit('executor','resolve_alert',{reason:'Correct product refill confirmed.',correction_confirmed:true},{alert_id:alert});
        await refresh('operator');await submit('operator','resume_mission');
      }else await submit('operator','step_mission');
    }
    assert('N/K/N mission completes without skipped assigned work',await scalar("SELECT status='completed' AND progress_pct=100 FROM public.mission WHERE mission_id=$1",[job]));
    const loads=await q('SELECT product_id FROM public.tank_load WHERE mission_id=$1 ORDER BY batch_no',[job]);
    assert('Loading preserves N/K/N product order',loads.map(x=>String(x.product_id)).join(',')===[nitrogen,potassium,nitrogen].map(String).join(','));
    await tab('operator','report');await choose('operator','plan',plan);
    const report=(await q('SELECT nabta_private.plan_report($1) AS data',[plan]))[0].data;
    assert('Persisted report matches complete actual mass and does not claim realized savings',Number(report.completion_pct)===100&&Number(report.actual_quantity_kg)===Number(report.planned_quantity_kg)&&report.actual_recorded_savings_egp===null);
    Object.defineProperty(frames.operator.contentWindow.navigator,'clipboard',{value:{writeText:async()=>{throw new Error('offline clipboard refusal');}},configurable:true});
    doc('operator').querySelector('[data-a="copy-report"]').click();await wait(()=>doc('operator').querySelector('.error'),'clipboard failure');
    assert('Clipboard refusal does not produce fake success',text('operator').includes('Clipboard unavailable')&&!text('operator').includes('Recorded report copied.'));await refresh('operator');
    fixture.offline.operator=true;await refresh('operator').catch(()=>{});await idle('operator',true);
    assert('Network failure is visible and disables business submissions',text('operator').includes('Connection unavailable')||text('operator').includes('Connection interrupted'));
    fixture.offline.operator=false;await refresh('operator');assert('Refresh recovers without another login',!doc('operator').querySelector('.error'));
    log('Beginning second (partial) plan from stored source scan.');
    await tab('operator','map');log('Partial setup: map loaded.');await choose('operator','scan',source);log('Partial setup: source selected.');await submit('operator','create_plan');log('Partial setup: draft created.');const partialPlan=await scalar('SELECT max(plan_id) FROM public.application_plan');
    await addItems(partialPlan,false);await approvePlan(partialPlan);const partialJob=await createPrepareMission(partialPlan);
    await submit('operator','step_mission');await submit('operator','finish_mission');
    assert('Early finish persists partial completion',await scalar("SELECT status='partially_completed' AND progress_pct<100 FROM public.mission WHERE mission_id=$1",[partialJob]));
    const partialReport=(await q('SELECT nabta_private.plan_report($1) AS data',[partialPlan]))[0].data;
    assert('Partial report retains unapplied mass and no achieved savings',Number(partialReport.unapplied_quantity_kg)>0&&Number(partialReport.completion_pct)<100&&partialReport.actual_recorded_savings_egp===null);
    await tab('operator','scan');await submit('operator','schedule_scan',{drone_id:drone,executor_id:fixture.ids.executor,scheduled_at:future(),related_mission_id:partialJob},{scan_type:'follow_up'});
    const followup=await scalar('SELECT max(scan_id) FROM public.scan');await approvePrepareScan(followup);await completeScan(followup);await tab('operator','map');
    assert('Follow-up compares persisted readings and shows remaining deficiencies',text('operator').includes('Recorded before / after')&&text('operator').includes('Remaining deficiencies')&&!!findForm('operator','create_plan',{plan_type:'touch_up'}));
    await submit('operator','create_plan',{}, {plan_type:'touch_up'});
    assert('Touch-up draft preserves the partial predecessor',await scalar("SELECT plan_type='touch_up' AND parent_plan_id=$1 FROM public.application_plan WHERE plan_id=(SELECT max(plan_id) FROM public.application_plan)",[partialPlan]));

    // Remaining controls use the same real SQL, exclusively in this disposable DB.
    const touchup=await scalar('SELECT max(plan_id) FROM public.application_plan');
    await tab('operator','map');await submit('operator','add_plan_item',{zone_id:zoneRows[0].zone_id,product_id:nitrogen,rate:10,tank_no:1});
    await submit('operator','add_plan_item',{zone_id:zoneRows[1].zone_id,product_id:potassium,rate:5,tank_no:1});
    await tab('operator','plan');
    const touchItems=await q('SELECT item_id FROM public.plan_item WHERE plan_id=$1 ORDER BY sequence_no',[touchup]);
    await submit('operator','update_plan_item',{rate:8},{item_id:touchItems[0].item_id});
    assert('Draft rate edit refreshes generated quantity from SQL',Number(await scalar('SELECT planned_rate_kg_per_feddan FROM public.plan_item WHERE item_id=$1',[touchItems[0].item_id]))===8);
    await submit('operator','remove_plan_item',{}, {item_id:touchItems[1].item_id});
    assert('Draft item removal is persisted',Number(await scalar('SELECT count(*) FROM public.plan_item WHERE item_id=$1',[touchItems[1].item_id]))===0);
    await submit('operator','submit_plan');await tab('manager','review');await refresh('manager');await choose('manager','plan',touchup);await submit('manager','review_plan',{}, {approved:'true'});
    await tab('owner','budget');await refresh('owner');await choose('owner','plan',touchup);await submit('owner','reject_budget',{reason:'Please review the projected budget.'});
    assert('Owner budget rejection keeps identity and reason',await scalar("SELECT status='revision_required' AND rejected_by=$2 AND rejection_note='Please review the projected budget.' FROM public.application_plan WHERE plan_id=$1",[touchup,fixture.ids.owner]));
    await tab('operator','scan');await submit('operator','schedule_scan',{drone_id:drone,executor_id:fixture.ids.executor,scheduled_at:future(),scan_type:'routine'},{scan_type:'initial'});
    const rejectedScan=await scalar('SELECT max(scan_id) FROM public.scan');await tab('owner','home');await refresh('owner');await submit('owner','reject_scan',{reason:'Weather unsuitable for the demonstration.'},{scan_id:rejectedScan});
    assert('Owner scan rejection is persisted',await scalar("SELECT status='cancelled' AND rejection_note IS NOT NULL FROM public.scan WHERE scan_id=$1",[rejectedScan]));
    await tab('operator','map');await choose('operator','scan',source);await submit('operator','create_plan');
    const finalPlan=await scalar('SELECT max(plan_id) FROM public.application_plan');await addItems(finalPlan,false);
    await tab('operator','map');await submit('operator','add_plan_item',{zone_id:zoneRows[1].zone_id,product_id:potassium,rate:10,tank_no:1});await tab('operator','plan');await approvePlan(finalPlan);
    await tab('operator','plan');await refresh('operator');await choose('operator','plan',finalPlan);await submit('operator','create_mission',{robot_id:robot,executor_id:fixture.ids.executor});
    const cancelled=await scalar('SELECT max(mission_id) FROM public.mission');await submit('operator','cancel_mission');
    assert('Unstarted mission cancellation preserves history',await scalar("SELECT status='cancelled' AND started_at IS NULL FROM public.mission WHERE mission_id=$1",[cancelled]));
    const finalJob=await createPrepareMission(finalPlan,true);await submit('operator','pause_mission');
    assert('Operator pause persists without frontend fabrication',await scalar("SELECT status='paused' FROM public.mission WHERE mission_id=$1",[finalJob]));
    await submit('operator','resume_mission');await click('operator','[data-a="auto-mission"]');
    await wait(()=>scalar("SELECT status='completed' FROM public.mission WHERE mission_id=$1",[finalJob]),'automatic mission completion');await idle('operator');
    assert('Automatic mission steps stop on persisted completion',!doc('operator').querySelector('form[data-command="step_mission"]'));
    await tab('operator','plan');await submit('operator','finish_plan');
    assert('Explicit plan closure preserves unassigned work as partial',await scalar("SELECT status='partially_completed' FROM public.application_plan WHERE plan_id=$1",[finalPlan])&&Number(await scalar('SELECT count(*) FROM public.plan_item WHERE plan_id=$1 AND mission_id IS NULL',[finalPlan]))===1);

    await mount('newowner',html);await login('newowner');
    assert('Trusted pending Owner sees onboarding without a role picker',!!findForm('newowner','register_farm')&&!doc('newowner').querySelector('[data-a="who"]'));
    const farmsBefore=await count('farm');fixture.drops.register_farm=2;
    const registration=findForm('newowner','register_farm');registration.elements.farm_name.value='Offline new farm';registration.elements.location.value='Local test';registration.elements.total_feddans.value='20';registration.requestSubmit();
    await wait(()=>text('newowner').includes('Previous request needs confirmation'),'onboarding pending');await idle('newowner',true);await mount('newowner',html);await idle('newowner');await click('newowner','[data-a="retry"]');
    assert('Onboarding receipt retries after farm binding without duplicate farm',Number(await count('farm'))===Number(farmsBefore)+1);
    await tab('newowner','farm');await submit('newowner','create_block',{block_code:'X',area_feddans:20});
    const ownFarm=await scalar('SELECT farm_id FROM public.profiles WHERE user_id=$1',[fixture.ids.newowner]);
    const ownBlock=await scalar('SELECT block_id FROM public.block WHERE farm_id=$1',[ownFarm]);
    await submit('newowner','create_zone',{block_id:ownBlock,zone_code:'X1',area_feddans:20});
    assert('Owner layout creation uses explicit persisted area',Number(await scalar('SELECT area_feddans FROM public.zone WHERE farm_id=$1',[ownFarm]))===20);
    doc('newowner').querySelector('[data-a="logout"]').click();await wait(()=>doc('newowner').querySelector('#login-form'),'onboarding logout');

    await fixture.query("UPDATE public.profiles SET role='operator' WHERE user_id=$1",[fixture.ids.manager]);await refresh('manager');
    assert('Trusted role change reroutes to its permitted dashboard',!!doc('manager').querySelector('[data-a="tab"][data-v="run"]')&&!doc('manager').querySelector('[data-a="tab"][data-v="review"]'));
    await fixture.query("UPDATE public.profiles SET role='manager' WHERE user_id=$1",[fixture.ids.manager]);await refresh('manager');
    await fixture.query('UPDATE public.profiles SET is_active=false WHERE user_id=$1',[fixture.ids.owner]);doc('owner').querySelector('[data-a="refresh"]').click();
    await wait(()=>!doc('owner').querySelector('.tabs'),'inactive account access screen');
    assert('Inactive account loses cached dashboard access',!doc('owner').querySelector('.tabs')&&text('owner').includes('does not allow'));
    await fixture.query('UPDATE public.profiles SET is_active=true WHERE user_id=$1',[fixture.ids.owner]);
    fixture.sessions.manager=null;doc('manager').querySelector('[data-a="refresh"]').click();await wait(()=>!doc('manager').querySelector('.tabs'),'expired manager session');
    assert('Expired session clears cached role pages',!doc('manager').querySelector('.tabs')&&text('manager').includes('session expired'));
    doc('manager').querySelector('[data-a="restore"]').click();await wait(()=>doc('manager').querySelector('#login-form'),'expired session login');await login('manager');
    for(const role of ['owner','manager','operator','executor']){
      doc(role).querySelector('[data-a="logout"]').click();await wait(()=>doc(role).querySelector('#login-form'),role+' sign out');
      assert(role+' local sign-out clears business UI',!doc(role).querySelector('.tabs'));
    }
    const allActions=new Set(fixture.calls.map(x=>x.action));
    assert('All 34 command kinds are connected and exercised through UI',allActions.size===34);
    const missing=[...new Set(Object.values(frames).flatMap(frame=>frame.contentWindow.NabtaI18n.missing))];
    assert('Rendered interface and message keys have complete dictionary coverage',missing.length===0);
    log(`Actual SQL command kinds exercised through UI: ${[...allActions].sort().join(', ')}`);
    window.NabtaTestResults={done:true,ok:true,results,commands:[...allActions].sort(),sqlVersion:(await q('SELECT version()'))[0].version};
    log(`DONE: ${results.length} PASS; no hosted API calls or business mutations.`);
  }catch(error){
    log('ERROR '+error.message);if(window.NabtaOffline?.errors?.length)log('Last isolated SQL error: '+JSON.stringify(window.NabtaOffline.errors.slice(-1)));
    window.NabtaTestResults={done:true,ok:false,results,error:error.message};output.classList.add('fail');
  }
});
