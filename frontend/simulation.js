/* Drone and robot demo engine. No network, hardware or database integration.
 * app.js owns state. Always use getState(): restarting replaces that object.
 */
window.NabtaSimulation = {
  create({ getState, render, toast, itemKg, planCost, clone, kg, tankCapacity }) {
    let timer, scanTimer;

    function buildChunks() {
      const S = getState(), by = {}, chunks = [];
      S.plan.forEach(it => by[it.n] = (by[it.n] || 0) + itemKg(it));
      for (const n in by) {
        let left = by[n];
        while (left > 0.01) {
          chunks.push({ n, kg: Math.min(tankCapacity, left) });
          left -= tankCapacity;
        }
      }
      S.chunks = chunks;
      S.ci = 0;
    }

    function startScan() {
      const S = getState();
      S.scanning = true;
      S.scanP = 0;
      clearInterval(scanTimer);
      scanTimer = setInterval(() => {
        const S = getState();
        S.scanP = Math.min(100, S.scanP + 5);
        if (S.scanP >= 100) {
          clearInterval(scanTimer);
          S.scanning = false;
          if (S.stage === 4) {
            S.stage = 5;
            S.scr.op = 'map';
            toast('Map ready — each zone compared with its crop target');
          } else if (S.stage === 12) {
            S.prev = S.lv;
            S.lv = S.next;
            S.next = null;
            S.stage = 13;
            S.cmp = S.plan[0] ? S.plan[0].n : 'N';
            toast('Follow-up scan done — before vs after ready');
          }
        }
        render.keep = true;
        render();
      }, 90);
    }

    function rescan() {
      const S = getState();
      S.next = clone(S.lv);
      S.plan.forEach((it, i) => {
        const planned = itemKg(it), applied = S.run.applied[i] || 0;
        S.next[it.n][it.z] = applied >= planned * 0.99 ? 0 : 1;
      });
      S.stage = 12;
      S.scr.op = 'scan';
      startScan();
    }

    function resetRun() {
      const S = getState();
      clearInterval(timer);
      S.run = null;
      S.loads = [];
      S.ticks = { bat: false, move: false, clean: false };
      S.chunks = [];
      S.ci = 0;
      S.tank = { n: '', kg: 0 };
      S.clogArm = false;
      S.note = '';
    }

    function loadTank() {
      const S = getState(), chunk = S.chunks[S.stage === 8 ? 0 : S.ci];
      S.tank = { n: chunk.n, kg: chunk.kg };
      S.loads.push({ n: chunk.n, kg: chunk.kg,
        time: new Date().toLocaleTimeString('en-GB', { hour: '2-digit', minute: '2-digit' }) });
      if (S.run && S.run.wait === 'refill') {
        S.run.wait = null;
        toast('Refilled — robot continues');
      } else {
        S.scr.exec = 'today';
        toast('Logged: Ahmed loaded ' + kg(chunk.kg));
      }
    }

    function startRun() {
      const S = getState();
      S.stage = 10;
      S.run = { i: 0, applied: [], wait: null,
        step: S.plan.reduce((sum, it) => sum + itemKg(it), 0) / 90 };
      clearInterval(timer);
      timer = setInterval(tick, 120);
    }

    function tick() {
      const S = getState(), r = S.run;
      if (!r || r.wait || S.stage !== 10) return;
      const it = S.plan[r.i];
      if (!it) { finish(); return; }
      const planned = r.cap && r.cap[r.i] ? r.cap[r.i] : itemKg(it);
      if (S.tank.kg <= 0.01 || S.tank.n !== it.n) {
        S.ci++;
        if (S.ci < S.chunks.length) {
          r.wait = 'refill';
          toast('Tank empty — Ahmed has been asked to refill');
          render.keep = true;
          render();
          return;
        }
        r.i++;
        render.keep = true;
        render();
        return;
      }
      if (S.clogArm && r.i === 1 && !r.clogDone && (r.applied[1] || 0) >= planned * 0.6) {
        r.wait = 'clog';
        r.clogZone = it.z;
        r.clogDone = true;
        r.cap = { 1: planned * 0.9 };
        toast('Flow 40% under target in zone ' + it.z + ' — Ahmed notified');
        render.keep = true;
        render();
        return;
      }
      const step = Math.min(r.step, planned - (r.applied[r.i] || 0), S.tank.kg);
      r.applied[r.i] = (r.applied[r.i] || 0) + step;
      S.tank.kg -= step;
      if (r.applied[r.i] >= planned - 0.01) r.i++;
      if (r.i >= S.plan.length) finish();
      render.keep = true;
      render();
    }

    function fixClog() {
      getState().run.wait = null;
      toast('Nozzle cleared — robot restarted');
    }

    function finish() {
      const S = getState();
      if (S.stage !== 10) return;
      S.stage = 11;
      clearInterval(timer);
      S.saved += planCost().save;
      toast('Mission complete — report ready');
      S.skill = Math.min(5, S.skill + 1);
    }

    function stop() {
      clearInterval(timer);
      clearInterval(scanTimer);
    }

    return { buildChunks, startScan, rescan, resetRun, loadTank, startRun, fixClog, finish, stop };
  }
};
