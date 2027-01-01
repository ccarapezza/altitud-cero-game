"use strict";

// Datos locales para que el GDD y Aviones se puedan abrir sin servidor.
(() => {
  const {jets, sorties, tankers, hz} = vuelo;
  const find = id => document.querySelector(`[data-vuelo="${id}"]`);
  const text = s => String(s).replaceAll("&", "&amp;").replaceAll("<", "&lt;")
    .replaceAll(">", "&gt;").replaceAll('"', "&quot;");
  const num = (n, digits = 6) => n.toLocaleString("es-AR", {maximumFractionDigits: digits});
  const percent = x => num(x * 100) + " %";
  const file = (path, label) => `<a href="../${text(path)}" title="${text(path)}">${text(label)}</a>`;
  const speeds = {"kt": 1.94384, "km/h": 3.6, "m/s": 1};
  const speed = mps => `<span data-mps="${mps}"></span>`;
  const aircraft = Object.entries(jets);
  const jetNames = aircraft.map(([id, j]) =>
    `<a href="aviones.html#${id}">${text(j.name)}</a>`);

  // Los campos de velocidad y aceleración de JetTuning están en unidades del mundo.
  // Los de RefuelProfile ya están en metros y segundos.
  function value(p, key, unit) {
    const v = p[key];
    switch (unit) {
      case "u": return num(v * p.meters_per_unit) + " m";
      case "u/s": return speed(v * p.meters_per_unit);
      case "u/s²": return num(v * p.meters_per_unit, 4) + " m/s²";
      case "kt": return speed(v / speeds.kt);
      case "m/s": return speed(v);
      case "°/s": case "°/s²": return num(v * 180 / Math.PI, 1) + " " + unit;
      case "°": return num(v) + "°";
      case "%": return percent(v);
      case "pp/s": return num(v * 100) + " pp/s";
      case "×": return "×" + num(v);
      case "±": return "±" + num(v) + " g";
      case "−": return "−" + num(v) + " g";
      case "escala": return v ? num(v) + " m" : "Constante";
      case "intentos": return v || "Sin tope";
      default: return num(v) + (unit ? " " + unit : "");
    }
  }

  function table(title, heads, profiles, rows, fields = true) {
    const columns = heads.map(h => `<th scope="col">${h}</th>`).join("");
    const body = rows.map(([key, label, unit]) => {
      const cells = profiles.map(p => {
        let raw = "";
        if (fields && ["u","u/s","u/s²","°/s","°/s²"].includes(unit)) {
          raw = `<small>${num(p[key], 8)} ${unit.replace("°","rad")}</small>`;
        } else if (key === "speed_mps") {
          raw = `<small class="flight-si">${num(p[key])} m/s</small>`;
        }
        return `<td>${value(p, key, unit)}${raw}</td>`;
      }).join("");
      return `<tr><th scope="row">${label}${fields ? "<code>" + key + "</code>" : ""}</th>${cells}</tr>`;
    }).join("");
    return `<table class="flight-table" aria-label="${title}"><thead><tr><th scope="col">${title}</th>${columns}</tr></thead><tbody>${body}</tbody></table>`;
  }

  const core = [
    ["speed_start", "Velocidad de referencia", "u/s"],
    ["vne", "Sobrevelocidad · Vne", "u/s"],
    ["roll_rate", "Alabeo máximo solicitado", "°/s"],
    ["spool_s", "Respuesta del motor · constante de tiempo", "s"],
    ["aoa_crit_deg", "Ángulo crítico de pérdida", "°"],
    ["max_load", "Límite de aceleración normal", "±"],
    ["fuel_burn", "Consumo base a fondo · puntos porcentuales por segundo", "pp/s"]
  ];
  find("resumen").innerHTML = `<div class="flight-toolbar">
      <span>Simulación · ${hz} Hz</span>
      <label>Velocidad <select id="flight-unit">${Object.keys(speeds).map(u => `<option>${u}</option>`).join("")}</select></label>
    </div>` + table("Perfil base", jetNames, Object.values(jets), core, false);

  const groups = [
    ["Motor, escala y velocidad",
      "Una unidad (u) representa la distancia indicada por la escala. La respuesta del motor mide cuánto tarda en recorrer cerca del 63 % de un cambio de gas. La densidad del Super Étendard disminuye con la altura.",
      [["meters_per_unit","Escala","m/u"], ["gravity","Gravedad","u/s²"],
       ["alt_start","Altura base antes de aplicar la salida","u"],
       ["speed_start","Velocidad de referencia","u/s"], ["throttle_cruise","Gas inicial en vuelo","%"],
       ["throttle_change","Recorrido del gas","pp/s"], ["spool_s","Respuesta del motor","s"],
       ["thrust_max","Aceleración por empuje máximo a nivel del mar","u/s²"],
       ["density_height_m","Escala de densidad","escala"], ["glide_speed_kn","Referencia de planeo sin motor","kt"],
       ["speed_min","Fin de la reducción de mando por baja velocidad","u/s"],
       ["speed_max","Referencia superior de cámara y sonido","u/s"], ["vne","Inicio de sobrevelocidad","u/s"],
       ["compress_auth_min","Mando disponible con máxima compresibilidad","%"],
       ["speed_cap","Tope de seguridad de la simulación","u/s"]]],
    ["Sustentación, resistencia y pérdida",
      "Los coeficientes se aplican a la velocidad en unidades del mundo. La pérdida depende del ángulo de ataque. En asistido, el mando deja un margen antes del ángulo crítico. En manual puede superarlo.",
      [["lift_k","Factor de sustentación","u⁻¹"], ["cl_slope","Pendiente del coeficiente de sustentación","rad⁻¹"],
       ["zero_lift_deg","Ángulo de sustentación nula","°"], ["drag_k","Resistencia parásita base","u⁻¹"],
       ["induced_k","Factor de resistencia inducida","u⁻¹"], ["stall_drag","Resistencia extra en pérdida","u⁻¹"],
       ["aoa_warn_deg","Aviso de pérdida","°"], ["aoa_crit_deg","Entrada en pérdida","°"],
       ["aoa_limit_margin","Margen de la asistencia","°"], ["stall_aoa_max_deg","Margen sobre el crítico a fondo en manual","°"],
       ["stall_break_deg","Exceso sobre el crítico para la máxima reducción de mando","°"],
       ["stall_cl_frac","Sustentación restante en pérdida profunda","%"]]],
    ["Alabeo, cabeceo y tirabuzón",
      "El mando de alabeo pide una velocidad de giro. El cabeceo pide carga y el avión ajusta su ángulo de ataque. La tasa de cambio de ese ángulo permite seguir girando al pasar por la vertical.",
      [["roll_rate","Tasa de alabeo solicitada","°/s"], ["roll_accel","Aceleración de alabeo","°/s²"],
       ["roll_response","Respuesta del alabeo","s"], ["roll_expo","Curva de palanca en alabeo"],
       ["pitch_expo","Curva de palanca en cabeceo"], ["stick_time","Recorrido de cabeceo sin endurecer","s"],
       ["roll_stick_time","Recorrido completo de alabeo","s"], ["firm_from","Comienzo del tramo duro de cabeceo","%"], ["firm_rate","Ritmo en el tramo duro","%"],
       ["pitch_rate","Cambio máximo del ángulo de ataque","°/s"], ["pitch_accel","Aceleración angular de cabeceo","°/s²"],
       ["pitch_frequency","Frecuencia natural de cabeceo","rad/s"], ["pitch_damping","Amortiguación relativa"],
       ["pull_g","Carga adicional al tirar","g"], ["push_g","Carga que se resta al empujar","g"],
       ["spin_rate_max","Giro máximo en tirabuzón","°/s"], ["spin_build","Entrada en tirabuzón","°/s²"],
       ["spin_recover","Frenado del tirabuzón","°/s²"]]],
    ["Timón y derrape",
      "El timón corre el morro respecto de la trayectoria. El aire de costado curva el rumbo, frena el avión e inclina las alas. En asistido, el viraje queda coordinado mientras no uses el timón. En manual, el morro también se atrasa al alabear y al quedar de costado.",
      [["slip_max_deg","Derrape con timón a fondo","°"], ["rudder_time","Recorrido completo del timón","s"],
       ["yaw_frequency","Frecuencia natural de guiñada","rad/s"], ["yaw_damping","Amortiguación relativa"],
       ["side_force","Fuerza lateral respecto de la sustentación","%"], ["slip_drag","Resistencia por derrape","u⁻¹"],
       ["dihedral","Alabeo inducido por el derrape","1/s"],
       ["adverse_yaw","Guiñada adversa en manual","s"], ["slip_lag","Retraso del morro al inclinarse en manual","s"], ["slip_settle","Vuelta al viraje coordinado en manual","s"]]],
    ["Nivelación y recuperación",
      "Con los mandos asistidos, la corrección entra al centrar la palanca. La referencia de altura se usa para calcular el radio de recuperación cerca del mar. El avión puede tocar el agua.",
      [["bank_gain","Ganancia de nivelación del ala","1/s"], ["bank_hold_s","Espera al soltar la palanca","s"],
       ["bank_rate","Velocidad máxima al nivelar sola","°/s"], ["ease_s","Entrada gradual de la ayuda","s"],
       ["path_gain","Corrección de la trayectoria","1/s"], ["level_g","Autoridad de nivelación","g"], ["level_push_g","Descarga al bajar el morro tras trepar","g"],
       ["recovery_g","Autoridad de recuperación","g"], ["recovery_alt_m","Altura de referencia","m"]]],
    ["Cargas y tolerancia del piloto",
      "La fuerza normal se limita en ambos sentidos. El piloto acumula estrés mientras supera el umbral de visión de túnel. Puede perder el conocimiento por carga sostenida antes de alcanzar el umbral de velo negro.",
      [["max_load","Límite de aceleración normal","±"], ["g_grey_start","Visión de túnel","g"],
       ["g_black","Umbral de velo negro","g"], ["g_neg_redout","Velo rojo","−"],
       ["gloc_stress_limit","Exceso acumulado para perder el conocimiento","g·s"],
       ["gloc_recover","Tiempo sin control","s"]]],
    ["Combustible y vuelo rasante",
      "El ralentí consume una fracción del gasto a fondo. Cerca del mar el consumo crece gradualmente. Cada salida puede ajustar el gasto base. Un punto porcentual (pp) equivale al 1 % de un tanque lleno.",
      [["fuel_start","Tanque inicial del perfil base","%"],
       ["fuel_burn","Consumo base a fondo","pp/s"], ["fuel_idle","Consumo relativo al ralentí","%"],
       ["fuel_warn","Alarma de reserva","%"], ["agua_band_alt","Inicio del rasante","m"],
       ["fuel_low_mult","Consumo junto al agua","×"], ["skim_arm_time","Carga del impulso al ras","s"],
       ["skim_hold_time","Duración al salir con carga completa","s"], ["skim_thrust_mult","Empuje con impulso","×"],
       ["skim_vne_mult","Umbral de endurecimiento de mandos con impulso","×"]]]
  ];

  function group(title, note, rows, heads = jetNames, profiles = Object.values(jets)) {
    return `<details class="flight-group"><summary>${title}</summary><p>${note}</p>${table(title, heads, profiles, rows)}</details>`;
  }
  if (find("ajustes")) {
    find("ajustes").innerHTML = groups.map(g => group(...g)).join("");
  }

  for (const element of document.querySelectorAll("[data-jet]")) {
    const id = element.dataset.jet, jet = jets[id];
    const metrics = [core[2], core[3], core[4], core[5]];
    element.innerHTML = `<dl class="flight-stats">${metrics.map(([key,label,unit]) =>
      `<div><dt>${label}</dt><dd>${value(jet, key, unit)}</dd></div>`).join("")}</dl>
      <p><a href="#fisica">Comparar la física</a> · <a href="modelos.html#${id}">Modelo y mapas</a></p>`;
  }

  for (const element of document.querySelectorAll("[data-salidas]")) {
    const id = element.dataset.salidas, jet = jets[id];
    const missions = Object.values(sorties).filter(m => m.aircraft === id);
    const names = missions.map(m => file(m.source, m.title));
    const rows = [
      ["height","Altura de inicio o elevación de pista","m"],
      ["velocity","Velocidad inicial","m/s"], ["gas","Gas inicial","%"], ["fuel","Tanque inicial","%"],
      ["fuel_multiplier","Factor de consumo","×"], ["burn","Consumo a fondo fuera del rasante","pp/s"],
      ["drag","Resistencia extra de la carga","u⁻¹"]
    ];
    const profiles = missions.map(m => ({...m,
      velocity: m.runway ? 0 : jet.speed_start * jet.meters_per_unit,
      gas: m.runway ? 0 : jet.throttle_cruise, burn: jet.fuel_burn * m.fuel_multiplier,
      drag: m.loadout.external_drag
    }));
    const stores = [...new Map(missions.map(m => [m.loadout.source, m.loadout])).values()];
    const release = stores.find(k => k.missile_drag);
    element.innerHTML = table("Salida", names, profiles, rows, false) +
      (release ? `<p>Al soltar el AM39 en Sheffield, la resistencia adicional baja a ${num(release.external_drag - release.missile_drag)} u⁻¹.</p>` : "") +
      `<p class="flight-sources">${[jet.frame,jet.source,...stores.map(k => k.source)].map(p => file(p,p)).join(" · ")}</p>`;
  }

  if (find("cisternas")) {
    const profiles = [tankers[sorties.trueno.tanker], tankers[sorties.sheffield.tanker]];
    const heads = profiles.map(t => file(t.source, t.registration + " · " + t.callsign));
    find("cisternas").innerHTML = table("Encuentro", heads, profiles, [
      ["height_m","Altura","m"], ["speed_mps","Velocidad del cisterna","m/s"],
      ["initial_fuel","Combustible del receptor al salir","%"], ["target_fuel","Objetivo de carga","%"],
      ["transfer_s","Contacto requerido","s"]], false) +
      group("Aproximación y transferencia",
        "La velocidad de cierre se mide respecto de la canasta. Los reintentos comparten el tiempo y el cupo de combustible disponibles.",
        [["join_s","Reunión guiada","s"], ["precontact_m","Distancia de precontacto","m"],
         ["capture_m","Radio de enganche","m"], ["max_closure_mps","Cierre máximo al conectar","m/s relativo"],
         ["breakaway_m","Desvío radial de corte","m"], ["allotment","Cupo sobre la capacidad del receptor","%"],
         ["assistance","Factor de asistencia"], ["turbulence","Intensidad de la estela"],
         ["attempts","Intentos","intentos"], ["limit_s","Tiempo total","s"]], heads, profiles);
  }

  const unit = document.getElementById("flight-unit");
  function changeUnit() {
    for (const node of document.querySelectorAll("[data-mps]")) {
      node.textContent = num(Number(node.dataset.mps) * speeds[unit.value], 2) + " " + unit.value;
    }
    for (const label of document.querySelectorAll(".flight-si")) label.hidden = unit.value === "m/s";
  }
  unit.addEventListener("change", changeUnit);
  changeUnit();

  // Reproducir muestras de Godot. El horizonte se mantiene fijo y gira el avión.
  const trial = find("alabeo");
  if (!trial) return;
  const {degrees, sample_ticks} = jets.a4b.roll;
  const marks = Array.from({length: 36}, (_, i) =>
    `<path transform="rotate(${10*i})" d="M0 -62v${i%9===0?10:i%3===0?7:3}"/>`).join("");
  trial.innerHTML = `<div class="flight-gauges">${aircraft.map(([id, jet]) => `
    <div class="roll-instrument">
      <svg viewBox="-70 -70 140 140" aria-hidden="true">
        <circle r="65" fill="var(--sea-deep)" stroke="var(--line)"/>
        <path d="M-49 0a49 49 0 0 1 98 0" fill="var(--steel)"/>
        <g stroke="var(--muted)">${marks}<path d="M-49 0H49M-10 -16H10M-10 16H10"/></g>
        <g data-bank="${id}" fill="currentColor">
          <path d="M-47 3L-43 -1L-5 -6L0 -21L5 -6L43 -1L47 3L6 1L0 6L-6 1Z"/>
          <circle r="3" fill="var(--sea-deep)"/>
          <path d="M0 -61L4 -51H-4Z"/>
        </g>
      </svg>
      <div><a href="#${id}">${text(jet.name)}</a>
        <strong id="bank-${id}"></strong>
        <span>${jet.roll.turn_ticks ? "Vuelta en " + num(jet.roll.turn_ticks / hz, 2) + " s" : "Vuelta incompleta"}</span>
      </div>
    </div>`).join("")}</div>
    <div class="roll-control"><label for="roll-time">Tiempo de alabeo</label>
      <output for="roll-time" id="roll-reading"></output>
      <input type="range" id="roll-time" min="0" max="${degrees.length-1}" step="1" value="${Math.round(.3 * hz / sample_ticks)}">
    </div>`;
  const slider = document.getElementById("roll-time");
  function scrub() {
    const i = Number(slider.value);
    const seconds = num(i * sample_ticks / hz, 3) + " s";
    document.getElementById("roll-reading").textContent = seconds;
    const labels = [seconds];
    for (const [id, jet] of aircraft) {
      const bank = jet.roll.degrees[i], reading = num(bank, 1) + "°";
      trial.querySelector(`[data-bank="${id}"]`).setAttribute("transform", `rotate(${bank})`);
      document.getElementById("bank-" + id).textContent = reading;
      labels.push(jet.name + " " + reading);
    }
    slider.setAttribute("aria-valuetext", labels.join(", "));
  }
  slider.addEventListener("input", scrub);
  scrub();
})();
