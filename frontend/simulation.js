/* Timers request authenticated backend steps; they never generate readings or doses. */
window.NabtaSimulation = Object.freeze({
  create({ step, refresh, canContinue, onError, interval = 1800 }) {
    let timer = null, running = false, generation = 0;
    function stop() { generation++; clearTimeout(timer); timer = null; running = false; }
    async function tick(version) {
      if (version !== generation || !running) return;
      try {
        if (!canContinue()) { stop(); return; }
        await step(); await refresh();
        if (!canContinue()) { stop(); return; }
        if (version === generation) timer = setTimeout(() => tick(version), interval);
      } catch (error) { stop(); onError(error); }
    }
    return Object.freeze({ start() { if (running) return; running = true; tick(++generation); }, stop, isRunning: () => running });
  }
});