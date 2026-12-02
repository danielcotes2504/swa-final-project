#!/usr/bin/env python3
"""Renderiza workspace.dsl (subconjunto de Structurizr DSL) a PNG con Graphviz.

Uso:  python3 render.py [workspace.dsl] [carpeta_salida]

Es un renderizador propio y minimalista: lee el mismo DSL que Structurizr
(vistas systemContext, container, component, deployment y dynamic) y dibuja
con `dot`. Para el aspecto oficial, abrir el DSL con Structurizr (CLI o Lite).
Solo usa la biblioteca estándar de Python y el binario `dot`.
"""
import re
import subprocess
import sys
import tempfile
import textwrap
from html import escape
from pathlib import Path

HERE = Path(__file__).resolve().parent
DSL = Path(sys.argv[1]) if len(sys.argv) > 1 else HERE / "workspace.dsl"
OUT = Path(sys.argv[2]) if len(sys.argv) > 2 else HERE / "png"

TOKEN = re.compile(r'"((?:[^"\\]|\\.)*)"|(\S+)')


def toks(text):
    return [a if a or not b else b for a, b in TOKEN.findall(text)]


# ----------------------------------------------------------------------------
# Modelo
# ----------------------------------------------------------------------------
class El:
    def __init__(self, id, kind, name, desc="", tech="", tags=(), parent=None, ref=None):
        self.id, self.kind, self.name, self.desc, self.tech = id, kind, name, desc, tech
        self.tags, self.parent, self.ref = list(tags), parent, ref
        self.children = []


els = {}          # id -> El (modelo y despliegue)
rels = []         # (src, dst, desc, tech)
envs = {}         # nombre de entorno -> [ids de nodos raíz]
views = []        # dict por vista
styles = {}       # tag -> {background, color, shape}
rel_style = {}
inst_n = [0]


def add(el):
    els[el.id] = el
    if el.parent:
        els[el.parent].children.append(el.id)
    return el


def parse(text):
    section = None
    stack = []                # (tipo, id|None)
    cur_view = None
    cur_style = None
    env = None
    for raw in text.splitlines():
        line = "" if raw.strip().startswith("#") else raw.strip()
        if not line:
            continue
        opens = line.endswith("{")
        if opens:
            line = line[:-1].strip()
        if line == "}":
            kind, _ = stack.pop()
            if kind == "view":
                cur_view = None
            elif kind == "style":
                cur_style = None
            elif kind == "env":
                env = None
            elif kind == "model":
                section = None
            elif kind == "views":
                section = None
            continue
        parent_id = next((i for k, i in reversed(stack) if k in ("elem", "dnode")), None)

        if line.startswith("workspace"):
            stack.append(("ws", None)) if opens else None
            continue
        if line == "model":
            section = "model"; stack.append(("model", None)); continue
        if line == "views":
            section = "views"; stack.append(("views", None)); continue

        if section == "model":
            m = re.match(r'^(?:(\w+)\s*=\s*)?(person|softwareSystem|container|component|deploymentNode|infrastructureNode|deploymentEnvironment)\b\s*(.*)$', line)
            if m:
                ident, kind, rest = m.groups()
                if ident is None:
                    inst_n[0] += 1
                    ident = f"anon{inst_n[0]}"
                a = toks(rest)
                if kind == "deploymentEnvironment":
                    env = a[0]; envs[env] = []
                    stack.append(("env", None)); continue
                g = lambda i: a[i] if len(a) > i else ""
                if kind in ("person", "softwareSystem"):
                    el = El(ident, kind, g(0), g(1), "", [t for t in g(2).split(",") if t])
                elif kind in ("container", "component"):
                    el = El(ident, kind, g(0), g(1), g(2), [t for t in g(3).split(",") if t], parent=parent_id)
                else:  # deploymentNode / infrastructureNode
                    el = El(ident, kind, g(0), g(1), g(2), [], parent=parent_id)
                    if parent_id is None:
                        envs[env].append(ident)
                add(el)
                if opens:
                    stack.append(("dnode" if kind == "deploymentNode" else "elem", ident))
                continue
            m = re.match(r'^containerInstance\s+(\w+)', line)
            if m:
                inst_n[0] += 1
                ref = els[m.group(1)]
                iid = f"inst{inst_n[0]}"
                add(El(iid, "instance", ref.name, ref.desc, ref.tech, ref.tags, parent=parent_id, ref=ref.id))
                if parent_id is None:
                    envs[env].append(iid)
                continue
            m = re.match(r'^(\w+)\s*->\s*(\w+)\s*(.*)$', line)
            if m:
                a = toks(m.group(3))
                rels.append((m.group(1), m.group(2), a[0] if a else "", a[1] if len(a) > 1 else ""))
                continue
            m = re.match(r'^(\w+)$', line)
            if m and opens and m.group(1) in els:
                stack.append(("elem", m.group(1))); continue
            if opens:
                stack.append(("other", None))
            continue

        if section == "views":
            if cur_style is not None:
                p = line.split(None, 1)
                if len(p) == 2:
                    cur_style[p[0]] = p[1].strip()
                continue
            m = re.match(r'^(systemContext|container|component|deployment|dynamic)\s+(.*)$', line)
            if m and opens:
                a = toks(m.group(2))
                v = dict(type=m.group(1), scope=a[0], include=[], layout="tb", steps=[])
                if v["type"] == "deployment":
                    v["env"], v["key"], v["title"] = a[1], a[2], a[3] if len(a) > 3 else a[2]
                else:
                    v["key"], v["title"] = a[1], a[2] if len(a) > 2 else a[1]
                views.append(v); cur_view = v; stack.append(("view", None)); continue
            if cur_view is not None:
                if line.startswith("include"):
                    cur_view["include"] += line.split()[1:]
                elif line.startswith("autolayout"):
                    p = line.split()
                    cur_view["layout"] = p[1] if len(p) > 1 else "tb"
                else:
                    m = re.match(r'^(\w+)\s*->\s*(\w+)\s*(.*)$', line)
                    if m:
                        a = toks(m.group(3))
                        cur_view["steps"].append((m.group(1), m.group(2), a[0] if a else ""))
                continue
            if line == "styles":
                stack.append(("styles", None)); continue
            m = re.match(r'^(element|relationship)\s+"([^"]+)"$', line)
            if m and opens:
                d = {}
                (styles if m.group(1) == "element" else rel_style)[m.group(2)] = d
                cur_style = d; stack.append(("style", None)); continue
            if opens:
                stack.append(("other", None))


# ----------------------------------------------------------------------------
# Utilidades de modelo
# ----------------------------------------------------------------------------
def ancestors(i):
    out = []
    while els[i].parent:
        i = els[i].parent
        out.append(i)
    return out


def rep(i, visible):
    if i in visible:
        return i
    for a in ancestors(i):
        if a in visible:
            return a
    return None


def model_rels():
    return [r for r in rels if els[r[0]].kind != "deploymentNode" and els[r[1]].kind != "deploymentNode"
            and els[r[0]].kind not in ("infrastructureNode",) and els[r[1]].kind not in ("infrastructureNode",)]


def visible_edges(visible):
    """Relaciones entre elementos visibles; las implícitas solo si no hay una explícita."""
    direct, rolled = {}, {}
    for s, d, desc, tech in model_rels():
        rs, rd = rep(s, visible), rep(d, visible)
        if rs is None or rd is None or rs == rd:
            continue
        if rs == s and rd == d:
            direct.setdefault((rs, rd), []).append((desc, tech))
        else:
            rolled.setdefault((rs, rd), (desc, tech))
    edges = []
    for (a, b), lst in direct.items():
        for desc, tech in lst:
            edges.append((a, b, desc, tech))
    for (a, b), (desc, tech) in rolled.items():
        if (a, b) not in direct:
            edges.append((a, b, desc, tech))
    return edges


def top_level(i):
    return els[i].parent is None


def connected_outsiders(inside, allowed):
    """Elementos `allowed` (no incluidos) conectados con alguno de `inside`."""
    out = []
    for s, d, *_ in model_rels():
        for x, y in ((s, d), (d, s)):
            if x in inside and y not in inside and y in allowed and y not in out:
                out.append(y)
    return out


def descendants(i):
    out = []
    for c in els[i].children:
        out.append(c); out += descendants(c)
    return out


def select(view):
    t, S = view["type"], view["scope"]
    if t == "systemContext":
        inside = {S} | set(descendants(S))
        tops = [i for i, e in els.items() if e.kind in ("person", "softwareSystem") and i != S]
        return [S] + connected_outsiders(inside, set(tops))
    if t == "container":
        cs = [c for c in els[S].children if els[c].kind == "container"]
        inside = set(cs) | {d for c in cs for d in descendants(c)}
        tops = {i for i, e in els.items() if e.kind in ("person", "softwareSystem") and i != S}
        return cs + connected_outsiders(inside, tops)
    if t == "component":
        cs = [c for c in els[S].children if els[c].kind == "component"]
        inside = set(cs)
        allowed = {i for i, e in els.items() if e.kind in ("person", "softwareSystem", "container") and i != S}
        return cs + connected_outsiders(inside, allowed)
    return []


# ----------------------------------------------------------------------------
# Estilo y etiquetas
# ----------------------------------------------------------------------------
BASE_TAG = {"person": "Person", "softwareSystem": "Software System", "container": "Container",
            "component": "Component", "instance": "Container", "infrastructureNode": "Element"}


def style_of(e):
    tags = ["Element", BASE_TAG.get(e.kind, "Element")] + e.tags
    if e.kind == "instance":
        tags = ["Element", "Container"] + els[e.ref].tags
    st = {}
    for t in tags:
        st.update(styles.get(t, {}))
    return st


def darker(hexcol):
    h = hexcol.lstrip("#")
    r, g, b = (int(h[i:i + 2], 16) for i in (0, 2, 4))
    return "#%02x%02x%02x" % (int(r * .75), int(g * .75), int(b * .75))


def type_line(e):
    if e.kind == "person":
        return "[Persona]"
    if e.kind == "softwareSystem":
        return "[Sistema externo]" if "Externo" in e.tags else "[Sistema de software]"
    if e.kind == "container":
        return f"[Contenedor: {e.tech}]" if e.tech else "[Contenedor]"
    if e.kind == "component":
        return f"[Componente: {e.tech}]" if e.tech else "[Componente]"
    if e.kind == "instance":
        return f"[Instancia: {e.tech}]" if e.tech else "[Instancia]"
    if e.kind == "infrastructureNode":
        return f"[{e.tech}]" if e.tech else "[Infraestructura]"
    return ""


def node(e, nid, width=30):
    st = style_of(e)
    bg = st.get("background", "#438dd5")
    fg = st.get("color", "#ffffff")
    shape = {"Cylinder": "cylinder", "Pipe": "cds"}.get(st.get("shape"), "box")
    style = "filled" if shape != "box" else "rounded,filled"
    lines = "".join(f'<TR><TD>{escape(x)}</TD></TR>' for x in textwrap.wrap(e.desc, width)) if e.desc else ""
    label = (f'<<TABLE BORDER="0" CELLBORDER="0" CELLSPACING="1">'
             f'<TR><TD><B>{escape(e.name)}</B></TD></TR>'
             f'<TR><TD><FONT POINT-SIZE="9">{escape(type_line(e))}</FONT></TD></TR>'
             f'<TR><TD><FONT POINT-SIZE="4"> </FONT></TD></TR>'
             f'{lines.replace("<TD>", "<TD><FONT POINT-SIZE=\"9\">").replace("</TD>", "</FONT></TD>")}'
             f'</TABLE>>')
    peri = 2 if st.get("shape") in ("MobileDevicePortrait", "WebBrowser") else 1
    return (f'  {nid} [shape={shape}, style="{style}", fillcolor="{bg}", color="{darker(bg)}", '
            f'fontcolor="{fg}", margin="0.18,0.10", peripheries={peri}, label={label}];')


def edge_label(desc, tech, n=None, width=26):
    t = textwrap.wrap(desc, width)
    if n is not None and t:
        t[0] = f"{n}: {t[0]}"
    s = "\\n".join(x.replace('"', "'") for x in t)
    if tech:
        s += f"\\n[{tech}]"
    return s


GRAPH = ('digraph G {{\n  graph [rankdir={rd}, fontname="Helvetica", labelloc=t, fontsize=16, label="{title}", '
         'nodesep=0.55, ranksep=1.0, pad=0.4, compound=true, newrank=true, dpi=120, splines=true];\n'
         '  node [fontname="Helvetica", fontsize=11];\n'
         '  edge [fontname="Helvetica", fontsize=9, color="#707070", fontcolor="#404040", arrowsize=0.8];\n')


def gtitle(view):
    return view["title"].replace('"', "'")


def rankdir(view):
    return "LR" if view["layout"] == "lr" else "TB"


def render_basic(view):
    visible = select(view)
    vis = set(visible)
    out = [GRAPH.format(rd=rankdir(view), title=gtitle(view))]
    scope = view["scope"]
    boundary = view["type"] in ("container", "component")
    inner = [i for i in visible if els[i].kind in (("container",) if view["type"] == "container" else ("component",))]
    if boundary:
        b = els[scope]
        lbl = f'{b.name}\\n{type_line(b)}'
        out.append(f'  subgraph cluster_b {{ label="{lbl}"; style="dashed"; color="#444444"; fontsize=12;')
        for i in inner:
            out.append(node(els[i], i))
        out.append("  }")
    for i in visible:
        if i not in inner or not boundary:
            out.append(node(els[i], i))
    for a, b, desc, tech in visible_edges(vis):
        out.append(f'  {a} -> {b} [label="{edge_label(desc, tech)}"];')
    out.append("}")
    return "\n".join(out)


def render_dynamic(view):
    seen = []
    for s, d, _ in view["steps"]:
        for x in (s, d):
            if x not in seen:
                seen.append(x)
    out = [GRAPH.format(rd=rankdir(view), title=gtitle(view))]
    for i in seen:
        out.append(node(els[i], i))
    for n, (s, d, desc) in enumerate(view["steps"], 1):
        out.append(f'  {s} -> {d} [label="{edge_label(desc, "", n, 30)}", color="#505050", penwidth=1.4];')
    out.append("}")
    return "\n".join(out)


def leaves(i):
    e = els[i]
    if e.kind in ("instance", "infrastructureNode"):
        return [i]
    return [l for c in e.children for l in leaves(c)]


def render_deployment(view):
    out = [GRAPH.format(rd=rankdir(view), title=gtitle(view))]
    out[0] = out[0].replace("ranksep=1.0", "ranksep=1.1")

    def walk(i, depth):
        e = els[i]
        if e.kind == "deploymentNode":
            sub = f"{e.tech}" if e.tech else ""
            lbl = e.name + (f"\\n[{sub}]" if sub else "") + (f"\\n{e.desc}" if e.desc else "")
            shade = ["#f4f4f4", "#e9eef5", "#dde6f0", "#cfdcec"][min(depth, 3)]
            out.append(f'  subgraph cluster_{i} {{ label="{lbl}"; style="filled"; fillcolor="{shade}"; color="#888888"; fontsize=10;')
            for c in e.children:
                walk(c, depth + 1)
            out.append("  }")
        elif e.kind == "instance":
            out.append(node(e, i, 26))
        elif e.kind == "infrastructureNode":
            out.append(node(El(i, "infrastructureNode", e.name, e.desc, e.tech), i, 26).replace('fillcolor="#438dd5"', 'fillcolor="#7a7a7a"')
                       .replace('color="#326aa0"', 'color="#555555"'))

    for r in envs[view["env"]]:
        walk(r, 0)

    # aristas derivadas: instancias del mismo contenedor, misma zona cuando aplica
    by_ref = {}
    for i, e in els.items():
        if e.kind == "instance":
            by_ref.setdefault(e.ref, []).append(i)

    def zone(i):
        for a in ancestors(i):
            if els[a].name.startswith("Réplicas en zona"):
                return a
        return None
    done = set()
    for s, d, _, _ in rels:
        if s not in by_ref or d not in by_ref:
            continue
        for si in by_ref[s]:
            if zone(si) is None and si != by_ref[s][0]:
                continue
            targets = by_ref[d]
            same = [t for t in targets if zone(t) and zone(t) == zone(si)]
            ti = same[0] if same else targets[0]
            if (si, ti) in done:
                continue
            done.add((si, ti))
            out.append(f'  {si} -> {ti} [color="#9a9a9a", arrowsize=0.6];')
    # relaciones declaradas entre nodos de despliegue
    for s, d, desc, tech in rels:
        if els[s].kind in ("deploymentNode", "infrastructureNode") or els[d].kind in ("deploymentNode", "infrastructureNode"):
            ls, ld = leaves(s)[0], leaves(d)[0]
            attrs = [f'label="{edge_label(desc, tech)}"', 'color="#b03030"', 'fontcolor="#b03030"', "penwidth=1.5"]
            if els[s].kind == "deploymentNode":
                attrs.append(f"ltail=cluster_{s}")
            if els[d].kind == "deploymentNode":
                attrs.append(f"lhead=cluster_{d}")
            out.append(f'  {ls} -> {ld} [{", ".join(attrs)}];')
    out.append("}")
    return "\n".join(out)


def main():
    parse(DSL.read_text(encoding="utf-8"))
    OUT.mkdir(parents=True, exist_ok=True)
    tmp = tempfile.TemporaryDirectory()   # el DOT intermedio no se conserva
    dots = Path(tmp.name)
    for v in views:
        if v["type"] == "dynamic":
            src = render_dynamic(v)
        elif v["type"] == "deployment":
            src = render_deployment(v)
        else:
            src = render_basic(v)
        f = dots / f'{v["key"]}.dot'
        f.write_text(src, encoding="utf-8")
        png = OUT / f'{v["key"]}.png'
        subprocess.run(["dot", "-Tpng", str(f), "-o", str(png)], check=True)
        print("ok", png.name)


if __name__ == "__main__":
    main()
