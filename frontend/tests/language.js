/* Local-only display checks; no hosted requests or credential use. */
export async function checkLanguages({fixture,frames,html,mount,idle,tab,assert,wait}) {
  const doc=role=>frames[role].contentDocument;
  const win=role=>frames[role].contentWindow;
  const beforeRequests=()=>JSON.stringify(fixture.requests);
  const values=role=>JSON.stringify([...doc(role).querySelectorAll('form')].map(form=>({id:form.id,fields:[...form.elements].filter(x=>x.name).map(x=>[x.name,x.value,x.checked,x.type])})));
  const switchTo=(role,language)=>{if(win(role).NabtaI18n.language!==language)doc(role).querySelector(`[data-a="language"][data-v="${language}"]`).click();};
  const pages={owner:['home','farm','budget','payback','report'],manager:['home','crops','map','review','report'],operator:['scan','map','plan','run','report'],executor:['today','tank','help']};
  for(const [role,tabs] of Object.entries(pages)){
    for(const name of tabs){
      await tab(role,name);
      for(const language of ['ar','en']){
        const requests=beforeRequests(),session=fixture.sessions[role],fields=values(role),commandCount=fixture.calls.length;
        switchTo(role,language);
        const d=doc(role),L=win(role).NabtaI18n;
        assert(`${role}/${name}: ${language} labels, direction and non-mutating switch`,
          d.documentElement.lang===language&&d.documentElement.dir===(language==='ar'?'rtl':'ltr')&&d.querySelector('#scr').dir===L.direction&&
          !d.querySelector('.top [data-a="language"]')&&d.querySelector('#scr .hd [data-a="language"]').textContent===(language==='ar'?'EN':'عربي')&&
          d.querySelector('.hd h2').firstChild.textContent===L.t(win(role).NabtaViews.tabs[role].find(([id])=>id===name)[1])&&
          !d.querySelector('.error')&&values(role)===fields&&beforeRequests()===requests&&fixture.calls.length===commandCount&&fixture.sessions[role]===session);
      }
    }
  }
  await tab('owner','payback');
  const projection=doc('owner').querySelector('form[data-command=projection]');
  projection.elements.p_spend_per_feddan.value='37000';projection.elements.p_workers.value='7';projection.elements.p_model.value='operating_lease';
  const projectionValues=values('owner');switchTo('owner','ar');switchTo('owner','en');
  assert('Unsubmitted projection range and select values survive both switches',values('owner')===projectionValues);
  await tab('operator','scan');
  const schedule=doc('operator').querySelector('form[data-command=schedule_scan]');
  schedule.closest('details').open=true;schedule.elements.scan_type.value='routine';schedule.elements.scheduled_at.value='2027-02-14T10:35';
  const scheduleValues=values('operator');switchTo('operator','ar');
  assert('Unsubmitted date, selected IDs, form expansion and raw payload values survive Arabic',values('operator')===scheduleValues&&doc('operator').querySelector('form[data-command=schedule_scan]').closest('details').open);
  switchTo('operator','en');

  await mount('language',html);await wait(()=>doc('language').querySelector('#login-form'),'language login');
  let login=doc('language').querySelector('#login-form');login.elements.email.value='owner@offline.nabta.invalid';login.elements.password.value='offline-only';
  doc('language').querySelector('[data-a=password]').click();const loginValues=values('language'),requests=beforeRequests();
  switchTo('language','ar');
  assert('Login Arabic toggle preserves email, password and show/hide without Auth calls',values('language')===loginValues&&doc('language').querySelector('[name=password]').type==='text'&&beforeRequests()===requests&&doc('language').querySelector('h2').textContent.includes('عودتك'));
  login=doc('language').querySelector('#login-form');login.elements.email.value='';login.elements.email.checkValidity();
  assert('Required login validation is Arabic',login.elements.email.validationMessage.includes('يرجى'));
  login.elements.email.value='invalid-email';login.elements.email.dispatchEvent(new (win('language').Event)('input',{bubbles:true}));login.elements.email.checkValidity();
  assert('Email validation is Arabic',login.elements.email.validationMessage.includes('بريد إلكتروني'));
  await mount('language',html);await wait(()=>doc('language').querySelector('#login-form'),'Arabic preference restore');
  assert('Tab language preference survives reload on the login screen',doc('language').documentElement.lang==='ar'&&doc('language').querySelector('#scr .hd [data-a=language]').textContent==='EN');
  login=doc('language').querySelector('#login-form');login.elements.email.value='owner@offline.nabta.invalid';login.elements.password.value='offline-only';login.requestSubmit();await idle('language');
  assert('Arabic sign-in routes to trusted Owner dashboard',doc('language').querySelector('.tabs')&&doc('language').documentElement.dir==='rtl'&&doc('language').querySelector('[data-a=tab][data-v=budget]').textContent.includes('الميزانية'));
  await mount('language',html);await idle('language');
  assert('Language and authenticated session restore together without role changes',doc('language').documentElement.lang==='ar'&&fixture.sessions.language.user.id===fixture.ids.owner&&doc('language').querySelector('.tabs'));
  const L=win('language').NabtaI18n;
  assert('Arabic numbers, EGP and Cairo Gregorian dates are localized',L.number(1234.5).includes('١')&&L.money(2500).includes('ج.م')&&L.date('2026-12-11').includes('٢٠٢٦'));
  assert('Known status codes translate for display and unknown codes stay unchanged',L.code('pending_owner_approval')==='بانتظار اعتماد المالك'&&L.code('a_future_code')==='a_future_code');
  const input=doc('language').createElement('input');input.type='number';input.min='2';input.step='1';input.value='1';doc('language').body.append(input);input.checkValidity();
  assert('Numeric limits use Arabic validation and localized bounds',input.validationMessage.includes('لا تقل عن ٢'));input.remove();
  switchTo('language','en');
  const sqlClient=fixture.client('language');
  const context=(await sqlClient.rpc('nabta_context',{})).data,data={};
  for(const resource of ['farm','team','catalog','scans','plans','missions','fleet','maintenance','contracts','payments'])data[resource]=(await sqlClient.rpc('nabta_read',{p_resource:resource,p_id:null})).data;
  const source=JSON.stringify(data),raw='Home / Report / محفوظ كما كُتب';
  const clone=JSON.parse(source);clone.farm.farm.farm_name='Home';clone.farm.farm.location=raw;
  const synthetic={context:{...context,profile:{...context.profile,full_name:'Report'}},data:clone,details:{},selected:{},tab:'farm',lang:'ar',paybackValues:{},nutrient:'N'};
  L.setLanguage('ar');
  const rendered=win('language').NabtaViews.build(synthetic),template=doc('language').createElement('template');template.innerHTML=rendered.screen+rendered.identity;
  assert('Database names that collide with UI dictionary keys remain original',template.content.textContent.includes('Home')&&template.content.textContent.includes('Report')&&template.content.textContent.includes(raw)&&JSON.stringify(data)===source);
  const customTask={task_type:'inspect_robot',task_description:raw},customAlert={alert_type:'low_tank',description:raw};
  assert('Custom task/alert text stays original; known generated instructions translate',L.task(customTask)===raw&&L.alert(customAlert)===raw&&L.task({task_type:'charge_drone',task_description:'Charge drone batteries'}).includes('اشحن'));
  L.setLanguage('en');switchTo('language','en');
  doc('language').querySelector('[data-a=logout]').click();await wait(()=>doc('language').querySelector('#login-form'),'language logout');
  assert('Language preference remains English after sign-out',doc('language').documentElement.lang==='en');
  // Leave all active account frames in English for the existing SQL workflow assertions.
  for(const role of Object.keys(pages))switchTo(role,'en');
}
