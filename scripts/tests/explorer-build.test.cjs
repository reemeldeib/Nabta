'use strict';
const fs=require('node:fs'),path=require('node:path'),vm=require('node:vm'),assert=require('node:assert/strict'),crypto=require('node:crypto');
const root=path.resolve(__dirname,'../..'),base=process.argv[2]||'http://localhost:8004';
let checks=0;const pass=label=>{checks++;process.stdout.write('PASS '+label+'\n');};
async function main(){
  const box={window:{},performance};
  vm.runInNewContext(fs.readFileSync(path.join(root,'frontend/explorer/schema.js'),'utf8'),box);
  const schema=box.window.NabtaSchema;
  for(const s of schema.sources){
    const source=fs.readFileSync(path.join(root,s.file),'utf8').replace(/\r\n/g,'\n');
    for(const encoding of [source,source.replace(/\n/g,'\r\n')])assert.equal(crypto.createHash('sha256').update(encoding.replace(/\r\n/g,'\n')).digest('hex'),s.sha256);
  }
  pass('Schema source fingerprints match migrations/API docs under both LF and CRLF checkouts');
  assert.equal(schema.tables.length,schema.stats.tables);assert.equal(schema.tables.reduce((n,t)=>n+t.columns.length,0),schema.stats.columns);pass('Published schema statistics agree with generated entity metadata');
  assert.ok(schema.tables.every(t=>t.rls));assert.equal(schema.tables.filter(t=>t.records).length,9);pass('All documented public tables have RLS and only nine have live browsing');
  assert.ok(!schema.tables.some(t=>['users','rpc_request'].includes(t.name)));pass('Auth and private receipt schemas have no browsing entries');
  assert.ok(!schema.tables.find(t=>t.name==='application_plan').projection.includes('estimated_cost'));
  assert.ok(!schema.tables.find(t=>t.name==='plan_item').projection.includes('unit_price_snapshot'));pass('Sensitive finance columns are excluded from table projections');
  vm.runInNewContext(fs.readFileSync(path.join(root,'frontend/explorer/transport.js'),'utf8'),box);
  let requests=0;const transport=box.window.NabtaExplorerTransport.create({rpc(){requests++;throw new Error('Should not call network');}});
  for(const [name,args] of [['nabta_command',{p_action:'step_scan'}],['any_sql',{query:'SELECT * FROM auth.users'}],['nabta_context',{role:'owner'}],['nabta_read',{p_resource:'rpc_request'}],['nabta_read',{p_resource:'plan',p_id:'1; DROP TABLE scan'}],['nabta_payback',{p_workers:-1}]]){
    await assert.rejects(()=>transport.execute(name,args));
  }
  assert.equal(requests,0);pass('Mutation, arbitrary SQL, role injection, private resource and malformed ID inputs never reach transport');
  await assert.rejects(()=>transport.records('profiles'));await assert.rejects(()=>transport.records('scan',{sort:'encrypted_password'}));assert.equal(requests,0);pass('Unapproved datasets and protected sort columns are rejected before requests');
  const files=[];function walk(dir){for(const f of fs.readdirSync(dir,{withFileTypes:true})){const p=path.join(dir,f.name);if(f.isDirectory())walk(p);else files.push(path.relative(path.join(root,'dist'),p).replaceAll('\\','/'));}}walk(path.join(root,'dist'));
  assert.ok(files.every(f=>!/(^tests\/|^scripts\/|^supabase\/|^docs\/|\.sql$|\.env|\.dump$)/.test(f)));pass('Production output excludes test fixtures, SQL, admin scripts, docs, backups and environment files');
  for(const route of ['/','/backend/','/database/']){
    const response=await fetch(base+route);assert.equal(response.status,200);const html=await response.text();
    const urls=[...html.matchAll(/(?:src|href)="([^"]+)"/g)].map(m=>m[1]).filter(u=>!u.startsWith('http')&&!u.startsWith('#'));
    for(const url of urls){const asset=await fetch(new URL(url,base+route));assert.equal(asset.status,200,'Asset '+url+' at '+route);await asset.arrayBuffer();}
    assert.equal(response.headers.get('x-frame-options'),'DENY');assert.ok(response.headers.get('content-security-policy')?.includes("script-src 'self'"));pass('Production route, relative assets, navigation and security headers: '+route);
  }
  for(const route of ['/tests/index.html','/__fixtures/initial.sql','/supabase/migrations/20261210000300_backend_workflows.sql','/scripts/reset_operational_data.sql']){
    const response=await fetch(base+route);assert.ok([403,404].includes(response.status));await response.arrayBuffer();
  }
  pass('Production server refuses test/SQL/admin routes');
  const config=JSON.parse(fs.readFileSync(path.join(root,'vercel.json'),'utf8'));assert.equal(config.outputDirectory,'dist');assert.equal(config.buildCommand,'node scripts/build-explorers.cjs');assert.equal(config.trailingSlash,true);pass('Vercel configuration selects the tested static build and directory routes');
  process.stdout.write(`DONE: ${checks} build/transport/HTTP checks PASS. Hosted Vercel deployment is not tested.\n`);
}
main().catch(e=>{process.stderr.write(e.stack+'\n');process.exitCode=1;});
