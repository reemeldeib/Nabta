/* Offline schema compiler. No project URL, network, Auth credentials or hosted SQL. */
'use strict';
const fs=require('node:fs'),path=require('node:path'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'..');
const sources=['supabase/migrations/20261210000100_initial_schema.sql','supabase/migrations/20261210000200_authorization.sql','supabase/migrations/20261210000300_backend_workflows.sql','docs/API-documentation.md'];
const read=p=>fs.readFileSync(path.join(root,p),'utf8').replace(/\r\n/g,'\n');
const sha=s=>crypto.createHash('sha256').update(s).digest('hex');
const purposes={farm:'Farm identity, area and onboarding.',profiles:'Trusted role, active status and farm membership; provisioned by administrators.',block:'Named farm areas.',zone:'Operational areas inside blocks.',crop:'Crop catalogue.',crop_nutrient_target:'Stage-specific product targets and application limits.',planting:'Preserved planting seasons and crop growth reference dates.',product:'Fertilizer products and rate limits.',machine:'Owned or contracted equipment; hardware is simulated.',contract:'Commercial agreements.',contract_machine:'Dated equipment assignments; overlaps are constrained.',payment:'Recorded payment history; no payment processing.',maintenance:'Equipment service records.',scan:'Scheduled, approved and simulated drone scans.',zone_reading:'Persisted normalized N/P/K target percentages, not laboratory measurements.',application_plan:'Versioned plans, Manager sign-off and Owner budget decisions.',plan_item:'Ordered zone/product doses with frozen planning snapshots.',mission:'Executor-assigned simulated robot operations.',application_record:'Append-only actual application events; recorded quantities drive completion.',alert:'Mission interruptions and recorded corrections.',task_checklist:'Assigned preparation and post-operation tasks.',tank_load:'Append-only confirmed product loading history.'};
const recordTables=['scan','zone_reading','application_plan','plan_item','mission','application_record','alert','task_checklist','tank_load'];
const readInfo={farm:['Farm, layout and planting history.',null],team:['Authorized team directory; other users’ phone numbers excluded.',null],catalog:['Crops, targets and permitted product fields.',null],scans:['Latest 100 visible scans and coverage.',null],map:['Stored nutrient readings for one scan.','scan_id'],plans:['Latest 100 authorized plan versions.',null],plan:['One authorized plan, ordered items and permitted summary.','plan_id'],missions:['Latest 100 visible mission states.',null],mission:['Mission, ordered items, tasks, loads, alerts and application events.','mission_id'],report:['Planned versus actual quantities and authorized cost estimates.','plan_id'],comparison:['Before/after readings for a completed follow-up scan.','scan_id'],touchups:['Remaining deficiency recommendations; creates no plan.','scan_id'],fleet:['Authorized machines and current availability.',null],contracts:['Owner-only agreements and equipment assignments.',null],payments:['Owner-only payment history.',null],maintenance:['Relevant service history; costs are Owner-only.',null]};
const fields={farm_name:['string','Farm display name.','Example farm'],location:['string','Farm location.','Beheira'],total_feddans:['number','Positive area in feddans.',1000],segment:['string','medium or large.','medium'],soil_type:['string','sandy, clay or loam.','sandy'],irrigation_method:['string','drip, pivot or flood.','drip'],block_code:['string','Unique code within farm.','A'],zone_code:['string','Unique zone code within farm.','A1'],area_feddans:['number','Positive area within the parent area.',10],gps_boundary:['object','Optional recorded boundary.',{}],executor_id:['uuid','Active same-farm Executor returned by team.','REPLACE_WITH_EXECUTOR_UUID'],scheduled_at:['timestamp with time zone','Future instant with explicit UTC offset.','2026-12-15T06:00:00+02:00'],scan_type:['string','initial, routine or follow_up.','initial'],season:['string','Planting season label.','Example season'],planting_date:['date','YYYY-MM-DD.','2026-11-01'],growth_reference_date:['date','Reference date for configured growth stages.','2026-11-01'],expected_harvest_date:['date','Optional YYYY-MM-DD.','2027-03-01'],status:['string','Allowed terminal status for this action.','harvested'],reason:['string','Nonblank recorded reason.','Example recorded reason'],plan_type:['string','initial, routine or touch_up.','initial'],rate:['number','Positive kg product/feddan within current limits.',10],sequence_no:['integer','Positive stored execution order.',1],tank_no:['integer','Positive tank number within robot capacity.',1],approved:['boolean','Manager review decision.',true],safety_confirmed:['boolean','Actual safe loading confirmation.',true],correction_confirmed:['boolean','Actual corrective action confirmation.',true],quantity_kg:['number','Positive load bounded by capacity and remaining work.',100],item_ids:['array of bigint strings','Ordered eligible item IDs.',['REPLACE_WITH_ITEM_ID']],alert_type:['string','low_tank, low_battery, off_route, nozzle_blockage or equipment_failure.','nozzle_blockage'],description:['string','Optional recorded interruption description.','Example simulated interruption'],severity:['string','low, medium, high or critical.','high']};
async function generate(runtime){
  if(!runtime)throw new Error('Pass the extracted local PGlite 0.3.14 package directory.');
  const {PGlite}=require(path.resolve(runtime,'dist/index.cjs')),{btree_gist}=require(path.resolve(runtime,'dist/contrib/btree_gist.cjs'));
  const db=new PGlite({extensions:{btree_gist}});await db.waitReady;
  try{
    await db.exec(`CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;CREATE SCHEMA auth;
      CREATE TABLE auth.users(id uuid PRIMARY KEY);CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql AS $$SELECT NULL::uuid$$;
      GRANT USAGE ON SCHEMA auth TO authenticated,service_role;`);
    for(const file of sources.slice(0,3))await db.exec(read(file));
    const rows=async(sql,args=[]) => (await db.query(sql,args)).rows;
    const tables=await rows(`SELECT c.relname AS name,obj_description(c.oid) AS comment,c.relrowsecurity AS rls,c.relforcerowsecurity AS force_rls
      FROM pg_class c WHERE c.relnamespace='public'::regnamespace AND c.relkind='r' ORDER BY c.relname`);
    for(const t of tables){
      t.purpose=purposes[t.name]||t.comment||'Public business entity.';
      t.records=recordTables.includes(t.name);
      t.columns=await rows(`SELECT a.attname AS name,format_type(a.atttypid,a.atttypmod) AS type,NOT a.attnotnull AS nullable,
        pg_get_expr(d.adbin,d.adrelid) AS default_value,a.attidentity AS identity,a.attgenerated AS generated,
        has_column_privilege('authenticated',a.attrelid,a.attname,'SELECT') AS selectable
        FROM pg_attribute a LEFT JOIN pg_attrdef d ON d.adrelid=a.attrelid AND d.adnum=a.attnum
        WHERE a.attrelid=$1::regclass AND a.attnum>0 AND NOT a.attisdropped ORDER BY a.attnum`,['public.'+t.name]);
      t.constraints=await rows(`SELECT k.conname AS name,k.contype AS type,pg_get_constraintdef(k.oid) AS definition,
        CASE WHEN k.confrelid<>0 THEN k.confrelid::regclass::text END AS references,
        ARRAY(SELECT a.attname FROM unnest(k.conkey) WITH ORDINALITY v(n,i) JOIN pg_attribute a ON a.attrelid=k.conrelid AND a.attnum=v.n ORDER BY i) AS columns,
        ARRAY(SELECT a.attname FROM unnest(k.confkey) WITH ORDINALITY v(n,i) JOIN pg_attribute a ON a.attrelid=k.confrelid AND a.attnum=v.n ORDER BY i) AS target_columns
        FROM pg_constraint k WHERE k.conrelid=$1::regclass ORDER BY k.contype,k.conname`,['public.'+t.name]);
      t.indexes=await rows('SELECT indexname AS name,indexdef AS definition FROM pg_indexes WHERE schemaname=$1 AND tablename=$2 ORDER BY indexname',['public',t.name]);
      t.policies=await rows('SELECT policyname AS name,cmd,roles,qual,with_check FROM pg_policies WHERE schemaname=$1 AND tablename=$2 ORDER BY policyname',['public',t.name]);
      t.primary=t.constraints.find(c=>c.type==='p').columns;
      t.projection=t.columns.filter(c=>c.selectable).map(c=>c.name);
    }
    const workflows=read(sources[2]),spec=JSON.parse(workflows.match(/SELECT \('(\{[\s\S]*?\})'::jsonb\)->action_name/)[1]);
    const apiDocs=read(sources[3]);
    const commands=Object.entries(spec).map(([name,s])=>{
      const section=apiDocs.split('### `'+name+'`')[1]?.split(/\n### |\n## /)[0]?.trim()||'';
      const parameters=s.required.concat(s.optional).map(key=>{
        const info=fields[key]||['bigint string','Authorized stored identifier; never assume example IDs exist.','REPLACE_WITH_AUTHORIZED_ID'];
        return {name:key,type:info[0],description:info[1],required:s.required.includes(key),example:info[2]};
      });
      return {name,roles:s.roles,parameters,description:section.replaceAll('`',''),example:{p_action:name,p_request_key:'REPLACE_WITH_NEW_REQUEST_UUID',p_payload:Object.fromEntries(parameters.filter(p=>p.required).map(p=>[p.name,p.example]))}};
    });
    const resources=Object.entries(readInfo).map(([name,[description,id]])=>({name,description,id,roles:['contracts','payments'].includes(name)?['owner']:['map','report','comparison','touchups','maintenance'].includes(name)?['owner','manager','operator']:['owner','manager','operator','executor']}));
    const readFunction=workflows.split('CREATE FUNCTION public.nabta_read')[1].split('CREATE FUNCTION public.nabta_payback')[0];
    const sqlReadNames=[...readFunction.matchAll(/^ WHEN ((?:'[^']+'[,]?)+) THEN/gm)].flatMap(m=>[...m[1].matchAll(/'([^']+)'/g)].map(x=>x[1]));
    if(JSON.stringify(sqlReadNames.sort())!==JSON.stringify(resources.map(r=>r.name).sort()))throw new Error('Read-resource documentation differs from deployed SQL source.');
    const rpc=await rows(`SELECT p.proname AS name,pg_get_function_arguments(p.oid) AS parameters,format_type(p.prorettype,NULL) AS returns,
      p.provolatile AS volatility,p.prosecdef AS security_definer FROM pg_proc p
      WHERE p.pronamespace='public'::regnamespace AND p.proname IN ('nabta_context','nabta_read','nabta_command','nabta_payback') ORDER BY p.proname`);
    const data={format:1,source:'Generated in isolated PostgreSQL from the three repository migrations; not a hosted schema introspection.',sources:sources.map(file=>({file,sha256:sha(read(file))})),tables,rpc,commands,resources,
      stats:{tables:tables.length,columns:tables.reduce((n,t)=>n+t.columns.length,0),foreignKeys:tables.reduce((n,t)=>n+t.constraints.filter(c=>c.type==='f').length,0),indexes:tables.reduce((n,t)=>n+t.indexes.length,0),policies:tables.reduce((n,t)=>n+t.policies.length,0),rpc:rpc.length,commands:commands.length,resources:resources.length}};
    fs.mkdirSync(path.join(root,'frontend/explorer'),{recursive:true});
    fs.writeFileSync(path.join(root,'frontend/explorer/schema.js'),'/* Generated by scripts/generate-explorer-metadata.cjs. No live records or secrets. */\nwindow.NabtaSchema = '+JSON.stringify(data,null,2)+';\n');
    process.stdout.write(JSON.stringify(data.stats)+'\n');return data;
  }finally{await db.close();}
}
if(require.main===module)generate(process.argv[2]).catch(e=>{process.stderr.write(e.stack+'\n');process.exitCode=1;});
module.exports={generate};
