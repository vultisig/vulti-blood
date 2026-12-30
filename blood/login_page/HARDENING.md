# login_page: what the hardening fixed

Reference: Vulti branch `harden-login_page`, from `336499a3` to
`c9d8299b31a074a004b1d912b62155af2a5b3ee6`. The port and its harness are at
3f6bfc16 now (reports/mac/older/login_page.md). The Rust tests are
in `crates/vulti-core/src/login_page.rs`; the Blood tests in
`login_page_tests.blood` have the same names in words.

| # | What was wrong | An input that showed it | The rule now | Commit | Test | Compatibility |
|---|---|---|---|---|---|---|
| 1 | An email address or a `mailto:` link was read as a site with credentials. The Rust test that lists it passed only because its site was `example.com` too. | `mailto:jo@example.com` for `a.example`: `https://example.com/` | Without a scheme, an address with `@` before the path is refused. Any scheme but http and https is refused. The test now also uses another site. | `8f2968db` | `nothing_else_is_taken` (failed before) | Released versions never stored one: they stored the `https://` form, which stays and opens. |
| 2 | Hosts that are no host were opened, and IPv6 without brackets was stored in a form no browser opens. | `https://1::2:80/x` kept as it is; `open_url("[")` gave `https://[/`; `::1` gave `https://::1/` | The host is a host name or an IP address. IPv6 gets its brackets, IPv4 loses any. Checked in both functions; without a valid host `open_url` gives nothing. | `f9a8c7ec` | `the_host_is_one_a_browser_takes`, `open_url_gives_only_an_address_for_the_site` (failed before) | Stored `https://1::2:80/x` opens as `https://[1::2]:80/x`, `https://[1.2.3.4]/x` as `https://1.2.3.4/x`; an edit writes that form. |
| 3 | A browser reads a host that ends in a number as an IPv4 address; the vault showed something else. Two such hosts could pass as one site. | `http://127.1/x` kept so; a locked save with `https://10.0.0.01/in` for `5.5.0.01` was accepted | Octal, hex, short and whole-number forms are written as the usual four numbers; what browsers refuse (`256.1.1.1`, `1.2.3.4.5`) is refused. The same-site test sees the canonical form. | `683f4ded` | `an_ip_address_is_shown_as_one`, `a_locked_save_brings_a_page_only_on_its_own_site` (failed before) | Stored `http://127.1/x` opens the same machine. Stored `https://256.1.1.1/x`, which no browser opens, now opens the login's site, and an edit drops it. |
| 4 | An address typed without a scheme was measured before `https://` was added: it was stored 8 bytes too long and never opened. | 2,048 bytes of `example.com/aaa...` | The stored text is at most 2,048 bytes. Reading what is stored allows the 8 more. | `28acbabb` | `what_is_stored_can_be_opened` (failed before) | The too-long ones open now. An edit drops them. |
| 5 | Session ids and tokens reached the vault, in the path and in the parameters that pick a page. | `/x;jsessionid=1A2B`, `/(S(4kq2...))/login.aspx`, `/reset/9f8e...`, `?flow=9f8e7d6c5b4a39281706f5e4d3c2b1a0` | See "Tokens" below. | `631efc7a` | `tokens_are_not_stored`, `random_tokens_are_seldom_kept` (failed before), `real_sign_in_pages_are_kept` | `open_url` opens what is stored unchanged, token included. It is cleaned when the login is next saved through the form. |
| 6 | Whether credentials and tricks get past was tested for one form only. | none: every form tried was already right | Tests: `user:pass@`, `%40` and a second `@` in the password, a backslash, every control character, tab and line break in the scheme, host, path and password, Unicode look-alikes of `@` and `/` | `435892aa` | `credentials_and_tricks_never_reach_the_vault_or_the_browser` (passes before too: no fault) | None. |
| 7 | Lowercase copies of what was being dropped stayed in freed memory. | any address with a token (read in the code, not measured) | Compared in place, no copy. | `8b8302a2` | None: reading freed memory is undefined behaviour. The answers are unchanged. | None. |
| 8 | The spec said Windows and Linux show no login page. They do, and open it. | none | The sentence is corrected, and the one on which sites get a button. | `c9d8299b` | none (text) | None. |

Same site (issue 5 of the task): case, a trailing dot, `www.`, punycode, a
Cyrillic look-alike, `bank.com.evil.com`, `bank.com@evil.com` and an IP
address against a name were all tried. Only the numeric hosts of row 3 were
wrong.

Blood only: the seam zeroes its own copies of the address and of the result
(`std.text.zeroize`). `seam/login_page.h` did not change.

## Tokens

The rule goes by looks. A token that looks like a page's name is kept.

- **Path parameters** (`;...`, `%3B...`) and ASP.NET's session folder
  (`(S(...))`) always go.
- **A path part that looks random** goes, with all that follows it: 22
  characters or more (room for 128 bits in base64), where the runs that mix
  letters and digits, are long numbers or have an odd case make up 22
  characters or half of the part, or there is any and the whole part has an
  odd case.
- **A page parameter's value** must read as a name: at most 32 characters,
  four words, ten letters a word (20 with a sign-in word such as `login` in
  it), four digits, four capitals unless all are.

The list of parameter names is unchanged. The 29 addresses in `REAL_PAGES`
are kept whole: Google, Microsoft (with a tenant's UUID), Amazon, AWS, Okta
(with its 20-character app id), Apple, GitHub, Facebook, Atlassian, Keycloak,
ADFS, CAS, Shibboleth, and the usual forum, shop and CMS forms. They were
written from memory of these products, not fetched.

Random tokens still kept, of 10,000 each:

| Kind | Length | In a page parameter | In the path |
|---|---:|---:|---:|
| hex | 16 / 22 / 32 / 43 | 0 / 0 / 0 / 0 | all / 0 / 0 / 0 |
| base36 | 16 / 22 / 32 / 43 | 0 / 0 / 0 / 0 | all / 11 / 0 / 0 |
| base62 | 16 / 22 / 32 / 43 | 0 / 0 / 0 / 0 | all / 1 / 0 / 0 |
| base64url | 16 / 22 / 32 / 43 | 31 / 0 / 0 / 0 | all / 54 / 1 / 0 |

## What remains

- A secret in the path under 22 characters, or a UUID there, is stored. App
  ids and tenant ids look the same, and dropping them would break real
  pages. So is a page parameter's value made of short words.
- A real page whose path has a long random id (22 characters or more) is cut
  before that id. The form shows what is kept before saving.
- A vault that already holds a token keeps it until that login is saved
  through the form. Saves that pass the old value through (a new code, a
  moved site) do not clean it. Cleaning at every save belongs in `vault.rs`.
- A new and an old device that accept the same locked save can write two
  values of `login_url`. The merge picks one by a fixed rule, so they end up
  the same, but it may be the old device's, with the token. Only updating
  every device ends that.
- `https://user:12/ss@host/x` is read as the host `user`, as browsers read it.

## Old and new devices

`harness/login_page/tests/compat.rs` compares the released code
(`src/released/`) with this one, over the vector cases and 200,000 random
ones:

- What a new version stores, an old version keeps, stores again and opens as
  the same bytes (52,128 addresses).
- What an old version stored opens the same page, or the same page with its
  host written as browsers read it, or, where the host is none to a browser,
  the login's site.
- An edit keeps such a page, cleans it, or drops it for one of three
  reasons: no host to a browser, too long, or only the site is left.

## What the caller must wipe

The address passed in, and the text returned. An address can hold
credentials or a token, and an old stored one is returned with its token by
`open_url`. In that case the pieces it is put together from are freed
unwiped, in Rust and in Blood; the apps show the same text on screen.
