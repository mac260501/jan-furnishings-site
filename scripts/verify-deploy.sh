#!/usr/bin/env bash
# Post-deploy health check for thejanfurniture.com
#
# Curtains & blinds moved to janfurnishings.com (see _redirects). This domain
# now serves Jan Interiors and the legal pages; everything else must 301.
HOST="https://thejanfurniture.com"
NEW="https://janfurnishings.com"
FAIL=0

# Pages that must still be served here
PAGES=("interiors/" "interiors/about/" "interiors/services/" "interiors/packages/"
       "interiors/portfolio/" "interiors/book/" "privacy-policy" "terms-of-use")

# Old paths, grouped by where they must land on the new domain.
# "x" paths exercise the wildcard rules.
TO_HOME=(/ /index.html /curtains /curtains.html /motorized /motorized.html
         /products /products.html /packages /packages.html /estimate /estimate.html
         /faq /faq.html /about /about.html /kevlar /kevlar.html
         /home /home.html /about-us /about-us.html /our-products /our-products.html
         /get-estimate /get-estimate.html /collections/curtains /collections/x
         /products/x /pages/about /pages/x /cart /account /blogs/x /apps/x)
TO_BLINDS=(/blinds /blinds.html /collections/blinds)
TO_CONTACT=(/book /book.html /help /help.html /book-a-free-visit
            /book-a-free-visit.html /pages/contact)

status() { curl -s -o /dev/null --max-time 15 -w "%{http_code}" "$1"; }

# check_redirects <expected destination> <path>...
check_redirects() {
  local want="301 $1" got p; shift
  for p in "$@"; do
    got=$(curl -s -o /dev/null --max-time 15 -w "%{http_code} %{redirect_url}" "$HOST$p")
    [ "$got" = "$want" ] || { echo "❌ $p → $got (expected $want)"; redirect_fail=1; FAIL=1; }
  done
}

echo "── Page status ─────────────────────────"
page_fail=0
for p in "${PAGES[@]}"; do
  code=$(status "$HOST/$p")
  [ "$code" = "200" ] || { echo "❌ /$p → $code"; page_fail=1; FAIL=1; }
done
[ $page_fail -eq 0 ] && echo "✅ all ${#PAGES[@]} pages 200"

echo "── Analytics ───────────────────────────"
ga_fail=0
for p in "${PAGES[@]}"; do
  n=$(curl -s --max-time 15 "$HOST/$p" | grep -c 'googletagmanager.com/gtag/js')
  [ "$n" -ge 1 ] || { echo "❌ no GA4 on /$p"; ga_fail=1; FAIL=1; }
done
[ $ga_fail -eq 0 ] && echo "✅ GA4 present on all pages"

echo "── Key files ───────────────────────────"
for f in robots.txt sitemap.xml llms.txt 2f27756be4974a51948c2aa285fb06d1.txt assets/images/brand/og-image.jpg; do
  code=$(status "$HOST/$f")
  printf "%-46s %s\n" "$f" "$code"
  [ "$code" = "200" ] || FAIL=1
done

echo "── Redirects to janfurnishings.com ─────"
redirect_fail=0
check_redirects "$NEW/" "${TO_HOME[@]}"
check_redirects "$NEW/blackout-blinds" "${TO_BLINDS[@]}"
check_redirects "$NEW/contact" "${TO_CONTACT[@]}"
[ $redirect_fail -eq 0 ] && echo "✅ all $((${#TO_HOME[@]} + ${#TO_BLINDS[@]} + ${#TO_CONTACT[@]})) old URLs 301 to the right page"

echo "── Redirect destinations ───────────────"
for p in / /blackout-blinds /contact; do
  code=$(status "$NEW$p")
  printf "%-46s %s\n" "$NEW$p" "$code"
  [ "$code" = "200" ] || FAIL=1
done

echo "── /interiors must stay on this domain ──"
got=$(curl -s -o /dev/null --max-time 15 -w "%{http_code} %{redirect_url}" "$HOST/interiors")
echo "/interiors → $got"
[ "$got" = "301 $HOST/interiors/" ] || FAIL=1

echo
[ $FAIL -eq 0 ] && echo "🎉 ALL CHECKS PASSED" || echo "⚠️  FAILURES ABOVE"
exit $FAIL
