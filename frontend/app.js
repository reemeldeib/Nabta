/* Authenticated vanilla UI controller. Business state is always read back from SQL. */
(() => {
  'use strict';
  const L = window.NabtaI18n;
  const $ = selector => document.querySelector(selector), V = window.NabtaViews;
  const initial = () => ({ context:null, data:{}, details:{}, selected:{scan:'',plan:'',mission:''}, tab:'',
    mode:'loading', error:'', stale:false, busy:false, refreshing:false, toast:'', lastSync:null,
    lang:L.language, nutrient:'N', pending:null, auto:'', paybackValues:{p_spend_per_feddan:25000,p_saving_pct:20,p_workers:6,p_model:'lease_to_own'} });
  let state = initial(), client, api, auth, session = null, epoch = 0, loading = null, polling, toastTimer;
  let booting = null, bootUser = null;
  const runners = {};
  const stopSimulations = () => { Object.values(runners).forEach(r => r.stop()); state.auto=''; };
  const showError = error => {
    state.error = error?.message || 'The operation could not be completed.';
    if (error?.code === '28000') stopSimulations();
    try { state.pending = api?.pending(); } catch (err) { state.error = err.message; }
    render();
    $('#scr .error')?.scrollIntoView({block:'nearest'});
  };
  function flash(message) {
    state.toast=message; clearTimeout(toastTimer);
    toastTimer=setTimeout(()=>{state.toast='';render();},4500);
  }
  function preserveForms(includeLogin = false) {
    const saved=[];
    document.querySelectorAll(includeLogin ? '#scr form' : '#scr form[data-command]').forEach(form => {
      const entries=[...form.elements].filter(el=>el.name&&el.type!=='hidden'&&(includeLogin||el.type!=='password')&&el.type!=='submit').map(el=>({name:el.name,type:el.type,value:el.value,checked:el.checked,invalid:el.validity?.customError}));
      saved.push({id:form.id,entries});
    });
    const focused=document.activeElement;
    return {saved,details:[...document.querySelectorAll('#scr details')].map(el=>el.open),focus:focused?.name,form:focused?.form?.id,start:focused?.selectionStart,end:focused?.selectionEnd};
  }
  function restoreForms(backup) {
    backup.saved.forEach(({id,entries})=>{
      const form=document.getElementById(id); if(!form)return;
      entries.forEach(entry=>{
        const matches=[...form.elements].filter(el=>el.name===entry.name&&(el.type===entry.type||entry.name==='password'));
        const el=entry.type==='checkbox'?matches.find(x=>x.value===entry.value):matches[0];
        if(!el)return;
        if(entry.name==='password')el.type=entry.type;
        if(el.type==='checkbox')el.checked=entry.checked;
        else if(el.tagName!=='SELECT'||[...el.options].some(x=>x.value===entry.value))el.value=entry.value;
        if(entry.invalid)L.validate(el);
      });
    });
    document.querySelectorAll('#scr details').forEach((el,index)=>{if(index<backup.details.length)el.open=backup.details[index];});
    document.querySelectorAll('input[type="range"]').forEach(el=>{const output=el.parentElement.querySelector('output');if(output)output.textContent=L.number(el.value);});
    const password=$('#login-form [name="password"]'),show=$('#login-form [data-a="password"]');
    if(password&&show){show.textContent=L.t(password.type==='text'?'Hide':'Show');show.setAttribute('aria-pressed',String(password.type==='text'));show.setAttribute('aria-label',L.t(password.type==='text'?'Hide password':'Show password'));}
    const form=document.getElementById(backup.form), el=form&&[...form.elements].find(x=>x.name===backup.focus);
    if(el){el.focus({preventScroll:true});if(typeof backup.start==='number'&&['text','email','search','password'].includes(el.type))el.setSelectionRange(backup.start,backup.end);}
  }
  function render(preserve = true) {
    document.title=L.t('Nabta · Farm workspace');
    $('.brand p').textContent=L.t('Precision agriculture · from scan to recorded application');
    $('#who').setAttribute('aria-label',L.t('Authenticated account'));
    $('#scr').setAttribute('aria-label',L.t('Nabta workspace'));
    const scr=$('#scr'), top=scr.querySelector('.bd')?.scrollTop||0, backup=preserve?preserveForms():null;
    if(state.mode==='ready'&&state.context){
      const view=V.build(state); scr.innerHTML=view.screen; scr.dir=view.direction; scr.classList.toggle('ar',view.direction==='rtl');
      $('#who').innerHTML=view.identity; $('#side').innerHTML=view.side;
      scr.querySelectorAll('form[data-command] fieldset').forEach(fieldset=>{
        if(state.busy||state.stale||(state.pending&&fieldset.closest('form').dataset.command!=='projection'))fieldset.disabled=true;
      });
      document.querySelectorAll('[data-a="logout"],[data-a="refresh"],[data-a="retry"]').forEach(el=>{el.disabled=state.busy||state.refreshing;});
      scr.querySelectorAll('[data-a="zone"],[data-a="suggest"],[data-a="clear-draft"],[data-a^="auto-"]').forEach(el=>{if(state.busy||state.stale||state.pending)el.disabled=true;});
      if(backup)restoreForms(backup);
      const bd=scr.querySelector('.bd');if(bd)bd.scrollTop=top;
      return;
    }
    $('#who').innerHTML=''; scr.dir=L.direction; scr.classList.toggle('ar',L.language==='ar');
    $('#side').innerHTML=L.markup('<h2>From scan to evidence.</h2><p class="role">Your own authenticated Nabta workspace.</p><p class="obj">Prepare, approve and apply one recorded plan across your farm team.</p><ol class="track"><li><span class="k">1</span><span>Sign in to your own account</span></li><li><span class="k">2</span><span>See your farm and assigned responsibilities</span></li><li><span class="k">3</span><span>Work from persisted records</span></li></ol><p class="fine">Hardware readings and equipment are simulated. Accounts and database operations are real. Your role is assigned by the project administrator.</p>');
    if(state.mode==='login'){
      scr.innerHTML=L.markup('<div class="sb"><span>Nabta</span><span>Secure workspace</span></div><div class="hd"><h2>Welcome back<small>Sign in to your farm account</small></h2>')+L.toggle()+L.markup('</div><div class="bd login-body">')+
        L.markup('<div class="hero"><small>Precision agriculture</small><div class="n">Grow with clarity.</div><p>Your farm, your team, one recorded workflow.</p></div>')+
        (state.error?L.markup('<div class="error" role="alert">')+V.esc(L.t(state.error))+'</div>':'')+
        L.markup('<form id="login-form"><div class="card"><label class="fld"><b>Email address</b><input type="email" name="email" autocomplete="username" required placeholder="you@nabta.example"></label><label class="fld"><b>Password</b><div class="password-input"><input type="password" name="password" autocomplete="current-password" required><button type="button" class="mini" data-a="password" aria-label="Show password" aria-pressed="false">Show</button></div></label></div><button class="btn" type="submit" ')+(state.busy?'disabled':'')+'>'+L.t(state.busy?'Signing in…':'Sign in')+L.markup('</button></form><p class="note">Use your existing account. Passwords are never saved by Nabta’s application code.</p></div>');
    }else{
      scr.innerHTML=L.markup('<div class="hd"><h2>')+L.t(state.mode==='access'?'Account access':'Connecting to Nabta')+'</h2>'+L.toggle()+L.markup('</div><div class="bd">')+
        (state.error?L.markup('<div class="error" role="alert">')+V.esc(L.t(state.error))+'</div>':L.markup('<div class="idle" role="status">Restoring and verifying your session…</div>'))+
        (state.error?L.markup('<button class="btn" data-a="restore">Retry connection</button><button class="btn2" data-a="logout">Sign out</button>'):'')+'</div>';
    }
  }
  function choose(list,key,current,priorities=[]){
    if(list.some(x=>String(x[key])===String(current)))return String(current);
    for(const status of priorities){
      const preferred=list.find(x=>x.status===status);
      if(preferred)return String(preferred[key]);
    }
    return String(list[0]?.[key]||'');
  }
  async function snapshot(version) {
    const context=await api.context();
    if(version!==epoch)return;
    if(!session||context.profile.user_id!==session.user.id)throw new NabtaApi.ApiError('The authenticated identity changed. Sign in again.','28000');
    const role=context.profile.role;
    let data={farm:{farm:null,blocks:[],zones:[],plantings:[]},scans:[],plans:[],missions:[],team:[],fleet:[],tasks:[]};
    if(context.profile.farm_id!=null){
      const resources=['farm','team','catalog','scans','plans','missions','fleet'];
      if(role!=='executor')resources.push('maintenance');
      if(role==='owner')resources.push('contracts','payments');
      const values=await Promise.all(resources.map(name=>api.read(name)));
      data={...data,...Object.fromEntries(resources.map((name,i)=>[name,values[i]]))};
      if(role==='executor')data.tasks=await api.tasks();
    }
    if(version!==epoch)return;
    const selected={
      scan:choose(data.scans,'scan_id',state.selected.scan,role==='owner'?['pending_approval']:['in_progress','ready','preparing','pending_approval']),
      plan:choose(data.plans,'plan_id',state.selected.plan,role==='manager'?['pending_manager_approval']:role==='owner'?['pending_owner_approval']:['draft','revision_required','approved','in_progress']),
      mission:choose(data.missions,'mission_id',state.selected.mission,['paused','in_progress','ready','pending_preparation'])
    };
    const details={}, jobs=[], add=(key,fn)=>jobs.push(fn().then(value=>{details[key]=value;}));
    const tab=NabtaViews.tabs[role].some(([key])=>key===state.tab)?state.tab:NabtaViews.tabs[role][0][0];
    if(selected.plan&&role!=='executor'&&['plan','review','budget','map','report','run'].includes(tab))add('plan',()=>api.read('plan',selected.plan));
    if(selected.scan&&role!=='executor'&&['map','scan','report'].includes(tab)){
      add('map',()=>api.read('map',selected.scan));
      const scan=data.scans.find(x=>String(x.scan_id)===selected.scan);
      if(scan?.parent_scan_id&&scan.status==='completed'){
        add('comparison',()=>api.read('comparison',selected.scan));add('touchups',()=>api.read('touchups',selected.scan));
        add('followupMission',()=>api.read('mission',scan.related_mission_id));
      }
    }
    if(selected.mission&&(role==='executor'||['run','report'].includes(tab))){
      add('mission',()=>api.read('mission',selected.mission));
      if(role==='operator'){
        const mission=data.missions.find(x=>String(x.mission_id)===selected.mission);
        if(mission)add('missionPlan',()=>api.read('plan',mission.plan_id));
      }
    }
    if(selected.plan&&tab==='report'&&role!=='executor')add('report',()=>api.read('report',selected.plan));
    if(tab==='payback'&&role==='owner'&&context.profile.farm_id!=null)add('payback',()=>api.payback(state.paybackValues));
    await Promise.all(jobs);
    if(version!==epoch)return;
    state.context=context;state.data=data;state.details=details;state.selected=selected;state.tab=tab;
    state.pending=api.pending();state.lastSync=Date.now();state.stale=false;state.mode='ready';
    if(state.auto){
      const current=state.auto==='scan'?data.scans.find(x=>String(x.scan_id)===selected.scan):data.missions.find(x=>String(x.mission_id)===selected.mission);
      if(current?.status!=='in_progress')stopSimulations();
    }
  }
  async function refresh({ quiet=false, preserve=true }={}){
    if(loading)return loading;
    const version=epoch;state.refreshing=true;
    if(!quiet)render(preserve);
    loading=(async()=>{
      try{await snapshot(version);if(version===epoch)state.error='';}
      catch(error){
        if(version!==epoch)return;
        stopSimulations();
        if(['42501','28000'].includes(error.code)){
          api.clear();state.context=null;state.data={};state.details={};state.mode='access';
        }else state.stale=true;
        state.error=error.message||'Connection unavailable. Use Refresh to try again.';
      }finally{
        if(version===epoch){state.refreshing=false;render(preserve);}
        if(version===epoch)loading=null;
      }
    })();
    return loading;
  }
  function signedOut(message=''){
    epoch++;stopSimulations();api?.clear();session=null;loading=null;booting=null;bootUser=null;
    state=initial();state.mode='login';state.error=message;render(false);
  }
  async function enterSession(candidate){
    if(!candidate){signedOut();return;}
    if(booting&&bootUser===candidate.user.id)return booting;
    const version=++epoch;stopSimulations();api.clear();loading=null;session=candidate;
    state=initial();state.mode='loading';bootUser=candidate.user.id;render(false);
    booting=(async()=>{
      try{
        const verified=await auth.restore();if(version!==epoch)return;
        if(!verified||verified.user.id!==candidate.user.id)throw new Error('Your session could not be verified. Sign in again.');
        session=verified;await refresh({preserve:false});
      }catch(error){if(version===epoch){state.mode='access';state.error=error.message;render(false);}}
      finally{if(version===epoch){booting=null;bootUser=null;}}
    })();
    return booting;
  }
  async function restore(){
    try{
      state.error='';state.mode='loading';render(false);
      if(!client){client=NabtaClient.getClient();api=NabtaApi.create(client);auth=NabtaAuth.create(client);attachAuth();}
      const current=await auth.restore();
      if(current)await enterSession(current);else signedOut();
    }catch(error){state.mode='access';state.error=error.message;render(false);}
  }
  function attachAuth(){
    auth.listen((event,current)=>{
      if(event==='SIGNED_OUT'){signedOut();return;}
      if(!current)return;
      if(event==='SIGNED_IN'&&(!session||session.user.id!==current.user.id))enterSession(current);
      else if(event==='TOKEN_REFRESHED')session=current;
    });
  }
  async function command(action,payload){
    const result=await api.command(action,payload);
    if(result.scan_id&&action==='schedule_scan')state.selected.scan=String(result.scan_id);
    if(result.plan_id&&['create_plan','revise_plan'].includes(action)){state.selected.plan=String(result.plan_id);state.tab='plan';}
    if(result.mission_id&&action==='create_mission'){state.selected.mission=String(result.mission_id);state.tab='run';}
    if(action==='register_farm')state.tab='farm';
    state.pending=api.pending();
    return result;
  }
  async function perform(task,message='Saved. Your team can refresh to see the change.'){
    if(state.busy||state.refreshing)return;
    const draft=preserveForms();let failed=false;
    state.busy=true;state.error='';render();
    try{await task();await refresh({preserve:false});if(state.mode==='ready')flash(message);}
    catch(error){failed=true;showError(error);await refresh({quiet:true});if(!state.error)state.error=error.message;}
    finally{state.busy=false;try{state.pending=api.pending();}catch{}render(false);if(failed&&state.mode==='ready')restoreForms(draft);}
  }
  function formPayload(form){
    const data=new FormData(form), payload={};
    for(const [key,value] of data.entries()){
      if(key==='item_ids'){payload.item_ids=data.getAll(key);continue;}
      if(value==='')continue;
      const element=[...form.elements].find(x=>x.name===key), type=element?.dataset.json;
      if(type==='number'){
        const n=Number(value);if(!Number.isFinite(n))throw new Error('Enter a valid numeric value.');payload[key]=n;
      }else if(type==='boolean')payload[key]=element.type==='checkbox'?element.checked:value==='true';
      else if(type==='instant'){
        const date=new Date(value);if(!Number.isFinite(date.getTime())||date.getTime()<=Date.now())throw new Error('Choose a future flight time.');payload[key]=date.toISOString();
      }else payload[key]=value;
    }
    if(form.dataset.command==='assign_items'&&!payload.item_ids?.length)throw new Error('Select at least one unassigned plan item.');
    if(payload.scan_type==='follow_up'){
      const mission=state.data.missions.find(x=>String(x.mission_id)===String(payload.related_mission_id));
      const plan=state.data.plans.find(x=>String(x.plan_id)===String(mission?.plan_id));
      if(!plan)throw new Error('The mission’s source plan is not loaded. Select a recent finished mission.');
      payload.parent_scan_id=plan.scan_id;
    }
    return payload;
  }
  document.addEventListener('submit',async event=>{
    const form=event.target;if(!(form instanceof HTMLFormElement))return;event.preventDefault();
    if(state.busy||state.refreshing||!form.reportValidity())return;
    if(form.id==='login-form'){
      state.busy=true;const email=form.elements.email.value;let password=form.elements.password.value;
      form.querySelector('button[type="submit"]').disabled=true;
      try{const candidate=await auth.login(email,password);form.elements.password.value='';password='';await enterSession(candidate);}
      catch(error){state.mode='login';state.error=error.message;render(false);}
      finally{password='';state.busy=false;render(false);}
      return;
    }
    if(!form.dataset.command)return;
    if(state.stale||state.pending){showError(new Error('Refresh or retry the pending request before submitting changes.'));return;}
    try{
      if(form.dataset.confirm&&!window.confirm(L.t(form.dataset.confirm)))return;
      const payload=formPayload(form), action=form.dataset.command;
      if(action==='projection')await perform(async()=>{state.paybackValues=payload;state.details.payback=await api.payback(payload);},'Projection updated from the backend.');
      else await perform(()=>command(action,payload));
    }catch(error){showError(error);}
  });
  document.addEventListener('change',async event=>{
    const el=event.target;
    if(el.dataset.select){
      if(state.busy||state.refreshing)return;stopSimulations();state.selected[el.dataset.select]=el.value;await refresh({preserve:false});
    }
  });
  document.addEventListener('input',event=>{
    const input=event.target;if(input.setCustomValidity)input.setCustomValidity('');if(input.type==='range'){
      let output=input.parentElement.querySelector('output');if(!output){output=document.createElement('output');input.after(output);}output.textContent=L.number(input.value);
    }
  });
  document.addEventListener('invalid',event=>L.validate(event.target),true);
  function suggestion(zoneId,productId,onlyLow=false){
    const z=state.data.farm.zones.find(x=>String(x.zone_id)===String(zoneId));
    const pr=state.data.catalog.products.find(x=>String(x.product_id)===String(productId));
    const planting=state.data.farm.plantings.find(x=>String(x.block_id)===String(z.block_id)&&x.status==='active');
    if(!planting)return null;
    const week=Math.floor((Date.parse(V.day())-Date.parse(planting.growth_reference_date))/604800000);
    const target=state.data.catalog.targets.find(x=>String(x.crop_id)===String(planting.crop_id)&&String(x.product_id)===String(productId)&&week>=x.stage_start_week&&(x.stage_end_week==null||week<x.stage_end_week));
    if(!target?.application_allowed||!pr.is_active)return null;
    const reading=state.details.map?.readings.find(x=>String(x.zone_id)===String(zoneId));
    const value=reading?.[{N:'nitrogen_level',P:'phosphorus_level',K:'potassium_level'}[pr.nutrient]];
    if(value==null||value>=95||(onlyLow&&value>=80))return null;
    return Math.min(Number(pr.max_rate_kg_per_feddan),Math.max(5,Math.round(Number(target.target_rate_kg_per_feddan)*(value>=80?.5:value>=65?.75:1)/5)*5));
  }
  async function copyReport(){
    const r=state.details.report;if(!r)throw new Error('Load a report before copying.');
    const cell=value=>'"'+String(value??'').replace(/^[=+@\-]/,"'$&").replaceAll('"','""')+'"';
    const rows=[['Plan','Item','Zone','Product','Planned kg','Applied kg','Completion %','Source'].map(label=>L.t(label)),...r.items.map(i=>[r.plan_id,i.item_id,i.zone_id,i.product_id,i.planned_quantity_kg,i.applied_quantity_kg,i.completion_pct,(r.data_sources||[]).join(';')])];
    if(!navigator.clipboard?.writeText)throw new Error('Clipboard access requires localhost/HTTPS and browser permission.');
    try{await navigator.clipboard.writeText(rows.map(row=>row.map(cell).join(',')).join('\r\n'));}
    catch{throw new Error('Clipboard unavailable. Allow clipboard access and try again.');}
    flash('Recorded report copied.');render();
  }
  document.addEventListener('click',async event=>{
    const button=event.target.closest('[data-a]');if(!button||button.disabled)return;
    const action=button.dataset.a,value=button.dataset.v;
    if(action==='language'){
      const draft=preserveForms(true), scroll=$('#scr .bd')?.scrollTop||0;
      L.setLanguage(value);state.lang=L.language;render(false);restoreForms(draft);
      const bd=$('#scr .bd');if(bd)bd.scrollTop=scroll;return;
    }
    if(action==='password'){
      const input=$('#login-form input[name="password"]'),shown=input.type==='text';input.type=shown?'password':'text';button.textContent=L.t(shown?'Show':'Hide');button.setAttribute('aria-pressed',String(!shown));button.setAttribute('aria-label',L.t(shown?'Show password':'Hide password'));return;
    }
    if(state.busy||state.refreshing)return;
    try{
      if(action==='logout'){stopSimulations();let message='';try{await auth?.logout();}catch(error){message=error.message;}signedOut(message);return;}
      if(action==='restore'){await restore();return;}
      if(action==='refresh'){await refresh();return;}
      if(action==='retry'){await perform(async()=>{const result=await api.retry();if(result.scan_id)state.selected.scan=String(result.scan_id);if(result.plan_id)state.selected.plan=String(result.plan_id);if(result.mission_id)state.selected.mission=String(result.mission_id);},'Previous request confirmed from the backend.');return;}
      if(action==='open-plan'||action==='pending-plans'){
        const role=state.context.profile.role;if(!['owner','manager'].includes(role))return;
        const plan=action==='open-plan'?state.data.plans.find(x=>String(x.plan_id)===value):state.data.plans.find(x=>x.status===(role==='owner'?'pending_owner_approval':'pending_manager_approval'));
        if(plan)state.selected.plan=String(plan.plan_id);state.tab=role==='owner'?'budget':'review';await refresh({preserve:false});return;
      }
      if(action==='open-assignment'){
        if(state.context.profile.role!=='executor'||!/^(scan|mission):[0-9]+$/.test(value))return;
        const [kind,id]=value.split(':');state.selected[kind]=id;state.tab='today';await refresh({preserve:false});return;
      }
      if(action==='open-scan'){
        if(state.context.profile.role!=='operator'||!state.data.scans.some(x=>String(x.scan_id)===value))return;
        stopSimulations();state.selected.scan=value;state.tab='scan';await refresh({preserve:false});return;
      }
      if(action==='tab'){
        if(!V.tabs[state.context.profile.role].some(([key])=>key===value))return;
        state.tab=value;await refresh({preserve:false});return;
      }
      if(action==='nutrient'){state.nutrient=value;render();return;}
      if(action==='copy-report'){await copyReport();return;}
      if(action==='plan-source'){state.selected.scan=String(state.details.plan.plan.scan_id);await refresh({preserve:false});return;}
      if(action==='zone'){
        const pr=state.data.catalog.products.find(x=>x.nutrient===state.nutrient);const rate=suggestion(value,pr.product_id);
        if(rate==null)throw new Error('This zone does not have an allowed current target.');
        state.zoneDraft=value;state.productDraft=pr.product_id;state.rateDraft=rate;render(false);
        const input=$('#scr form[data-command="add_plan_item"] input[name="rate"]');input?.focus();return;
      }
      if(action==='suggest'){
        const plan=state.details.plan?.plan,pr=state.data.catalog.products.find(x=>x.nutrient===state.nutrient);
        if(!plan||plan.status!=='draft'||plan.created_by!==state.context.profile.user_id)throw new Error('Choose your own draft first.');
        const existing=state.details.plan.items;
        const rows=state.data.farm.zones.filter(z=>!existing.some(i=>String(i.zone_id)===String(z.zone_id)&&String(i.product_id)===String(pr.product_id)))
          .map(z=>({zone_id:z.zone_id,rate:suggestion(z.zone_id,pr.product_id,true)})).filter(x=>x.rate!=null);
        if(!rows.length)throw new Error('No additional low zones have an allowed target.');
        if(!window.confirm(L.text`Add ${rows.length} suggested ${pr.product_name} items? Each is validated and saved separately.`))return;
        await perform(async()=>{for(const row of rows)await command('add_plan_item',{plan_id:plan.plan_id,product_id:pr.product_id,...row});},'Suggested items saved. Review their recorded quantities.');return;
      }
      if(action==='clear-draft'){
        if(!window.confirm(L.t('Remove every item from this unsubmitted draft? Each removal is saved separately.')))return;
        const items=[...state.details.plan.items];await perform(async()=>{for(const i of items)await command('remove_plan_item',{item_id:i.item_id});},'Draft items removed.');return;
      }
      if(action==='auto-scan'||action==='auto-mission'){
        const kind=action==='auto-scan'?'scan':'mission';
        if(runners[kind]?.isRunning()){runners[kind].stop();state.auto='';render();return;}
        stopSimulations();state.auto=kind;
        runners[kind]=NabtaSimulation.create({
          canContinue:()=>state.mode==='ready'&&state.context.profile.role==='operator'&&!state.stale&&!state.pending&&
            (kind==='scan'?state.data.scans.find(x=>String(x.scan_id)===state.selected.scan):state.data.missions.find(x=>String(x.mission_id)===state.selected.mission))?.status==='in_progress',
          step:async()=>{
            if(state.busy)throw new Error('Automatic steps stopped while another operation was active.');
            state.busy=true;render();
            try{await command(kind==='scan'?'step_scan':'step_mission',{[kind==='scan'?'scan_id':'mission_id']:state.selected[kind]});}
            finally{state.busy=false;}
          },refresh:()=>refresh(),onError:error=>{state.auto='';showError(error);}
        });runners[kind].start();render();return;
      }
    }catch(error){showError(error);}
  });
  function startPolling(){
    clearInterval(polling);polling=setInterval(()=>{
      if(state.mode!=='ready'||document.hidden||state.busy||state.refreshing||state.auto||document.activeElement?.closest('form'))return;
      refresh({quiet:true});
    },15000);
  }
  window.addEventListener('offline',()=>{stopSimulations();state.stale=true;state.error='You are offline. Reconnect and Refresh before sending changes.';render();});
  window.addEventListener('online',()=>{if(state.mode==='ready')refresh();});
  window.addEventListener('pagehide',()=>{stopSimulations();clearInterval(polling);});
  window.addEventListener('pageshow',event=>{if(event.persisted){startPolling();if(state.mode==='ready')refresh();}});
  render(false);startPolling();restore();
})();
