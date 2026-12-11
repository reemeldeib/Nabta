(() => {
  'use strict';
  function create(client) {
    function authError(error) {
      const credential = ['invalid_credentials','email_not_confirmed','user_banned'].includes(error?.code) || error?.status === 400;
      return new Error(credential ? 'The email/password is incorrect, or this account cannot sign in. Check your details.'
        : 'Sign-in could not be verified. Check your connection and try again.');
    }
    return Object.freeze({
      async restore() {
        const { data, error } = await client.auth.getSession();
        if (error) throw authError(error);
        if (!data.session) return null;
        const verified = await client.auth.getUser();
        if (verified.error) throw authError(verified.error);
        if (verified.data.user?.id !== data.session.user?.id) throw new Error('The session could not be verified. Sign in again.');
        return data.session;
      },
      async login(email, password) {
        const { data, error } = await client.auth.signInWithPassword({ email: email.trim(), password });
        if (error || !data.session) throw authError(error);
        return data.session;
      },
      async logout() {
        const { error } = await client.auth.signOut({ scope: 'local' });
        if (error) throw new Error('Signed out locally. Server sign-out could not be confirmed; check the connection.');
      },
      listen(callback) {
        return client.auth.onAuthStateChange((event, session) => {
          if (event !== 'INITIAL_SESSION') setTimeout(() => callback(event, session), 0);
        }).data.subscription;
      }
    });
  }
  window.NabtaAuth = Object.freeze({ create });
})();
