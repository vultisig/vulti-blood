#!/usr/bin/env python3
"""blood/login_page's login_page.blood (stdin), made align-core's (stdout).

align-core's login_page.rs differs from the pin blood/login_page ports in
three places, and only these are changed here (sync-copies.sh):
  1. url_host asks sites.rs's normalize_host (one trailing dot, IPv4 as
     browsers read it), not quick.rs's;
  2. its own ends_in_number, ipv4 and number are gone: sites.rs's are used
     (a number of an address may now be as long as 64 bits hold);
  3. of_proposal asks sites.rs for both sites itself.
And open_url and site_url go: sync.rs does not call them.
Fails when the source no longer has the text it replaces.
"""
import re, sys
src = sys.stdin.read()

def swap(old, new, count=1):
    global src
    if src.count(old) != count:
        sys.exit(f"login_page_patch: expected {count} of: {old[:60]!r}, found {src.count(old)}")
    src = src.replace(old, new)

swap("fn url_host(host: str) -> Option<str> {\n    if !sync.login_page.quick_host.is_host(host) { return .None }\n",
     "fn url_host(host: str) -> Option<str> needs { sync.vault.sites.Psl } {\n"
     "    try { let _ = sync.vault.sites.normalize_host(host)? } catch { sync.vault.sites.BadHost { .. } => { return .None } }\n")
swap("    if ends_in_number(host) { return ipv4(host) }\n",
     "    if sync.vault.sites.ends_in_number(host) { return .Some(sync.vault.sites.show_ipv4(sync.vault.sites.ipv4(host)?)) }\n")
# Its own ends_in_number, ipv4 and number: from the first to the end of the last.
# The comments before the first go with it: a doc comment of nothing does not parse.
a = src.index("// `ends_in_number`, `ipv4` and `number` are from sites.rs")
b = src.index("fn number(s: str) -> Option<u64> {")
b = src.index("\n}\n", b) + 3
# The doc comments before `ipv4` and `number` go with them.
src = src[:a] + src[b:]
a = src.index("/// `login_url` and `host` are the entry's.")
b = src.index("    normalize_login_url(p.text(), host)\n}\n", a) + len("    normalize_login_url(p.text(), host)\n}\n")
src = src[:a] + (
    "pub fn of_proposal(login_url: Option<str>, host: str) -> Option<str> needs { sync.vault.sites.Psl } {\n"
    "    let .Some(u) = login_url else { return .None }\n"
    "    let p = parse(u, .Given)?\n"
    "    let site = sync.vault.sites.site_of_login(host)?\n"
    "    let page = try { sync.vault.sites.normalize_host(p.host)? } catch { sync.vault.sites.BadHost { .. } => { return .None } }\n"
    "    if page != site { return .None }\n"
    "    normalize_login_url(p.text(), host)\n"
    "}\n") + src[b:]
a = src.index('/// What "Open site" and "Change password on site" open')
b = src.index("/// The login page a locked save may bring into the vault", a)
src = src[:a] + src[b:]
# Every function on the way to url_host now needs the list.
for sig in ["fn parse(", "pub fn normalize_login_url("]:
    m = re.search(r"^" + re.escape(sig) + r"[^\n]*\{\n", src, re.M)
    if not m:
        sys.exit(f"login_page_patch: no {sig}")
    line = m.group(0)
    if "needs" in line:
        continue
    src = src.replace(line, line[:-2] + "needs { sync.vault.sites.Psl } {\n", 1)
sys.stdout.write(src)
