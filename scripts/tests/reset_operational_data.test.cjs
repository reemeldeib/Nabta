/* Isolated PostgreSQL/WASM only. Never reads remote config, credentials or browser sessions. */
'use strict';
const fs=require('node:fs');
const path=require('node:path');
const assert=require('node:assert/strict');
const root=path.resolve(__dirname,'../..');
const runtime=process.argv[2];
if(!runtime)throw new Error('Usage: node scripts/tests/reset_operational_data.test.cjs <local PGlite 0.3.14 package directory>');
const {PGlite}=require(path.resolve(runtime,'dist/index.cjs'));
const {btree_gist}=require(path.resolve(runtime,'dist/contrib/btree_gist.cjs'));
const read=name=>fs.readFileSync(path.join(root,name),'utf8');
const preview=read('scripts/preview_operational_reset.sql');
const reset=read('scripts/reset_operational_data.sql');
const validation=read('scripts/validate_operational_reset.sql');
const ops=['scan','zone_reading','application_plan','plan_item','mission','application_record','alert','task_checklist','tank_load'];
const actions=['schedule_scan','approve_scan','reject_scan','complete_task','ready_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','review_plan','approve_budget','reject_budget','create_mission','assign_items','load_tank','ready_mission','start_mission','step_mission','pause_mission','resume_mission','raise_alert','resolve_alert','finish_mission','cancel_mission','finish_plan'];
const nonops=['register_farm','create_block','create_zone','set_planting','end_planting'];
const ids={};
let db,passed=0;
function pass(label){passed++;process.stdout.write('PASS '+label+'\n');}
async function query(sql,args=[]){return (await db.query(sql,args)).rows;}
async function scalar(sql,args=[]){return Object.values((await query(sql,args))[0])[0];}
async function snapshot(){
  const sets=await db.exec(preview);
  const row=sets.flatMap(x=>x.rows).find(x=>x.manifest);
  assert.ok(row,'Preview must return the JSON manifest');return row.manifest;
}
function configured(m){return reset.replace("expected_farm_id='0'",`expected_farm_id='${m.farm.farm_id}'`)
  .replace('REPLACE_FROM_VERIFIED_BACKUP',m.snapshot_sha256).replace("backup_confirmed='NO'","backup_confirmed='YES_LOCAL_BACKUP_VERIFIED'");}
function configuredValidation(m){let sql=validation.replace("expected_farm_id='0'",`expected_farm_id='${m.farm.farm_id}'`);
  for(const key of ['preserved','schema','sequences'])sql=sql.replace(`expected_${key}_sha256='REPLACE_FROM_VERIFIED_BACKUP'`,`expected_${key}_sha256='${m[key+'_sha256']}'`);return sql;}
async function rejected(label,sql,pattern){
  let error;try{await db.exec(sql);}catch(e){error=e;}finally{await db.exec('ROLLBACK');}
  assert.ok(error,label+' should reject');assert.match(error.message,pattern);pass(label);
}
async function asActor(role,action,payload,key=crypto.randomUUID(),prefix='target'){
  await db.exec('BEGIN');
  try{
    await query("SELECT set_config('request.jwt.claim.sub',$1,true)",[ids[prefix+'_'+role]]);
    await db.exec('SET LOCAL ROLE authenticated');
    const value=await scalar('SELECT public.nabta_command($1,$2,$3::jsonb)',[action,key,JSON.stringify(payload)]);
    await db.exec('COMMIT');return value;
  }catch(error){await db.exec('ROLLBACK');throw error;}
}
async function seedFarm(prefix){
  const roles=['owner','manager','operator','executor'];
  for(const [i,role] of roles.entries()){
    ids[prefix+'_'+role]=`aaaaaaaa-0000-4000-${prefix==='target'?'8000':'9000'}-00000000000${i+1}`;
    await query('INSERT INTO auth.users(id,email,encrypted_password) VALUES($1,$2,$3)',[ids[prefix+'_'+role],`${prefix}-${role}@offline.nabta.invalid`,'synthetic-password-hash-'+prefix+'-'+role]);
  }
  let independent=read('supabase/seed.sql'),authenticated=read('supabase/seed_authenticated_demo.sql');
  if(prefix!=='target'){
    independent=independent.replaceAll('delta-farm-phase4','control-farm-reset-test').replaceAll('Delta Farm','Control Farm').replaceAll('DEMO-','CONTROL-');
    authenticated=authenticated.replaceAll('delta-farm-phase4','control-farm-reset-test').replaceAll('DEMO-','CONTROL-');
  }
  for(const role of roles)authenticated=authenticated.replace(new RegExp(role+"_email\\s+text\\s*:=\\s*'[^']*'"),`${role}_email text := '${prefix}-${role}@offline.nabta.invalid'`);
  await db.exec(independent);await db.exec(authenticated);
}
async function main(){
  db=new PGlite({extensions:{btree_gist}});await db.waitReady;
  await db.exec(`CREATE ROLE anon; CREATE ROLE authenticated; CREATE ROLE service_role BYPASSRLS;
    CREATE SCHEMA auth; CREATE TABLE auth.users(id uuid PRIMARY KEY,email text UNIQUE,encrypted_password text);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    GRANT USAGE ON SCHEMA auth TO anon,authenticated,service_role;`);
  await db.exec(read('supabase/migrations/20261210000100_initial_schema.sql'));
  await seedFarm('target');await seedFarm('control');
  await db.exec(read('supabase/migrations/20261210000200_authorization.sql'));
  await db.exec(read('supabase/migrations/20261210000300_backend_workflows.sql'));
  for(const prefix of ['target','control']){
    const farm=await scalar('SELECT farm_id FROM public.profiles WHERE user_id=$1',[ids[prefix+'_owner']]);
    // Every receipt category is deliberately represented, including the five retained actions.
    for(const action of actions.concat(nonops))await query(`INSERT INTO nabta_private.rpc_request(actor_id,request_key,farm_id,action,payload,response)
      VALUES($1,$2,$3,$4,'{}'::jsonb,'{"synthetic_receipt":true}'::jsonb)`,[ids[prefix+'_owner'],crypto.randomUUID(),farm,action]);
  }
  const farm=await scalar("SELECT farm_id FROM public.farm WHERE demo_key='delta-farm-phase4'");
  const drone=await scalar("SELECT machine_id FROM public.machine WHERE serial_no='DEMO-DRONE-001'");
  const oldScan=await asActor('operator','schedule_scan',{drone_id:drone,executor_id:ids.target_executor,scheduled_at:new Date(Date.now()+3600000).toISOString()});
  const oldApproveKey=crypto.randomUUID();await asActor('owner','approve_scan',{scan_id:oldScan.scan_id},oldApproveKey);
  const m=await snapshot();assert.equal(m.farm.farm_id,farm);
  for(const table of ops)assert.ok(m.delete_counts['public.'+table]>0,table+' fixture must contain history');
  assert.equal(m.delete_counts['nabta_private.rpc_request'],31);
  assert.equal(m.delete_rows.length,Object.values(m.delete_counts).reduce((a,b)=>a+b,0));
  pass('Read-only preview identifies all nine populated tables and all 29 operational receipt actions');
  assert.equal(JSON.stringify(m),JSON.stringify(await snapshot()));pass('Read-only preview is deterministic and makes no data/schema/sequence changes');
  assert.ok(!JSON.stringify(m).includes('synthetic-password-hash'));pass('Operational export contains no Auth password hashes or raw Auth rows');
  await rejected('Unedited reset refuses destructive execution',reset,/acknowledgement are required/);
  assert.deepEqual(await snapshot(),m);
  await rejected('Wrong farm ID refuses execution',configured(m).replace(`expected_farm_id='${farm}'`,"expected_farm_id='999999'"),/acknowledgement are required/);
  await rejected('Unverified local backup refuses execution',configured(m).replace('YES_LOCAL_BACKUP_VERIFIED','NO'),/acknowledgement are required/);
  await rejected('Incorrect reviewed fingerprint refuses execution',configured(m).replace(m.snapshot_sha256,'0'.repeat(64)),/differs from the reviewed backup/);
  // Alter farm identity inside a surrounding transaction; the guard must reject before writes.
  await rejected('Changed demonstration identity refuses execution',"BEGIN; UPDATE public.farm SET is_demo=false WHERE farm_id="+farm+';\n'+configured(m),/expected seeded identity/);
  await db.exec("CREATE TABLE public.unreviewed_dependency(scan_id bigint REFERENCES public.scan(scan_id) ON DELETE RESTRICT)");
  const dependency=await snapshot();await rejected('Unknown incoming foreign key refuses execution',configured(dependency),/outside the deletion set/);
  await db.exec('DROP TABLE public.unreviewed_dependency');
  await db.exec(`CREATE FUNCTION public.reset_test_hook() RETURNS trigger LANGUAGE plpgsql AS $$BEGIN RETURN OLD;END$$;
    CREATE TRIGGER unreviewed_hook BEFORE DELETE ON public.scan FOR EACH ROW EXECUTE FUNCTION public.reset_test_hook()`);
  const hooks=await snapshot();await rejected('Unexpected user trigger refuses execution',configured(hooks),/Unexpected, missing/);
  await db.exec('DROP TRIGGER unreviewed_hook ON public.scan; DROP FUNCTION public.reset_test_hook()');
  await db.exec('ALTER TABLE public.scan DISABLE TRIGGER preserve_history');
  const disabled=await snapshot();await rejected('Previously disabled history guard refuses execution',configured(disabled),/Unexpected, missing/);
  await db.exec('ALTER TABLE public.scan ENABLE TRIGGER preserve_history');
  await db.exec('ALTER TABLE public.scan DISABLE ROW LEVEL SECURITY');
  const noRls=await snapshot();await rejected('Previously disabled RLS refuses execution',configured(noRls),/Required RLS safeguards/);
  await db.exec('ALTER TABLE public.scan ENABLE ROW LEVEL SECURITY');
  await rejected('Unknown receipt action fails closed',`BEGIN; INSERT INTO nabta_private.rpc_request(actor_id,request_key,farm_id,action,payload,response)
    VALUES('${ids.target_owner}','${crypto.randomUUID()}',${farm},'future_unclassified_action','{}','{}');\n`+configured(m),/unclassified request receipt/);
  // Inject failure AFTER deletion and trigger restoration to exercise transaction atomicity.
  const fresh=await snapshot();
  await rejected('Late validation failure rolls back every deletion and trigger change',configured(fresh).replace('DO $validate$',"DO $injected$ BEGIN RAISE EXCEPTION 'injected validation failure'; END $injected$;\nDO $validate$"),/injected validation failure/);
  assert.deepEqual(await snapshot(),fresh);pass('Rollback restores exact operational rows, receipts, preserved data, safeguards and sequences');
  await rejected('Preservation validation detects and rolls back an unexpected preserved-row change',configured(fresh).replace('DO $validate$',"UPDATE public.machine SET model='unexpected preserved-row mutation';\nDO $validate$"),/Preserved data, other farms/);
  assert.deepEqual(await snapshot(),fresh);
  await rejected('Schema validation detects and rolls back an unrestored safeguard',configured(fresh).replace('DO $validate$',"ALTER TABLE public.scan DISABLE TRIGGER prevent_truncate;\nDO $validate$"),/Schema, triggers, constraints/);
  assert.deepEqual(await snapshot(),fresh);
  const guardFailure=configured(fresh).replace('ALTER TABLE public.scan ENABLE TRIGGER keep_scan_keys;',"DO $injected$ BEGIN RAISE EXCEPTION 'failure while guards suspended'; END $injected$;\nALTER TABLE public.scan ENABLE TRIGGER keep_scan_keys;");
  await rejected('Failure while scan guards are suspended rolls back their disabled state',guardFailure,/failure while guards suspended/);
  assert.deepEqual(await snapshot(),fresh);
  const result=await db.exec(configured(fresh));assert.ok(result.flatMap(x=>x.rows).some(x=>x.result?.startsWith('VALIDATED:')));
  const after=await snapshot();for(const count of Object.values(after.delete_counts))assert.equal(count,0);
  assert.deepEqual(after.preserved,fresh.preserved);assert.equal(after.schema_sha256,fresh.schema_sha256);assert.equal(after.sequences_sha256,fresh.sequences_sha256);
  pass('Reset deletes all target operations including follow-up/revision cycles and 31 operational receipts');
  pass('Every other-farm row, all 13 preserved tables, Auth passwords and five non-operational receipt kinds remain unchanged');
  pass('Functions, grants, RLS, policies, constraints, all trigger states and every identity sequence remain unchanged');
  const post=await db.exec(configuredValidation(fresh));assert.ok(post.flatMap(x=>x.rows).some(x=>x.result?.startsWith('PASS:')));pass('Standalone read-only post-reset validation matches the pre-reset backup');
  await rejected('Post-reset validation rejects an incorrect preservation fingerprint',configuredValidation(fresh).replace(fresh.preserved_sha256,'0'.repeat(64)),/differ from the pre-reset backup/);
  await rejected('Reusing the old reset acknowledgement cannot delete new/unreviewed data',configured(fresh),/differs from the reviewed backup/);
  await rejected('Freshly acknowledged empty state refuses an unnecessary second reset',configured(after),/unnecessary repeated reset/);
  const controlFarm=await scalar("SELECT farm_id FROM public.farm WHERE demo_key='control-farm-reset-test'");
  for(const table of ['scan','zone_reading','application_record','tank_load'])await rejected(table+' history deletion guard remains active',`DELETE FROM public.${table} WHERE farm_id=${controlFarm}`,/history cannot be DELETE/);
  await rejected('Submitted plan-item delete guard remains active',`DELETE FROM public.plan_item WHERE farm_id=${controlFarm} AND mission_id IS NOT NULL`,/Submitted items cannot be deleted/);
  await rejected('Anti-truncation guard remains active','TRUNCATE public.zone_reading',/history cannot be TRUNCATE/);
  await rejected('Request receipt immutability remains active',`DELETE FROM nabta_private.rpc_request WHERE farm_id=${controlFarm}`,/history cannot be DELETE/);
  await rejected('Append-only reading update guard remains active',`UPDATE public.zone_reading SET nitrogen_level=90 WHERE farm_id=${controlFarm}`,/history cannot be UPDATE/);
  await rejected('Application role cannot execute maintenance writes',"BEGIN; SET LOCAL ROLE authenticated; DELETE FROM public.scan",/permission denied/);
  let stale;try{await asActor('owner','approve_scan',{scan_id:oldScan.scan_id},oldApproveKey);}catch(e){stale=e;}
  assert.equal(stale?.code,'P0002');pass('Deleted approval receipt cannot return its obsolete cached response');
  const created=await asActor('operator','schedule_scan',{drone_id:drone,executor_id:ids.target_executor,scheduled_at:new Date(Date.now()+7200000).toISOString()});
  assert.ok(Number(created.scan_id)>Number(oldScan.scan_id));
  const approved=await asActor('owner','approve_scan',{scan_id:created.scan_id});assert.equal(approved.status,'preparing');
  pass('Fresh Operator schedule and Owner approval succeed using increasing IDs and reach preparing');
  process.stdout.write(`DONE: ${passed} isolated checks PASS; no remote connection or frontend changes.\n`);
}
main().catch(e=>{process.stderr.write((e.stack||String(e))+'\n');process.exitCode=1;}).finally(async()=>{if(db)await db.close();});
