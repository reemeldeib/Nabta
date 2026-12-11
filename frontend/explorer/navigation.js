(() => {
  const update=()=>{
    const ar=window.NabtaI18n?.language==='ar';
    document.querySelectorAll('[data-surface]').forEach(a=>{a.textContent=({app:ar?'التطبيق':'Application',backend:ar?'واجهة البرمجة':'Backend API',database:ar?'قاعدة البيانات':'Database'})[a.dataset.surface];});
  };
  update();document.addEventListener('click',e=>{if(e.target.closest('[data-a="language"]'))queueMicrotask(update);});
  window.addEventListener('nabta:language',update);
})();
