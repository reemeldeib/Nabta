// Original prototype: shared demo state, calculations, screens and UI events.
// simulation.js must load first. auth.js and api.js are reserved for a later phase.
{
const NUT={N:{label:'Nitrogen',prod:'Urea 46%',sh:'Urea',max:60,price:22},K:{label:'Potassium',prod:'Potassium sulfate',sh:'K-sulfate',max:50,price:38},P:{label:'Phosphorus',prod:'MAP 12-61-0',sh:'MAP',max:40,price:48}};
/* crop library: base dose per round (kg product per feddan) and growth stages [week from, name, profile] */
const CROPLIB={
 Tomatoes:{base:{N:45,P:30,K:45},st:[[0,'Seedling','seed'],[3,'Vegetative','veg'],[6,'Flowering','flow'],[9,'Fruiting','fruit'],[14,'Harvest','hold']]},
 Cucumbers:{base:{N:40,P:25,K:40},st:[[0,'Seedling','seed'],[2,'Vegetative','veg'],[4,'Flowering','flow'],[6,'Fruiting','fruit'],[11,'Harvest','hold']]},
 Potatoes:{base:{N:40,P:30,K:45},st:[[0,'Sprouting','seed'],[3,'Vegetative','veg'],[6,'Tuber growth','fruit'],[12,'Harvest','hold']]},
 Onions:{base:{N:35,P:20,K:35},st:[[0,'Seedling','seed'],[4,'Vegetative','veg'],[9,'Bulbing','fruit'],[16,'Harvest','hold']]},
 Peppers:{base:{N:40,P:25,K:40},st:[[0,'Seedling','seed'],[3,'Vegetative','veg'],[7,'Flowering','flow'],[10,'Fruiting','fruit'],[14,'Harvest','hold']]},
 Grapes:{base:{N:30,P:20,K:40},st:[[0,'Dormant','hold'],[6,'Bud break','veg'],[10,'Flowering','flow'],[13,'Fruit set','fruit'],[22,'Harvest','hold']]},
 Strawberries:{base:{N:35,P:25,K:40},st:[[0,'Establishing','seed'],[4,'Vegetative','veg'],[8,'Flowering','flow'],[11,'Fruiting','fruit'],[20,'Harvest','hold']]}
};
const FACT={seed:{N:.5,P:1,K:.4},veg:{N:1,P:.6,K:.6},flow:{N:.6,P:.8,K:.9},fruit:{N:.5,P:.5,K:1},hold:{N:0,P:0,K:0}};
const FOCUS={seed:'P',veg:'N',flow:'K',fruit:'K'};
const LV0={N:{B1:3,B2:3,B3:2,B4:1,A2:1,C3:2,E1:1,F2:2,F4:2},K:{C1:2,C2:2,A3:1,E3:2,D2:2},P:{D1:2,E4:1,A4:1}};
const ZONES=[];for(let r=0;r<4;r++)for(let c=0;c<6;c++){const b='ABCDEF'[Math.floor(c/2)+(r>1?3:0)];const i=(r%2)*2+(c%2)+1;ZONES.push(b+i)}
const BL='ABCDEF'.split('');
const GOV=['Beheira','Nubaria','Ismailia','Sharqia','Minya'],SOIL=['Sandy','Clay','Loam'],IRR=['Drip','Pivot','Flood'],TIMES=['6:00 am','7:00 am','5:30 pm'];
const TANK=2000,LVL=['on target','slightly low','low','very low'];
const PEOPLE={
 owner:{name:'Mahmoud',age:50,role:'Farm Owner',av:'M',sub:()=>`Farm owner · ${S.farm.size.toLocaleString("en-US")} feddans`,obj:'“Will it pay back, and when?”',
  tries:['Add the farm: name, location, size, soil, and see how Nabta splits it into blocks','Open Payback to compare lease-to-own with an operating lease for his farm size','Approve the budget, then open Report at the end to see what was fixed and saved'],
  tabs:[['home','Home'],['farm','Farm'],['budget','Budget'],['payback','Payback'],['report','Report']]},
 mgr:{name:'Dr. Omar',age:33,role:'Farm Manager',av:'O',sub:()=>`Farm manager · ${S.farm.name}`,obj:'“Will this fit my planting plan and my team’s workload?”',
  tries:['Pick a crop and planting date for each block, and see the fertilizer it needs at that stage','Review the plan: zones that clash with a crop stage are flagged','Sign it off, or send it back to Mostafa with a note'],
  tabs:[['home','Home'],['crops','Crops'],['map','Map'],['review','Review']]},
 op:{name:'Mostafa',age:29,role:'Operator',av:'M',sub:()=>`Operator · ${S.farm.name}`,obj:'“If the report says it was done, how do I know it was applied correctly?”',
  tries:['Book the drone scan, then launch it once Ahmed has the drone ready','On the Map, compare each zone with its crop target and tap the low ones into the plan','Run the robot (try a nozzle clog), then fly a follow-up scan to check every zone'],
  tabs:[['scan','Scan'],['map','Map'],['plan','Plan'],['run','Run'],['report','Report']]},
 exec:{name:'Ahmed',age:27,role:'Executor',av:'A',sub:()=>'Executor · Block team',obj:'“If the robot does the work, what is my job?”',
  tries:['Switch the app to Arabic','Prep the drone for the scan, then load the tank and move the robot','When the robot stops, follow the help steps'],
  tabs:[['today','Today'],['tank','Tank'],['help','Help']]}
};
const ORDER=['owner','mgr','op','exec'];
const AR={'Today':'اليوم','Tank':'التانك','Help':'مساعدة',"Today's plan":'خطة اليوم','Charge 2 batteries':'اشحن البطاريتين','Fill the tank':'املأ التانك','Move robots to Block':'حرك الروبوتات لقطعة','Ready — tell Mostafa':'جاهز — بلّغ مصطفى','Clean nozzles after the run':'نظف البشابير بعد الشغل','No plan yet':'لا توجد خطة بعد','Mostafa is still preparing it':'مصطفى لسه بيجهزها','Check the bag label':'راجع اسم الشكارة','Wear gloves and mask':'البس الجوانتي والكمامة','Close the lid fully':'اقفل الغطا كويس','I loaded it':'ملأته','Robot is running':'الروبوت شغال','All good — nothing to fix':'كله تمام — مفيش مشكلة','Switch the robot off':'اطفي الروبوت','Clean the blocked nozzle with the brush':'نظف البشبورة المسدودة بالفرشة','Fixed — restart':'اتصلحت — شغّل تاني','Call support':'كلم الدعم','Refill needed':'محتاج تملا تاني','steps':'خطوات','Certified technician':'فني معتمد','Robot stopped':'الروبوت وقف','Tank empty':'التانك فاضي','Run finished':'الشغل خلص',
 'Drone prep':'تجهيز الدرون','Charge the drone batteries':'اشحن بطاريات الدرون','Check the propellers':'افحص المراوح','Place the drone at the launch point':'حط الدرون في نقطة الإقلاع','Drone ready — tell Mostafa':'الدرون جاهز — بلّغ مصطفى','Drone is ready':'الدرون جاهز','Waiting for Mostafa to launch the scan':'مستني مصطفى يطلّع الدرون','Waiting for the next task':'مستني المهمة الجاية','Mostafa is building the fertilizer plan':'مصطفى بيعمل خطة السماد','Follow-up scan':'تصوير المتابعة'};
let S;
const clone=o=>JSON.parse(JSON.stringify(o));
function fresh(){S={who:'owner',scr:{owner:'farm',mgr:'home',op:'scan',exec:'today'},
 farm:{name:'Delta Farm',gov:'Beheira',size:1000,soil:'Sandy',irr:'Drip'},
 crops:{A:{c:'Cucumbers',w:7},B:{c:'Tomatoes',w:7},C:{c:'Potatoes',w:7},D:{c:'Grapes',w:2},E:{c:'Onions',w:10},F:{c:'Peppers',w:14}},
 sched:{time:'6:00 am'},scanP:0,scanning:false,lv:clone(LV0),next:null,prev:null,
 nut:'N',mnut:'N',cmp:'N',stage:0,plan:[],note:'',lang:'en',dt:{bat:false,props:false,place:false},ticks:{bat:false,move:false,clean:false},
 chunks:[],ci:0,tank:{n:'',kg:0},loads:[],run:null,clogArm:false,toast:'',calc:{spend:25000,cut:20,workers:6},pb:'lto',skill:3,saved:0,round:1}}
fresh();
const $=s=>document.querySelector(s);
const esc=s=>String(s).replace(/[&<>"]/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;'}[c]));
const fmt=n=>'EGP '+Math.round(n).toLocaleString('en-US');
const kg=n=>Math.round(n)+' kg';
const f1=n=>Math.round(n*10)/10;
const t=s=>S.who==='exec'&&S.lang==='ar'?(AR[s]||s):s;
const FD=()=>S.farm.size/24;
const lvl=(n,z,src)=>((src||S.lv)[n][z]||0);
const blockOf=z=>z[0];
const stageOf=b=>{const c=S.crops[b],L=CROPLIB[c.c];let s=L.st[0];L.st.forEach(x=>{if(c.w>=x[0])s=x});return{name:s[1],f:s[2]}};
const isHold=b=>stageOf(b).f==='hold';
const needOf=(b,n)=>Math.round(CROPLIB[S.crops[b].c].base[n]*FACT[stageOf(b).f][n]);
const r5=x=>Math.max(5,Math.round(x/5)*5);
const rateFor=(z,n)=>{const b=blockOf(z),need=needOf(b,n)||Math.round(CROPLIB[S.crops[b].c].base[n]*.6);return r5(need*[0,.5,.75,1][lvl(n,z)])};
const meas=l=>[98,86,72,58][l];
const itemKg=it=>it.rate*FD();
function planCost(){let p=0,bl=0;const mx={};S.plan.forEach(it=>{p+=itemKg(it)*NUT[it.n].price;mx[it.n]=Math.max(mx[it.n]||0,it.rate)});for(const n in mx)bl+=mx[n]*S.farm.size*NUT[n].price;return{p,bl,save:bl-p}}
const overLimit=()=>S.plan.some(it=>it.rate>NUT[it.n].max);
const clashes=()=>S.plan.filter(it=>isHold(blockOf(it.z)));
const blocks=()=>[...new Set(S.plan.map(it=>blockOf(it.z)))].join(', ');
const STEPS=[
 {st:0,w:'owner',ph:'1 · Set up the farm',t:'Mahmoud adds the farm: location, size and blocks',d:'add the farm'},
 {st:1,w:'mgr',ph:'1 · Set up the farm',t:'Dr. Omar picks the crops; Nabta sets fertilizer targets for each stage',d:'pick the crops for each block'},
 {st:2,w:'op',ph:'2 · Scan',t:'Mostafa books the drone scan',d:'book the drone scan'},
 {st:3,w:'exec',ph:'2 · Scan',t:'Ahmed charges and preps the drone',d:'prep the drone'},
 {st:4,w:'op',ph:'2 · Scan',t:'Mostafa flies the scan',d:'launch the drone scan'},
 {st:5,w:'op',ph:'3 · Compare and plan',t:'Mostafa compares the scan with the crop targets and builds the plan',d:'build the plan from the scan'},
 {st:6,w:'mgr',ph:'3 · Compare and plan',t:'Dr. Omar signs it off against the crop calendar',d:'sign off the plan'},
 {st:7,w:'owner',ph:'3 · Compare and plan',t:'Mahmoud approves the budget',d:'approve the budget'},
 {st:8,w:'exec',ph:'4 · Apply',t:'Ahmed charges, loads the tank and moves the robot',d:'load the tank and move the robot'},
 {st:9,w:'op',ph:'4 · Apply',t:'Mostafa starts and monitors the robot',d:'start the robot'},
 {st:11,w:'op',ph:'5 · Report and re-check',t:'Planned vs applied report, then a follow-up scan',d:'fly the follow-up scan'},
 {st:13,w:'all',ph:'5 · Report and re-check',t:'Everyone sees before vs after; anything still low goes into a touch-up',d:''}
];
const stepIdx=()=>{let i=0;STEPS.forEach((s,k)=>{if(S.stage>=s.st)i=k});return i};
function actor(){if(S.stage===10)return S.run&&S.run.wait?'exec':'op';if(S.stage===12)return 'op';if(S.stage>=13)return 'all';return STEPS[stepIdx()].w}
const ic={home:'<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>',farm:'<path d="M3 20h18M5 20V10l7-5 7 5v10M9 20v-6h6v6"/>',crops:'<path d="M12 21V11M12 11c0-4 3-7 8-7 0 5-3 8-8 7zM12 15c0-3-2-5-7-5 0 4 2 6 7 5z"/>',scan:'<path d="M9 9h6v4H9zM3 6h5M16 6h5M5.5 6v3H9M18.5 6v3H15M12 13v3M8 20l4-4 4 4"/>',budget:'<path d="M4 6h16v12H4zM4 10h16M8 14h3"/>',payback:'<path d="M4 18l5-6 4 3 7-9M15 6h5v5"/>',report:'<path d="M6 3h9l4 4v14H6zM9 12h7M9 16h7M9 8h3"/>',map:'<path d="M4 5h7v7H4zM13 5h7v7h-7zM4 14h7v6H4zM13 14h7v6h-7z"/>',review:'<path d="M5 12l4 4 10-10"/>',plan:'<path d="M5 6h14M5 12h14M5 18h9"/>',run:'<path d="M5 17h14M7 17l2-8h6l2 8M10 9V6h4v3"/>',today:'<path d="M5 5h14v15H5zM5 9h14M9 3v4M15 3v4"/>',tank:'<path d="M7 4h10v16H7zM7 12h10"/>',help:'<path d="M12 21a9 9 0 1 1 0-18 9 9 0 0 1 0 18zM9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .8-1 1.5v.7M12 17h.01"/>'};
function frame(title,body){const p=PEOPLE[S.who];const tabs=p.tabs.map(([k,l])=>`<button data-a="tab" data-v="${k}" ${S.scr[S.who]===k?'aria-current="page"':''}><svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round">${ic[k]}</svg>${t(l)}</button>`).join('');
 return `<div class="sb"><span>9:41</span><span>●●● 5G</span></div><div class="hd"><h2>${title}<small>${S.who==='exec'&&S.lang==='ar'?'المنفذ · فريق القطعة':esc(p.sub())}</small></h2>${S.who==='exec'?`<button class="mini" data-a="lang">${S.lang==='en'?'عربي':'EN'}</button>`:''}<div class="av">${p.av}</div></div><div class="bd">${body}<div class="note">Sample data · prices, rates and readings are assumed</div></div>${S.toast?`<div class="toast" role="status">${S.toast}</div>`:''}<nav class="tabs">${tabs}</nav>`}
const row=(b,s,v='',cls='',vc='')=>`<div class="row ${cls}"><div><b>${b}</b><span>${s}</span></div><div class="v ${vc}">${v}</div></div>`;
const waitCard=(b,s,act,label)=>`<div class="wait"><b>${b}</b><span>${s}</span>${act?`<button class="btn" style="margin-top:10px" data-a="${act}">${label}</button>`:''}</div>`;
function waitingOn(){const a=actor();if(a==='all')return'';const p=PEOPLE[a];const what=S.stage===10?(S.run&&S.run.wait?'clear the robot so it can continue':'the robot is running'):S.stage===12?'the follow-up scan is flying':STEPS[stepIdx()].d;return `<div class="idle">Nothing waiting for you. Now with ${p.name} (${p.role}): ${what}.</div>`}
const LEG=`<div class="leg"><span><i class="l0"></i>On target</span><span><i class="l1"></i>Slightly low</span><span><i class="l2"></i>Low</span><span><i class="l3"></i>Very low</span></div>`;
function mapGrid(n,clickable,reveal=24,src,noSel){src=src||S.lv;return `<div class="map">${ZONES.map((z,i)=>{if(i>=reveal)return `<button class="l9" tabindex="-1" aria-label="Zone ${z}, not scanned yet">${z}</button>`;const l=lvl(n,z,src);const sel=S.plan.some(it=>it.z===z&&it.n===n);return `<button class="l${l} ${sel&&src===S.lv&&!noSel?'sel':''}" ${clickable?`data-a="zone" data-v="${z}"`:'tabindex="-1"'} aria-label="Zone ${z}, ${LVL[l]}">${z}</button>`}).join('')}</div>`}
const seg=(key,act)=>`<div class="seg">${Object.keys(NUT).map(n=>`<button data-a="${act}" data-v="${n}" aria-pressed="${S[key]===n}">${NUT[n].label}</button>`).join('')}</div>`;
function farmPlan(){const crops=S.stage>=2;return `<div class="fp">${BL.map(b=>{const st=stageOf(b);return `<div class="${crops&&st.f==='hold'?'hold':''}"><b>Block ${b}</b>${crops?`${S.crops[b].c}<br>${st.name}`:`4 zones<br>${f1(S.farm.size/6)} feddans`}</div>`}).join('')}</div>`}
function belowCounts(src){return Object.keys(NUT).map(n=>({n,c:ZONES.filter(z=>lvl(n,z,src)>=1).length}))}
function reportRows(){if(!S.run)return '<div class="idle">No run yet. The report fills in once the robot has worked.</div>';const re=S.stage>=13&&S.prev;
 return `<div class="card">${S.plan.map((it,i)=>{const a=S.run.applied[i]||0,pl=itemKg(it),pc=pl?a/pl*100:0;const cls=pc>=99?'':'bad';return row(`Zone ${it.z} · ${NUT[it.n].prod}`,`Planned ${kg(pl)} · applied ${kg(a)}${S.run.clogZone===it.z?' · nozzle blocked for part of the zone':''}${re?' · re-scan: '+(lvl(it.n,it.z)===0?'on target':'still low'):''}`,(pc>=99?'✓ ':'')+Math.round(pc)+'%',cls,pc>=99?'g':'r')}).join('')}</div>`}
const touchups=()=>S.plan.filter(it=>lvl(it.n,it.z)>0);
function checkCard(){const tu=touchups(),ok=S.plan.length-tu.length,watch=Object.keys(NUT).reduce((s,n)=>s+ZONES.filter(z=>lvl(n,z)>=1&&!S.plan.some(i=>i.z===z&&i.n===n)).length,0);
 return `<div class="card">${row('Treated zones back on target',`Follow-up scan · round ${S.round}`,`${ok} of ${S.plan.length}`,tu.length?'warn':'ok',tu.length?'o':'g')}${tu.map(it=>row(`Zone ${it.z} · ${NUT[it.n].label}`,`Still ${LVL[lvl(it.n,it.z)]} · ${S.run&&S.run.clogZone===it.z?'nozzle was blocked here':'run ended before the full dose'}`,'Touch-up','bad','r')).join('')}${row('Untreated zones slightly low','Left for now, checked again at the next scan',String(watch))}</div>`}
const fleet=()=>({d:Math.max(1,Math.ceil(S.farm.size/4000)),r:Math.max(1,Math.ceil(S.farm.size/360))});
const fmtM=n=>Math.abs(n)>=1e6?(n<0?'−':'')+'EGP '+(Math.abs(n)/1e6).toFixed(1)+'M':fmt(n);
const segOf=()=>S.farm.size>=6000?'Large farm: operating lease fits best':S.farm.size>5000?'Between segments: either plan works':S.farm.size>=100?'Medium farm: lease-to-own fits best':'Below the farm size Nabta serves at launch';
function pbOut(){const k=S.calc,fl=fleet(),fert=S.farm.size*k.spend*k.cut/100,lab=k.workers*7000*12,save=fert+lab;
 const lto=S.pb==='lto',m=lto?fl.d*24000+fl.r*36000:fl.d*20000+fl.r*30000,net=save-m*12,keep=save>0?Math.round(net/save*100):0,after=save-120000,buy=fl.d*96000+fl.r*135000,pilotDays=Math.ceil(50000/(save/365));
 return `<div class="hero"><small>${lto?'Lease-to-own · 36 months':'Operating lease · 3-year contract'} · no upfront cost</small><div class="n">${net>0?fmtM(net)+' a year':'Not worth it yet'}</div><p>${net>0?`ahead after fees · you keep ${keep}% of the savings`:'The monthly fee is higher than the savings at this size'}</p></div>
 <div class="card" style="margin-top:12px">${row('Your fleet',`${fl.d} drone${fl.d>1?'s':''} · ${fl.r} robot${fl.r>1?'s':''} · each field fertilized about every 3 weeks`,'')}${row('Saved a year',`Fertilizer ${fmtM(fert)} + labor ${fmtM(lab)}`,fmtM(save),'','g')}${row('Monthly fee',lto?`${fl.d} × EGP 24,000 drone + ${fl.r} × EGP 36,000 robot`:`${fl.d} × EGP 20,000 drone + ${fl.r} × EGP 30,000 robot`,fmt(m),'','r')}${row(lto?'Ahead each year for 3 years':'Ahead each year','Savings minus the fee',fmtM(net)+'/yr',net>0?'ok':'bad',net>0?'g':'r')}${lto?row('After you own the machines','Only the EGP 10,000 monthly software plan',fmtM(after)+'/yr','ok','g'):row('At the end of the 3 years',`Renew, upgrade, or buy out at 30%`,fmt(buy))}${row('Paid pilot first','EGP 50,000, deducted from the first payments if you sign',`covered in ${pilotDays} days`,'','g')}</div>`}
const opts=(list,cur)=>list.map(o=>`<option ${o===cur?'selected':''}>${o}</option>`).join('');
function scanning(){const src=S.stage===12?S.next:S.lv;return `<div class="hero"><small>${S.stage===12?'Follow-up scan':'Drone scan'} · blocks A–F · ${S.farm.size} feddans</small><div class="n">${S.scanP}%</div><p>Reading the crop zone by zone</p><div class="bar" style="background:#2f4a38"><i style="width:${S.scanP}%;background:#9cd6a9"></i></div></div>${seg('nut','nut')}${mapGrid(S.nut,false,Math.floor(S.scanP/100*24),src)}${LEG}`}
const SCREENS={
 owner:{
  home(){const c=planCost();let w;
   if(S.stage===0)w=waitCard('Add your farm','Start here: location, size and how the land is split','go-farm','Add farm');
   else if(S.stage===7)w=waitCard('Approve plan budget',`From Mostafa · ${S.plan.length} zones · ${fmt(c.p)}`,'go-budget','Review budget');
   else w=waitingOn();
   const hero=S.stage===0?`<div class="hero"><small>Welcome to Nabta</small><div class="n">Hajj Mahmoud</div><p>Add your farm to get started</p></div>`:`<div class="hero"><small>Fertilizer saved this season</small><div class="n">${fmtM(S.farm.size*2300+S.saved)}</div><p>vs. blanket spreading on all ${S.farm.size} feddans${S.saved?' · includes this round':''}</p></div>`;
   return frame('Hi, Hajj Mahmoud',`${hero}${w}${S.stage>0?`<div class="card">${row(esc(S.farm.name),`${S.farm.gov} · ${S.farm.size} feddans · ${S.farm.irr} irrigation`,'Farm ›')}${row('Drone scan',S.stage<3?'Not booked yet':`Blocks A–F · ${S.sched.time}`,S.stage>=13?'Checked':S.stage>=5?'Done':S.stage>=3?'Booked':'—','',S.stage>=3?'g':'')}${row('Payback','Lease-to-own vs operating lease','Open ›')}</div>`:''}`)},
  farm(){if(S.stage===0)return frame('Add your farm',`<div class="card"><label class="fld"><b>Farm name</b><input type="text" data-f="name" value="${esc(S.farm.name)}" maxlength="30"></label><label class="fld"><b>Location</b><select class="sel" data-f="gov">${opts(GOV,S.farm.gov)}</select></label><label class="fld"><b>Size</b><span id="fz">${S.farm.size} feddans · each zone about ${f1(FD())} feddans</span><input class="range" type="range" min="100" max="5000" step="100" value="${S.farm.size}" data-f="size" aria-label="Farm size in feddans"></label><label class="fld"><b>Soil</b><select class="sel" data-f="soil">${opts(SOIL,S.farm.soil)}</select></label><label class="fld"><b>Irrigation</b><select class="sel" data-f="irr">${opts(IRR,S.farm.irr)}</select></label></div>
   <div class="h3">How your farm will look in Nabta</div><div id="fpw">${farmPlan()}</div><div class="note" style="text-align:left">The land is split into 6 blocks of 4 zones. The drone reads every zone, and the robot treats each zone on its own.</div><button class="btn" data-a="addfarm">Add farm</button>`);
   return frame(esc(S.farm.name),`<div class="card">${row('Location',S.farm.gov)}${row('Size',`${S.farm.size} feddans · 24 zones of ${f1(FD())} fd`)}${row('Soil and irrigation',`${S.farm.soil} · ${S.farm.irr}`)}</div><div class="h3">Your farm</div>${farmPlan()}${S.stage<2?`<div class="idle">Crops: waiting for Dr. Omar to plan each block.</div>`:''}`)},
  budget(){if(!S.plan.length||S.stage<7)return frame('Approve budget',`<div class="idle">No plan waiting for your approval yet.</div>${waitingOn()}`);const c=planCost();
   return frame('Approve budget',`<div class="card">${row('Zones to treat',`Out of ${ZONES.length} scanned · blocks ${blocks()}`,S.plan.length+' of 24')}${row('Product',[...new Set(S.plan.map(i=>NUT[i.n].prod))].join(' · '),kg(S.plan.reduce((s,i)=>s+itemKg(i),0)))}${row('This plan','Only the zones below target',fmt(c.p),'','g')}${row('Blanket spreading',`Same products on all ${S.farm.size} feddans`,fmt(c.bl),'','r')}${row('You save on this run','',fmt(c.save),'ok','g')}${row('Signed off by','Dr. Omar · fits the crop calendar','✓','','g')}</div>${S.stage===7?'<button class="btn" data-a="approve">Approve budget</button>':`<div class="idle">Approved. The plan has gone to Ahmed.</div>`}`)},
  payback(){const k=S.calc;
   return frame('Will it pay back?',`<div class="idle" style="border-style:solid">${S.farm.size.toLocaleString('en-US')} feddans · ${segOf()}</div><div class="seg"><button data-a="pbplan" data-v="lto" aria-pressed="${S.pb==='lto'}">Lease-to-own</button><button data-a="pbplan" data-v="ol" aria-pressed="${S.pb==='ol'}">Operating lease</button></div><div id="pbout">${pbOut()}</div>
   <div class="card"><div class="row" style="display:block"><b>Fertilizer spend per feddan a year</b><span id="pb-spend">${fmt(k.spend)} · ${fmtM(S.farm.size*k.spend)} for the farm</span><input class="range" type="range" min="5000" max="40000" step="1000" value="${k.spend}" data-c="spend" aria-label="Fertilizer spend per feddan"></div>
   <div class="row" style="display:block"><b>Fertilizer cut with Nabta</b><span id="pb-cut">${k.cut}% · trials report 30–50%, so 20% is cautious</span><input class="range" type="range" min="5" max="40" value="${k.cut}" data-c="cut" aria-label="Fertilizer cut percent"></div>
   <div class="row" style="display:block"><b>Spreading workers no longer needed</b><span id="pb-work">${k.workers} · ${fmt(k.workers*84000)} a year at EGP 7,000 a month</span><input class="range" type="range" min="0" max="40" step="1" value="${k.workers}" data-c="workers" aria-label="Workers no longer needed"></div></div>`)},
  report(){const c=planCost();return frame('Season report',`${S.stage>=11?`<div class="hero"><small>Round ${S.round}</small><div class="n">${fmt(c.save)}</div><p>saved vs blanket spreading</p></div>`:''}${reportRows()}${S.stage>=13?checkCard():S.stage>=11?'<div class="idle">Waiting for the follow-up scan to confirm the zones are back on target.</div>':''}`)}
 },
 mgr:{
  home(){let w;if(S.stage===1)w=waitCard('Plan the crops',`${esc(S.farm.name)} is set up · 6 blocks are ready`,'go-crops','Pick crops');
   else if(S.stage===6)w=waitCard('Plan waiting for your sign-off',`From Mostafa · ${S.plan.length} zones in blocks ${blocks()}${clashes().length?' · '+clashes().length+' clash with crop stages':''}`,'go-review','Review plan');else w=waitingOn();
   return frame('Good morning, Dr. Omar',`<div class="hero"><small>This week</small><div class="n">${S.stage<2?'Crop plan':'1 scan · 1 application'}</div><p>${S.stage<2?'choose what grows in each block':'scheduled around crop stages'}</p></div>${w}${S.stage>=2?`<div class="card">${BL.map(b=>{const st=stageOf(b),h=st.f==='hold';return row(`Block ${b} · ${S.crops[b].c}`,st.name,h?'Hold':'Can apply','',h?'o':'g')}).join('')}</div>`:''}`)},
  crops(){if(S.stage<1)return frame('Crop plan',`<div class="idle">The farm has not been added yet.</div>${waitingOn()}`);const ed=S.stage===1;
   const tot=Object.keys(NUT).map(n=>({n,k:BL.reduce((s,b)=>s+needOf(b,n)*4*FD(),0)}));
   return frame('Crop plan',`<div class="idle" style="border-style:solid">For each block: what is planted and when. Nabta works out the growth stage and the fertilizer the crop should get this round.</div>${BL.map(b=>{const st=stageOf(b),h=st.f==='hold',fo=FOCUS[st.f],c=S.crops[b];
    return `<div class="card"><div class="row" style="display:block"><b>Block ${b} · zones ${b}1–${b}4 · ${f1(S.farm.size/6)} fd</b><div style="display:flex;gap:6px;margin:6px 0"><select class="sel" data-crop="${b}" ${ed?'':'disabled'} aria-label="Crop for block ${b}">${opts(Object.keys(CROPLIB),c.c)}</select><select class="sel" data-wk="${b}" ${ed?'':'disabled'} aria-label="Weeks since ${c.c==='Grapes'?'pruning':'planting'} for block ${b}" style="max-width:120px">${Array.from({length:25},(_,i)=>`<option value="${i}" ${i===c.w?'selected':''}>${i} wk</option>`).join('')}</select></div>
    <span>${c.c==='Grapes'?'Weeks since pruning':'Weeks since planting'} · stage: <b style="display:inline;font-size:12px">${st.name}</b></span><br>${h?`<span class="o">Hold: no fertilizer at this stage</span>`:`<span>Needs this round: Urea ${needOf(b,'N')} · K-sulfate ${needOf(b,'K')} · MAP ${needOf(b,'P')} kg/fd · focus on ${NUT[fo].label.toLowerCase()}</span>`}</div></div>`}).join('')}
    <div class="card">${row('Fertilizer needed this round','If every zone were short. The scan decides what is actually applied.','')}${tot.map(x=>row(NUT[x.n].prod,NUT[x.n].label,kg(x.k))).join('')}</div>
    ${ed?'<button class="btn" data-a="crops">Confirm crop plan</button>':'<div class="idle">Crop plan confirmed. Mostafa compares every scan with these targets.</div>'}`)},
  map(){if(S.stage<5)return frame('Map on planting layout',`<div class="idle">No scan yet. The map appears after the drone flies.</div>${waitingOn()}`);
   return frame('Map on planting layout',`${seg('mnut','mnut')}${mapGrid(S.mnut,false)}${LEG}<div class="blk">${BL.map(b=>`<span>${b} · ${S.crops[b].c}</span>`).join('')}</div>`)},
  review(){if(S.stage<6||!S.plan.length)return frame('Review plan',`<div class="idle">No plan to review yet.</div>${waitingOn()}`);const cl=clashes();
   return frame('Review plan',`<div class="card">${S.plan.map(it=>{const b=blockOf(it.z),st=stageOf(b),h=st.f==='hold';return row(`Zone ${it.z} · ${S.crops[b].c}`,`${NUT[it.n].prod} · ${it.rate} kg/fd · ${st.name}`,h?'Clash':'Fits',h?'bad':'',h?'r':'g')}).join('')}</div>${cl.length?`<div class="wait"><b>${cl.length} zone${cl.length>1?'s':''} clash with the crop calendar</b><span>${[...new Set(cl.map(i=>blockOf(i.z)))].map(b=>`Block ${b}: ${S.crops[b].c.toLowerCase()} at ${stageOf(b).name.toLowerCase()}`).join(' · ')}. Send it back so Mostafa removes them.</span></div>`:''}
   ${S.stage===6?`<button class="btn" data-a="signoff" ${cl.length?'disabled':''}>Sign off plan</button><button class="btn2" data-a="sendback">Send back with a note</button>`:'<div class="idle">Signed off.</div>'}`)}
 },
 op:{
  scan(){let b;
   if(S.stage<2)b=`<div class="idle">The scan can be booked once the farm and crop plan are set.</div>${waitingOn()}`;
   else if(S.stage===2)b=`<div class="card">${row('Area',`Blocks A–F · ${S.farm.size} feddans · 24 zones`,'')}${row('Compared against',"Dr. Omar's crop plan and stage targets",'✓','','g')}<label class="fld"><b>Flight time</b><select class="sel" data-time="1">${opts(TIMES,S.sched.time)}</select><span>Early morning gives low wind and steady light.</span></label></div><button class="btn" data-a="sched">Book scan and ask Ahmed to prep the drone</button>`;
   else if(S.stage===3)b=`<div class="card">${row('Scan booked',`Blocks A–F · ${S.sched.time}`,'Booked','','g')}</div>${waitingOn()}`;
   else if(S.stage===4||S.stage===12)b=S.scanning?scanning():waitCard('Drone is ready','Ahmed charged it and placed it at the launch point','launch','Launch scan');
   else if(S.stage>=13){const tu=touchups();b=`<div class="hero"><small>Follow-up scan · round ${S.round}</small><div class="n">${S.plan.length-tu.length} of ${S.plan.length}</div><p>treated zones back on target</p></div>${seg('cmp','cmp')}<div class="pair"><div><small>Before</small>${mapGrid(S.cmp,false,24,S.prev)}</div><div><small>After</small>${mapGrid(S.cmp,false,24,S.lv,true)}</div></div>${LEG}${checkCard()}${tu.length?`<button class="btn" data-a="touchup">Plan a touch-up for ${tu.length} zone${tu.length>1?'s':''}</button>`:''}<button class="${tu.length?'btn2':'btn'}" data-a="nextround">Book the next routine scan (in 3 weeks)</button>`}
   else{b=`<div class="card">${row(`Scan · round ${S.round}`,`Today · ${S.sched.time} · 24 zones`,'Done','','g')}${belowCounts().map(x=>row(NUT[x.n].label,'Zones below their crop target',x.c+' zones','',x.c?'o':'g')).join('')}</div>${S.stage===11?waitCard('Robot run finished','Fly a follow-up scan to check the treated zones are back on target','rescan','Launch follow-up scan'):'<button class="btn2" data-a="tab" data-v="map">Open the compare map</button>'}`}
   return frame(S.stage>=12?'Follow-up scan':'Drone scan',b)},
  map(){if(S.stage<5)return frame('Scan vs crop targets',`<div class="idle">No scan yet. The map appears after the drone flies.</div>${waitingOn()}`);
   const n=S.nut,list=ZONES.filter(z=>lvl(n,z)>=1).sort((a,b)=>lvl(n,b)-lvl(n,a));
   return frame('Scan vs crop targets',`${S.note?`<div class="wait"><b>Sent back by Dr. Omar</b><span>${S.note}</span></div>`:''}${seg('nut','nut')}${mapGrid(n,S.stage===5)}${LEG}<div class="card">${list.map(z=>{const b=blockOf(z),st=stageOf(b),h=st.f==='hold',l=lvl(n,z),inP=S.plan.some(i=>i.z===z&&i.n===n);
    return row(`Zone ${z} · ${S.crops[b].c} · ${st.name}`,h?`No target at this stage · measured ${meas(l)}%`:`Target 100% · measured ${meas(l)}% · needs ~${rateFor(z,n)} kg/fd`,inP?'In plan':h?'Hold':S.stage===5?'Tap zone':LVL[l],h?'':l===3?'bad':l===2?'warn':'',inP?'g':h?'o':l>=2?'r':'o')}).join('')||row('All zones on target','Nothing to apply for '+NUT[n].label.toLowerCase(),'✓','ok','g')}</div>${S.stage===5?`<button class="btn2" data-a="suggest">Add all low and very low ${NUT[n].label.toLowerCase()} zones</button>`:''}`)},
  plan(){const tot=S.plan.reduce((s,i)=>s+itemKg(i),0),ov=overLimit();
   if(!S.plan.length)return frame('Build the plan',S.stage<5?`<div class="idle">The plan is built from the scan.</div>${waitingOn()}`:'<div class="idle">Tap zones on the Map tab to add them.</div>');
   return frame(S.round>1?'Touch-up plan':'Build the plan',`<div class="card">${S.plan.map((it,i)=>`<div class="row ${it.rate>NUT[it.n].max?'bad':''}"><div><b>Zone ${it.z} · ${NUT[it.n].prod}</b><span>Order ${i+1} · ${kg(itemKg(it))} · ${S.crops[blockOf(it.z)].c}${it.rate>NUT[it.n].max?' · over label limit '+NUT[it.n].max:''}</span></div>${S.stage===5?`<div style="display:flex;gap:6px;align-items:center"><button class="mini" data-a="rate" data-v="${i}" data-d="-5" aria-label="Lower rate">−</button><b style="width:58px;text-align:center">${it.rate} kg/fd</b><button class="mini" data-a="rate" data-v="${i}" data-d="5" aria-label="Raise rate">+</button></div>`:`<div class="v">${it.rate} kg/fd</div>`}</div>`).join('')}</div>
   <div class="card">${row('Rate check',ov?'A rate is above the product label limit':'All rates within label limits',ov?'✕':'✓',ov?'bad':'ok',ov?'r':'g')}${row('Robot load',`${kg(tot)} in ${Math.ceil(tot/TANK)||0} refill batch${Math.ceil(tot/TANK)>1?'es':''} of up to ${kg(TANK)} · ${fleet().r} robots`,'~'+Math.max(1,Math.ceil(S.plan.length*FD()/(17.5*fleet().r)))+' days')}</div>
   ${S.stage===5&&clashes().length?`<div class="wait"><b>${clashes().length} zone${clashes().length>1?'s':''} clash with the crop calendar</b><span>${clashes().map(i=>i.z+' ('+stageOf(blockOf(i.z)).name.toLowerCase()+')').join(', ')}</span><button class="btn2" style="margin-top:10px" data-a="declash">Remove clashing zones</button></div>`:''}${S.stage===5?`<button class="btn" data-a="send" ${ov?'disabled':''}>Send to Dr. Omar for sign-off</button><button class="btn2" data-a="clear">Clear plan</button>`:`<div class="idle">Sent. ${S.stage<11?'Locked while it moves through sign-off and the run.':'Run complete.'}</div>`}`)},
  run(){const r=S.run;let b='';
   if(S.stage<9)b=`<div class="idle">The robot can start once Ahmed has loaded the tank.</div>${waitingOn()}`;
   else if(S.stage===9)b=`${waitCard('Ahmed is ready',`Batch 1 loaded: ${kg(S.tank.kg)} ${NUT[S.tank.n].prod} · robots at Block ${blocks()}`,'start','Start the robots')}<label class="row card" style="cursor:pointer"><div><b>Test: nozzle clog on zone 2</b><span>See how a field problem shows up</span></div><input type="checkbox" data-a="arm" ${S.clogArm?'checked':''} style="width:22px;height:22px;accent-color:#1f6b3a"></label>`;
   else{const tot=S.plan.reduce((s,i)=>s+itemKg(i),0),done=r.applied.reduce((s,a)=>s+a,0);
    b=`<div class="hero"><small>${S.stage>=11?'Mission complete':r.wait?'Paused':'Robot running'}</small><div class="n">${Math.round(done/tot*100)}%</div><p>${kg(done)} of ${kg(tot)} applied${S.stage===10?' · zone '+S.plan[Math.min(r.i,S.plan.length-1)].z:''}</p><div class="bar" style="background:#2f4a38"><i style="width:${done/tot*100}%;background:#9cd6a9"></i></div></div>
    ${r.wait==='refill'?`<div class="card bad">${row('Tank empty','Waiting for Ahmed to refill: '+NUT[S.chunks[S.ci].n].prod+' · '+kg(S.chunks[S.ci].kg),'Paused','','r')}</div>`:''}
    ${r.wait==='clog'?`<div class="card bad">${row('Flow 40% under target','Nozzle 3 blocked in zone '+r.clogZone+' · Ahmed notified','Stopped','','r')}</div>`:''}
    <div class="card">${row('Tank',S.tank.n?NUT[S.tank.n].prod:'—',kg(S.tank.kg))}${row('Battery','Swap at 20%',Math.max(20,Math.round(100-done/tot*55))+'%')}</div>
    ${S.stage===10?'<button class="btn2" data-a="endrun">End run now and report</button>':'<button class="btn" data-a="tab" data-v="report">See planned vs applied</button>'}`}
   return frame('Mission',b)},
  report(){const ld=S.loads.map(l=>row('Loaded by Ahmed',`${NUT[l.n].prod} · ${l.time}`,kg(l.kg))).join('');
   return frame('Planned vs applied',`${reportRows()}${ld?`<div class="card">${ld}</div>`:''}${S.stage===11?`<button class="btn" data-a="go-scan">Next: fly the follow-up scan</button>`:''}${S.stage>=13?checkCard():''}${S.run&&S.stage>=11?`<button class="btn2" data-a="copy">Copy report for owner and auditors</button>`:''}`)}
 },
 exec:{
  today(){const st=(k,ok,label,sub,act)=>`<button class="step ${ok?'done':''}" ${act?`data-a="${act}" data-v="${k}"`:'disabled'}><span class="ic">${ok?'✓':''}</span><span><b>${label}</b><span>${sub}</span></span></button>`;
   if(S.stage<3)return frame(t("Today's plan"),`<div class="idle">${t('No plan yet')} · ${t('Mostafa is still preparing it')}</div>`);
   if(S.stage===3){const ok=S.dt.bat&&S.dt.props&&S.dt.place;
    return frame(t('Drone prep'),`<div class="hero"><small>${S.lang==='ar'?'تصوير':'Scan'} · ${S.sched.time}</small><div class="n">3 ${t('steps')}</div><p>${S.lang==='ar'?'طلب من مصطفى':'Requested by Mostafa'}</p></div><div class="card">${st('bat',S.dt.bat,t('Charge the drone batteries'),'2 × 100%','dtick')}${st('props',S.dt.props,t('Check the propellers'),'No cracks, tightly fitted','dtick')}${st('place',S.dt.place,t('Place the drone at the launch point'),'Edge of Block A','dtick')}</div><button class="btn" data-a="dready" ${ok?'':'disabled'}>${t('Drone ready — tell Mostafa')}</button>`)}
   if(S.stage<8)return frame(t("Today's plan"),`<div class="idle">${S.stage===4?t('Drone is ready')+' · '+t('Waiting for Mostafa to launch the scan'):t('Waiting for the next task')+' · '+t('Mostafa is building the fertilizer plan')}</div><div class="card">${row(t('Certified technician'),`${S.skill} / 5`,Math.round(S.skill/5*100)+'%','ok','g')}</div>`);
   const c=S.chunks[0],ready=S.ticks.bat&&S.loads.length&&S.ticks.move;
   return frame(t("Today's plan"),`<div class="hero"><small>Block ${blocks()} · ${S.chunks.length} ${S.lang==='ar'?'دفعة':'refill batches'}</small><div class="n">${S.plan.length+3} ${t('steps')}</div><p>Plan from Mostafa · signed off by Dr. Omar</p></div>
   <div class="card">${st('bat',S.ticks.bat,t('Charge 2 batteries'),'2 × 80%+','tick')}${st('fill',S.loads.length>0,t('Fill the tank')+' · '+NUT[c.n].prod,kg(c.kg)+(S.chunks.length>1?' · batch 1 of '+S.chunks.length:''),S.loads.length?'':'go-tank')}${st('move',S.ticks.move,t('Move robots to Block')+' '+blocks(),S.plan.map(i=>i.z).join(' → '),'tick')}${st('clean',S.ticks.clean,t('Clean nozzles after the run'),S.stage>=11?(S.lang==='ar'?'دلوقتي':'Now'):(S.lang==='ar'?'بعد الشغل':'After the run'),S.stage>=11?'tick':'')}</div>
   ${S.stage===8?`<button class="btn" data-a="ready" ${ready?'':'disabled'}>${t('Ready — tell Mostafa')}</button>`:S.stage===10?`<div class="${S.run.wait?'wait':'idle'}">${S.run.wait?`<b>${S.run.wait==='refill'?t('Refill needed'):t('Robot stopped')}</b><span>${S.lang==='ar'?'افتح':'Open'} ${S.run.wait==='refill'?t('Tank'):t('Help')}</span>`:t('Robot is running')}</div>`:S.stage>=11?`<div class="idle">${t('Run finished')}${S.stage===12?' · '+t('Follow-up scan'):''}</div>`:''}
   <div class="card">${row(t('Certified technician'),`${S.skill} / 5`,Math.round(S.skill/5*100)+'%','ok','g')}</div>`)},
  tank(){const need=S.stage===8&&!S.loads.length||(S.run&&S.run.wait==='refill');const c=S.chunks[S.stage===8?0:S.ci];
   if(!c||S.stage<8)return frame(t('Fill the tank'),`<div class="idle">${t('No plan yet')}</div>`);
   return frame(t('Fill the tank'),`<div class="hero" style="text-align:center"><small>${S.lang==='ar'?'الدفعة':'Refill batch'} ${S.stage===8?1:S.ci+1} of ${S.chunks.length}</small><div class="n" style="font-size:44px">${need?kg(c.kg):kg(S.tank.kg)}</div><p>${NUT[need?c.n:S.tank.n||c.n].prod}${need?'':' · '+(S.lang==='ar'?'في التانك':'in the tank now')}</p></div>
   <div class="card">${row(t('Check the bag label'),'Must say '+NUT[c.n].prod,'')}${row(t('Wear gloves and mask'),'Safe fertilizer handling','')}${row(t('Close the lid fully'),'Robot checks the tank level','')}</div>${need?`<button class="btn" data-a="load">${t('I loaded it')} ✓</button>`:''}`)},
  help(){const cl=S.run&&S.run.wait==='clog';
   return frame(t('Help'),cl?`<div class="card bad">${row(t('Robot stopped'),'Nozzle 3 blocked · zone '+S.run.clogZone,'!','','r')}</div><div class="card">${[t('Switch the robot off'),t('Clean the blocked nozzle with the brush')].map((s,i)=>`<div class="step"><span class="ic" style="background:#e7f4ea;color:#1f6b3a;border-color:#e7f4ea">${i+1}</span><span><b>${s}</b></span></div>`).join('')}</div><button class="btn" data-a="fix">${t('Fixed — restart')}</button>`:`<div class="idle">${t('All good — nothing to fix')}</div>`+`<button class="btn2" data-a="call">📞 ${t('Call support')}</button><div class="note">Hotline 19xxx · on-site help in the first week</div>`)}
 }
};
function side(){const p=PEOPLE[S.who],a=actor();const si=S.stage>=13?STEPS.length:stepIdx();let ph='';
 const tr=STEPS.map((s,i)=>{const cls=si>i?'done':si===i?'now':'';const head=s.ph!==ph?`<li class="ph">${s.ph}</li>`:'';ph=s.ph;
  return `${head}<li class="${cls}"><span class="k">${cls==='done'?'✓':i+1}</span><span>${s.t}${cls==='now'&&S.stage===10&&S.run&&S.run.wait?`<br><small>Paused: Ahmed needs to ${S.run.wait==='refill'?'refill the tank':'clear a blocked nozzle'}</small>`:''}</span>${cls==='now'&&a!=='all'&&a!==S.who?`<button class="go" data-a="who" data-v="${a}">Go to ${PEOPLE[a].name}</button>`:''}</li>`}).join('');
 $('#side').innerHTML=`<h2>${p.name}, ${p.age} · ${p.role}</h2><p class="role">You are seeing what ${p.name} sees in the Nabta app.</p><p class="obj">${p.obj}</p><h3>Try this</h3><ul class="try">${p.tries.map(x=>`<li>${x}</li>`).join('')}</ul><h3>Where the farm is in the journey${S.round>1?' · round '+S.round:''}</h3><ol class="track">${tr}</ol><button class="reset" data-a="reset">Start the demo again</button><p class="fine">Sample farm, crops, scan readings, prices and rates are assumptions for the prototype, based on the write-up’s pricing: lease-to-own EGP 24,000 a month per drone and EGP 36,000 per robot, operating lease EGP 20,000 and EGP 30,000, software plan EGP 10,000 a month, fertilizer EGP 25,000 per feddan a year, a 20% cut.</p>`}
function who(){const a=actor();$('#who').innerHTML=ORDER.map(k=>{const p=PEOPLE[k];return `<button data-a="who" data-v="${k}" aria-pressed="${S.who===k}"><span class="av">${p.av}</span><span><b>${p.name}</b><small>${p.role}</small></span>${a===k&&S.who!==k?'<span class="dot" title="Waiting on this person"></span>':''}</button>`}).join('')}
function render(){const scr=$('#scr');const top=scr.querySelector('.bd')?.scrollTop||0;scr.innerHTML=SCREENS[S.who][S.scr[S.who]]();scr.dir=S.who==='exec'&&S.lang==='ar'?'rtl':'ltr';scr.classList.toggle('ar',S.who==='exec'&&S.lang==='ar');side();who();const bd=scr.querySelector('.bd');if(bd&&render.keep)bd.scrollTop=top;render.keep=false}
let tt;function toast(m){S.toast=m;clearTimeout(tt);tt=setTimeout(()=>{S.toast='';render.keep=true;render()},2600)}
const simulation = NabtaSimulation.create({
 getState: () => S, render, toast, itemKg, planCost, clone, kg, tankCapacity: TANK
});
document.addEventListener('click',e=>{const b=e.target.closest('[data-a]');if(!b)return;const a=b.dataset.a,v=b.dataset.v;
 if(a==='arm')return;
 switch(a){
 case 'who':S.who=v;break;
 case 'tab':S.scr[S.who]=v;break;
 case 'nut':S.nut=v;render.keep=true;break;
 case 'mnut':S.mnut=v;break;
 case 'pbplan':S.pb=v;render.keep=true;break;
 case 'cmp':S.cmp=v;render.keep=true;break;
 case 'go-farm':S.scr.owner='farm';break;
 case 'addfarm':if(!S.farm.name.trim()){toast('Give the farm a name first');break}S.pb=S.farm.size>=6000?'ol':'lto';S.stage=1;toast('Farm added — Dr. Omar can now plan the crops');break;
 case 'go-crops':S.scr.mgr='crops';break;
 case 'crops':S.stage=2;toast('Crop plan saved — fertilizer targets set for each block');break;
 case 'sched':S.stage=3;toast('Scan booked — Ahmed asked to prep the drone');break;
 case 'dtick':S.dt[v]=!S.dt[v];break;
 case 'dready':S.stage=4;toast('Drone ready — Mostafa can launch the scan');break;
 case 'launch':simulation.startScan();break;
 case 'go-scan':S.scr.op='scan';break;
 case 'rescan':simulation.rescan();break;
 case 'zone':{if(lvl(S.nut,v)===0){toast('Zone '+v+' is on target for '+NUT[S.nut].label.toLowerCase()+' — nothing to add');break}const i=S.plan.findIndex(it=>it.z===v&&it.n===S.nut);if(i>=0)S.plan.splice(i,1);else S.plan.push({z:v,n:S.nut,rate:rateFor(v,S.nut)});render.keep=true;break}
 case 'suggest':ZONES.filter(z=>lvl(S.nut,z)>=2&&!S.plan.some(i=>i.z===z&&i.n===S.nut)).forEach(z=>S.plan.push({z,n:S.nut,rate:rateFor(z,S.nut)}));toast('Added — check the Plan tab');break;
 case 'rate':{const it=S.plan[+v];it.rate=Math.max(5,it.rate+ +b.dataset.d);render.keep=true;break}
 case 'clear':S.plan=[];break;
 case 'declash':S.plan=S.plan.filter(it=>!isHold(blockOf(it.z)));toast('Clashing zones removed');break;
 case 'send':S.stage=6;S.note='';toast('Sent to Dr. Omar for sign-off');break;
 case 'go-review':S.scr.mgr='review';break;
 case 'sendback':{const cl=[...new Set(clashes().map(i=>blockOf(i.z)))];S.stage=5;S.note=cl.length?'Please remove the zones in '+cl.map(b=>`Block ${b} (${stageOf(b).name.toLowerCase()})`).join(' and ')+'.':'Please lower the rates a little and resend.';S.scr.op='plan';toast('Sent back to Mostafa with a note');break}
 case 'signoff':S.stage=7;toast('Signed off — sent to Mahmoud for the budget');break;
 case 'go-budget':S.scr.owner='budget';break;
 case 'approve':S.stage=8;simulation.buildChunks();toast('Approved — plan sent to Ahmed as a checklist');break;
 case 'tick':S.ticks[v]=!S.ticks[v];render.keep=true;break;
 case 'go-tank':S.scr.exec='tank';break;
 case 'load':simulation.loadTank();break;
 case 'ready':S.stage=9;toast('Mostafa can start the robot');break;
 case 'start':simulation.startRun();break;
 case 'fix':simulation.fixClog();break;
 case 'endrun':simulation.finish();break;
 case 'touchup':{const tu=touchups();S.plan=tu.map(it=>({z:it.z,n:it.n,rate:rateFor(it.z,it.n)}));simulation.resetRun();S.prev=null;S.round++;S.stage=5;S.scr.op='plan';toast('Touch-up plan ready — send it for sign-off');break}
 case 'nextround':S.plan=[];simulation.resetRun();S.prev=null;S.dt={bat:false,props:false,place:false};S.round++;S.stage=2;S.scr.op='scan';toast('Next routine scan: book it when the 3 weeks are up');break;
 case 'call':toast('Calling Nabta support… (demo)');break;
 case 'lang':S.lang=S.lang==='en'?'ar':'en';break;
 case 'copy':{const txt='Zone,Product,Planned kg,Applied kg,Re-scan\n'+S.plan.map((it,i)=>[it.z,NUT[it.n].prod,Math.round(itemKg(it)),Math.round(S.run.applied[i]||0),S.stage>=13?(lvl(it.n,it.z)===0?'on target':'still low'):'pending'].join(',')).join('\n');navigator.clipboard?.writeText(txt).then(()=>{toast('Report copied');render()},()=>{toast('Copy blocked here');render()});toast('Report copied');break}
 case 'reset':simulation.stop();clearTimeout(tt);fresh();break;
 }
 render()});
document.addEventListener('change',e=>{const el=e.target,d=el.dataset;
 if(d.a==='arm'){S.clogArm=el.checked;return}
 if(el.tagName!=='SELECT')return;
 if(d.f)S.farm[d.f]=el.value;else if(d.crop)S.crops[d.crop].c=el.value;else if(d.wk)S.crops[d.wk].w=+el.value;else if(d.time)S.sched.time=el.value;else return;
 render.keep=true;render()});
document.addEventListener('input',e=>{const el=e.target,d=el.dataset;
 if(d.f==='name'){S.farm.name=el.value;return}
 if(d.f==='size'){S.farm.size=+el.value;$('#fz').textContent=`${S.farm.size} feddans · each zone about ${f1(FD())} feddans`;$('#fpw').innerHTML=farmPlan();$('#scr .hd small').textContent=PEOPLE.owner.sub();return}
 const k=d.c;if(!k)return;S.calc[k]=+el.value;const c=S.calc;$('#pbout').innerHTML=pbOut();$('#pb-spend').textContent=fmt(c.spend)+' · '+fmtM(S.farm.size*c.spend)+' for the farm';$('#pb-cut').textContent=c.cut+'% · trials report 30–50%, so 20% is cautious';$('#pb-work').textContent=c.workers+' · '+fmt(c.workers*84000)+' a year at EGP 7,000 a month'});
render();
}
