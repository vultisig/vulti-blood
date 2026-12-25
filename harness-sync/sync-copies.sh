#!/bin/sh
# blood/sync stands on other Blood packages as COPIES in namespaces of its own
# (Blood takes no path out of a package). The sources are read-only here: edit
# them there, then run this. Where a copy is CHANGED (merge, login_page: the
# align-core core moved since their pins), the change is a sed line below and
# is listed in reports/crypto/sync.md.
#
#   harness-sync/sync-copies.sh           write the copies
#   harness-sync/sync-copies.sh --check   say which differ, and fail
set -eu
cd "$(dirname "$0")/.."
check=${1:-}
bad=0
put() {
    # $1 source, $2 copy; the copy's text on stdin
    { printf '// A COPY of %s (harness-sync/sync-copies.sh): edit the source.\n' "$1"; cat; } > "$2.new"
    if [ "$check" = --check ]; then
        cmp -s "$2.new" "$2" || { echo "sync-copies: $2 is not a copy of $1" >&2; bad=1; }
        rm "$2.new"
    else
        mv "$2.new" "$2"
    fi
}
d=blood/sync
sed -e 's/^namespace sjson$/namespace sync.sjson/' blood/sjson/sjson.blood | put blood/sjson/sjson.blood $d/sjson.blood
sed -e 's/^namespace merge\.entry$/namespace sync.entry/' -e 's/merge\.sjson\./sync.sjson./g; s/merge\.entry\./sync.entry./g' \
    blood/merge/entry.blood | put blood/merge/entry.blood $d/entry.blood
sed -e 's/^namespace merge\.activity$/namespace sync.activity/' blood/merge/activity.blood | put blood/merge/activity.blood $d/activity.blood
# merge.blood, CHANGED: `combine` asks sync.sites (align-core's sites.rs, the
# Psl service) for the alternate sites, where the pin's asked quick.rs through
# a list of domains passed in; `is_app_record` is pub(crate) in align-core.
sed -e 's/^namespace merge$/namespace sync.merge/' \
    -e 's/merge\.entry\./sync.entry./g; s/merge\.activity\./sync.activity./g' \
    -e 's/^pub fn combine(logins: \[sync\.entry\.Entry\], domains: \[merge\.quick\.Domain\]) -> Option<sync\.entry\.Entry>$/pub fn combine(logins: [sync.entry.Entry]) -> Option<sync.entry.Entry> needs { sync.sites.Psl }/' \
    -e '/^    fails { merge\.quick\.UnknownDomain }$/d' \
    -e 's/merge\.quick\.clean_alt_hosts(newest_change(sorted, "host")\.host, alt, domains)?/sync.sites.clean_alt_hosts(newest_change(sorted, "host").host, alt)/' \
    -e 's/^fn is_app_record(/pub fn is_app_record(/' \
    blood/merge/merge.blood | put blood/merge/merge.blood $d/merge.blood
# sites.rs as blood/quick has it (align-core's), CHANGED only in what is
# public: login_page's url_host needs `ipv4` and `show_ipv4`.
sed -e 's/^namespace quick\.sites$/namespace sync.sites/' \
    -e 's/^fn ipv4(/pub fn ipv4(/; s/^fn show_ipv4(/pub fn show_ipv4(/' \
    blood/quick/sites.blood | put blood/quick/sites.blood $d/sites.blood
for f in text casing; do
    sed -e 's/^namespace item\.text$/namespace sync.text/' blood/item/$f.blood | put blood/item/$f.blood $d/$f.blood
done
# login_page, CHANGED to align-core's: `url_host` asks sites.rs's
# normalize_host, ends_in_number and ipv4 (its own were removed there), and
# `of_proposal` takes the entry's two fields and asks sites.rs itself.
for f in quick_host health_url text; do
    sed -e "s/^namespace login_page\.$f\$/namespace sync.login_page.$f/" -e 's/login_page\.text\./sync.login_page.text./g' \
        blood/login_page/$f.blood | put blood/login_page/$f.blood $d/lp_$f.blood
done
sed -e 's/^namespace login_page$/namespace sync.login_page/' \
    -e 's/login_page\.text\./sync.login_page.text./g; s/login_page\.quick_host\./sync.login_page.quick_host./g; s/login_page\.health_url\./sync.login_page.health_url./g' \
    blood/login_page/login_page.blood | python3 harness-sync/login_page_patch.py | put blood/login_page/login_page.blood $d/login_page.blood
for f in mont params point ecdsa; do
    sed -e 's/^namespace p384$/namespace sync.p384/' blood/p384/$f.blood | put blood/p384/$f.blood $d/p384_$f.blood
done
for f in params field poly mldsa; do
    sed -e 's/^namespace mldsa$/namespace sync.pqid.mldsa/' blood/mldsa/$f.blood | put blood/mldsa/$f.blood $d/mldsa_$f.blood
done
sed -e 's/^namespace pqid$/namespace sync.pqid/' -e 's/pqid\.mldsa\./sync.pqid.mldsa./g' blood/pqid/pqid.blood | put blood/pqid/pqid.blood $d/pqid.blood
exit $bad
