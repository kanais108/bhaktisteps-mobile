#!/usr/bin/env python3
"""Import only book-cover images associated with the official Vedabase library.
No book text is downloaded into app assets. Local preview only until reuse is approved.
"""
import argparse
import hashlib
import io
import json
import pathlib
import time
from urllib.parse import urlparse
from PIL import Image, ImageOps
from playwright.sync_api import sync_playwright

ROOT = pathlib.Path(__file__).resolve().parents[1]
OUT = ROOT / "assets" / "book_covers"
INDEX = "https://vedabase.io/en/library/"
KEYS = "bg sb cc noi kb nod iso ssr bbd tlc tqk pqpa bhakti bs cat josd owk pop poy rv sc tlk lob cabh spl rkd mbk".split()
MAX_BYTES = 5 * 1024 * 1024

def official(url):
    u = urlparse(url)
    return (u.scheme == "https" and not u.username and not u.password
            and u.port in (None, 443)
            and (u.hostname == "vedabase.io" or (u.hostname or "").endswith(".vedabase.io")))

# Find the image actually associated with the book's exact link. Do not
# guess a media filename or select unrelated artwork from a whole page.
EXTRACT = r"""
(keys) => {
 const root = '/en/library/';
 const bookKey = a => {
  try {
   const u = new URL(a.href, location.href);
   if (u.origin !== location.origin) return null;
   const m = u.pathname.match(/^\/en\/library\/([a-z0-9]+)\/?$/);
   return m && keys.includes(m[1]) ? m[1] : null;
  } catch { return null; }
 };
 const absolute = s => { try { return new URL(s,location.href).href; } catch { return null; } };
 const candidates = {};
 for (const a of document.querySelectorAll('a[href]')) {
  const key = bookKey(a);
  if (!key) continue;
  const items = candidates[key] ||= {};
  let node = a;
  for(let depth=0;node&&depth<4;depth++,node=node.parentElement) {
   const other = new Set([...node.querySelectorAll('a[href]')].map(bookKey).filter(Boolean));
   if ([...other].some(k=>k!==key)) break;
   const add=(raw,score)=> {
    if(!raw||raw.startsWith('data:')||raw.startsWith('blob:'))return;
    const url=absolute(raw); if(!url)return;
    items[url]=Math.max(items[url]||0,score);
   };
   for(const img of node.querySelectorAll('img')) {
    const coverHint = /cover|book/i.test([img.alt,img.className,img.getAttribute('src')].join(' '));
    const portrait = img.naturalWidth>0 && img.naturalHeight>=img.naturalWidth*1.05;
    const base=100-depth*20+(coverHint?10:0)+(portrait?5:0);
    for(const src of [img.currentSrc,img.getAttribute('data-src'),img.getAttribute('data-lazy-src'),img.getAttribute('src')]) add(src,base);
   }
   for(const el of [node,...node.querySelectorAll('[style], [class*="cover"], [class*="book-image"]')]) {
    const bg=getComputedStyle(el).backgroundImage;
    for(const match of bg.matchAll(/url\(["']?([^"')]+)["']?\)/g)) add(match[1],80-depth*20);
   }
  }
 }
 return Object.fromEntries(Object.entries(candidates).map(([key,values])=>[key,Object.entries(values).sort((a,b)=>b[1]-a[1])]));
}
"""

def image_bytes(context, url):
    if not official(url):
        raise ValueError("not an official HTTPS Vedabase host")
    response = context.request.get(url, timeout=20000, max_redirects=0)
    if not response.ok:
        raise ValueError(f"HTTP {response.status}")
    if not official(response.url):
        raise ValueError("unexpected response host")
    mime = response.headers.get("content-type", "").lower()
    if not mime.startswith("image/"):
        raise ValueError("not an image")
    raw = response.body()
    if len(raw) > MAX_BYTES:
        raise ValueError("image too large")
    with Image.open(io.BytesIO(raw)) as original:
        if original.width * original.height > 16_000_000:
            raise ValueError("image dimensions too large")
        image = ImageOps.exif_transpose(original)
        w,h=image.size
        if w<55 or h<75 or not 1.06<=h/w<=2.2:
            raise ValueError(f"not a portrait cover ({w}x{h})")
        image.thumbnail((360, 520), Image.Resampling.LANCZOS)
        result=Image.new("RGB",image.size,"white")
        if image.mode in ("RGBA","LA") or "transparency" in image.info:
            rgba=image.convert("RGBA");result.paste(rgba,mask=rgba.getchannel("A"))
        else:
            result.paste(image.convert("RGB"))
        buf=io.BytesIO()
        result.save(buf,format="JPEG",quality=88,optimize=True)
        return buf.getvalue(),result.size

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--overrides",type=pathlib.Path,help="Optional JSON object mapping catalogue keys to manually verified official cover URLs")
    parser.add_argument("--browser-channel", choices=["chrome", "msedge", "chromium"], default="chromium", help="Reuse installed Chrome or Edge to avoid downloading a browser")
    args=parser.parse_args()
    override=json.loads(args.overrides.read_text()) if args.overrides else {}
    if not isinstance(override,dict) or any(k not in KEYS or not isinstance(v,str) or not official(v) for k,v in override.items()):
        parser.error("Overrides must map known keys to official Vedabase HTTPS URLs")
    OUT.mkdir(parents=True,exist_ok=True)
    source_path=OUT/"sources.json"
    previous=json.loads(source_path.read_text()) if source_path.exists() else {}
    manifest={}
    missing=[]
    seen={}
    with sync_playwright() as playwright:
        browser=playwright.chromium.launch(headless=True, **({"channel": args.browser_channel} if args.browser_channel != "chromium" else {}))
        context=browser.new_context(user_agent="Mozilla/5.0 BhaktiStepsLocalCoverImporter/1.0")
        page=context.new_page()
        page.goto(INDEX,wait_until="domcontentloaded",timeout=45000)
        if not official(page.url): raise RuntimeError("Unexpected library redirect")
        page.wait_for_selector('a[href*="/library/bg/"]',timeout=30000)
        # Trigger lazy-loading without visiting or scraping book chapters.
        page.evaluate("document.querySelectorAll('img[loading=lazy]').forEach(i=>i.loading='eager')")
        page.wait_for_timeout(2000)
        candidates=page.evaluate(EXTRACT,KEYS)
        for key in KEYS:
            rows=[[override[key],1000]] if key in override else candidates.get(key,[])
            selected=None
            errors=[]
            viable=[]
            for url,score in rows[:8]:
                if not official(url): continue
                try:
                    raw,size=image_bytes(context,url)
                    digest=hashlib.sha256(raw).hexdigest()
                    if digest in seen and seen[digest]!=key: continue
                    viable.append((score,digest,url,raw,size))
                    time.sleep(.15)
                except Exception as e:
                    errors.append(str(e))
            if viable:
                best=max(v[0] for v in viable)
                top=[v for v in viable if v[0]==best]
                # A srcset can provide several sizes of the same cover. If
                # different candidates have equal priority, don't guess.
                if len({v[1] for v in top})==1 or len(top)==1:
                    selected=top[0]
            if selected:
                score,digest,url,raw,size=selected
                (OUT/f"{key}.jpg").write_bytes(raw)
                manifest[key]={"source":url,"book":INDEX+key+"/","sha256":digest,"size":list(size)}
                seen[digest]=key
                print(f"OK {key}: {size[0]}x{size[1]} ({len(raw)//1024} KB)")
            elif (OUT/f"{key}.jpg").exists() and key in previous:
                manifest[key]=previous[key]
                print(f"KEEP {key}: existing local artwork; no unambiguous new source")
            else:
                missing.append(key)
                print(f"SKIP {key}: no unambiguous official cover. {('; '.join(errors[:2]))}")
        browser.close()
    source_path.write_text(json.dumps(manifest,ensure_ascii=False,indent=2)+"\n")
    print(f"\n{len(manifest)}/{len(KEYS)} covers available in {OUT}")
    if missing:
        print("Missing/ambiguous:",", ".join(missing))
        print("The app will show its existing placeholders. Verify sources manually and rerun with --overrides if desired.")
    print("Review covers visually before release and confirm redistribution rights.")
    return 0 if manifest else 1

if __name__=="__main__":
    raise SystemExit(main())
