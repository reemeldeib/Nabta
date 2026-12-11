/* Fixed read-only transport. Database grants/RLS remain the authorization boundary. */
(() => {
  'use strict';
  const S=window.NabtaSchema,roles=['owner','manager','operator','executor'];
  const allowed={nabta_context:[],nabta_read:['p_resource','p_id'],nabta_payback:['p_spend_per_feddan','p_saving_pct','p_workers','p_model']};
  const failure=(message,code='22023')=>Object.assign(new Error(message),{code});
  function validate(name,args){
    if(!Object.hasOwn(allowed,name))throw failure('Mutation execution is disabled in this explorer.','42501');
    if(!args||Array.isArray(args)||typeof args!=='object'||Object.keys(args).some(k=>!allowed[name].includes(k)))throw failure('Check request parameter names and values.');
    if(name==='nabta_read'){
      const resource=S.resources.find(r=>r.name===args.p_resource);
      if(!resource)throw failure('Choose a documented read resource.');
      if(resource.id&&!/^[1-9][0-9]*$/.test(String(args.p_id??'')))throw failure('Enter a positive record ID from your authorized records.');
      if(args.p_id!=null&&!/^[1-9][0-9]*$/.test(String(args.p_id)))throw failure('Enter a positive record ID from your authorized records.');
    }
    if(name==='nabta_payback'){
      for(const [key,max] of [['p_spend_per_feddan',1000000],['p_saving_pct',100],['p_workers',1000]])if(args[key]!==undefined&&
        (typeof args[key]!=='number'||!Number.isFinite(args[key])||args[key]<0||args[key]>max||(key==='p_workers'&&!Number.isInteger(args[key]))))throw failure('Check the projection limits.');
      if(args.p_model!==undefined&&!['lease_to_own','operating_lease'].includes(args.p_model))throw failure('Choose a documented contract model.');
    }
  }
  function create(client){
    const readError=(raw,status)=>{
      const error=window.NabtaApi.normalize(raw,status);
      if(error.uncertain)error.message='Connection unavailable. Try again after reconnecting.';
      return error;
    };
    async function execute(name,args={}){
      validate(name,args);const start=performance.now();
      let result;try{result=await client.rpc(name,args);}catch{throw failure('Connection unavailable. Try again after reconnecting.','NETWORK');}
      const duration=Math.round(performance.now()-start);
      if(result.error){const error=readError(result.error,result.status);error.status=result.status||0;error.duration=duration;throw error;}
      return {data:result.data,status:result.status||200,duration,request:{rpc:name,parameters:args}};
    }
    async function context(){
      const result=await execute('nabta_context');
      if(!result.data?.profile?.is_active||!roles.includes(result.data.profile.role))throw failure('An active provisioned Nabta account is required.','42501');
      return result;
    }
    async function records(table,options={}){
      const meta=S.tables.find(t=>t.name===table&&t.records);
      if(!meta)throw failure('Live records are not enabled for this table.','42501');
      const {page=0,size=10,sort=meta.primary[0],ascending=false,column='',value=''}=options;
      if(!Number.isInteger(page)||page<0||page>100000||![10,25,50].includes(size)||!meta.projection.includes(sort)||
        (column&&!meta.projection.includes(column))||String(value).length>200)throw failure('Check record filters and pagination.');
      const actor=(await context()).data.profile;
      if(actor.farm_id==null)throw failure('Farm onboarding is required before browsing records.','42501');
      const start=performance.now();
      let query=client.from(table).select(meta.projection.join(','),{count:'exact'}).eq('farm_id',actor.farm_id);
      if(column&&String(value)!==''){
        const type=meta.columns.find(c=>c.name===column).type;
        if(/character|text/.test(type))query=query.ilike(column,'%'+String(value).replace(/[\\%_]/g,'\\$&')+'%');
        else query=query.eq(column,String(value));
      }
      query=query.order(sort,{ascending});if(sort!==meta.primary[0])query=query.order(meta.primary[0],{ascending:true});
      let result;try{result=await query.range(page*size,page*size+size-1);}catch{throw failure('Connection unavailable. Try again after reconnecting.','NETWORK');}
      if(result.error){const error=readError(result.error,result.status);error.status=result.status||0;throw error;}
      return {data:result.data||[],count:result.count,status:result.status||200,duration:Math.round(performance.now()-start),
        request:{table,columns:meta.projection,filters:{farm_id:actor.farm_id,column,value},page,size,sort,ascending}};
    }
    return Object.freeze({execute,context,records});
  }
  window.NabtaExplorerTransport=Object.freeze({create,validate});
})();
