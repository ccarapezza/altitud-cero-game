"use strict";

// El índice generado y las imágenes son archivos locales. También funciona por file://.
const $ = selector => document.querySelector(selector);
const filename = path => path.split("/").pop();
// El navegador resuelve los enlaces desde docs/. Las rutas que se muestran y
// copian parten siempre del directorio que contiene project.godot.
const projectPath = url => url.startsWith("../") ? url.slice(3) : "docs/" + url;
const normalize = value => value.normalize("NFD").replace(/\p{M}/gu, "").toLowerCase();
const escapeHTML = text => text.replaceAll("&", "&amp;").replaceAll("<", "&lt;").replaceAll('"', "&quot;");
const states = new Map([["", "Todos"], ["Hecho", "Hechos"], ["Provisorio", "Provisorios"],
  ["Por hacer", "Por hacer"], ["Archivo", "Archivo"]]);
const groups = $("#groups"), missions = $("#missions"), query = $("#query");
const viewer = $("#viewer"), stage = $("#stage"), full = $("#full"), spin = $("#spin");
const labels = {
  pintura: "Pintura", orm: "ORM", matriculas: "Matrículas", normal: "Normales", numerales: "Numerales",
  cielo: "Cielo", oleaje: "Oleaje", matiz: "Matiz", relieve: "Relieve", esmalte_casco: "Esmalte",
  Oclusion: "Oclusión", Borceguis: "Borceguís", grupo5: "Grupo 5", trueno_tres: "Tres", trueno_cuatro: "Cuatro",
  equipo: "Atlas"
};
const usage = {
  pintura: "Color base y desgaste de la pintura",
  orm: "R · Oclusión   /   G · Rugosidad   /   B · Metalicidad",
  normal: "Normales de la superficie", matriculas: "Identificación de la aeronave",
  numerales: "Variantes de matrícula", cielo: "Panorama y reflejos", oleaje: "Ruido compartido de agua y efectos",
  matiz: "RGB · Tono de la piel   /   Alfa · Rugosidad",
  relieve: "RG · Normales   /   B · Oclusión   /   Alfa · Pliegues de expresión",
  Uniforme: "Color del tejido y accesorios", Pliegues: "Normales de los pliegues",
  Oclusion: "Oclusión del uniforme", Manos: "Color de piel y manos", Tejido: "Normales del tejido",
  sarga: "RG · Normales   /   B · Rugosidad   /   Alfa · Intensidad del tejido",
  cuero: "RG · Normales   /   B · Rugosidad   /   Alfa · Oclusión",
  pavimento: "RG · Relieve   /   B · Manchas   /   Alfa · Grano"
};
for (const name of ["tablero", "esmalte_casco"]) {
  usage[name] = "RG · Normales   /   B · Rugosidad   /   Alfa · Variación de superficie";
}

function views(row) {
  const list = [];
  if (row.turn) {
    const model = "estudio/modelos/" + row.id;
    list.push({type:"spin", label:"Girar 360°", thumb:model+".webp", url:model+"-giro.webp"});
  }
  if (row.photo) {
    list.push({type:"photo", label:row.state === "Por hacer" ? "Referencia" : "Captura",
      url:row.photo, thumb:row.photo});
  }
  row.mapStart = list.length;
  for (const [name, path, origin, materials, glb] of row.maps) {
    const key = name.replace(/^(sue|a4b|kc130|uno|dos|jefe)_/, "");
    const label = name === "Manos" ? "Piel " + filename(glb).split(".")[0] :
      (labels[key] || key[0].toUpperCase() + key.slice(1));
    const unused = origin === "GLB externo" && !materials.length;
    const detail = [usage[key], origin, unused ? "Material sin asignar a la malla" : materials.join(", ")]
      .filter(Boolean).join(" · ");
    const light = ["a4b_numerales","a4b_matriculas","Cejas"].includes(name);
    list.push({type:"map", name, url:path, thumb:path, label, detail, unused, light, glb});
  }
  return list;
}

function link(path, text) {
  return `<a href="${escapeHTML(path)}" title="${escapeHTML(projectPath(path))}" target="_blank" rel="noopener">${escapeHTML(text)} ↗</a>`;
}

function pathLink(url, label = "") {
  const path = escapeHTML(projectPath(url));
  return `<div class="path">${label ? `<span>${escapeHTML(label)}</span>` : ""}
    <a href="${escapeHTML(url)}" target="_blank" rel="noopener">${path}</a>
    <button type="button" class="copy" aria-label="Copiar ${path}" title="Copiar ruta relativa"></button></div>`;
}

function fileList(row) {
  const [primary, ...files] = row.files;
  const extra = files.map(p => pathLink(p));
  const origins = new Set();
  if (primary && row.ref) extra.push(pathLink(row.ref, "Ficha"));
  if (row.flight && (primary || row.ref)) extra.push(pathLink(row.flight, "Física y vuelo"));
  for (const v of row.views) {
    if (v.type === "spin") extra.push(pathLink(v.thumb, "Miniatura"));
    extra.push(pathLink(v.url, v.label));
    if (v.glb && !row.files.includes(v.glb)) origins.add(v.glb);
  }
  for (const path of origins) extra.push(pathLink(path, "GLB de origen"));
  extra.push(pathLink("modelos.html#" + row.id, "Esta fila"));
  return `${pathLink(primary || row.ref || row.flight)}
    <details class="paths"><summary>Otras rutas (${extra.length})</summary><div class="more">${extra.join("")}</div></details>`;
}

function sharedMaps(row) {
  if (!row.shared.length) return "";
  const groups = new Map();
  for (const ref of row.shared) {
    const owner = byId.get(ref.owner);
    const index = owner.mapStart + ref.index;
    const map = owner.views[index];
    if (!groups.has(owner)) groups.set(owner, []);
    const alias = ref.name === map.name ? "" : ` (${ref.name})`;
    groups.get(owner).push(`<a data-id="${owner.id}" data-view="${index}" href="${map.url}"
      title="${escapeHTML(projectPath(map.url))}">${escapeHTML(map.label + alias)}${ref.unused ? " *" : ""}</a>`);
  }
  const count = row.shared.length;
  return `<details class="shared"><summary>${count} ${count === 1 ? "mapa compartido" : "mapas compartidos"}</summary>
    ${[...groups].map(([owner, links]) => `<div><a href="#${owner.id}">${escapeHTML(owner.name)} →</a>
      ${links.join(" · ")}</div>`).join("")}</details>`;
}

function thumbnail(row, view, index, large = false) {
  const title = [row.name, view.name || view.label, view.detail, projectPath(view.url)].filter(Boolean).join(" · ");
  const label = view.type === "spin" && !large ? "Modelo" : view.label;
  const css = large ? "preview plano" : (view.light ? "tile light" : "tile");
  return `<a class="${css} ${view.type}" data-id="${row.id}" data-view="${index}" href="${view.url}"
    aria-label="${escapeHTML(title)}" title="${escapeHTML(title)}">
    <img src="${view.thumb}" loading="lazy" decoding="async" alt="">
    <span>${escapeHTML(label)}${view.unused ? " *" : ""}</span></a>`;
}

function renderRow(row) {
  const items = row.views;
  const preview = !items.length || items[0].type === "map" ? `<a class="missing" href="${row.flight || row.ref}">Ver ficha ↗</a>` : thumbnail(row, items[0], 0, true);
  const mapTiles = items.map((v, i) => v.type === "map" ? thumbnail(row, v, i) : "").join("");
  const noMap = row.state === "Por hacer" ? "Sin modelo ni mapas propios" : (row.empty || "Materiales sin mapas de imagen");
  const info = row.missions.map(m => m === "P" ? "Polígono" : "M" + m).join(" · ");
  const flight = row.flight ? link(row.flight, "Aviones · Física y vuelo") : "";
  const ref = row.ref ? link(row.ref, row.state === "Por hacer" ? "Plan de campaña" : "Ficha") : "";
  const shot = row.turn && row.photo ? `<a data-id="${row.id}" data-view="1" href="${row.photo}" title="${projectPath(row.photo)}">Captura ↗</a>` : "";
  return `<tr id="${row.id}" data-state="${row.state}">
    <td class="cell-preview">${preview}</td>
    <th scope="row"><span class="tag">${row.group}${info ? " &nbsp; / &nbsp; " + info : ""}</span>
      <h3><a href="#${row.id}" title="docs/modelos.html#${row.id}">${escapeHTML(row.name)}</a></h3>
      ${fileList(row)}
    </th>
    <td class="note"><span class="badge">${row.state}</span><p>${escapeHTML(row.note)}</p>
      <div class="links">${flight}${ref}${shot}</div></td>
    <td class="maps">${mapTiles ? `<div class="tiles">${mapTiles}</div>` : ""}
      ${!mapTiles && !row.shared.length ? `<span class="muted">${escapeHTML(noMap)}</span>` : ""}
      ${sharedMaps(row)}
      ${items.some(v => v.unused) || row.shared.some(v => v.unused) ? "<small>* Matrículas declaradas en el GLB, sin asignar a la malla.</small>" : ""}</td></tr>`;
}

let state = "";
const byId = new Map(inventario.map(row => [row.id, row]));
const rows = [...inventario].sort((a,b) => Number(a.state === "Archivo") - Number(b.state === "Archivo"));
for (const row of rows) {
  row.views = views(row);
  const paths = [...row.files, row.ref, row.flight, "modelos.html#" + row.id, ...row.views.flatMap(v => [v.thumb, v.url])];
  row.search = normalize([row.name, row.id, row.group, ...paths.filter(Boolean).map(projectPath),
    ...row.views.map(v => [v.label, v.name, v.detail].join(" "))].join(" "));
}
const glbs = new Set(rows.flatMap(r => r.files).filter(p => p.endsWith(".glb")));
const textures = new Set(rows.flatMap(r => r.maps.map(m => m[1])));
$("#totals").textContent = `Inventario de arte   /   ${glbs.size} GLB   /   ${textures.size} texturas`;
for (const name of new Set(rows.map(r => r.group))) groups.add(new Option(name, name));
groups.add(new Option("Solo archivos GLB", "glb"));
for (const m of [...new Set(rows.flatMap(r => r.missions))].sort()) {
  missions.add(new Option(m === "P" ? "Polígono" : "Misión " + m, m));
}
$("#rows").innerHTML = rows.map(renderRow).join("");
$("#states").innerHTML = [...states].map(([val, label]) =>
  `<button value="${val}">${label} <span></span></button>`).join("");

function filter() {
  const words = normalize(query.value.trim()).split(/\s+/);
  const match = row => (!groups.value || row.group === groups.value || (groups.value === "glb" && row.tris)) &&
    (!missions.value || row.missions.includes(missions.value)) && words.every(word => row.search.includes(word));
  const matched = rows.filter(match);
  const visible = new Set(matched.filter(r => !state || r.state === state));
  for (const row of rows) document.getElementById(row.id).hidden = !visible.has(row);
  for (const btn of $("#states").children) {
    btn.setAttribute("aria-pressed", btn.value === state);
    btn.firstElementChild.textContent = matched.filter(r => !btn.value || r.state === btn.value).length;
  }
  $("#results").textContent = `${visible.size} de ${rows.length} recursos`;
  $("#clear").hidden = !state && !query.value && !missions.value && !groups.value;
  $("#empty").hidden = !!visible.size;
}
function resetFilters() {
  state = query.value = missions.value = groups.value = "";
  filter();
}
$("#states").onclick = e => {
  const btn = e.target.closest("button");
  if (btn) { state = btn.value; filter(); }
};
query.oninput = groups.onchange = missions.onchange = filter;
$("#clear").onclick = resetFilters;
function locate() {
  const id = location.hash.slice(1);
  if (!byId.has(id)) return;
  const tr = document.getElementById(id);
  if (tr.hidden) resetFilters();
  tr.scrollIntoView({block:"center"});
}
window.addEventListener("hashchange", locate);
filter();
locate();

// Filtrar en SVG evita leer píxeles por canvas al abrir la documentación localmente.
$("#filters").innerHTML = [..."rgba"].map((id,i) => {
  const values = [0,0,0,0,0];
  values[i] = 1;
  const matrix = [...values, ...values, ...values, 0,0,0,0,1].join(" ");
  return `<filter id="canal-${id}" color-interpolation-filters="sRGB" x="0" y="0" width="100%" height="100%">
    <feColorMatrix type="matrix" values="${matrix}"/></filter>`;
}).join("");

let current, currentIndex, frame, drag;
function rotate(step) {
  frame = ((step % 16) + 16) % 16;
  spin.style.backgroundPosition = `${frame % 4 * 100/3}% ${Math.floor(frame / 4) * 100/3}%`;
  $("#angle").textContent = `${String(frame+1).padStart(2, "0")} / 16`;
}
function channel(id) {
  full.style.filter = id ? `url(#canal-${id})` : "";
  for (const btn of $("#channels").children) btn.setAttribute("aria-pressed", btn.value === id);
}
function zoom(actual) {
  stage.classList.toggle("actual", actual);
  $("#zoom").textContent = actual ? "Ajustar" : "Tamaño real";
  stage.scrollTo(0, 0);
}
function show(row, index) {
  const v = row.views[index];
  const isSpin = v.type === "spin", isMap = v.type === "map";
  if (row !== current) {
    $("#strip").innerHTML = row.views.map((item, i) => thumbnail(row, item, i)).join("");
    frame = 0;
  }
  current = row;
  currentIndex = index;
  drag = null;
  $("#title").textContent = row.name;
  $("#kind").textContent = isMap ? "Textura   /   " + v.name : row.group + "   /   " + v.label;
  $("#rotation").hidden = spin.hidden = !isSpin;
  $("#inspector").hidden = full.hidden = isSpin;
  $("#channels").hidden = !isMap;
  stage.classList.toggle("texture", isMap);
  stage.classList.toggle("light", !!v.light);
  spin.style.backgroundImage = isSpin ? `url("${v.url}")` : "";
  zoom(false);
  channel("");
  const source = $("#source");
  if (isSpin) {
    full.removeAttribute("src");
    spin.setAttribute("aria-label", "Giro de " + row.name);
    rotate(frame);
    const count = row.tris ? row.tris.toLocaleString("es-AR") + " triángulos en el GLB" : "Geometría de Godot";
    $("#detail").textContent = count + " · 16 vistas con luz de estudio";
    source.innerHTML = pathLink(row.files[0]);
  } else {
    $("#dimensions").textContent = "";
    full.alt = row.name + " · " + v.label;
    full.onload = () => $("#dimensions").textContent = `${full.naturalWidth} × ${full.naturalHeight} px`;
    full.src = v.url;
    $("#detail").textContent = v.detail || (row.state === "Por hacer" ? row.note : "Captura de la escena");
    source.innerHTML = pathLink(v.url, v.glb ? "Copia extraída" : "") +
      (v.glb ? pathLink(v.glb, "GLB de origen") : "");
  }
  if (!viewer.open) viewer.showModal();
  for (const el of $("#strip").children) el.setAttribute("aria-current", +el.dataset.view === index);
  $("#strip").children[index].scrollIntoView({block:"nearest", inline:"nearest"});
}
async function copyPath(button) {
  const link = button.previousElementSibling;
  const status = viewer.open ? $("#viewer-status") : $("#copy-status");
  try {
    await navigator.clipboard.writeText(link.textContent);
    status.textContent = "Ruta copiada";
  } catch {
    // En contextos sin portapapeles, dejar la ruta lista para la copia manual.
    const range = document.createRange();
    range.selectNodeContents(link);
    const selection = window.getSelection();
    selection.removeAllRanges();
    selection.addRange(range);
    const copied = document.execCommand?.("copy");
    if (copied) selection.removeAllRanges();
    status.textContent = copied ? "Ruta copiada" : "Ruta seleccionada para copiar";
  }
  clearTimeout(status.timer);
  status.timer = setTimeout(() => { status.textContent = ""; }, 2000);
}
document.addEventListener("click", e => {
  const copy = e.target.closest(".copy");
  if (copy) return copyPath(copy);
  const el = e.target.closest("[data-view]");
  if (!el || e.metaKey || e.ctrlKey || e.shiftKey || e.altKey) return;
  e.preventDefault();
  show(byId.get(el.dataset.id), +el.dataset.view);
});
$("#featured").onclick = () => show(byId.get("sue"), 0);
$("#channels").onclick = e => { if (e.target.matches("button")) channel(e.target.value); };
$("#zoom").onclick = () => zoom(!stage.classList.contains("actual"));
$("#close").onclick = () => viewer.close();
viewer.onclick = e => { if (e.target === viewer) viewer.close(); };
viewer.onclose = () => {
  spin.style.backgroundImage = "";
  full.removeAttribute("src");
  current = null;
};
$("#prev").onclick = () => rotate(frame-1);
$("#next").onclick = () => rotate(frame+1);
viewer.onkeydown = e => {
  if (!["ArrowLeft", "ArrowRight"].includes(e.key) || stage.classList.contains("actual")) return;
  e.preventDefault();
  const step = e.key === "ArrowLeft" ? -1 : 1;
  if (!spin.hidden) rotate(frame + step);
  else show(current, (currentIndex + step + current.views.length) % current.views.length);
};
spin.onpointerdown = e => {
  if (!e.isPrimary || e.button !== 0) return;
  spin.setPointerCapture(e.pointerId);
  drag = {x:e.clientX, start:frame};
};
spin.onpointermove = e => {
  if (drag && spin.hasPointerCapture(e.pointerId)) {
    rotate(drag.start + Math.round((e.clientX - drag.x) / (spin.clientWidth / 14)));
  }
};
spin.onlostpointercapture = () => { drag = null; };
