"""Catálogo de arte de Altitud Cero. No necesita Godot para releer los GLB.

Después de renderizar tools/Inventario.tscn, ejecutar python3 tools/inventario.py.
La opción --check verifica el índice y las copias sin escribir archivos.
"""
import argparse
import hashlib
import json
from pathlib import Path
import struct

ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"
OUT = DOCS / "estudio/modelos"
DATA = DOCS / "assets/modelos-datos.js"

# Los mapas externos conservan sus rutas reales. Los internos se extraen
# byte por byte del buffer binario del GLB, una sola vez por imagen distinta.
def relative(path):
    return path.relative_to(DOCS).as_posix() if path.is_relative_to(DOCS) else "../"+path.relative_to(ROOT).as_posix()


def glb(path, embedded):
    raw = path.read_bytes()
    magic, version, length, size, chunk = struct.unpack_from("<4sIII4s", raw)
    assert (magic, version, length, chunk) == (b"glTF", 2, len(raw), b"JSON"), path
    doc = json.loads(raw[20:20+size])
    prims = [p for mesh in doc["meshes"] for p in mesh["primitives"]]
    mats = {p["material"] for p in prims if "material" in p}
    triangles = sum(doc["accessors"][p.get("indices", p["attributes"]["POSITION"])]["count"]//3
                    for p in prims if p.get("mode", 4) == 4)
    textures = []
    for index, image in enumerate(doc.get("images", [])):
        # Un GLB puede conservar el material de otra pieza del exportador.
        used = []
        for i in sorted(mats):
            material = doc["materials"][i]
            for key, value in (material | material.get("pbrMetallicRoughness", {})).items():
                if key.endswith("Texture") and doc["textures"][value["index"]]["source"] == index:
                    used.append(material.get("name", str(i)))
        if "uri" in image:
            link = (path.parent/image["uri"]).resolve()
            name = link.stem
            origin = "GLB externo"
        else:
            view = doc["bufferViews"][image["bufferView"]]
            assert view["buffer"] == 0 and raw[size+24:size+28] == b"BIN\0"
            start = size + 28 + view.get("byteOffset", 0)
            content = raw[start:start+view["byteLength"]]
            ext = {"image/jpeg": ".jpg", "image/png": ".png"}[image["mimeType"]]
            assert len(content) == view["byteLength"] and content.startswith((b"\x89PNG", b"\xff\xd8"))
            link = OUT / "mapas" / (hashlib.sha256(content).hexdigest()[:16]+ext)
            embedded[link] = content
            name = image["name"]
            origin = "Dentro del GLB"
        textures.append((name, relative(link), origin, list(dict.fromkeys(used))))
    return {"path": relative(path), "triangles": triangles, "textures": textures}


# El resto de los recursos se asocia aquí porque los asignan escenas, scripts
# o variantes del vestuario durante el juego. Las rutas parten del repositorio.
A, B, C, D, E, F, G = ("Aeronaves", "Buques", "Cargas y equipo", "Personajes",
                       "Escenarios", "Radio e instrumentos", "Entorno")
OK, WIP, TODO, OLD = "Hecho", "Provisorio", "Por hacer", "Archivo"
catalog = []


def add(key, group, status, name, missions, note, files="", maps="", photo="", ref="", empty=""):
    row = dict(id=key, group=group, state=status, name=name, missions=missions.split(),
               note=note, files=files.split(), maps=maps.split(), photo=photo, ref=ref, empty=empty)
    if group == A:
        row["flight"] = "aviones.html#" + key
    catalog.append(row)


# Las misiones indican dónde se usa o se prevé reutilizar el recurso.
add("a4b", A, OK, "A-4B Skyhawk", "1 6", "Cuatro matrículas de Trueno. La carga de bombas se instala aparte.",
    "scenes/A4B.tscn data/campaign/a4b.tres data/campaign/a4b_flight.tres shaders/aeronave_hangar.gdshader tools/skyhawk.py tools/skyhawk_paint.py",
    "a4b_numerales cielo oleaje pavimento",
    "estudio/a4b-planta.jpg")
add("sue", A, OK, "Super Étendard", "2 5", "3-A-202 y 3-A-203. La sonda y el tren desplegados se agregan en Godot.",
    "scenes/SuperEtendard.tscn data/campaign/sue.tres data/campaign/sue_flight.tres assets/models/sue_chapa.tres tools/etendard.py tools/etendard_paint.py",
    "cielo oleaje", "estudio/sue-babor.webp", "agave.html#equipo")
add("kc130", A, OK, "KC-130H Hércules", "1 2 5", "TC-70 en Trueno y TC-69 en Sheffield. Comparten camuflaje. En vuelo se ven las hélices en movimiento y las dos mangueras.",
    "scenes/KC130Exterior.tscn scenes/KC130.tscn src/world/refuel_stage.gd data/campaign/rev_tc70.tres data/campaign/rev_tc69.tres "
    "shaders/hercules.gdshader shaders/helice.gdshader tools/hercules.py tools/hercules_paint.py",
    "cielo", "estudio/kc130-contacto.webp")
add("neptune", A, WIP, "SP-2H Neptune", "2", "Doble del 2-P-112 en la apertura. Faltan fuselaje, motores, cabina y pintura definitivos.",
    "scenes/Neptune.tscn src/world/neptune.gd", photo="estudio/sheffield-explorador.webp")
add("machi", A, TODO, "Aermacchi MB-339A", "3 4", "Avión de Crippa en San Carlos. También figura en el episodio de Pradera del Ganso.",
    photo="moodboard/mb339.jpg", ref="misiones.html#m3")
add("pucara", A, TODO, "IA-58 Pucará", "4", "Bimotor jugable de la misión terrestre.", photo="moodboard/pucara_flight.jpg", ref="misiones.html#m4")
add("a4c", A, TODO, "A-4C Skyhawk", "5", "Variante para la sección Zonda. Evaluar qué piezas se pueden reutilizar del A-4B.",
    ref="misiones.html#m5")
add("scout", A, TODO, "Westland Scout", "4", "Helicóptero del episodio de Pradera del Ganso.", ref="misiones.html#m4")
add("harrier", A, TODO, "Sea Harrier FRS.1", "", "Amenaza en la ficha de aviones. Su aparición en una misión queda por definir.",
    photo="moodboard/seaharrier.jpg")
add("formosa", B, OK, "ELMA Formosa", "1", "Mercante de Trueno. El material genera desgaste y marcas de daño. El ruido alimenta el humo.",
    "scenes/ships/Formosa.tscn src/ships/ship.gd shaders/buque.gdshader tools/formosa.py", "oleaje", "estudio/formosa.png", "formosa.md")
add("ficha", B, WIP, "Contacto de la carta", "2", "Silueta genérica de la mesa del Neptune. El exterior del Sheffield sigue pendiente.",
    "scenes/NavalContact.tscn src/world/naval_contact.gd", photo="estudio/sheffield-neptune.webp", ref="sheffield.html#sistemas")
add("sheffield", B, TODO, "HMS Sheffield", "2", "Exterior del destructor Type 42. La versión jugable usa el puente y contactos anónimos.",
    photo="moodboard/sheffield.jpg", ref="sheffield.html#regreso")
add("argonaut", B, TODO, "HMS Argonaut", "3", "Fragata de la pasada de San Carlos.", photo="moodboard/argonaut.jpg", ref="misiones.html#m3")
add("anfibios", B, TODO, "Flota de San Carlos", "3", "Otros buques y transportes para el reconocimiento. Falta definir el reparto.", ref="misiones.html#m3")
add("invincible", B, TODO, "HMS Invincible", "5", "Portaaviones de la quinta misión.", photo="moodboard/invincible.jpg", ref="misiones.html#m5")
add("exeter", B, TODO, "HMS Exeter", "5", "Escolta Type 42. La foto es una referencia de clase.", photo="moodboard/type42.jpg", ref="misiones.html#m5")
add("galahad", B, TODO, "RFA Sir Galahad", "6", "Buque de desembarco de Bahía Agradable. Estudiar una base común con el Sir Tristram.", ref="misiones.html#m6")
add("tristram", B, TODO, "RFA Sir Tristram", "6", "Segundo buque de desembarco de Bahía Agradable.", photo="moodboard/sir_tristram.jpg", ref="misiones.html#m6")
add("buque-lab", B, WIP, "Buque del polígono", "P", "Blanco de práctica con casco y torre esquemáticos.", "src/combat/enemy_ship.gd", ref="gdd.html#godot")
add("mercante", B, OLD, "Mercante original", "", "Primera silueta de carga, anterior al Formosa.", ref="formosa.md")
add("sue_carga", C, OK, "AM39, pilones y depósito", "2 5", "Conjunto separable del Super Étendard. Comparte los mapas de chapa con la célula.",
    "data/weapons/sue_am39.tres assets/models/sue_chapa.tres", photo="estudio/sue-carga.webp", ref="armamento.html#exocet")
add("brp", C, OK, "Bomba BRP-250", "1 6", "Cuerpo de la bomba frenada. El acabado usa el mapa compartido de desgaste.",
    "scenes/weapons/BRP.tscn src/world/store_model.gd shaders/carga_exterior.gdshader", "pavimento", "estudio/armamento-godot.jpg", "armamento.html#trueno")
add("ter", C, OK, "Soporte triple TER", "1 6", "Portabombas ventral del A-4B.", "scenes/weapons/TER.tscn src/world/store_model.gd", "pavimento", ref="armamento.html#trueno")
add("paracaidas", C, OK, "Paracaídas de frenado", "1 6", "Campana y suspentes de la BRP desplegados.", "src/world/brake_chute.gd", ref="armamento.html#practica", empty="Malla con color de vértice")
add("canasta", C, OK, "Canasta de reabastecimiento", "1 2 5", "Se acopla al extremo de cada manguera del Hércules.", "src/world/refuel_stage.gd", photo="estudio/sheffield-cita.webp", ref="aviones.html#apoyo")
add("tren", C, WIP, "Tren, flaps y sonda del SUE", "2 5", "Piezas móviles. La vista las reúne desplegadas para poder revisar el montaje.",
    "src/world/flight_fittings.gd scenes/SuperEtendard.tscn data/campaign/sue.tres", photo="estudio/sheffield-pista.webp",
    ref="sheffield.html#pista", empty="Piezas sin mapas propios. La pintura figura en el Super Étendard.")
add("casco", C, OK, "Casco de vuelo", "1", "Casco y visor de la mesa. El equipo de los pilotos usa el mismo acabado.",
    "tools/casco_vuelo.py shaders/casco.gdshader shaders/visor_casco.gdshader", "esmalte_casco sarga cuero", "estudio/personal/trueno-casco-vuelo.jpg", "personal.html")
add("practica", C, OK, "Carga de práctica", "P", "Malla usada en el polígono.", "src/sandbox.gd", ref="gdd.html#godot")
add("ensayo", C, OLD, "Carga de laboratorio", "P", "Volumen de prueba para verificar soportes.", "scenes/weapons/LabStore.tscn")
add("machi-carga", C, TODO, "Equipo exterior del MB-339A", "3", "Contenedores y lanzadores previstos para el avión de San Carlos.", ref="misiones.html#m3")
add("pucara-carga", C, TODO, "Cargas del Pucará", "4", "Conjunto de soportes y cargas para la variante de campaña.", ref="misiones.html#m4")
add("defensas", C, TODO, "Defensas de superficie", "3 4 5", "Montajes navales y piezas terrestres. El Rapier ilustra la defensa de San Carlos.",
    photo="moodboard/rapier.jpg", ref="armamento.html#britanico")

for who, name, profile, suit in [
    ("uno", "Trueno Uno", "piloto_a", "oliva"), ("dos", "Trueno Dos", "piloto_b", "verde"),
    ("jefe", "Oficial de Operaciones", "oficial", "campera")]:
    insignia = "brigadier" if who == "jefe" else "grupo5 esmalte_casco"
    flight_gear = "" if who == "jefe" else f" data/personal/equipo/{suit}_vuelo.tres"
    add("elenco-"+who, D, OK, name, "1", "Campera de servicio y distintivos de grado." if who=="jefe" else "Piloto de la mesa. El traje y los accesorios cambian según el puesto.",
        f"data/personal/fichas/{profile}.tres data/personal/equipo/{suit}.tres{flight_gear} art/animacion/trueno.blend tools/personal_mh.py tools/vestuario.py",
        f"{who}_matiz {who}_relieve sarga cuero brevet {insignia}", f"estudio/personal/trueno-{'oficial' if who=='jefe' else 'elenco'}.jpg", "personal.html")
add("mecanicos", D, OK, "Mecánicos de plataforma", "1", "Usan los cuerpos de Uno y Dos con ropa de tierra. La vista muestra la variante de Uno.",
    "src/world/hangar_mechanic.gd data/personal/equipo/tierra.tres assets/models/tripulacion/uno.glb assets/models/tripulacion/dos.glb",
    "sarga cuero", ref="personal.html")
add("naval", D, WIP, "Tripulación naval", "2", "Un mismo doble para el personal del Neptune, los aviadores y el puente británico. Faltan los repartos definitivos.",
    "scenes/NavalCrew.tscn src/world/naval_crew.gd", photo="estudio/sheffield-mesa.webp", ref="sheffield.html#guion")
add("ffaa", D, TODO, "Personal de tierra de M4", "4", "Figuras de la escena terrestre. Cantidad y vestuario por definir.", photo="moodboard/soldiers.jpg", ref="misiones.html#m4")
for who, name in [("uno","Uno"), ("dos","Dos"), ("jefe","Oficial")]:
    add("prueba-"+who, D, OLD, name+" · ensayo de cuerpo", "1", "Versión de comparación del estudio de personal.",
        "tests/Personal.tscn tests/personal/revision.gd", ref="figura-humana.html")
for who, name in [("uno","Uno"),("dos","Dos"),("jefe","Oficial"),("mecanico","Mecánico")]:
    add("personal_"+who, D, OLD, name+" · cuerpo anterior", "", "Cuerpo modular del prototipo, sin cabeza. Conservado para referencia.", "tools/personal.py", ref="figura-humana.html")

add("hangar", E, OK, "Hangar de Río Gallegos", "1", "Estructura, equipos de taller y utilería. El GLB reúne las piezas antes de montar el decorado.",
    "scenes/Hangar.tscn src/world/hangar.gd tools/hangar.py", "pavimento esmalte_casco tablero costa cielo", "estudio/personal/trueno-hangar.jpg", "personal.html")
add("mesa", E, OK, "Mesa y carta de Trueno", "1", "Tablero, jarro y materiales de la carta. Son piezas del hangar.",
    "assets/models/hangar.glb src/world/planning_chart.gd shaders/tablero.gdshader", "tablero esmalte_casco costa pavimento", "estudio/personal/trueno-mesa.jpg", "personal.html")
add("rio-grande", E, WIP, "Río Grande y puesto del Neptune", "2", "Decorado de la previa y el regreso. Estructura, carta y puestos provisionales.",
    "scenes/NavalMesa.tscn scenes/NavalRegreso.tscn src/world/naval_film.gd", photo="estudio/sheffield-mesa.webp",ref="sheffield.html#guion")
add("pista", E, WIP, "Pista de Río Grande", "2 5", "Geometría de pista y señalización funcional. Falta ambientar la base.",
    "scenes/Runway.tscn src/world/runway.gd", photo="estudio/sheffield-pista.webp",ref="sheffield.html#pista")
add("puente", E, WIP, "Puente del Sheffield", "2", "Interior de la escena posterior al regreso. Falta el detalle de época.",
    "scenes/NavalPuente.tscn src/world/naval_film.gd", photo="estudio/sheffield-puente.webp",ref="sheffield.html#regreso")
add("san-carlos", E, TODO, "San Carlos y su costa", "3", "Estrecho y zona del desembarco. La imagen es una referencia de relieve costero.",
    photo="moodboard/coast_cliffs.jpg", ref="misiones.html#m3")
add("condor", E, TODO, "Pradera del Ganso y BAM Cóndor", "4", "Base y terreno. La foto sirve de referencia para el color y la textura de la turba.",
    photo="moodboard/malvinas_coast.jpg", ref="misiones.html#m4")
add("bahia", E, TODO, "Bahía Agradable", "6", "Costa y zona de fondeo para el cierre de campaña. Referencia de roca costera.",
    photo="moodboard/coast_rocks.jpg", ref="misiones.html#m6")

add("panel", F, OK, "Instrumental y cabinas", "1 2", "Tablero dibujado en pantalla con variantes por avión. La vista del SUE incluye el panel Agave.",
    "src/ui/cockpit_frame.gd src/ui/flight_panel.gd src/campaign/naval_panel.gd", "panel rumbo", "estudio/sheffield-cabina.webp", "agave.html")
add("rostros", F, OK, "Retratos de radio", "1 2", "Hojas 2D del piloto, numerales y torre. El diálogo elige la expresión.",
    "scenes/radio/piloto.tscn scenes/radio/numeral.tscn scenes/radio/torre.tscn scenes/radio/trueno_tres.tscn scenes/radio/trueno_cuatro.tscn",
    "piloto numeral trueno_tres trueno_cuatro torre", "estudio/seccion-godot.jpg", "personal.html")
add("perfiles", F, OK, "Retratos de hangar", "1", "Alternativa 2D de la mesa. Incluye la hoja anterior de Operaciones.",
    "data/campaign/trueno_1982_radio.tres data/campaign/trueno_radio.tres", "uno dos jefe oficial", "estudio/personal/trueno-silueta.jpg", "personal.html")
add("radio_operaciones", F, OK, "Operaciones · busto", "1", "Busto 3D disponible en la escena de radio.", "scenes/radio/operaciones.tscn", ref="personal.html")
for who, name in [("piloto","Piloto"), ("numeral","Numeral"), ("torre","Torre")]:
    add("radio_"+who, F, OLD, name+" · busto", "", "Versión 3D anterior a las hojas de expresiones.", ref="personal.html")
add("bandera", F, OLD, "Parche de bandera", "1", "Prueba de distintivo independiente en el vestuario.", "tests/campaign/film_smoke.gd", "bandera", ref="personal.html")

add("costa", G, OK, "Costa de referencia", "1", "Silueta de tierra de la travesía. El humo se agrega en la escena.", "src/world/silent_pass.gd", "oleaje", "estudio/cruce-godot.jpg", "gdd.html#arte")
add("mar", G, OK, "Océano y espuma", "1 2 P", "Superficie dinámica, reflejos, rompiente y spray.", "src/world/ocean_surface.gd src/world/sea_spray.gd", "oleaje rompiente cielo", "estudio/mar-actual.jpg", "gdd.html#arte")
add("cielo", G, OK, "Cielo, nubes y bruma", "1 2 P", "Cielo panorámico, capas de estratos y bancos de bruma.", "src/world/cloud_layer.gd src/world/south_atlantic.gd", "cielo estratos oleaje", "estudio/nubes.jpg", "gdd.html#arte")

MATERIALS = "Materiales compartidos"
add("vestuario", MATERIALS, OK, "Uniformes y calzado", "1",
    "Atlas original, copia del uniforme dentro del GLB, pliegues, oclusión, borceguís y tramas de tela y cuero.",
    "shaders/indumentaria.gdshader shaders/equipo_trueno.gdshader tools/vestuario.py",
    photo="estudio/personal/trueno-variantes.jpg", ref="personal.html")
add("distintivos", MATERIALS, OK, "Distintivos del personal", "1",
    "Brevet de piloto, escudo del Grupo 5 y grado del oficial. La ficha de equipo determina qué lleva cada persona.",
    "src/world/crew_model.gd data/personal/equipo/oliva.tres data/personal/equipo/verde.tres data/personal/equipo/campera.tres",
    photo="estudio/personal/calce-mameluco.webp", ref="personal.html")
add("piel", MATERIALS, OK, "Piel y cejas", "1",
    "Cada cuerpo usa un atlas para la piel y las manos. El matiz y el relieve de la cara están en la fila de cada personaje.",
    "shaders/piel_trueno.gdshader shaders/cejas.gdshader tools/trueno_uno.py",
    photo="estudio/personal/rostros-actual-frente.jpg", ref="personal.html")
add("materiales-ensayo", MATERIALS, OLD, "Materiales de los ensayos", "1",
    "Texturas comunes de las pruebas de cuerpo y del prototipo modular.",
    "tests/personal/revision.gd tools/personal.py", photo="estudio/personal/rostros-antes-frente.jpg", ref="figura-humana.html")

# La clave es la fila donde se ve el mapa. Cada par indica de dónde se lee y
# con qué nombres. Para los GLB importa el archivo, dos «Manos» pueden diferir.
MAP_HOMES = {
    "mar": [("mar", "oleaje")],
    "cielo": [("cielo", "cielo")],
    "hangar": [("hangar", "pavimento")],
    "mesa": [("mesa", "tablero costa")],
    "casco": [("casco", "esmalte_casco")],
    "sue": [("sue", "sue_pintura sue_orm sue_matriculas sue_normal")],
    "vestuario": [("elenco-uno", "equipo Uniforme Pliegues Oclusion Borceguis sarga cuero")],
    "distintivos": [("elenco-uno", "brevet grupo5"), ("elenco-jefe", "brigadier")],
    "piel": [("elenco-uno", "Manos Cejas"), ("elenco-dos", "Manos"), ("elenco-jefe", "Manos")],
    "elenco-jefe": [("elenco-jefe", "Oclusion")],
    "materiales-ensayo": [("prueba-uno", "Tejido Borceguis Ojos"), ("personal_uno", "personal")],
}


def group_maps(records):
    """Publicar cada imagen una vez y enlazar sus usos desde las demás filas."""
    rows = {row["id"]: row for row in records}
    sources = {key: row["maps"] for key, row in rows.items()}
    homes = {}
    for owner, bindings in MAP_HOMES.items():
        for source, names in bindings:
            for name in names.split():
                matches = [m for m in sources[source] if m[0] == name]
                if len(matches) != 1 or matches[0][1] in homes:
                    raise SystemExit(f"Revisar MAP_HOMES para {source} / {name}")
                homes[matches[0][1]] = (owner, source, matches[0])

    for row in records:
        row["maps"], row["shared"] = [], []
    published = {}
    for key, textures in sources.items():
        for texture in textures:
            name, url, origin, usage = texture
            if url in published and url not in homes:
                raise SystemExit(f"Definí una fila en MAP_HOMES para {url}")
            owner, source, canonical = homes.get(url, (key, key, texture))
            if url not in published:
                target = rows[owner]["maps"]
                published[url] = len(target)
                glb_path = rows[source]["files"][0] if canonical[2] == "Dentro del GLB" else ""
                target.append((*canonical, glb_path))
            if owner != key:
                rows[key]["shared"].append(dict(owner=owner, index=published[url], name=name,
                                                unused=origin == "GLB externo" and not usage))
    return len(published)


def write(path, data, check):
    if check:
        if not path.is_file() or path.read_bytes() != data:
            raise SystemExit("Hace falta regenerar "+str(path.relative_to(ROOT)))
    else:
        path.parent.mkdir(parents=True, exist_ok=True)
        path.write_bytes(data)


def export(check):
    images, models = {}, {}
    for folder, prefix in [("assets/models",""), ("assets/models/tripulacion","elenco-"), ("tests/personal","prueba-")]:
        for p in sorted((ROOT/folder).glob("*.glb")):
            models[prefix+p.stem] = glb(p, images)
    external = {}
    for path in sorted((ROOT/"assets").rglob("*")):
        if path.suffix.lower() in {".svg", ".png", ".jpeg", ".jpg", ".webp"}:
            if path.stem in external:
                raise SystemExit(f"Nombre de textura ambiguo: {path.stem}")
            external[path.stem] = relative(path)
    for p, content in images.items():
        write(p, content, check)
    ids = [item["id"] for item in catalog]
    assert len(set(ids)) == len(ids)
    assert set(models) <= set(ids), "GLB sin clasificar: "+str(set(models)-set(ids))
    associated = set()
    records = []
    for item in catalog:
        key = item["id"]
        model = models.get(key, {})
        paths = ["../"+p for p in item["files"]]
        if model:
            paths.insert(0,model["path"])
        textures = list(model.get("textures", []))
        if key=="mecanicos":
            # Los cuerpos se vuelven a vestir. El mecánico no usa cejas ni insignias.
            for person in ["elenco-uno", "elenco-dos"]:
                for name, path, _, usage in models[person]["textures"]:
                    if name!="Cejas" and path not in {m[1] for m in textures}:
                        textures.append((name, path, "GLB de "+person.split("-")[1].title(), usage))
        if key.startswith("elenco-") or key=="mecanicos":
            textures.append(("equipo", external["equipo"], "Atlas fuente de Uniforme", []))
        textures.extend((name, external[name], "Godot", []) for name in item["maps"])
        associated.update(p for _,p,_,_ in textures)
        turn = bool(model or key in {"neptune","naval","ficha","brp","ter","ensayo","paracaidas","buque-lab","tren","mecanicos"})
        urls = paths + [item["photo"],item["ref"],item.get("flight")] + [m[1] for m in textures]
        if turn:
            urls += ["estudio/modelos/"+key+suffix for suffix in (".webp","-giro.webp")]
        for url in filter(None,urls):
            path, _, anchor = url.partition("#")
            file = DOCS/path
            if not file.is_file():
                raise SystemExit("Falta "+url+" en "+key)
            if anchor and f'id="{anchor}"' not in file.read_text(encoding="utf-8"):
                raise SystemExit("Falta el apartado "+url+" en "+key)
        records.append(item | {"files": paths, "maps":textures, "turn":turn, "tris":model.get("triangles",0)})
    unused = set(external.values())-associated
    if unused:
        raise SystemExit("Mapas sin asociar: "+str(sorted(unused)))
    count = group_maps(records)
    if count != len(external) + len(images):
        raise SystemExit("La cantidad de mapas publicados difiere de los originales")
    content = "// Generado con python3 tools/inventario.py\nconst inventario = [\n"
    content += ",\n".join("  "+json.dumps(record,ensure_ascii=False) for record in records)+"\n]\n"
    write(DATA, content.encode(), check)
    print(f"{len(catalog)} filas · {len(models)} GLB · {sum(r['turn'] for r in records)} vistas giratorias")
    print(f"{count} mapas únicos · {len(external)} externos · {len(images)} internos")
    print(" · ".join(f"{k} {sum(row['state']==k for row in records)}" for k in (OK,WIP,TODO,OLD)))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--check", action="store_true")
    export(parser.parse_args().check)
