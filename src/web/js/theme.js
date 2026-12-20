// Dark or light, before anything is drawn: the choice made in the menu, else dark.
{ let saved = null; try { saved = localStorage.getItem('crunchco-theme'); } catch {}
  document.body.classList.toggle('dark', saved !== 'light'); }
