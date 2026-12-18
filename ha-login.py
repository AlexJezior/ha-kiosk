#!/usr/bin/env python3
"""Fill the HA login form in the kiosk Chromium via the local DevTools port."""
import getpass, json, time, urllib.request, websocket
tabs = json.load(urllib.request.urlopen("http://127.0.0.1:9222/json"))
page = next(t for t in tabs if t["type"] == "page")
print("Page:", page["title"], page["url"][:80])
ws = websocket.create_connection(page["webSocketDebuggerUrl"], suppress_origin=True)
n = 0
def cdp(method, **params):
    global n; n += 1
    ws.send(json.dumps({"id": n, "method": method, "params": params}))
    while True:
        r = json.loads(ws.recv())
        if r.get("id") == n: return r.get("result", {})
FIND = """(() => { const all=[]; const walk=r=>{ r.querySelectorAll('*').forEach(e=>{ if(e.tagName==='INPUT') all.push(e); if(e.shadowRoot) walk(e.shadowRoot); }); }; walk(document);
  const i = all.filter(e=>e.type!=='hidden' && e.type!=='checkbox')[%d]; if(!i) return false; i.focus(); i.select && i.select(); return i.type; })()"""
def fill(idx, text):
    r = cdp("Runtime.evaluate", expression=FIND % idx, returnByValue=True)
    t = r.get("result", {}).get("value")
    if not t: raise SystemExit(f"Input #{idx} not found - is the login page showing?")
    cdp("Input.insertText", text=text); return t
u = input("HA user: "); p = getpass.getpass("HA pass: ")
print("field 1:", fill(0, u)); print("field 2:", fill(1, p))
KEEP = """(() => { const all=[]; const walk=r=>{ r.querySelectorAll(*).forEach(e=>{ if(e.tagName===INPUT) all.push(e); if(e.shadowRoot) walk(e.shadowRoot); }); }; walk(document);
  const c = all.find(e=>e.type===checkbox); if(!c) return no checkbox; if(!c.checked) c.click(); return keep logged in: +c.checked; })()"""
print(cdp("Runtime.evaluate", expression=KEEP, returnByValue=True).get("result", {}).get("value"))
CLICK = """(() => { const els=[]; const walk=r=>{ r.querySelectorAll(*).forEach(e=>{ els.push(e); if(e.shadowRoot) walk(e.shadowRoot); }); }; walk(document);
  const b = els.find(e=>e.tagName===HA-BUTTON && (e.innerText||).trim()===Log in); if(!b) return Log in button not found; b.click(); return clicked Log in; })()"""
print(cdp("Runtime.evaluate", expression=CLICK, returnByValue=True).get("result", {}).get("value"))
time.sleep(4)
print("Now:", json.load(urllib.request.urlopen("http://127.0.0.1:9222/json"))[0]["url"][:80])
