/* Render server snapshots in the original Nabta shell. No operational state lives here. */
(() => {
  'use strict';
  const L = window.NabtaI18n;
  const esc = value => String(value ?? '').replace(/[&<>"']/g, c => ({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
  const num = value => Number(value || 0);
  const scanBlocker = (scans, requested) => scans.find(x =>
    String(x.scan_id) !== String(requested.scan_id) && String(x.drone_id) === String(requested.drone_id) &&
    ['preparing','ready','in_progress'].includes(x.status));
  const amount = value => L.number(value);
  const money = value => L.money(value);
  const title = value => L.code(value);
  const time = value => L.datetime(value);
  const status = value => L.html`<span class="badge ${['completed','approved','resolved','ready'].includes(value) ? 'g' : ''}">${esc(title(value))}</span>`;
  const row = (name, description = '', value = '', cls = '') => L.html`<div class="row ${cls}"><div><b>${esc(name)}</b><span>${esc(description)}</span></div><div class="v">${value}</div></div>`;
  const empty = text => L.html`<div class="idle">${esc(text)}</div>`;
  const card = html => L.html`<div class="card">${html}</div>`;
  const heading = text => L.html`<h3 class="h3">${esc(text)}</h3>`;
  const hero = (label, value, description) => L.html`<div class="hero"><small>${esc(label)}</small><div class="n">${esc(value)}</div><p>${esc(description)}</p></div>`;
  const tabs = {
    owner: [['home','Home'],['farm','Farm'],['budget','Budget'],['payback','Payback'],['report','Report']],
    manager: [['home','Home'],['crops','Crops'],['map','Map'],['review','Review'],['report','Report']],
    operator: [['scan','Scan'],['map','Map'],['plan','Plan'],['run','Run'],['report','Report']],
    executor: [['today','Today'],['tank','Tank'],['help','Help']]
  };
  const roles = { owner: 'Farm Owner', manager: 'Farm Manager', operator: 'Operator', executor: 'Executor' };
  const icons = {home:L.markup('<path d="M4 11l8-7 8 7v9h-5v-6H9v6H4z"/>'),farm:L.markup('<path d="M3 20h18M5 20V10l7-5 7 5v10M9 20v-6h6v6"/>'),crops:L.markup('<path d="M12 21V11M12 11c0-4 3-7 8-7 0 5-3 8-8 7zM12 15c0-3-2-5-7-5 0 4 2 6 7 5z"/>'),scan:L.markup('<path d="M9 9h6v4H9zM3 6h5M16 6h5M5.5 6v3H9M18.5 6v3H15M12 13v3M8 20l4-4 4 4"/>'),budget:L.markup('<path d="M4 6h16v12H4zM4 10h16M8 14h3"/>'),payback:L.markup('<path d="M4 18l5-6 4 3 7-9M15 6h5v5"/>'),report:L.markup('<path d="M6 3h9l4 4v14H6zM9 12h7M9 16h7M9 8h3"/>'),map:L.markup('<path d="M4 5h7v7H4zM13 5h7v7h-7zM4 14h7v6H4zM13 14h7v6h-7z"/>'),review:L.markup('<path d="M5 12l4 4 10-10"/>'),plan:L.markup('<path d="M5 6h14M5 12h14M5 18h9"/>'),run:L.markup('<path d="M5 17h14M7 17l2-8h6l2 8M10 9V6h4v3"/>'),today:L.markup('<path d="M5 5h14v15H5zM5 9h14M9 3v4M15 3v4"/>'),tank:L.markup('<path d="M7 4h10v16H7zM7 12h10"/>'),help:L.markup('<path d="M12 21a9 9 0 1 1 0-18 9 9 0 0 1 0 18zM9.5 9.5a2.5 2.5 0 1 1 3.5 2.3c-.6.3-1 .8-1 1.5v.7M12 17h.01"/>')};
  const icon = key => L.html`<svg viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linejoin="round" stroke-linecap="round">${icons[key] || icons.home}</svg>`;
  function day(offset = 0) {
    const date = new Date(Date.now() + offset * 86400000);
    const p = Object.fromEntries(new Intl.DateTimeFormat('en-CA', { timeZone:'Africa/Cairo', year:'numeric',month:'2-digit',day:'2-digit' }).formatToParts(date).map(x => [x.type,x.value]));
    return `${p.year}-${p.month}-${p.day}`;
  }
  const hidden = (name, value, json = '') => L.html`<input type="hidden" name="${esc(name)}" value="${esc(value)}" ${json ? `data-json="${json}"` : ''}>`;
  function field(name, label, type = 'text', value = '', attrs = '') {
    return L.html`<label class="fld"><b>${esc(label)}</b><input name="${esc(name)}" type="${type}" value="${esc(value)}" ${type==='range'?'class="range"':''} ${attrs}>${type==='range'?L.html`<output>${esc(amount(value))}</output>`:''}</label>`;
  }
  function select(name, label, options, value = '', attrs = '') {
    return L.html`<label class="fld"><b>${esc(label)}</b><select name="${esc(name)}" class="sel" ${attrs}>${options.map(([id,label]) => L.html`<option value="${esc(id)}" ${String(id) === String(value) ? 'selected' : ''}>${esc(label)}</option>`).join('')}</select></label>`;
  }
  const check = (name, label) => L.html`<label class="checkline"><input type="checkbox" name="${esc(name)}" data-json="boolean" required> ${esc(label)}</label>`;
  const button = (action, label, value = '', disabled = false, secondary = true) => L.html`<button type="button" class="${secondary ? 'btn2' : 'btn'}" data-a="${action}" data-v="${esc(value)}" ${disabled ? 'disabled' : ''}>${esc(label)}</button>`;
  function form(action, label, fields, { suffix = '', disabled = false, confirm = '', secondary = false } = {}) {
    return L.html`<form id="${action}-${esc(suffix)}" data-command="${action}" ${confirm ? `data-confirm="${esc(confirm)}"` : ''}><fieldset ${disabled ? 'disabled' : ''}><div class="card">${fields}</div><button class="${secondary ? 'btn2' : 'btn'}" type="submit">${esc(label)}</button></fieldset></form>`;
  }
  function picker(kind, label, list, idKey, selected) {
    if (!list?.length) return '';
    return L.html`<label class="fld picker"><b>${esc(label)}</b><select class="sel" data-select="${kind}" aria-label="${esc(label)}">${list.map(r => L.html`<option value="${esc(r[idKey])}" ${String(r[idKey]) === String(selected) ? 'selected' : ''}>#${esc(r[idKey])} · ${esc(title(r.status))}${r.revision_no ? L.text` · revision ${amount(r.revision_no)}` : ''}${r.scan_type ? ` · ${esc(title(r.scan_type))}` : ''}</option>`).join('')}</select></label>`;
  }
  function build(s) {
    const p = s.context.profile, role = p.role, d = s.data, q = s.details, t = L.t;
    const farm = d.farm?.farm, blocks = d.farm?.blocks || [], zones = d.farm?.zones || [], plantings = d.farm?.plantings || [];
    const scans = d.scans || [], plans = d.plans || [], missions = d.missions || [], catalog = d.catalog || {crops:[],products:[],targets:[]};
    const product = id => catalog.products.find(x => String(x.product_id) === String(id));
    const zone = id => zones.find(x => String(x.zone_id) === String(id));
    const crop = id => catalog.crops.find(x => String(x.crop_id) === String(id));
    const member = id => d.team?.find(x => x.user_id === id)?.full_name || L.t('Recorded team member');
    const scan = scans.find(x => String(x.scan_id) === String(s.selected.scan));
    const plan = plans.find(x => String(x.plan_id) === String(s.selected.plan));
    const mission = missions.find(x => String(x.mission_id) === String(s.selected.mission));
    const editable = role === 'operator' && plan?.status === 'draft' && plan.created_by === p.user_id;
    const cropOptions = catalog.crops.map(x => [x.crop_id,x.crop_name]);
    const executorOptions = (d.team || []).filter(x => x.role === 'executor' && x.is_active).map(x => [x.user_id,x.full_name]);
    const machines = kind => (d.fleet || []).filter(x => x.machine_type === kind && !['retired','under_maintenance'].includes(x.status)).map(x => [x.machine_id,`${x.model} · ${x.serial_no}${x.available_now ? '' : L.t(' · check schedule')}`]);
    const scanPicker = () => picker('scan',L.t('Scan history'),scans,'scan_id',s.selected.scan);
    const planPicker = () => picker('plan',L.t('Plan history'),plans,'plan_id',s.selected.plan);
    const missionPicker = () => picker('mission',L.t('Mission history'),missions,'mission_id',s.selected.mission);
    const cmd = (action,label,idKey,id,extra = '',options = {}) => form(action,label,hidden(idKey,id)+extra,{suffix:id,...options});
    const reason = () => field('reason',L.t('Reason'),'text','', 'required minlength="3" maxlength="1000"');
    function scanAvailability(requested) {
      const active = scanBlocker(scans,requested);
      if (!active) return '';
      return empty(L.text`This drone is occupied by scan #${active.scan_id} (${title(active.status)}). Complete that scan before approving this request.`) +
        empty(L.t('The assigned Executor completes preparation and marks the drone ready. The Operator then launches and completes the scan. Refresh after completion to approve the waiting request.')) +
        (role === 'operator' ? button('open-scan',L.text`Open active scan #${active.scan_id}`,active.scan_id) : '');
    }
    const planInfo = () => q.plan ? card(row(L.text`Plan #${q.plan.plan.plan_id}`,L.text`Revision ${q.plan.plan.revision_no} · ${title(q.plan.plan.plan_type)}`,status(q.plan.plan.status)) +
      (q.plan.plan.rejection_note ? row(L.t('Return reason'),q.plan.plan.rejection_note) : '') +
      q.plan.items.map(i => row(`${zone(i.zone_id)?.zone_code || L.t('Zone ')+i.zone_id} · ${product(i.product_id)?.product_name || L.t('Product ')+i.product_id}`,
        L.text`${amount(i.planned_rate_kg_per_feddan)} kg/fd · ${title(i.growth_stage_snapshot)} · order ${i.sequence_no}`,L.text`${amount(i.planned_quantity_kg)} kg`)).join('') +
      (q.plan.summary ? row(L.t('Planned product cost'),L.t('Frozen price and area snapshots'),esc(money(q.plan.summary.planned_cost_egp))) +
        row(L.t('Blanket comparison'),L.t('Planning estimate, not achieved savings'),esc(money(q.plan.summary.estimated_avoided_blanket_cost_egp))) : '')) : empty(L.t('Select an available plan to see its items.'));
    function currentTarget(z, pr) {
      const planting = plantings.find(x => String(x.block_id) === String(z.block_id) && x.status === 'active');
      if (!planting) return null;
      const week = Math.floor((Date.parse(day()) - Date.parse(planting.growth_reference_date)) / 604800000);
      const matches = catalog.targets.filter(x => String(x.crop_id) === String(planting.crop_id) && String(x.product_id) === String(pr.product_id) && week >= x.stage_start_week && (x.stage_end_week == null || week < x.stage_end_week));
      return matches.length === 1 ? matches[0] : null;
    }
    function planProblems(detail) {
      if(!detail)return [];
      return detail.items.filter(i=>{
        const z=zone(i.zone_id),pr=product(i.product_id);
        if(!z||!pr?.is_active)return true;
        const active=plantings.find(x=>String(x.block_id)===String(z.block_id)&&x.status==='active'),target=currentTarget(z,pr);
        return !active||String(active.planting_id)!==String(i.planting_id)||!target?.application_allowed||target.growth_stage!==i.growth_stage_snapshot||num(i.planned_rate_kg_per_feddan)>num(pr.max_rate_kg_per_feddan);
      });
    }
    function orderedZones() {
      if (blocks.length === 6 && blocks.every(b => zones.filter(z => String(z.block_id) === String(b.block_id)).length === 4)) {
        const groups = blocks.map(b => zones.filter(z => String(z.block_id) === String(b.block_id)).sort((a,b) => a.zone_code.localeCompare(b.zone_code)));
        return [0,3].flatMap(start => [0,2].flatMap(row => groups.slice(start,start+3).flatMap(g => g.slice(row,row+2))));
      }
      return [...zones].sort((a,b) => a.zone_code.localeCompare(b.zone_code));
    }
    const level = value => value == null ? 9 : value >= 95 ? 0 : value >= 80 ? 1 : value >= 65 ? 2 : 3;
    function mapGrid(readings = q.map?.readings || [], nutrient = s.nutrient, comparisonSide = '') {
      const column = {N:'nitrogen_level',P:'phosphorus_level',K:'potassium_level'}[nutrient];
      return L.html`<div class="map">${orderedZones().map(z => {
        const r = readings.find(x => String(x.zone_id) === String(z.zone_id));
        const value = comparisonSide ? r?.[comparisonSide]?.[nutrient] : r?.[column];
        const pr = catalog.products.find(x => x.nutrient === nutrient), target = pr && currentTarget(z,pr);
        const selected = q.plan?.items?.some(i => String(i.zone_id) === String(z.zone_id) && String(i.product_id) === String(pr?.product_id));
        const can = editable && String(plan.scan_id) === String(scan?.scan_id) && value != null && value < 95 && pr?.is_active && target?.application_allowed && !selected;
        return L.html`<button type="button" class="l${level(value)} ${selected ? 'sel' : ''}" ${can ? `data-a="zone" data-v="${esc(z.zone_id)}"` : 'disabled'} aria-label="${esc(z.zone_code)}, ${value == null ? L.t('not recorded') : esc(amount(value))+L.t(' percent')}">${esc(z.zone_code)}<br>${value == null ? '—' : esc(amount(value))+L.t('%')}</button>`;
      }).join('')}</div>`;
    }
    const nutrientTabs = () => L.html`<div class="seg">${[['N',L.t('Nitrogen')],['P',L.t('Phosphorus')],['K',L.t('Potassium')]].map(([k,label]) => L.html`<button type="button" data-a="nutrient" data-v="${k}" aria-pressed="${s.nutrient===k}">${label}</button>`).join('')}</div>`;
    function mapPage() {
      let html = scanPicker();
      if (!scan) return html + empty(L.t('A stored scan will appear here after scheduling.'));
      html += hero(L.t('Persisted scan · simulated'),L.text`${amount(scan.progress_pct)}%`,L.text`${title(scan.status)} · ${scan.recorded_zones || 0} recorded zones`) + nutrientTabs() + mapGrid() +
        L.markup('<div class="leg"><span><i class="l0"></i>On target</span><span><i class="l1"></i>Slightly low</span><span><i class="l2"></i>Low</span><span><i class="l3"></i>Very low</span><span>Gray: not recorded</span></div>');
      const viewedProduct=catalog.products.find(x=>x.nutrient===s.nutrient), column={N:'nitrogen_level',P:'phosphorus_level',K:'potassium_level'}[s.nutrient];
      if(viewedProduct&&q.map?.readings?.length)html+=card(zones.map(z=>{
        const value=q.map.readings.find(r=>String(r.zone_id)===String(z.zone_id))?.[column], target=currentTarget(z,viewedProduct);
        if(value==null||value>=95)return '';
        return row(z.zone_code,L.text`${title(target?.growth_stage||L.t('No active planting'))} · recorded ${value}% of normalized target`,target?.application_allowed?L.text`${amount(target.target_rate_kg_per_feddan)} kg/fd target`:L.t('Hold'));
      }).join('')||row(L.t('All recorded zones are on target'),L.t('For the selected nutrient')));
      if (role === 'operator') {
        html += planPicker();
        if (scan.status === 'completed') html += cmd('create_plan',L.t('Create an empty draft from this scan'),'scan_id',scan.scan_id);
        if (editable) {
          if (String(plan.scan_id) !== String(scan.scan_id)) html += empty(L.t('This draft uses a different scan.')) + button('plan-source',L.t('Show the draft source scan'));
          else html += empty(L.t('Select a low zone, then confirm its product and rate. SQL validates the current crop stage.')) + button('suggest',L.t('Add low and very low zones with allowed targets'), '', !(q.map?.readings?.length));
          const prOptions = catalog.products.filter(x => x.is_active).map(x => [x.product_id,L.text`${x.product_name} · limit ${x.max_rate_kg_per_feddan} kg/fd`]);
          html += form('add_plan_item',L.t('Add zone to draft'), hidden('plan_id',plan.plan_id) +
            select('zone_id',L.t('Zone'),zones.map(x => [x.zone_id,x.zone_code]),s.zoneDraft || '') +
            select('product_id',L.t('Fertilizer'),prOptions,s.productDraft || '') + field('rate',L.t('Proposed kg product/feddan'),'number',s.rateDraft || '', 'required min="0.0001" step="0.0001" data-json="number"') +
            field('tank_no',L.t('Tank number'),'number',1,'required min="1" step="1" data-json="number"'),{suffix:plan.plan_id});
        } else html += empty(L.t('Select your own draft plan to add items. Submitted/approved plans are locked.'));
      }
      if (q.comparison) html += heading(L.t('Recorded before / after')) + L.html`<div class="pair"><div><small>Before</small>${mapGrid(q.comparison.zones,s.nutrient,'before')}</div><div><small>After</small>${mapGrid(q.comparison.zones,s.nutrient,'after')}</div></div>`;
      if (q.touchups) {
        html += heading(L.t('Remaining deficiencies')) + card(q.touchups.recommendations.map(x => row(`${zone(x.zone_id)?.zone_code || x.zone_id} · ${product(x.product_id)?.product_name || x.product_id}`,
          `${amount(x.measured_target_pct)}% · ${title(x.growth_stage)}`,x.application_allowed ? L.text`${amount(x.suggested_rate)} kg/fd suggested` : L.t('Hold'))).join('') || row(L.t('No touch-up recommendations'),L.t('For the related recorded mission')));
        if (role === 'operator' && q.touchups.recommendations.some(x => x.application_allowed)) html += cmd('create_plan',L.t('Create empty touch-up draft'),'scan_id',scan.scan_id,
          hidden('parent_plan_id',q.followupMission?.mission.plan_id || missions.find(m => String(m.mission_id) === String(scan.related_mission_id))?.plan_id || '') + hidden('plan_type','touch_up'),{suffix:'touchup-'+scan.scan_id});
      }
      return html;
    }
    function scanApprovals() {
      const pending = scans.filter(x => x.status === 'pending_approval');
      return heading(L.t('Scan requests')) + (pending.length ? pending.map(x => card(row(L.text`Scan #${x.scan_id}`,`${title(x.scan_type)} · ${time(x.scheduled_at)} · ${member(x.planned_by)}`,status(x.status))) +
        scanAvailability(x) + cmd('approve_scan',L.t('Approve scan'),'scan_id',x.scan_id,'',{disabled:!!scanBlocker(scans,x)}) +
        cmd('reject_scan',L.t('Reject scan'),'scan_id',x.scan_id,reason(),{secondary:true})).join('') : empty(L.t('No scan approval requests.')));
    }
    function planQueue() {
      const waiting=plans.filter(x=>x.status===(role==='owner'?'pending_owner_approval':'pending_manager_approval'));
      return heading(role==='owner'?L.t('Pending budget requests'):L.t('Pending plan reviews'))+(waiting.length?waiting.map(x=>card(row(L.text`Plan #${x.plan_id} · revision ${x.revision_no}`,L.text`From ${member(x.created_by)}`,status(x.status)))+button('open-plan',L.text`Review plan #${x.plan_id}`,x.plan_id)).join(''):empty(L.t('No plan decisions are waiting for you.')));
    }
    function farmPage() {
      if (!farm) return s.context.permissions.register_farm ? form('register_farm',L.t('Register farm'),
        field('farm_name',L.t('Farm name'),'text','','required maxlength="100"') + field('location',L.t('Location'),'text','','required') +
        field('total_feddans',L.t('Total feddans'),'number','','required min="0.0001" step="0.0001" data-json="number"') +
        select('segment',L.t('Farm segment'),[['medium',L.t('Medium')],['large',L.t('Large')]]) +
        select('soil_type',L.t('Soil'),[['sandy',L.t('Sandy')],['clay',L.t('Clay')],['loam',L.t('Loam')]]) + select('irrigation_method',L.t('Irrigation'),[['drip',L.t('Drip')],['pivot',L.t('Pivot')],['flood',L.t('Flood')]])) : empty(L.t('No farm is assigned. Contact your administrator.'));
      let html = hero(farm.farm_name,L.text`${amount(farm.total_feddans)} feddans`,`${farm.location} · ${title(farm.soil_type)} · ${title(farm.irrigation_method)}`);
      html += L.html`<div class="fp">${blocks.map(b => L.html`<div><b>Block ${esc(b.block_code)}</b>${amount(b.area_feddans)} fd<br>${zones.filter(z => String(z.block_id) === String(b.block_id)).map(z => esc(z.zone_code)).join(' · ')}</div>`).join('')}</div>`;
      html += card(zones.map(z => row(L.text`Zone ${z.zone_code}`,L.text`Block ${blocks.find(b => String(b.block_id) === String(z.block_id))?.block_code || z.block_id}`,L.text`${amount(z.area_feddans)} fd`)).join('') || row(L.t('No zones'),L.t('Owner can create them below.')));
      if (role === 'owner') html += L.html`<details class="expand"><summary>Add a block or zone</summary>${empty(L.t('Existing layout cannot be edited or deleted in this backend. New areas must fit the stored parent area.'))}` +
        form('create_block',L.t('Create block'),field('block_code',L.t('Block code'),'text','','required maxlength="20"') + field('area_feddans',L.t('Block feddans'),'number','','required min="0.0001" step="0.0001" data-json="number"')) +
        (blocks.length ? form('create_zone',L.t('Create zone'),select('block_id',L.t('Parent block'),blocks.map(b => [b.block_id,b.block_code])) + field('zone_code',L.t('Zone code'),'text','','required maxlength="20"') + field('area_feddans',L.t('Zone feddans'),'number','','required min="0.0001" step="0.0001" data-json="number"')) : '') + '</details>';
      if(role==='owner')html+=heading(L.t('Authorized equipment'))+card((d.fleet||[]).map(m=>row(m.model,m.serial_no,status(m.status))).join('')||row(L.t('No equipment')))+
        heading(L.t('Maintenance history'))+card((d.maintenance||[]).map(m=>row(m.issue,`${L.date(m.service_date)} · ${title(m.status)}`,esc(money(m.cost)))).join('')||row(L.t('No maintenance records')));
      return html;
    }
    function cropsPage() {
      return blocks.map(b => {
        const active = plantings.find(x => String(x.block_id) === String(b.block_id) && x.status === 'active');
        const targets = active ? catalog.targets.filter(x => String(x.crop_id) === String(active.crop_id)) : [];
        const week = active ? Math.floor((Date.parse(day()) - Date.parse(active.growth_reference_date)) / 604800000) : 0;
        const current = targets.filter(x => week >= x.stage_start_week && (x.stage_end_week == null || week < x.stage_end_week));
        let html = heading(L.text`Block ${b.block_code} · ${amount(b.area_feddans)} fd`);
        if (active) html += card(row(crop(active.crop_id)?.crop_name || L.t('Crop'),L.text`${active.season} · planted ${L.date(active.planting_date)}`,status(active.status)) +
          row(L.t('Calendar stage'),L.text`Reference ${L.date(active.growth_reference_date)} · week ${week}`,esc(title(current[0]?.growth_stage || L.t('Configuration needs review')))) +
          current.map(x => row(product(x.product_id)?.product_name || L.t('Product'),L.text`${title(x.growth_stage)} · current configured target`,x.application_allowed ? L.text`${amount(x.target_rate_kg_per_feddan)} kg/fd` : L.t('Hold'))).join('')) +
          cmd('end_planting',L.t('End this planting'),'planting_id',active.planting_id,select('status',L.t('End state'),[['harvested',L.t('Harvested')],['cancelled',L.t('Cancelled')]]),{confirm:L.t('End this active planting? Its history remains, and active plans may need revision.')});
        else html += form('set_planting',L.t('Save planting'),hidden('block_id',b.block_id) + select('crop_id',L.t('Crop'),cropOptions) +
          field('season',L.t('Season / planting label'),'text','','required maxlength="80"') + field('planting_date',L.t('Planting date'),'date',day(),'required') +
          field('growth_reference_date',L.t('Growth reference / pruning date'),'date',day(),'required') + field('expected_harvest_date',L.t('Expected harvest (optional)'),'date'),{suffix:b.block_id});
        html += L.html`<details class="expand"><summary>Planting history</summary>${card(plantings.filter(x => String(x.block_id) === String(b.block_id)).map(x => row(crop(x.crop_id)?.crop_name || L.t('Crop'),L.text`${x.season} · ${L.date(x.planting_date)} to ${x.ended_date ? L.date(x.ended_date) : L.t('present')}`,status(x.status))).join('') || row(L.t('No records')))}</details>`;
        return html;
      }).join('') || empty(L.t('The Owner needs to configure blocks before planting.'));
    }
    function planPage() {
      let html = planPicker() + planInfo();
      if (!plan) return html + button('tab',L.t('Open Map to create a draft'),'map');
      const conflicts=planProblems(q.plan);
      if(conflicts.length&&!['completed','partially_completed','cancelled','revision_required'].includes(plan.status))html+=empty(L.text`${conflicts.length} item(s) no longer match the current planting, growth stage or product limits. Review the crop calendar and revise/re-add affected items before approval or execution.`);
      if (editable && q.plan) {
        html += q.plan.items.map(i => form('update_plan_item',L.text`Save item #${i.item_id}`,
          hidden('item_id',i.item_id) + field('rate',L.text`${zone(i.zone_id)?.zone_code || i.zone_id} rate · kg/fd`,'number',i.planned_rate_kg_per_feddan,
          `required min="0.0001" max="${esc(product(i.product_id)?.max_rate_kg_per_feddan)}" step="0.0001" data-json="number"`) +
          field('sequence_no',L.t('Order'),'number',i.sequence_no,'required min="1" step="1" data-json="number"') + field('tank_no',L.t('Tank'),'number',i.tank_no,'required min="1" step="1" data-json="number"'),{suffix:i.item_id}) +
          cmd('remove_plan_item',L.t('Remove this draft item'),'item_id',i.item_id,'',{secondary:true,confirm:L.t('Remove this unsubmitted item?')})).join('');
        html += button('tab',L.t('Add zones on Map'),'map') + cmd('submit_plan',L.t('Send for Manager review'),'plan_id',plan.plan_id,'',{disabled:!q.plan.items.length||conflicts.length>0}) +
          button('clear-draft',L.t('Clear draft items'),'',!q.plan.items.length);
      }
      if (role === 'operator' && plan.status === 'revision_required') html += empty(L.text`Returned: ${plan.rejection_note || L.t('Review the recorded reason.')} A revision is a new empty draft; add the intended items again.`) + cmd('revise_plan',L.t('Create revised draft'),'parent_plan_id',plan.plan_id);
      if (role === 'manager' && plan.status === 'pending_manager_approval') html += cmd('review_plan',L.t('Approve for Owner budget review'),'plan_id',plan.plan_id,hidden('approved','true','boolean'),{disabled:conflicts.length>0}) +
        cmd('review_plan',L.t('Request revision'),'plan_id',plan.plan_id,hidden('approved','false','boolean') + reason(),{suffix:'return-'+plan.plan_id,secondary:true});
      if (role === 'owner' && plan.status === 'pending_owner_approval') html += cmd('approve_budget',L.t('Approve budget'),'plan_id',plan.plan_id,'',{disabled:conflicts.length>0}) + cmd('reject_budget',L.t('Return budget for revision'),'plan_id',plan.plan_id,reason(),{secondary:true});
      if (role === 'operator' && ['approved','in_progress'].includes(plan.status)) {
        html += heading(L.t('Assign an approved mission')) + form('create_mission',L.t('Create robot mission'),hidden('plan_id',plan.plan_id) + select('robot_id',L.t('Robot'),machines('robot')) + select('executor_id',L.t('Executor'),executorOptions),{suffix:plan.plan_id,disabled:!machines('robot').length || !executorOptions.length});
        const running = missions.some(m => String(m.plan_id) === String(plan.plan_id) && !['completed','partially_completed','cancelled'].includes(m.status));
        if (plan.status === 'in_progress') html += cmd('finish_plan',L.t('Close remaining plan as partial'),'plan_id',plan.plan_id,'',{disabled:running,confirm:L.t('Close this plan using recorded actuals? Unassigned or unfinished items will remain incomplete.')});
      }
      if (plan.rejected_by) html += empty(L.text`Decision recorded by ${member(plan.rejected_by)} · ${time(plan.rejected_at)}.`);
      return html;
    }
    function schedulePage() {
      let html = scanPicker();
      if (scan) {
        html += card(row(L.text`Scan #${scan.scan_id}`,`${title(scan.scan_type)} · ${time(scan.scheduled_at)}`,status(scan.status)) + row(L.t('Stored coverage'),L.t('Simulated nutrient readings'),L.text`${scan.recorded_zones || 0} zones · ${amount(scan.progress_pct)}%`) +
          (scan.rejection_note ? row(L.t('Rejected'),scan.rejection_note) : ''));
        if (scan.status === 'pending_approval') html += scanAvailability(scan);
        if (scan.status === 'ready') html += cmd('launch_scan',L.t('Launch simulated scan'),'scan_id',scan.scan_id);
        if (scan.status === 'in_progress') html += cmd('step_scan',L.t('Record next scan step'),'scan_id',scan.scan_id) + button('auto-scan',s.auto === 'scan' ? L.t('Stop automatic steps') : L.t('Request automatic scan steps'));
        if (scan.status === 'completed') html += button('tab',L.t('Open stored nutrient map'),'map');
      }
      const terminal = missions.filter(m => ['completed','partially_completed'].includes(m.status));
      html += L.html`<details class="expand" ${!scan ? 'open' : ''}><summary>Schedule a scan</summary>` + form('schedule_scan',L.t('Request scan approval'),
        select('drone_id',L.t('Drone'),machines('drone')) + select('executor_id',L.t('Assigned Executor'),executorOptions) +
        field('scheduled_at',L.t('Flight time (your local timezone)'),'datetime-local','','required data-json="instant"') +
        select('scan_type',L.t('Scan type'),[['initial',L.t('Initial')],['routine',L.t('Routine')]]),{disabled:!machines('drone').length || !executorOptions.length}) + '</details>';
      html += L.html`<details class="expand"><summary>Schedule a follow-up scan</summary>` + empty(L.t('Choose the finished mission. Its original scan becomes the parent. Owner approval and Executor preparation are still required.')) +
        form('schedule_scan',L.t('Request follow-up approval'),select('drone_id',L.t('Drone'),machines('drone')) + select('executor_id',L.t('Executor'),executorOptions) +
        field('scheduled_at',L.t('Follow-up time (local)'),'datetime-local','','required data-json="instant"') + hidden('scan_type','follow_up') +
        select('related_mission_id',L.t('Finished mission'),terminal.map(m => [m.mission_id,L.text`Mission #${m.mission_id} · ${title(m.status)}`]),'', 'data-followup="true"'),
        {suffix:'followup',disabled:!terminal.length || !machines('drone').length || !executorOptions.length}) + '</details>';
      if (scan?.parent_scan_id && scan.status === 'completed') html += button('tab',L.t('Compare before and after / touch-ups'),'map');
      return html;
    }
    function runPage() {
      let html = missionPicker();
      if (!mission || !q.mission) return html + empty(L.t('Create a mission from an approved plan.'));
      const m = q.mission.mission, items = q.mission.items;
      const total = items.reduce((n,i) => n + num(i.planned_quantity_kg),0), actual = q.mission.applications.reduce((n,r) => n + num(r.applied_quantity_kg),0);
      html += hero(L.text`Mission #${m.mission_id} · simulated`,L.text`${amount(m.progress_pct)}%`,L.text`${title(m.status)} · ${amount(actual)} / ${amount(total)} kg recorded`) +
        card(row(L.t('Executor'),member(m.executor_id)) + row(L.t('Battery'),L.t('Persisted simulation telemetry'),L.text`${amount(m.battery_level_pct)}%`) + row(L.t('Tank'),L.t('Confirmed loads minus recorded application'),L.text`${amount(m.current_tank_kg)} kg`));
      const open = q.mission.alerts.filter(a => ['open','acknowledged'].includes(a.status));
      const conflicts=planProblems(q.missionPlan);
      if(conflicts.length)html+=empty(L.t('The current crop stage/product configuration changed. Pause or end with recorded actuals, then revise and obtain approvals before further application.'));
      html += card(open.map(a => row(title(a.alert_type),L.alert(a),status(a.status),'bad')).join('') || row(L.t('Operational alerts'),L.t('No unresolved alerts')));
      if (m.status === 'pending_preparation') {
        const available = (q.missionPlan?.items || []).filter(i => i.mission_id == null);
        html += form('assign_items',L.t('Assign selected plan items'),hidden('mission_id',m.mission_id) + available.map(i => L.html`<label class="checkline"><input type="checkbox" name="item_ids" value="${esc(i.item_id)}"> Order ${esc(i.sequence_no)} · ${esc(zone(i.zone_id)?.zone_code || i.zone_id)} · ${esc(product(i.product_id)?.product_name || i.product_id)} · ${amount(i.planned_quantity_kg)} kg</label>`).join(''),{suffix:m.mission_id,disabled:!available.length});
      }
      if (m.status === 'ready') html += cmd('start_mission',L.t('Start simulated mission'),'mission_id',m.mission_id,'',{disabled:conflicts.length>0});
      if (m.status === 'in_progress') html += cmd('step_mission',L.t('Record next application step'),'mission_id',m.mission_id,'',{disabled:conflicts.length>0}) + button('auto-mission',s.auto === 'mission' ? L.t('Stop automatic steps') : L.t('Request automatic mission steps'),'',conflicts.length>0&&s.auto!=='mission') +
        cmd('pause_mission',L.t('Pause mission'),'mission_id',m.mission_id) + form('raise_alert',L.t('Simulate an interruption'),hidden('mission_id',m.mission_id) +
          select('alert_type',L.t('Fault'),[['nozzle_blockage',L.t('Nozzle blockage')],['low_battery',L.t('Low battery')],['low_tank',L.t('Low tank')],['off_route',L.t('Off route')],['equipment_failure',L.t('Equipment failure')]]),{suffix:m.mission_id});
      if (m.status === 'paused') html += cmd('resume_mission',L.t('Resume after corrections'),'mission_id',m.mission_id,'',{disabled:open.length>0||conflicts.length>0});
      if (['in_progress','paused'].includes(m.status)) html += cmd('finish_mission',L.t('End now using recorded actuals'),'mission_id',m.mission_id,'',{confirm:L.t('End this mission now? Incomplete application is preserved as partial.')});
      if (!['completed','partially_completed','cancelled'].includes(m.status)) html += cmd('cancel_mission',L.t('Cancel / finish this mission'),'mission_id',m.mission_id,'',{secondary:true,confirm:L.t('Cancel this mission? Any application already recorded will remain in its history.')});
      html += heading(L.t('Preparation and execution order')) + card(q.mission.tasks.map(tk => row(L.task(tk),member(tk.assigned_to),status(tk.status))).join('') + items.map(i => row(L.text`Order ${i.sequence_no} · ${zone(i.zone_id)?.zone_code || i.zone_id}`,product(i.product_id)?.product_name || L.t('Product'),L.text`${amount(i.planned_quantity_kg)} kg · tank ${i.tank_no}`)).join(''));
      return html;
    }
    function taskList(tasks, allowed) {
        return tasks.map(tk => L.html`<div class="card task-card">${row(L.task(tk),`${tk.task_phase === 'post_operation' ? L.t('After operation') : L.t('Preparation')} · ${tk.scan_id ? L.t('scan #')+tk.scan_id : L.t('mission #')+tk.mission_id}`,status(tk.status))}${tk.status==='pending' ? cmd('complete_task',L.t('Confirm task'),'task_id',tk.task_id,'',{disabled:!(typeof allowed==='function'?allowed(tk):allowed),confirm:L.t('Confirm this assigned task has actually been completed?')}) : ''}</div>`).join('') || empty(L.t('No assigned preparation tasks in this selection.'));
    }
    function todayPage() {
      const groups=new Map();
      for(const task of s.context.assigned_tasks){const key=task.scan_id?'scan:'+task.scan_id:'mission:'+task.mission_id;groups.set(key,(groups.get(key)||0)+1);}
      let html = hero(p.full_name,L.t('Assigned tasks'),L.text`${s.context.assigned_tasks.length} pending · ${title(p.training_status)}`)+
        [...groups].map(([key,count])=>button('open-assignment',L.text`${L.text`${L.code(key.split(':')[0])} #${key.split(':')[1]}`} · ${count} pending task(s)`,key)).join('') + scanPicker();
      if (scan) {
        const tasks = (d.tasks || []).filter(x => String(x.scan_id) === String(scan.scan_id));
        const required = tasks.filter(x => x.is_required && x.task_phase === 'preparation');
        html += card(row(L.text`Drone scan #${scan.scan_id}`,time(scan.scheduled_at),status(scan.status))) + taskList(tasks,scan.status==='preparing');
        if (scan.status === 'preparing') html += cmd('ready_scan',L.t('Drone ready'),'scan_id',scan.scan_id,'',{disabled:!required.length || required.some(x => x.status!=='completed')});
      }
      html += missionPicker();
      if (q.mission) {
        const m = q.mission.mission, required = q.mission.tasks.filter(x => x.is_required && x.task_phase === 'preparation');
        html += card(row(L.text`Robot mission #${m.mission_id}`,L.t('Assigned to you'),status(m.status))) + taskList(q.mission.tasks,tk=>tk.task_phase==='post_operation'?['completed','partially_completed','cancelled'].includes(m.status):m.status==='pending_preparation');
        html += heading(L.t('Approved execution order'))+card(q.mission.items.map(i=>row(L.text`Order ${i.sequence_no} · ${zone(i.zone_id)?.zone_code||i.zone_id}`,
          L.text`${product(i.product_id)?.product_name||L.t('Product')} · tank ${i.tank_no}`,L.text`${amount(i.planned_quantity_kg)} kg · ${amount(i.planned_rate_kg_per_feddan)} kg/fd`)).join('')||row(L.t('No items assigned')));
        if (m.status === 'pending_preparation') html += cmd('ready_mission',L.t('Robot ready'),'mission_id',m.mission_id,'',{disabled:!required.length || required.some(x=>x.status!=='completed') || !m.load_confirmed || num(m.current_tank_kg)<=0});
        html += button('tab',L.t('Tank'),'tank') + button('tab',L.t('Help'),'help');
      }
      html += L.html`<details class="expand"><summary>Recorded task history (latest 300)</summary>${card((d.tasks || []).filter(x => x.status==='completed').map(x => row(L.task(x),time(x.completed_at),status(x.status))).join('') || row(L.t('No completed tasks')))}</details>`;
      return html;
    }
    function tankPage() {
      let html = missionPicker();
      if (!q.mission) return html + empty(L.t('No assigned mission is available.'));
      const m = q.mission.mission, load = nextLoad(q.mission,d.fleet || []);
      html += hero(L.t('Assigned mission · simulated'),L.text`${amount(m.current_tank_kg)} kg`,L.text`${title(m.status)} · loaded stock remaining`);
      if (load) {
        html += card(row(L.t('Next ordered product'),product(load.item.product_id)?.product_name || L.t('Product'),L.text`Tank ${load.item.tank_no}`) + row(L.t('Next contiguous zones'),load.run.map(i => zone(i.zone_id)?.zone_code || i.zone_id).join(' → ')) +
          row(L.t('Next contiguous run remaining'),L.t('Cannot preload across a product switch'),L.text`${amount(load.remaining)} kg`) + row(L.t('Maximum additional load'),L.t('Equipment capacity and remaining approved work'),L.text`${amount(load.maximum)} kg`));
        html += form('load_tank',L.t('Confirm loading'),hidden('mission_id',m.mission_id) + hidden('product_id',load.item.product_id) + hidden('tank_no',load.item.tank_no,'number') +
          field('quantity_kg',L.t('Quantity actually loaded (kg)'),'number',load.maximum,`required min="0.000001" max="${esc(load.maximum)}" step="0.000001" data-json="number"`) +
          check('safety_confirmed',L.t('I checked the product label, wore protection and closed the tank safely.')),{suffix:m.mission_id,disabled:!['pending_preparation','paused'].includes(m.status) || load.maximum<=0});
      } else html += empty(L.t('No remaining assigned item needs loading.'));
      html += heading(L.t('Confirmed loading history')) + card(q.mission.loads.map(l => row(L.text`Batch ${l.batch_no} · tank ${l.tank_no}`,`${product(l.product_id)?.product_name || L.t('Product')} · ${time(l.loaded_at)}`,L.text`${amount(l.quantity_loaded_kg)} kg`)).join('') || row(L.t('No loads yet')));
      return html;
    }
    function helpPage() {
      let html = missionPicker();
      const alerts = q.mission?.alerts || [];
      html += alerts.map(a => card(row(title(a.alert_type),L.alert(a),status(a.status),a.status==='resolved'?'':'bad')) +
        (['open','acknowledged'].includes(a.status) ? cmd('resolve_alert',L.t('Record correction; Operator resumes'),'alert_id',a.alert_id,reason() + check('correction_confirmed',L.t('I completed the required correction. Low tank requires a matching refill first.'))) : card(row(L.t('Recorded resolution'),a.resolution_note,time(a.resolved_at))))).join('') || empty(L.t('No operational alerts on this assigned mission.'));
      return html + empty(L.t('For a physical emergency, follow your farm safety procedure. Nabta support contact/ticket dispatch is not configured in this project.'));
    }
    function reportPage() {
      let html = planPicker();
      if (!q.report) return html + empty(L.t('Select a plan to load its persisted report.'));
      const r = q.report;
      html += hero(L.t('Planned versus applied · simulated'),L.text`${amount(r.completion_pct)}%`,L.text`${amount(r.actual_quantity_kg)} / ${amount(r.planned_quantity_kg)} kg · ${title(r.status)}`) +
        card(r.items.map(i => row(`${zone(i.zone_id)?.zone_code || i.zone_id} · ${product(i.product_id)?.product_name || i.product_id}`,
          L.text`Planned ${amount(i.planned_quantity_kg)} kg · applied ${amount(i.applied_quantity_kg)} kg`,L.text`${amount(i.completion_pct)}%`)).join('') || row(L.t('No plan items'))) +
        card(row(L.t('Distinct planned zones'),L.t('Counted across products'),esc(amount(r.distinct_zone_count))) + row(L.t('Planned product cost'),L.t('Historical price snapshots'),esc(money(r.planned_cost_egp))) + row(L.t('Actual product cost'),L.t('Recorded mass at snapshot prices'),esc(money(r.actual_product_cost_egp))) +
          row(L.t('Blanket comparison'),L.t('Estimated avoided cost of the plan'),esc(money(r.estimated_avoided_blanket_cost_egp))) + row(L.t('Realized savings'),L.t('No equivalent-coverage control baseline'), L.t('Not established'))) +
        empty(L.system(r.savings_basis)) + button('copy-report',L.t('Copy recorded report as CSV'));
      if (role==='operator') html += button('tab',L.t('Schedule follow-up verification'),'scan');
      html+=heading(L.t('Follow-up verification'))+scanPicker();
      if(q.comparison&&String(q.followupMission?.mission.plan_id)===String(r.plan_id)){
        html+=empty(L.text`Scan #${q.comparison.scan_id} compared with parent #${q.comparison.parent_scan_id}, for mission #${q.comparison.related_mission_id}.`)+nutrientTabs()+
          L.html`<div class="pair"><div><small>Before</small>${mapGrid(q.comparison.zones,s.nutrient,'before')}</div><div><small>After</small>${mapGrid(q.comparison.zones,s.nutrient,'after')}</div></div>`+
          card((q.touchups?.recommendations||[]).map(x=>row(`${zone(x.zone_id)?.zone_code||x.zone_id} · ${product(x.product_id)?.product_name||x.product_id}`,
            L.text`Recorded ${amount(x.measured_target_pct)}% · ${title(x.growth_stage)}`,x.application_allowed?L.t('Touch-up proposed'):L.t('Hold'))).join('')||row(L.t('No remaining touch-up recommendations'),L.t('For this recorded mission')));
      }else html+=empty(L.t('Select a completed follow-up belonging to this plan to compare its recorded results.'));
      return html;
    }
    function paybackPage() {
      const v = s.paybackValues, r = q.payback;
      return form('projection',L.t('Update financial projection'),
        select('p_model',L.t('Lease model'),[['lease_to_own',L.t('Lease-to-own')],['operating_lease',L.t('Operating lease')]],v.p_model) +
        field('p_spend_per_feddan',L.t('Assumed annual fertilizer spend / feddan'),'range',v.p_spend_per_feddan,'min="0" max="100000" step="1000" data-json="number"') +
        field('p_saving_pct',L.t('Assumed fertilizer saving (%)'),'range',v.p_saving_pct,'min="0" max="100" step="1" data-json="number"') +
        field('p_workers',L.t('Assumed workers saved'),'range',v.p_workers,'min="0" max="40" step="1" data-json="number"')) +
        (r ? hero(L.t('Financial projection · assumptions'),money(r.annual_net_estimate_egp),L.t('Estimated annual net, not recorded operational savings')) + card(
          row(L.t('Assigned / owned fleet'),L.system(r.fleet_basis),L.text`${r.drones} drones · ${r.robots} robots`) + row(L.t('Assumed fertilizer saving'),L.t('Annual'),esc(money(r.annual_fertilizer_saving_estimate_egp))) + row(L.t('Assumed labor saving'),L.t('Annual'),esc(money(r.annual_labor_saving_estimate_egp))) +
          row(L.t('Estimated monthly fee'),L.t('Selected model'),esc(money(r.monthly_fee_estimate_egp))) + row(L.t('Estimated net after ownership'),L.t('Assumed software/support fee'),esc(money(r.post_ownership_annual_net_estimate_egp))) + row(L.t('Operating lease buyout estimate'),L.t('No payment is processed'),esc(money(r.operating_lease_buyout_estimate_egp)))) + empty(L.system(r.warning)) : empty(L.t('Update the projection to load server-calculated estimates.'))) +
        heading(L.t('Equipment contracts')) + ((d.contracts||[]).map(c => L.html`<details class="expand"><summary>Contract #${esc(c.contract_id)} · ${esc(title(c.contract_type))}</summary>`+card(row(L.t('Contract term'),L.text`${L.date(c.start_date)} to ${L.date(c.end_date)}`,status(c.status))+
          row(L.t('Monthly service fee'),L.t('Recorded contract amount'),esc(money(c.monthly_service_fee)))+(c.machines||[]).map(m=>row((d.fleet||[]).find(x=>String(x.machine_id)===String(m.machine_id))?.serial_no||L.text`Machine #${m.machine_id}`,L.text`${L.date(m.start_date)} to ${L.date(m.end_date)} · ${title(m.assignment_status)}`,esc(money(m.monthly_rate))+L.t('/month'))).join(''))+'</details>').join('')||empty(L.t('No equipment contracts.'))) +
        heading(L.t('Payment records')) + card((d.payments||[]).map(x => row(L.text`Payment #${x.payment_id}`,L.text`Due ${L.date(x.due_date)} · ${title(x.status)}`,esc(money(x.amount)))).join('') || row(L.t('No payments'))) +
        empty(L.t('Pilot credits, refunds and ownership transfer are not automatically booked. These records are read-only.'));
    }
    function homePage() {
      const pendingScan = scans.filter(x => x.status==='pending_approval').length;
      const pendingPlans = plans.filter(x => x.status===(role==='owner'?'pending_owner_approval':'pending_manager_approval')).length;
      let html = hero(farm?.farm_name || L.t('Welcome to Nabta'),p.full_name,L.text`${L.t(roles[role])} · authenticated workspace`) + card(
        row(L.t('Scan history'),L.t('Latest authorized scans'),esc(amount(scans.length))) + row(L.t('Plans awaiting your decision'),L.t('Recorded workflow state'),esc(amount(pendingPlans))) +
        row(L.t('Active robot missions'),L.t('Ready, running or paused'),esc(amount(missions.filter(m=>['ready','in_progress','paused'].includes(m.status)).length))));
      if (role==='owner') html += scanApprovals() + button('pending-plans',L.text`Budget requests (${pendingPlans})`,'budget');
      if (role==='manager') html += button('pending-plans',L.text`Plan reviews (${pendingPlans})`,'review') + button('tab',L.t('Planting records and stages'),'crops');
      html += heading(L.t('Recorded decisions')) + card(scans.filter(x=>x.approved_by||x.rejected_by).map(x => row(L.text`Scan #${x.scan_id}`,x.rejection_note || L.text`Approved ${time(x.approved_at)}`,status(x.status))).join('') +
        plans.filter(x=>x.signed_off_by||x.rejected_by||x.approved_by).map(x => row(L.text`Plan #${x.plan_id} · revision ${x.revision_no}`,x.rejection_note || L.text`Manager review ${time(x.signed_off_at)} · budget ${time(x.approved_at)}`,status(x.status))).join('') || row(L.t('No recorded decisions')));
      return html;
    }
    const page = s.tab;
    let body;
    if (!farm) body = farmPage();
    else if (page==='home') body=homePage();
    else if (page==='farm') body=farmPage();
    else if (page==='budget') body=scanApprovals()+planQueue()+planPage();
    else if (page==='payback') body=paybackPage();
    else if (page==='report') body=reportPage();
    else if (page==='crops') body=cropsPage();
    else if (page==='review') body=planQueue()+planPage();
    else if (page==='plan') body=planPage();
    else if (page==='map') body=mapPage();
    else if (page==='scan') body=schedulePage();
    else if (page==='run') body=runPage();
    else if (page==='today') body=todayPage();
    else if (page==='tank') body=tankPage();
    else body=helpPage();
    const pending = s.pending;
    const banners = (s.error ? L.html`<div class="error" role="alert">${esc(L.t(s.error))}</div>` : '') +
      (s.stale ? empty(L.t('Connection unavailable. Showing the last successful snapshot; changes are disabled until Refresh succeeds.')) : '') +
      (pending ? L.html`<div class="wait"><b>Previous request needs confirmation</b><span>${esc(title(pending.request.p_action))}. Retry sends the original request; do not submit it again.</span>${button('retry',L.t('Retry previous request'))}</div>` : '');
    const tabTitle = tabs[role].find(([key])=>key===page)?.[1] || L.t('Farm');
    const nameInitials = p.full_name.split(/\s+/).map(x=>x[0]).slice(0,2).join('');
    const screen = L.html`<div class="sb"><span>${s.busy?L.t('Saving…'):s.refreshing?L.t('Refreshing…'):s.lastSync?L.t('Synced ')+L.clock(s.lastSync):L.t('Connecting')}</span><span>Simulated hardware</span></div>` +
      L.html`<div class="hd"><h2>${esc(t(tabTitle))}<small>${esc(farm?.farm_name || L.t('Farm onboarding'))} · ${esc(L.t(roles[role]))}</small></h2>${L.toggle()}<div class="av">${esc(nameInitials)}</div></div>` +
      L.html`<div class="bd">${banners}${body}<div class="note">Persisted demonstration records · simulated readings and equipment · agronomic and price assumptions</div></div>` +
      L.html`<nav class="tabs" aria-label="${esc(L.t(roles[role]))} pages">${tabs[role].map(([key,label])=>L.html`<button type="button" data-a="tab" data-v="${key}" ${page===key?'aria-current="page"':''}>${icon(key)}${esc(t(label))}</button>`).join('')}</nav>` +
      (s.toast?L.html`<div class="toast" role="status">${esc(L.t(s.toast))}</div>`:'');
    const identity = L.html`<div class="account"><span class="av">${esc(nameInitials)}</span><span><b>${esc(p.full_name)}</b><small>${esc(L.t(roles[role]))}</small></span></div>${button('refresh',L.t('Refresh'))}${button('logout',L.t('Sign out'))}`;
    const side = L.html`<h2>${esc(p.full_name)}</h2><p class="role">${esc(L.t(roles[role]))} · ${esc(farm?.farm_name || L.t('Onboarding'))}</p><p class="obj">${esc({owner:L.t('Review approvals and track the farm’s recorded outcomes.'),manager:L.t('Keep planting stages current and review application plans.'),operator:L.t('Scan, plan and run approved operations with recorded evidence.'),executor:L.t('Complete assigned preparation, loading and corrective actions.')}[role])}</p>` +
      L.markup('<h3>Live hand-offs</h3><ol class="track">') + [
        ['1',L.t('Scan approval'),L.text`${scans.filter(x=>x.status==='pending_approval').length} awaiting Owner`],
        ['2',L.t('Prepare and scan'),L.text`${scans.filter(x=>['preparing','ready','in_progress'].includes(x.status)).length} active scans`],
        ['3',L.t('Plan review'),L.text`${plans.filter(x=>x.status==='pending_manager_approval').length} awaiting Manager`],
        ['4',L.t('Budget approval'),L.text`${plans.filter(x=>x.status==='pending_owner_approval').length} awaiting Owner`],
        ['5',L.t('Apply and verify'),L.text`${missions.filter(x=>!['completed','partially_completed','cancelled'].includes(x.status)).length} active missions`]
      ].map(([n,label,note])=>L.html`<li><span class="k">${n}</span><span>${esc(label)}<br><small>${esc(note)}</small></span></li>`).join('') +
      L.markup('</ol><p class="fine">Counts reflect records visible to your account (latest 100 per history). Refresh retrieves other users’ changes. No role switching or database reset is available.</p>') +
      L.markup('<p class="fine">Hardware is simulated. Financial projections are assumptions, and incomplete work is never claimed as achieved savings.</p>');
    return { screen, identity, side, direction: L.direction };
  }
  function nextLoad(detail, fleet) {
    const items = [...detail.items].sort((a,b)=>num(a.sequence_no)-num(b.sequence_no));
    const applied = id => detail.applications.filter(r=>String(r.item_id)===String(id)).reduce((n,r)=>n+num(r.applied_quantity_kg),0);
    const first = items.findIndex(i=>Number((num(i.planned_quantity_kg)-applied(i.item_id)).toFixed(6))>0);
    if (first<0) return null;
    const item=items[first],run=[]; let remaining=0;
    for (let j=first;j<items.length;j++) {
      if (String(items[j].product_id)!==String(item.product_id)||String(items[j].tank_no)!==String(item.tank_no)) break;
      run.push(items[j]);
      remaining+=num(items[j].planned_quantity_kg)-applied(items[j].item_id);
    }
    const balance = detail.loads.filter(l=>String(l.tank_no)===String(item.tank_no)).reduce((n,l)=>n+num(l.quantity_loaded_kg),0) -
      items.filter(i=>String(i.tank_no)===String(item.tank_no)).reduce((n,i)=>n+applied(i.item_id),0);
    const robot=fleet.find(m=>String(m.machine_id)===String(detail.mission.robot_id));
    const maximum=Math.max(0,Math.floor(Math.min(num(robot?.tank_capacity_kg)-balance,remaining-balance)*1e6+0.00001)/1e6);
    return {item,remaining,maximum,balance,run};
  }
  window.NabtaViews = Object.freeze({ build,tabs,roles,esc,day,nextLoad,amount });
})();
