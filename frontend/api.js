/* Four reviewed RPCs; no direct writes or privileged credentials. */
(() => {
  'use strict';
  const commands = {
    owner: ['register_farm','create_block','create_zone','approve_scan','reject_scan','approve_budget','reject_budget'],
    manager: ['set_planting','end_planting','review_plan'],
    operator: ['schedule_scan','launch_scan','step_scan','create_plan','revise_plan','add_plan_item','update_plan_item','remove_plan_item','submit_plan','create_mission','assign_items','start_mission','step_mission','pause_mission','resume_mission','raise_alert','finish_mission','cancel_mission','finish_plan'],
    executor: ['complete_task','ready_scan','load_tank','ready_mission','resolve_alert']
  };
  const sharedReads = ['farm','team','catalog','scans','plans','plan','missions','mission','fleet'];
  const reads = {
    owner: [...sharedReads,'map','report','comparison','touchups','contracts','payments','maintenance'],
    manager: [...sharedReads,'map','report','comparison','touchups','maintenance'],
    operator: [...sharedReads,'map','report','comparison','touchups','maintenance'], executor: sharedReads
  };
  class ApiError extends Error {
    constructor(message, code = '', uncertain = false) { super(message); this.name = 'NabtaApiError'; this.code = code; this.uncertain = uncertain; }
  }
  function normalize(error, status = 0) {
    if (error instanceof ApiError) return error;
    const code = String(error?.code || ''), uncertain = (!code && (!status || status >= 500)) || status >= 500 || ['40001','40P01'].includes(code);
    let message = 'The request could not be completed. Refresh and try again.';
    if (uncertain) message = 'Connection interrupted. The result may already be saved. Retry the same request below.';
    else if (status === 401 || code === '28000' || code === 'PGRST301') message = 'Your session expired. Sign in again to continue.';
    else if (code === '42501') message = 'Your active account, role or assignment does not allow this action.';
    else if (code === 'P0002') message = 'This record is no longer available to your account. Refresh first.';
    else if (['22023','22P02','22007','22008','22003'].includes(code)) message = 'Check the fields, dates and numeric limits before submitting.';
    else if (code === '23514') message = 'Check approvals, crop stage, preparation and product/loading limits. Refresh before continuing.';
    else if (['23505','23P01'].includes(code)) message = 'These details conflict with an existing record or equipment assignment. Refresh first.';
    else if (code === '23503') message = 'A related record is missing or belongs to a different farm. Refresh first.';
    return new ApiError(message, status === 401 ? '28000' : code, uncertain);
  }
  const canonical = value => JSON.stringify(value, function(key, val) {
    return val && !Array.isArray(val) && typeof val === 'object'
      ? Object.keys(val).sort().reduce((acc, name) => { acc[name] = val[name]; return acc; }, {}) : val;
  });
  function uuid() {
    if (crypto.randomUUID) return crypto.randomUUID();
    const b = crypto.getRandomValues(new Uint8Array(16)); b[6] = (b[6] & 15) | 64; b[8] = (b[8] & 63) | 128;
    return Array.from(b, (x, i) => ([4,6,8,10].includes(i) ? '-' : '') + x.toString(16).padStart(2, '0')).join('');
  }
  function create(client, storage = sessionStorage) {
    let context = null, active = null, contextEpoch = 0, activeActor = null, activeSignature = '';
    const signature = request => request.p_action + ':' + canonical(request.p_payload);
    const key = () => `nabta.pending.v1.${context?.profile.user_id}`;
    const actor = () => {
      if (!context?.profile.is_active || !commands[context.profile.role]) throw new ApiError('An active Nabta profile is required.', '42501');
      return context.profile;
    };
    const pending = () => {
      if (!context) return null;
      try {
        const raw = storage.getItem(key());
        if (!raw) return null;
        const p = JSON.parse(raw);
        if (p.actor !== context.profile.user_id || !p.request?.p_request_key || !p.request?.p_action || !p.request?.p_payload) throw new Error();
        return p;
      } catch { throw new ApiError('The pending request could not be read. Keep this tab open and contact the administrator.'); }
    };
    async function rpc(name, args) {
      try {
        const result = await client.rpc(name, args);
        if (result.error) throw normalize(result.error, result.status);
        return result.data;
      } catch (error) { throw normalize(error); }
    }
    async function transmit(entry) {
      actor();
      const onboardingReplay = entry.request.p_action === 'register_farm' && entry.farm == null;
      if (entry.actor !== context.profile.user_id || (!onboardingReplay && String(entry.farm ?? '') !== String(context.profile.farm_id ?? ''))) {
        throw new ApiError('Sign in to the original account and farm to retry this request.', '42501');
      }
      const receiptKey = `nabta.pending.v1.${entry.actor}`;
      for (let attempt = 0; attempt < 2; attempt++) {
        if (context?.profile.user_id !== entry.actor) throw new ApiError('Sign in to the original account before retrying.', '28000');
        try {
          const result = await rpc('nabta_command', entry.request);
          storage.removeItem(receiptKey);
          return result;
        } catch (raw) {
          const error = entry.request.p_action === 'approve_scan' && raw.code === '23505'
            ? new ApiError('This drone is already preparing or running another scan. Complete that scan, then refresh and approve this request.','23505')
            : normalize(raw);
          if (!error.uncertain && error.code !== '28000') storage.removeItem(receiptKey);
          if (!error.uncertain || attempt === 1) throw error;
          await new Promise(resolve => setTimeout(resolve, 350));
        }
      }
    }
    function execute(entry) {
      if (active) return activeActor === entry.actor && activeSignature === signature(entry.request) ? active : Promise.reject(new ApiError('Wait for the previous request to finish.'));
      activeActor = entry.actor;
      activeSignature = signature(entry.request);
      active = transmit(entry).finally(() => { active = null; activeActor = null; activeSignature = ''; });
      return active;
    }
    return Object.freeze({
      async context() {
        const version = contextEpoch;
        const result = await rpc('nabta_context', {});
        if (version !== contextEpoch) throw new ApiError('The session changed. Sign in again.', '28000');
        if (!result?.profile?.is_active || !commands[result.profile.role]) throw new ApiError('Your Nabta profile is inactive or has not been provisioned.', '42501');
        context = result; return result;
      },
      clear() { contextEpoch++; context = null; }, pending,
      async read(resource, id = null) {
        const p = actor();
        if (!reads[p.role].includes(resource)) throw new ApiError('This page is not available to your role.', '42501');
        return rpc('nabta_read', { p_resource: resource, p_id: id });
      },
      async payback(values) {
        if (actor().role !== 'owner') throw new ApiError('Financial projections are Owner-only.', '42501');
        return rpc('nabta_payback', values);
      },
      async tasks() {
        const p = actor();
        if (p.role !== 'executor') throw new ApiError('This task view is for assigned Executors.', '42501');
        try {
          const result = await client.from('task_checklist')
            .select('task_id,farm_id,scan_id,mission_id,assigned_to,task_type,task_description,sequence_no,status,task_phase,is_required,completed_at,completed_by,created_at')
            .eq('farm_id',p.farm_id).eq('assigned_to',p.user_id).order('task_id',{ascending:false}).limit(300);
          if (result.error) throw normalize(result.error,result.status);
          return result.data;
        } catch (error) { throw normalize(error); }
      },
      command(action, payload = {}) {
        const p = actor();
        if (!commands[p.role].includes(action)) return Promise.reject(new ApiError('This action is not available to your role.', '42501'));
        if (active) return activeActor === p.user_id && activeSignature === signature({p_action:action,p_payload:payload})
          ? active : Promise.reject(new ApiError('Another operation is being saved. Wait for it to finish.'));
        if (pending()) return Promise.reject(new ApiError('Resolve the previous request with Retry before starting another operation.'));
        const entry = { actor: p.user_id, farm: p.farm_id, request: {
          p_action: action, p_request_key: uuid(), p_payload: JSON.parse(canonical(payload))
        } };
        try { storage.setItem(key(), JSON.stringify(entry)); }
        catch { return Promise.reject(new ApiError('Allow session storage before sending changes. Nothing was submitted.')); }
        return execute(entry);
      },
      retry() {
        const entry = pending();
        if (!entry) return Promise.reject(new ApiError('There is no pending request to retry.'));
        return execute(entry);
      }
    });
  }
  window.NabtaApi = Object.freeze({ create, normalize, ApiError, canonical, commands, reads });
})();
