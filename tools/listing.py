"""Accessible, script-free direct downloads, including historic releases."""
from html import escape as h
from urllib.parse import urlparse


def size(n):
    return f"{n / 1048576:.2f} MB" if n >= 1048576 else f"{n / 1024:.1f} KB"


def render(out, catalog):
    mods = catalog["mods"]
    nav, panels = [], []
    for m in sorted(mods, key=lambda m: ("合集阵营玩法卡牌美术其他".index(m["category"]), m["slug"])):
        title = h(m["title"])
        nav.append(f'<a href="#{m["slug"]}">{title}</a>')
        shots = "".join(
            f'<a href="{urlparse(s["url"]).path}"><img alt="{title} · {i}" loading="lazy" '
            f'src="{urlparse(s["url"]).path}"></a>'
            for i, s in enumerate(m["screenshots"], 1))
        releases = []
        for i, r in enumerate(m["versions"]):
            link = urlparse(r["url"]).path
            version = r["version"]
            releases.append(f"""<details{' open' if i == 0 else ''}>
            <summary>v{version}　{size(r['size'])}　·　LSCards ≥ {r['minClient']}</summary>
            <p>{h(r['notes'])}</p>
            <a class="action" href="{link}" download="{m['slug']}-{version}.kpack">下载 .kpack ↓</a>
            <code>SHA-256　{r['sha256']}</code></details>""")
        panels.append(f"""<article id="{m['slug']}">
        <div class="shots">{shots}</div>
        <div class="info"><small>{h(m['category'])}　 /　 {m['versions'][0]['collectible']} 张可组牌</small>
        <h2>{title}</h2><span>{h(m['author'])}　·　{h(m['license'])}</span>
        <p>{h(m['summary'])}</p>{''.join(releases)}</div></article>""")
    (out / "index.html").write_text(f"""<!doctype html>
<html lang="zh-CN"><meta charset="utf-8"><title>官方模组仓库 · LSCards</title>
<meta name="viewport" content="width=device-width,initial-scale=1">
<link rel="stylesheet" href="/style.css">
<header><strong>LSCards</strong><a href="https://cards.wd-fz.org/">打开游戏 ↗</a>
<a href="https://github.com/wd-fz/LSCards-Mods">提交模组 ↗</a></header>
<main><small>MOD LIBRARY　 /　 NO. {catalog['revision']:03}</small>
<h1>官方模组仓库</h1>
<p>在 LSCards 1.18.0 及以上版本打开「模组工坊 → 官方仓库」即可验证、安装和切换版本。
<br>也可以下载文件后手动导入。复用本体素材的版本需配合对应客户端使用。</p>
<nav>{''.join(nav)}</nav>
{''.join(panels)}
<footer><a href="/catalog.json">下载签名目录</a>　·　
<a href="https://github.com/wd-fz/LSCards-Mods/blob/main/README.md">来源与许可</a></footer>
</main></html>""")
    (out / "style.css").write_text("""
:root{color-scheme:dark;background:#0b181c;color:#ebede6;font:16px/1.6 system-ui,sans-serif}
body{margin:0 auto;max-width:1050px;padding:0 clamp(14px,4vw,42px)}
header,nav{display:flex;gap:18px;align-items:center;flex-wrap:wrap}
header{padding:20px 0;border-bottom:1px solid #405453;margin-bottom:56px;font-size:14px}
strong{letter-spacing:1.5px;font-size:19px;margin-right:auto}
a,summary{color:#94e3d2;text-underline-offset:4px;cursor:pointer}
small{color:#efbd76;letter-spacing:2px}h1,h2{line-height:1.2;margin:12px 0}
h1{font-size:clamp(32px,6vw,52px)}h2{font-size:30px}span,p,code{color:#b6c8c7}
nav{margin:28px 0;gap:10px}
nav a,.action{border:1px solid #405958;border-radius:6px;padding:6px 16px;text-decoration:none}
article{display:grid;grid-template-columns:38% 1fr;margin:24px 0;background:#14272b;border:1px solid #30484a;border-radius:12px;overflow:hidden;scroll-margin:18px}
article:target{border-color:#dfb470}
.shots{background:#102022;display:grid;align-content:center;gap:10px;padding:16px}
.shots a{display:block}img{display:block;object-fit:contain;width:100%;max-height:370px}
.info{padding:clamp(16px,4vw,34px);min-width:0;overflow-wrap:anywhere}
details{border-top:1px solid #395153;padding:12px 0}details p{font-size:14px}
.action,nav a:hover{background:#edc484;color:#102022;font-weight:650;display:inline-block}
code{display:block;margin-top:14px;font-size:12px}footer{margin:40px 0}
@media(max-width:700px){article{display:block}.shots{display:flex;align-items:center}.shots a{flex:1}img{max-height:230px}header{gap:10px;margin-bottom:28px}}
""")
