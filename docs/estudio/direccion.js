const $ = selector => document.querySelector(selector);
const stage = $(".stage");
const note = $("#note");
const size = $("#size");
const subtitles = $("#subs");
const volume = $("#level");
const faces = $("#faces");
const hints = {
  menu: "Menú · Abrí «Ver vuelo animado» para probar los instrumentos y la conversación de radio.",
  parte: "Parte · Texto dramatizado. La fecha y el episodio se documentan en Misiones.",
  vuelo: "Vuelo animado · Escuchá la llamada y elegí qué informar. Espacio pausa la escena. Esc vuelve al menú.",
  cierre: "Cierre · Datos ficticios de una partida. El registro histórico se consulta por separado.",
  archivo: "Archivo · Resumen histórico sujeto a revisión editorial. Fuentes en la ficha de M1.",
  ajustes: "Ajustes · Los cambios se aplican a la maqueta y duran hasta recargar la página."
};

const flight = new Vuelo($("#scene"));
const gauges = new Tablero($("#dials"));
const detail = new Tablero($("#detail"));
const instant = $("#instant");
function inspectPanel() {
  const time=Number(instant.value);
  const s=flight.sample(time,54+(endings.entrada-time)*.72);
  detail.paint(s);
  $("#readings").textContent=time.toFixed(1).replace(".",",")+" s · "+Math.round(s.knots)+" kn · "+Math.round(s.feet)+" ft";
}
const lines = {
  llamada: ["torre","Trueno, de Torre. ¿Me escuchás?"],
  respuesta: ["piloto","Acá Trueno. Te escucho. Estamos sobre el agua."],
  informe: ["torre","Trueno, ¿lo ves claro?"],
  repetir: ["piloto","Un segundo. Está abriendo."],
  confirmar: ["torre","Trueno, ¿qué ves ahora?"],
  duda: ["piloto","Torre, no puedo confirmarlo. Volvemos."],
  mercante: ["piloto","Es un mercante. Volvemos juntos."],
  recibido: ["torre","Recibido, Trueno. Los esperamos."]
};
const clips = {};
for (const key of Object.keys(lines)) {
  clips[key] = new Audio("estudio/radio/"+key+".ogg");
  clips[key].preload = "auto";
}
const shots = {
  entrada: [[.3,"llamada"],[3.05,"respuesta"],[7,"informe"]],
  espera: [[.1,"repetir"],[2.87,"confirmar"]],
  duda: [[.15,"duda"],[3.6,"recibido"]],
  mercante: [[.15,"mercante"],[3.3,"recibido"]]
};
const endings = {entrada:9.05,espera:5,duda:7,mercante:6.7};
instant.addEventListener("input",inspectPanel);
inspectPanel();
const motion = matchMedia("(prefers-reduced-motion: reduce)");
const portrait = $(".portrait");
const answer = $("#result");
const unconfirmed = answer.textContent;
const pilotReport = $('[data-report="mercante"]');
const wait = $("#wait");
const play = $("#play");
const radio = $(".radio");
const guide = $(".guide");
const music = $("#bruma"), air = $("#aire");
let active = false, paused = false, audible = true, automaticAir = false;
let elapsed = 0, phaseStart = 0, phase = "entrada", last = 0, frame = 0;
let currentLine = "", lastReading = -1;
let waited = false;

function applySettings() {
  stage.classList.toggle("big",size.checked);
  $(".subtitle").hidden = !subtitles.checked;
  $(".receiver").hidden = !faces.checked;
  $(".subtitle b").classList.toggle("sr",faces.checked);
  const gain = Number(volume.value)/100;
  music.volume = gain * (currentLine ? .23 : .68);
  air.volume = gain * (currentLine ? .48 : .9);
  for (const clip of Object.values(clips)) clip.volume = audible ? gain : 0;
}
for (const control of [size,subtitles,faces,volume]) control.addEventListener("input",applySettings);
applySettings();

function stopVoice() {
  const previous = clips[currentLine];
  if (previous) previous.pause();
  currentLine = "";
  radio.hidden = true;
  applySettings();
}
function startVoice(offset) {
  const clip=clips[currentLine];
  if (!clip || paused || !audible || offset>=voces[currentLine][0]) return;
  if (clip.readyState) clip.currentTime = offset;
  clip.play().catch(error=>{
    if (error.name!=="AbortError" && active)
      note.textContent = "El audio no se pudo iniciar. Activá Radio para volver a probar.";
  });
}

function transmit(id, offset) {
  if (id !== currentLine) {
    stopVoice();
    if (!id) return;
    currentLine = id;
    const [role,text] = lines[id];
    const name = role==="piloto" ? "TRUENO" : "TORRE";
    $(".call b").textContent = name;
    $(".subtitle small").textContent = role==="piloto" ? "Grupo 5 · A-4B" : "Río Gallegos";
    $(".subtitle b").textContent = name+" · ";
    $(".subtitle span").textContent = text;
    portrait.className = "portrait "+role;
    radio.hidden = false;
    applySettings();
    startVoice(offset);
  }
  if (!id) return;
  // En silencio, el reloj de escena recorre la misma envolvente.
  const [duration,levels] = voces[id];
  const clip = clips[id];
  const time = audible && !clip.paused && clip.currentTime>0 ? clip.currentTime : offset;
  const index = Math.floor(time/duration*levels.length);
  const amp = Number(levels[index] || 0);
  const blinkAt = {llamada:1.13,respuesta:1.84,duda:1.73,recibido:1.3}[id];
  const blink = time>=blinkAt && time<blinkAt+.11;
  // Con máscara, sostener la mirada por frase para que el casco no salte entre sílabas.
  const pilot = lines[id][0]==="piloto";
  const glance = (id==="respuesta" || id==="duda" || id==="mercante") && time>.84 && time<1.21;
  const focused = time>.18 && time<duration-.28 && (time<.65 || amp>0 || levels.slice(Math.max(0,index-5),index).match(/[2-9]/));
  const pose = blink ? 3 : pilot ? (glance ? 2 : focused ? 1 : 0) : (amp>=7 ? 2 : amp>=2 ? 1 : 0);
  portrait.style.backgroundPosition = (pose%2*100)+"% "+(pose>1?100:0)+"%";
  $(".call span").style.setProperty("--level",(4+amp*3)+"%");
  radio.style.opacity = Math.max(0,Math.min(1,offset/.11,(duration-offset)/.12));
}

function render() {
  const u = elapsed-phaseStart;
  const line = shots[phase].find(([at,id]) => u>=at && u<at+voces[id][0]);
  if (line) transmit(line[1],u-line[0]);
  else transmit("",0);
  const ready = (phase==="entrada" || phase==="espera") && u>=endings[phase];
  if (ready && guide.hidden) {
    wait.hidden=waited;
    pilotReport.hidden=!waited;
    $("#prompt").textContent = waited ? "Se distingue un mercante" : "Informá lo que ves";
    guide.hidden=false;
    if ($("#vuelo").contains(document.activeElement)) {
      (waited ? pilotReport : $('[data-report="duda"]')).focus({preventScroll:true});
    }
  }
  let fuel=54-5*(waited ? 1 : 0);
  if (phase==="entrada") fuel+=Math.max(0,endings.entrada-u)*.72;
  if (phase==="espera") fuel+=Math.max(0,endings.espera-u);
  if (phase==="duda" || phase==="mercante") fuel-=u*.72;
  const state = flight.sample(elapsed,fuel);
  flight.paint(state);
  gauges.paint(state);
  if (Math.floor(elapsed)!==lastReading) {
    lastReading = Math.floor(elapsed);
    $("#dials").setAttribute("aria-label",
      "Combustible "+Math.round(fuel)+" %, "+Math.round(state.knots)+" nudos, "+
      Math.round(state.feet)+" pies, rumbo "+Math.round(state.heading)+" grados.");
  }
}
function tick(now) {
  if (!active || paused) return;
  elapsed += (now-last)/1000;
  last = now;
  if ((phase==="duda" || phase==="mercante") && elapsed-phaseStart>=endings[phase]) {
    showScreen("cierre");return;
  }
  render();
  frame=requestAnimationFrame(tick);
}
function setPaused(value) {
  paused=value;
  play.textContent=paused ? "Seguir" : "Pausa";
  cancelAnimationFrame(frame);
  if (paused) {
    clips[currentLine]?.pause();
    if (automaticAir) air.pause();
  } else {
    last=performance.now();
    if (automaticAir) air.play().catch(()=>{});
    const shot=shots[phase].find(([,id])=>id===currentLine);
    if (shot) startVoice(elapsed-phaseStart-shot[0]);
    frame=requestAnimationFrame(tick);
  }
}
function enterPhase(next, resume=true) {
  phase=next; phaseStart=elapsed;
  guide.hidden=true;
  play.focus({preventScroll:true});
  if (resume && paused) setPaused(false);
}
function begin(startPaused=motion.matches) {
  active=true; elapsed=0; waited=false;
  stopVoice();
  answer.textContent=unconfirmed;
  $(".measure").textContent="01 min 24 s · 26 % de combustible";
  automaticAir = automaticAir || air.paused;
  enterPhase("entrada",false);
  setPaused(startPaused);
  note.textContent=startPaused ? "Elegí Seguir para iniciar la escena con radio y motor." : hints.vuelo;
  render();
}
function leave() {
  cancelAnimationFrame(frame);
  active=false;
  stopVoice();
  if (automaticAir) {air.pause();automaticAir=false;}
}

play.addEventListener("click",()=>setPaused(!paused));
$("#restart").addEventListener("click",()=>begin());
wait.addEventListener("click",()=>{
  waited=true;
  $(".measure").textContent="01 min 29 s · 21 % de combustible";
  enterPhase("espera");
});
for (const button of stage.querySelectorAll("[data-report]")) {
  button.addEventListener("click",()=>{
    if (button===pilotReport) answer.textContent="Informaste que era un mercante. La sección está de regreso.";
    enterPhase(button.dataset.report);
  });
}
$("#voice").addEventListener("click",event=>{
  audible=!audible;
  event.currentTarget.setAttribute("aria-pressed",String(audible));
  applySettings();
  if (!audible) clips[currentLine]?.pause();
  else if (currentLine && !paused) {
    const shot=shots[phase].find(([,id])=>id===currentLine);
    if (shot) startVoice(elapsed-phaseStart-shot[0]);
  }
  note.textContent = audible ? "Radio encendida." : "Radio silenciada. Los retratos mantienen el ritmo del guion.";
});
function showScreen(id, startPaused=motion.matches) {
  if (active) leave();
  for (const panel of stage.children) panel.hidden = panel.id !== id;
  for (const tab of document.querySelectorAll(".deck [data-go]")) {
    tab.setAttribute("aria-pressed", tab.dataset.go === id);
  }
  note.textContent = hints[id];
  if (id==="vuelo") begin(startPaused);
  else stage.querySelector(".screen:not([hidden]) button").focus({preventScroll:true});
}
for (const button of document.querySelectorAll("[data-go]")) {
  button.addEventListener("click",()=>showScreen(button.dataset.go));
}
document.addEventListener("keydown",event=>{
  if (event.key==="Escape" && stage.getBoundingClientRect().bottom>0) showScreen("menu");
  if (active && event.code==="Space" && (event.target===play || event.target===document.body)) {
    event.preventDefault();
    if (!event.repeat) setPaused(!paused);
  }
  const item=event.target.closest(".choices button, .report button");
  if (!item || !["ArrowUp","ArrowDown","ArrowLeft","ArrowRight"].includes(event.key)) return;
  event.preventDefault();
  const list=Array.from(item.parentNode.querySelectorAll("button:not([hidden])"));
  const delta=["ArrowUp","ArrowLeft"].includes(event.key)?-1:1;
  list[(list.indexOf(item)+delta+list.length)%list.length].focus();
});
document.addEventListener("visibilitychange",()=>{
  if (document.hidden && active && !paused) setPaused(true);
});
window.addEventListener("resize",()=>{if(active && paused)render();});
flight.sky.addEventListener("load",()=>{if(active && paused)render();});

for (const button of document.querySelectorAll("[data-sound]")) {
  const track = document.getElementById(button.dataset.sound);
  track.addEventListener("play", () => button.setAttribute("aria-pressed", "true"));
  track.addEventListener("pause", () => button.setAttribute("aria-pressed", "false"));
  button.addEventListener("click", async () => {
    if(track===air) automaticAir=false;
    if (!track.paused) return track.pause();
    try {
      await track.play();
    } catch {
      button.setAttribute("aria-pressed", "false");
      note.textContent = "No se pudo reproducir el audio. Probá abrir los Ogg de la sección Sonido.";
    }
  });
}
function followSection() {
  if (location.hash==="#vuelo") {
    showScreen("vuelo",true);
    stage.scrollIntoView({block:"nearest"});
  } else if (active && !paused && location.hash!=="#maqueta") {
    setPaused(true);
  }
}
window.addEventListener("hashchange",followSection);
followSection();
