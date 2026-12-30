# Copies in blood/vault and blood/sync that the older ports have left behind

Written up only; neither folder was touched. Their results for the cloud run stand as measured, with the copies they were measured with. What `sync-copies.sh --check` names on
main, 2026-12-26; all the other harnesses' checks are clean:

| Copy | Source | What changed in the source | Does the code that carries it call it? |
|---|---|---|---|
| `blood/vault/totp_totp.blood`, `blood/sync/v_totp_totp.blood` | `blood/totp/totp.blood` | `parse_otpauth` refuses a link with `encoder=`; 3 lines | **No.** By reading: neither calls `parse_otpauth`; the rest of the file is the same |
| `blood/sync/lp_quick_host.blood` | `blood/login_page/quick_host.blood` | one trailing dot is dropped, not all | `is_host`, which changed, is not called there; `is_ipv4` and `is_ipv6` are, and did not change |
| `blood/sync/login_page.blood` (made by `login_page_patch.py`) | `blood/login_page/login_page.blood` | numbers of a host up to 64 bits; an empty last part is no number | **Yes**, `rules.blood` (`of_proposal`) and `seam.blood` (op 26), **but its code would not change**: made again from the new source it differs in 5 lines of comment. **Corrected:** three of them are a doc comment with no function under it, and the package then does not parse |

## What a resync needs

1. `harness/vault/sync-copies.sh`, `harness/sync/sync-copies.sh`, and one run of both harnesses.
2. `harness/sync/login_page_patch.py` mended for that (this report first said that it still applied: I had compared its output as text and not built it; the session that resyncs found it). It can go only if `blood/login_page` stands on `blood/sites`: it still takes both sites from its caller, having no
   Public Suffix List.

The session that moves the fork to 0.0.23 resyncs and reruns both.
