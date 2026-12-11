/* Public configuration. Database authorization remains enforced by PostgreSQL. */
(() => {
  'use strict';
  const config = Object.freeze({
    url: 'https://xinqoenwhjihvdwzflxx.supabase.co',
    publishableKey: 'sb_publishable_rVjg4VMfv353UhjzflAlHw_23SEH1L6', sdkVersion: '2.120.0'
  });
  let client;
  function getClient() {
    if (client) return client;
    if (!window.supabase?.createClient) throw new Error('The authentication client could not load. Reload the page.');
    let tabId;
    try {
      tabId = sessionStorage.getItem('nabta.tab.v1');
      if (!tabId) {
        tabId = Array.from(crypto.getRandomValues(new Uint8Array(16)), x => x.toString(16).padStart(2, '0')).join('');
        sessionStorage.setItem('nabta.tab.v1', tabId);
      }
    } catch { throw new Error('Allow session storage for this site to sign in securely.'); }
    client = window.supabase.createClient(config.url, config.publishableKey, {
      auth: { storage: sessionStorage, storageKey: `nabta.auth.${tabId}`,
        persistSession: true, autoRefreshToken: true, detectSessionInUrl: false },
      global: { fetch: async (url, options = {}) => {
        const controller = new AbortController(), upstream = options.signal;
        const abort = () => controller.abort();
        if (upstream?.aborted) abort(); else upstream?.addEventListener('abort', abort, { once: true });
        const timeout = setTimeout(abort, 30000);
        try { return await fetch(url, { ...options, signal: controller.signal }); }
        finally { clearTimeout(timeout); upstream?.removeEventListener('abort', abort); }
      } }
    });
    return client;
  }
  window.NabtaClient = Object.freeze({ config, getClient });
})();
