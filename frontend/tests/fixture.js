/* Test-only Auth double backed by the REAL local Phase 6 SQL. Never loaded by index.html. */
export async function createFixture(log) {
  let modules;
  try {
    modules=await Promise.all([import('/__runtime/dist/index.js'),import('/__runtime/dist/contrib/btree_gist.js')]);
  } catch {
    modules=await Promise.all([import('https://cdn.jsdelivr.net/npm/@electric-sql/pglite@0.3.14/dist/index.js'),import('https://cdn.jsdelivr.net/npm/@electric-sql/pglite@0.3.14/dist/contrib/btree_gist.js')]);
  }
  const db=new modules[0].PGlite({extensions:{btree_gist:modules[1].btree_gist}});await db.waitReady;
  await db.exec(`CREATE ROLE anon;CREATE ROLE authenticated;CREATE ROLE service_role BYPASSRLS;
    CREATE SCHEMA auth;CREATE TABLE auth.users(id uuid PRIMARY KEY,email text UNIQUE);
    CREATE FUNCTION auth.uid() RETURNS uuid LANGUAGE sql STABLE AS $$SELECT nullif(current_setting('request.jwt.claim.sub',true),'')::uuid$$;
    GRANT USAGE ON SCHEMA auth TO anon,authenticated,service_role;`);
  const roles=['owner','manager','operator','executor','newowner'], ids={};
  for(const [i,role] of roles.entries()){
    ids[role]=`aaaaaaaa-0000-4000-8000-00000000000${i+1}`;
    await db.query('INSERT INTO auth.users(id,email) VALUES($1,$2)',[ids[role],`${role}@offline.nabta.invalid`]);
  }
  for(const name of ['initial','seed','auth-seed','authorization','workflows']){
    const response=await fetch(`/__fixtures/${name}.sql`);if(!response.ok)throw new Error('Start serve-frontend.ps1 with -Tests to load SQL fixtures.');
    let sql=await response.text();
    if(name==='auth-seed')for(const role of roles)sql=sql.replace(new RegExp(role+"_email\\s+text\\s*:=\\s*'[^']*'"),`${role}_email text := '${role}@offline.nabta.invalid'`);
    await db.exec(sql);log(`Loaded isolated SQL: ${name}`);
  }
  await db.query("INSERT INTO public.profiles(user_id,full_name,role) VALUES($1,'Offline pending Owner','owner')",[ids.newowner]);
  let queue=Promise.resolve();
  const serialized=task=>{const next=queue.then(task,task);queue=next.catch(()=>{});return next;};
  const query=(sql,args=[])=>serialized(()=>db.query(sql,args));
  const sessions={},listeners={},offline={},drops={},calls=[],errors=[],requests={auth:0,rpc:0,table:0};
  async function asUser(user,sql,args){
    return serialized(async()=>{
      try{
        await db.exec('BEGIN');
        await db.query("SELECT set_config('request.jwt.claim.sub',$1,true),set_config('request.jwt.claims',$2,true)",[user,JSON.stringify({sub:user,role:'authenticated'})]);
        await db.exec('SET LOCAL ROLE authenticated');
        const result=await db.query(sql,args);await db.exec('COMMIT');return result;
      }catch(error){await db.exec('ROLLBACK');throw error;}
    });
  }
  function client(name){
    listeners[name]=new Set();
    const emit=(event,value)=>listeners[name].forEach(fn=>fn(event,value));
    return {
      auth:{
        async getSession(){requests.auth++;return {data:{session:sessions[name]||null},error:null};},
        async getUser(){requests.auth++;return sessions[name]?{data:{user:sessions[name].user},error:null}:{data:{user:null},error:{code:'session_not_found',status:401}};},
        async signInWithPassword({email,password}){
          requests.auth++;
          const role=roles.find(x=>email===`${x}@offline.nabta.invalid`);
          if(!role||password!=='offline-only')return {data:{session:null},error:{code:'invalid_credentials',status:400}};
          sessions[name]={user:{id:ids[role],email}};emit('SIGNED_IN',sessions[name]);return {data:{session:sessions[name]},error:null};
        },
        async signOut({scope}){requests.auth++;if(scope!=='local')throw new Error('Expected local sign-out');sessions[name]=null;emit('SIGNED_OUT',null);return {error:null};},
        onAuthStateChange(fn){listeners[name].add(fn);return {data:{subscription:{unsubscribe(){listeners[name].delete(fn);}}}};}
      },
      async rpc(fn,args){
        requests.rpc++;
        const user=sessions[name]?.user.id;
        if(!user)return {data:null,error:{code:'28000'},status:401};
        if(offline[name])return {data:null,error:{message:'offline test'},status:0};
        try{
          const signatures={nabta_context:['SELECT public.nabta_context() AS data',[]],
            nabta_read:['SELECT public.nabta_read($1,$2::bigint) AS data',[args.p_resource,args.p_id]],
            nabta_command:['SELECT public.nabta_command($1,$2::uuid,$3::jsonb) AS data',[args.p_action,args.p_request_key,JSON.stringify(args.p_payload)]],
            nabta_payback:['SELECT public.nabta_payback($1::numeric,$2::numeric,$3::integer,$4) AS data',[args.p_spend_per_feddan,args.p_saving_pct,args.p_workers,args.p_model]]};
          if(!signatures[fn])throw new Error('Unexpected RPC');
          if(fn==='nabta_command')calls.push({name,action:args.p_action,key:args.p_request_key,payload:JSON.stringify(args.p_payload)});
          const [sql,params]=signatures[fn],result=await asUser(user,sql,params);
          if(fn==='nabta_command'&&drops[args.p_action]>0){drops[args.p_action]--;return {data:null,error:{message:'lost response'},status:0};}
          return {data:result.rows[0].data,error:null,status:200};
        }catch(error){errors.push({fn,action:args.p_action,code:error.code,message:error.message});return {data:null,error:{code:error.code||'XX000',message:'isolated SQL rejected request'},status:error.code==='42501'?403:error.code==='28000'?401:400};}
      },
      from(table){
        if(table!=='task_checklist')throw new Error('Unexpected direct table');
        const filters=[];let columns='';let limit=300;
        const builder={select(value){columns=value;return builder;},eq(k,v){filters.push([k,v]);return builder;},order(){return builder;},limit(value){limit=value;return builder;},
          async then(resolve,reject){
            requests.table++;
            try{
              if(!/^[a-z_,]+$/.test(columns)||filters.some(([k])=>!['farm_id','assigned_to'].includes(k)))throw new Error('Unsafe test query');
              const sql=`SELECT ${columns} FROM public.task_checklist WHERE ${filters.map(([k],i)=>`${k}=$${i+1}`).join(' AND ')} ORDER BY task_id DESC LIMIT ${Number(limit)}`;
              const data=(await asUser(sessions[name].user.id,sql,filters.map(([,v])=>v))).rows;resolve({data,error:null,status:200});
            }catch(error){if(reject)reject(error);else resolve({data:null,error:{code:error.code},status:400});}
          }};return builder;
      }
    };
  }
  return {db,query,client,ids,sessions,offline,drops,calls,errors,requests,asUser};
}
