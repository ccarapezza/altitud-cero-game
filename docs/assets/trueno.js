// Prueba de gestos de la ficha. No reproduce tiempos ni mecanismos del avión.
(() => {
  const sheet = document.querySelector('#ensayo');
  const plane = sheet.querySelector('#skyhawk');
  const release = sheet.querySelector('#release');
  const reload = sheet.querySelector('#reload');
  const burst = sheet.querySelector('#burst');
  const sound = sheet.querySelector('#sound');
  const cannon = sheet.querySelector('#cannon');
  const status = sheet.querySelector('#announce');
  const angles = sheet.querySelectorAll('[data-angle]');
  const views = { frente: 'de frente', perfil: 'de perfil' };
  let loaded = true;
  let source = null;

  function render() {
    const view = sheet.dataset.view;
    const state = loaded ? 'carga' : 'vacio';
    plane.src = 'estudio/trueno-' + view + '-' + state + '.webp';
    const detail = loaded ? 'Tres bombas en el soporte central.' : 'El soporte central quedó vacío.';
    plane.alt = 'A-4B ' + views[view] + '. ' + detail + ' Dos cañones en total y un depósito bajo cada ala.';
    sheet.classList.toggle('empty', !loaded);
    sheet.querySelector('#load-state').textContent = loaded ? '3 a bordo' : 'Sin bombas';
    release.disabled = !loaded;
    reload.disabled = loaded;
    angles.forEach(button => button.setAttribute('aria-pressed', button.dataset.angle === view));
  }

  function setLoad(value) {
    if (loaded === value) return;
    loaded = value;
    const moveFocus = document.activeElement === (loaded ? reload : release);
    render();
    if (moveFocus) (loaded ? release : reload).focus({ preventScroll: true });
    status.textContent = loaded ? 'Se repusieron las tres bombas.' : 'Carga liberada. Los dos depósitos siguen a bordo.';
  }

  function play() {
    if (!sound.checked || !source) return;
    cannon.volume = .32;
    cannon.play().catch(error => {
      if (error.name !== 'AbortError' && sound.checked) {
        sound.checked = false;
        status.textContent = 'No se pudo reproducir el sonido. La prueba visual sigue activa.';
      }
    });
  }

  function fire(input) {
    if (source) return;
    source = input;
    sheet.classList.add('firing');
    sheet.querySelector('#gun-state').textContent = 'En ráfaga';
    status.textContent = 'Ráfaga activa.';
    play();
  }

  function stop() {
    if (!source) return;
    source = null;
    cannon.pause();
    cannon.currentTime = 0;
    sheet.classList.remove('firing');
    sheet.querySelector('#gun-state').textContent = 'En reposo';
    status.textContent = 'Fin de ráfaga.';
  }

  angles.forEach(button => button.addEventListener('click', () => {
    sheet.dataset.view = button.dataset.angle;
    render();
  }));
  release.addEventListener('click', () => setLoad(false));
  reload.addEventListener('click', () => setLoad(true));
  sound.addEventListener('change', () => sound.checked ? play() : cannon.pause());

  burst.addEventListener('pointerdown', event => {
    if (event.button !== 0 || source) return;
    burst.setPointerCapture(event.pointerId);
    fire('pointer');
  });
  for (const type of ['pointerup','pointercancel','lostpointercapture']) {
    burst.addEventListener(type, () => { if (source === 'pointer') stop(); });
  }
  // Una activación por tecnología de asistencia puede llegar sin pulsación previa.
  burst.addEventListener('click', event => {
    if (event.detail || source) return;
    fire('click');
    setTimeout(() => { if (source === 'click') stop(); }, 320);
  });
  burst.addEventListener('contextmenu', event => event.preventDefault());
  burst.addEventListener('blur', stop);

  // B y F sólo se activan cuando la lámina está a la vista.
  function visible() {
    const rect = plane.getBoundingClientRect();
    return rect.top < innerHeight && rect.bottom > 54;
  }
  document.addEventListener('keydown', event => {
    if (event.ctrlKey || event.metaKey || event.altKey) return;
    if (event.repeat) {
      if (event.code === 'Enter' && sheet.contains(event.target)) event.preventDefault();
      return;
    }
    if (event.target === burst && ['Enter','Space'].includes(event.code)) {
      event.preventDefault();
      fire(event.code);
      return;
    }
    if (!visible()) return;
    if (event.code === 'KeyB') setLoad(false);
    if (event.code === 'KeyF') fire(event.code);
  });
  document.addEventListener('keyup', event => { if (event.code === source) stop(); });
  window.addEventListener('blur', stop);
  window.addEventListener('pagehide', stop);
  window.addEventListener('scroll', () => { if (source && !visible()) stop(); }, { passive: true });
  document.addEventListener('visibilitychange', () => { if (document.hidden) stop(); });
  render();
})();
