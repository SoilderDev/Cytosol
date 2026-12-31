#!/bin/bash
# Tests bin/packs on this Linux, in a temporary directory:  tests/packs.sh
set -u
cd "$(dirname "$0")/.."
T=$(mktemp -d)
server=
trap '[ -z "$server" ] || kill $server; rm -rf "$T"' EXIT
scripts=$PWD/build_scripts
gcc -DCONFIG_FILE='"packs.conf"' -std=gnu11 -g -Wall -Wextra -Werror -fsanitize=address,undefined -o "$T/packs" bin/packs/*.c || exit 1
export ASAN_OPTIONS=detect_leaks=0
cd "$T"
R=$T/root
failed=0 count=0

ok() { count=$((count + 1)); eval "$1" || { echo "FAILED (line ${BASH_LINENO[0]}): $1"; failed=$((failed + 1)); }; }
packs() { ./packs -R "$R" -p "$T/repo" "$@" >out 2>&1; local code=$?; ! grep -q "Sanitizer\|runtime error" out || { cat out; failed=$((failed + 1)); }; return $code; }
# pack NAME VERSION NUMBER DEPENDS [SOURCE>TARGET...] : a manifest for the folder src/NAME
pack() { local d=src/$1; mkdir -p "$d"; { printf 'name=%s\nversion=%s\nintversion=%s\n' "$1" "$2" "$3"; [ -z "$4" ] || echo "depends=$4"; echo files=; shift 4; printf '%s\n' "$@"; } >"$d/manifest"; }
fresh() { rm -rf "$R" src repo; mkdir -p "$R" src repo; }

fresh
pack tool 1.0 100 "" "tool>/bin/tool" "conf>/etc/tool.conf" "dir>/var/tool" "link>/bin/t" "with space>/usr/share/a/b/with space"
echo one >src/tool/tool; chmod 4755 src/tool/tool; echo x=1 >src/tool/conf; mkdir -m 1777 src/tool/dir; ln -s tool src/tool/link; echo sp >"src/tool/with space"

# From a folder
ok 'packs install src/tool'
ok '[ "$(cat $R/bin/tool)" = one ] && [ "$(stat -c %a $R/bin/tool)" = 4755 ] && [ "$(stat -c %a $R/var/tool)" = 1777 ]'
ok '[ "$(readlink $R/bin/t)" = tool ] && [ "$(cat "$R/usr/share/a/b/with space")" = sp ]'
ok 'packs list && grep -q "^tool *1.0" out && packs files tool && grep -qx /etc/tool.conf out'
ok 'packs install src/tool && grep -q "installed already" out'
ok 'packs remove tool && [ -z "$(find $R -type f ! -name .lock -o -type l)" ] && [ ! -e $R/usr ] && [ ! -e $R/bin ]'
ok '! packs remove tool'

# From archives of all kinds, by name
long=$(printf 'd%.0s' {1..90})/$(printf 'f%.0s' {1..120})
mkdir -p "src/tool/$(dirname "$long")"; echo long >"src/tool/$long"; echo "$long>/opt/long" >>src/tool/manifest
ln src/tool/tool src/tool/same; echo "same>/bin/same" >>src/tool/manifest
head -c 3000000 /dev/urandom >src/tool/big; seq 400000 >>src/tool/big; echo "big>/opt/big" >>src/tool/manifest
for format in gnu ustar pax; do
    for level in -1 -9 none; do
        rm -f repo/*
        [ $format = ustar ] && sed -i '/opt.long/d' src/tool/manifest && rm -rf src/tool/ddd*
        [ $format = pax ] && mkdir -p "src/tool/$(dirname "$long")" && echo long >"src/tool/$long" && { grep -q opt.long src/tool/manifest || echo "$long>/opt/long" >>src/tool/manifest; }
        if [ $level = none ]; then tar --format=$format -C src/tool -cf repo/tool.tar .; else tar --format=$format -C src/tool -cf - . | gzip $level >repo/tool.tar.gz; fi
        ok 'packs install tool && cmp $R/opt/big src/tool/big && cmp $R/bin/same src/tool/tool && [ "$(stat -c %a $R/bin/tool)" = 4755 ]'
        [ $format = ustar ] || ok '[ "$(cat $R/opt/long)" = long ]'
        ok 'packs remove tool'
    done
done

# Damaged archives change nothing
tar -C src/tool -czf good.tar.gz .
size=$(stat -c %s good.tar.gz)
for i in $(seq 40); do
    cp good.tar.gz bad.tar.gz
    if [ $((i % 4)) = 0 ]; then truncate -s $((RANDOM * 32 % size)) bad.tar.gz; else printf "\\x$(printf %02x $((RANDOM % 256)))\\x$(printf %02x $((RANDOM % 256)))" | dd of=bad.tar.gz bs=1 seek=$((i < 20 ? RANDOM % 400 + 10 : RANDOM * 32 % size)) conv=notrunc status=none; fi
    cmp -s good.tar.gz bad.tar.gz && continue
    if packs install ./bad.tar.gz; then ok 'cmp $R/opt/big src/tool/big && packs remove tool'; else ok '[ ! -e $R/bin/tool ] && [ -s out ]'; fi
done
gunzip -c good.tar.gz >good.tar
for i in $(seq 40); do
    cp good.tar bad.tar; dd if=/dev/urandom of=bad.tar bs=1 count=2 seek=$((RANDOM % 3000)) conv=notrunc status=none
    packs install ./bad.tar && packs -f remove tool
done
ok '[ ! -e $R/bin/tool ]'

# Settings and updates
fresh
pack tool 1.0 100 "" "tool>/bin/tool" "old>/bin/old" "a>/etc/a" "b>/etc/b" "c>/etc/c"
echo 1 >src/tool/tool; echo 1 >src/tool/old; echo a1 >src/tool/a; echo b1 >src/tool/b; echo c1 >src/tool/c
ok 'packs install src/tool'
echo mine >"$R/etc/b"; echo mine >"$R/etc/c"
pack tool 1.1 110 "" "tool>/bin/tool" "a>/etc/a" "b>/etc/b" "c>/etc/c"
echo 2 >src/tool/tool; echo a2 >src/tool/a; echo b2 >src/tool/b
tar -C src/tool -czf repo/tool.tar.gz .
ok '! packs install src/tool && packs available && grep -q "tool .*1.1 .*older" out'
ok 'packs update && [ "$(cat $R/bin/tool)$(cat $R/etc/a)$(cat $R/etc/b)$(cat $R/etc/b.new)" = 2a2mineb2 ]'
ok '[ ! -e $R/bin/old ] && [ "$(cat $R/etc/c)" = mine ] && [ ! -e $R/etc/c.new ]'
ok 'packs update && grep -q "up to date" out && packs update repo && packs update src/tool'
ok 'packs remove tool && [ ! -e $R/etc/a ] && [ "$(cat $R/etc/b)" = mine ]'
ok 'packs install tool && [ "$(cat $R/etc/b)" = mine ]'

# What packages need, and conflicts
fresh
pack a 1 1 "b c" "f>/bin/a"; pack b 1 1 "a" "f>/bin/b" "d>/usr/both"; pack c 1 1 "" "f>/bin/c" "d>/usr/both"; pack d 1 1 "" "f>/bin/c"; pack e 1 1 "gone" "f>/bin/e"
for n in a b c d e; do echo $n >src/$n/f; mkdir -p src/$n/d; done
for n in a b c d e; do tar -C src/$n -czf repo/$n.tar.gz .; done
echo junk >repo/junk.tar.gz; mkdir repo/nothing; tar -C src/a/d -czf repo/other.tar.gz .
ok 'packs install a && [ -e $R/bin/b ] && [ -e $R/bin/c ]'
ok '! packs install d && grep -q "/bin/c belongs to c" out && [ "$(cat $R/bin/c)" = c ]'
ok '! packs install e && grep -q "needs gone" out && [ ! -e $R/bin/e ]'
ok '! packs remove c && grep -q "a needs c" out && packs remove a b && [ -d $R/usr/both ] && packs remove c && [ ! -e $R/usr ]'
echo else >"$R/x"; mkdir -p "$R/bin"; echo else >"$R/bin/c"
ok '! packs install c && [ "$(cat $R/bin/c)" = else ] && packs -f install c && [ "$(cat $R/bin/c)" = c ]'
ok '! packs install nope && ! packs install /nope/x.tar'
ok 'echo broken >$R/bin/c; packs -f install c && [ "$(cat $R/bin/c)" = c ]'

# A file that moves to another package, in both orders
for order in "a b" "b a"; do
    set -- $order; fresh
    pack $1 1 1 "" "f>/bin/x" "g>/bin/1"; pack $2 1 1 "" "g>/bin/2"
    for n in a b; do echo old$n >src/$n/f; echo $n >src/$n/g; done
    ok "packs install src/a src/b"
    pack $1 2 2 "" "g>/bin/1"; pack $2 2 2 "" "g>/bin/2" "f>/bin/x"
    ok "! packs update src/$2"
    ok "packs update src && [ \"\$(cat \$R/bin/x)\" = old$2 ] && packs remove $1 && [ -e \$R/bin/x ]"
done

# Nothing gets out of the root directory or the package
fresh; mkdir outside
pack evil 1 1 "" "f>/link/f" "f>/up/f"; echo evil >src/evil/f
ln -s "$T/outside" "$R/link"; ln -s ../../../../../../../../"$T"/outside "$R/up"
ok 'packs install src/evil; [ -z "$(ls outside)" ] && [ -e "$R$T/outside/f" ]'
for line in "../f>/a" "f>/../a" "f>a" "/f>/a" "f" ">/a" "f>/"; do pack evil 1 1 "" "$line"; ok '! packs install src/evil && grep -q "line 5" out'; done
pack ../evil 1 1 "" 2>/dev/null; printf 'name=../x\nversion=1\nintversion=1\nfiles=\n' >src/evil/manifest; ok '! packs install src/evil'
packs remove evil
ln -s loop "$R/loop"; pack evil 1 1 "" "f>/loop/f"; ok '! packs install src/evil'
pack evil 1 1 "" "missing>/a"; ok '! packs install src/evil && grep -q "not in the package" out'

# A new system
fresh
pack packs 1 1 "" "p>/bin/packs"; echo p >src/packs/p; pack a 1 1 b "f>/bin/a"; pack b 1 1 "" "f>/bin/b"; echo f >src/a/f; echo f >src/b/f
for n in a b packs; do tar -C src/$n -czf repo/$n-1.tar.gz .; done
strap() { ./packs -p repo strap "$@" >out 2>&1; }
ok 'strap $R a && [ -e $R/bin/packs ] && [ -e $R/bin/b ] && strap $R a b && grep -q "already" out'
ok '! strap / a && ! strap $T/none a && [ "$(ls $R/var/lib/packs | wc -l)" = 3 ]'

# From the internet: a web server on this computer that is asked for its log, too
fresh; mkdir web store
curl=$scripts/../build/ports/curl/bin/curl      # the one in the image
[ ! -e "$curl" ] || { mkdir path; ln -s "$(realpath "$curl")" path/curl; PATH=$T/path:$PATH; }
python3 -I -u -c 'import http.server as h
class H(h.SimpleHTTPRequestHandler):
    def __init__(s, *a): super().__init__(*a, directory="web")
s = h.ThreadingHTTPServer(("127.0.0.1", 0), H); print(s.server_port, flush=True); s.serve_forever()' >port 2>log & server=$!
for i in $(seq 50); do [ -s port ] && break; sleep 0.1; done
url=http://127.0.0.1:$(cat port)
newkey() { openssl genpkey -algorithm ed25519 -out "$1"; openssl pkey -in "$1" -pubout -outform DER | tail -c 32 | od -An -v -tx1 | tr -d ' \n'; }
public=$(newkey key); other=$(newkey other)
conf() { printf 'package_path=%s\n' "$T/repo" >packs.conf; printf 'repository=%s\n' "$@" >>packs.conf; }
conf "$url/r $public"
publish() { sh "$scripts/repository.sh" "${KEY:-key}" packs.conf web/r store/*.tar.gz; }
net() { : >log; ./packs -R "$R" "$@" >out 2>&1; local code=$?; ! grep -q "Sanitizer\|runtime error" out || { cat out; failed=$((failed + 1)); }; return $code; }
store() { for n in "$@"; do tar -C src/$n -czf store/$n.tar.gz $(ls src/$n); done; }
pack a 1.0 100 "b c" "f>/bin/a" "s>/etc/a"; pack b 1.0 100 "" "f>/bin/b"; pack c 1.0 100 a "f>/bin/c"
for n in a b c; do echo $n >src/$n/f; done; echo s >src/a/s; store a b c; cp store/c.tar.gz repo
ok publish
ok 'net available && [ $(wc -l <out) = 3 ] && [ $(grep -c GET log) = 1 ]'
ok 'net install a && [ "$(cat $R/bin/a $R/bin/b $R/bin/c | tr -d "\n")" = abc ] && [ $(grep -c GET log) = 3 ] && ! grep -q "GET /r/c" log'
ok 'net update && grep -q "up to date" out && net remove c a b'
ok 'net install c && ! net remove a && net remove a b c'
ok 'net -o install c; ! grep -q GET log && grep -q "needs a" out && [ ! -e $R/bin/c ]'
ok '! net -p repo install b && ! grep -q GET log && ! net install nope && grep -q "or on the internet" out'

# Updates, also with new dependencies and settings, and the newest of both places
ok 'net install a'
pack a 1.1 110 "b c d" "f>/bin/a" "s>/etc/a"; pack d 1 1 "" "f>/bin/d"; echo a2 >src/a/f; echo d >src/d/f; echo s2 >src/a/s; echo mine >$R/etc/a; store a d
ok 'publish && net available && grep -q "^a .*1.1 .*older" out && net update'
ok '[ "$(cat $R/bin/a $R/bin/d $R/etc/a $R/etc/a.new | tr -d "\n")" = a2dmines2 ]'
pack b 1.1 110 "" "f>/bin/b"; echo b2 >src/b/f; store b; pack b 1.2 120 "" "f>/bin/b"; echo b3 >src/b/f; tar -C src/b -czf repo/b.tar.gz .
ok 'publish && net update b && [ $(cat $R/bin/b) = b3 ] && ! grep -q "GET /r/b" log'
pack b 1.3 130 "" "f>/bin/b"; echo b4 >src/b/f; store b
ok 'publish && net -o update && [ $(cat $R/bin/b) = b3 ] && net update b && [ $(cat $R/bin/b) = b4 ]'
ok 'net remove a b c d'

# Nothing that was changed on the way gets in, and one bad package stops all of them
rm -f repo/*
cp -r web/r good
again() { rm -rf web/r; cp -r good web/r; }
refused() { ! net install a && [ ! -e $R/bin/a ] && [ ! -e $R/bin/b ] && [ -s out ]; }
bad=$(cd web/r && ls c.*)
printf X | dd of=web/r/$bad bs=1 seek=50 conv=notrunc status=none; ok 'refused && grep -q "nothing was changed" out'
again; truncate -s -1 web/r/$bad; ok refused
again; echo more >>web/r/$bad; ok 'refused && grep -q larger out'
again; rm web/r/$bad; ok 'refused && grep -q 404 out'
again; cp web/r/a.* web/r/$bad; ok refused
again; sed -i 's/^b 1.3 130/b 1.3 999/' web/r/index; ok 'refused && grep -q "signature is wrong" out'
again; sed -i '1s/^\(.*\)..$/\100/' web/r/index; ok refused
again; tail -n +2 web/r/index >x; mv x web/r/index; ok refused
for size in 0 1 100 129 130; do again; truncate -s $size web/r/index; ok refused; done
again; head -c 6000000 /dev/zero >web/r/index; ok 'refused && grep -q larger out'
ok '! KEY=other publish >out && grep -q "does not belong" out'
again; conf "$url/r $other"; ok 'refused && ! net update && ! net available'
sign() { openssl pkeyutl -sign -rawin -inkey key -in body -out sig; { od -An -v -tx1 sig | tr -d ' \n'; echo; cat body; } >web/r/index; }
conf "$url/r $public"
for change in '1s/1/2/' '/^c/s/ c\./ ..\/c./' '/^c/s/ c\./ \//' '/^c/s/^c/..\/c/' '/^c/s/ 100 / -1 /' '/^c/s/ [0-9a-f]\{100\}/ /' '/^c/s/^c .*/c/'; do
    again; tail -n +2 good/index | sed "$change" >body; sign; ok 'refused && ! cmp -s body <(tail -n +2 good/index)'
done
again; tail -n +2 good/index | sed '/^c/s/^c /e /; s/ c\( \|$\)/ e\1/g' >body; sign; ok 'refused && grep -q "another package" out'

# Many at the same time, in the order of the plan, and one that fails stops the others
names=$(for i in $(seq 30); do echo m$i; done)
for n in $names; do
    pack $n 1 1 "$([ $n = m1 ] || echo m$((${n#m} - 1)))" "f>/bin/$n" "d/e>/usr/share/x/$n/e" "s>/etc/$n"
    mkdir -p src/$n/d; seq ${n#m}000 >src/$n/f; echo $n | tee src/$n/s >src/$n/d/e; store $n
done
ok 'publish >out && net install m30 && [ "$(grep -c "^installed" out)" = 30 ] && [ "$(sed -n 1p out)" = "installed m30 1" ]'
ok 'for n in $names; do cmp $R/bin/$n src/$n/f && cmp $R/etc/$n src/$n/s && cmp $R/usr/share/x/$n/e src/$n/s || break; done'
ok 'net remove $names && [ -z "$(ls $R/usr/share 2>/dev/null)" ]'
rm web/r/m7*; ok '! net install m30 && [ "$(grep -c "nothing was changed" out)" = 1 ] && [ "$(ls $R/bin 2>/dev/null | wc -l)" = 0 ]'

# Only root changes the system, and it says so before anything else
ok '! ./packs install a >out 2>&1 && grep -q "only root" out && [ "$(wc -l <out)" -le 2 ]'
ok './packs list >out 2>&1; ! grep -q "only root" out'
mkdir locked; chmod 555 locked
ok '! ./packs -R locked remove a >out 2>&1 && grep -q "only root" out && ! ./packs strap locked >out 2>&1 && grep -q "only root" out'

# Short commands, options at any place, and one command at a time
again; rm -f repo/*
ok 'net -i a && [ -e $R/bin/c ] && net -l && grep -q "^a " out && net -F a && grep -qx /bin/a out && net -a && net -u'
ok '! net -r a && net -rf a && [ ! -e $R/bin/a ] && net install a --force && net remove a b c'
ok '! net -ir a && grep -q "one command" out && ! net -i && ! net --nope && ! net nope a'
ok '! net -r /mnt/root update && grep -q "use -R" out'

# In a terminal, each package has a bar while it is downloaded and installed
if script -qc true /dev/null >/dev/null 2>&1; then
    term() { script -qec "stty cols ${COLS:-80} rows ${ROWS:-24}; TERM=linux ./packs -R $R $*" /dev/null </dev/null | tr -d '\r' >out; return ${PIPESTATUS[0]}; }
    bars() { grep "\[.*#.*\] 100%" out | grep -o "$1" | sort -u | wc -l; }
    ok 'term -i a && [ $(bars "[abc] 1[0-9.]*  *[0-9.]* K\?B ") = 3 ] && [ $(bars "(./3) installing [abc]") = 3 ] && ! grep -q "Sanitizer\|runtime error" out'
    ok 'term -r a b c && [ $(bars "(./3) removing [abc]") = 3 ] && [ ! -e $R/bin/a ]'
    for size in "20 3" "50 5" "300 60"; do ok "COLS=${size% *} ROWS=${size#* } term -i a && ! grep -q Sanitizer out && term -r a b c"; done
    # The last column has to stay free, as some terminals begin a new line there
    ok 'term -i a && [ "$(sed "s/\x1b\[[0-9]*[A-Za-z]//g" out | grep "\] *[0-9]*%" | awk "{print length}" | sort -u)" = 79 ] && term -r a b c'
    printf X | dd of=web/r/$bad bs=1 seek=50 conv=notrunc status=none; ok '! term -i a && grep -q "nothing was changed" out && [ ! -e $R/bin/a ]'
    ok 'net list; TERM=linux net list; ! grep -q "$(printf "\\033")" out'
fi

# Several repositories, of which one does not answer
again; conf "http://127.0.0.1:1/x $public" "$url/r $public"
ok 'net install a && grep -q "127.0.0.1:1" out && [ -e $R/bin/c ]'
ok '! net update && ! grep -q "up to date" out && ! net available && grep -q "^a .*installed" out'
kill $server; wait $server 2>/dev/null; server=
ok '! net update; ! net install nope'
cp store/b.tar.gz repo; ok 'net remove a c b d && net install b && [ -e $R/bin/b ]'
for line in "ftp://x/ $public" "$url" "$url ${public%?}" "$url ${public%?}g"; do conf "$line"; ok '! net list'; done

rm -f packs.conf
# Links in /etc that somebody has removed do not come back, others do
fresh
pack tool 1 1 "" "on>/etc/runlevels/default/x" "link>/bin/t"; ln -s ../x src/tool/on; ln -s y src/tool/link
ok 'packs install src/tool && rm $R/etc/runlevels/default/x $R/bin/t && sed -i "s/intversion=1/intversion=2/" src/tool/manifest'
ok 'packs update src/tool && [ ! -L $R/etc/runlevels/default/x ] && [ -L $R/bin/t ] && packs remove tool && packs install src/tool && [ -L $R/etc/runlevels/default/x ]'

# Scripts of packages. This needs a system to run them in.
if [ -e "$OLDPWD/downloads/busybox-1.35.0" ] && unshare -r true 2>/dev/null; then
    inside() { unshare -r ./packs -R "$R" -p "$T/repo" "$@" >out 2>&1; local code=$?; ! grep -q "Sanitizer\|runtime error" out || { cat out; failed=$((failed + 1)); }; return $code; }
    fresh; mkdir "$R/bin"; cp "$OLDPWD/downloads/busybox-1.35.0" "$R/bin/sh"; chmod 755 "$R/bin/sh"
    pack a 1 1 b "setup>/usr/share/packs/setup/a" "data>/usr/share/data/x"; echo 'echo a >>/log; [ -e /bin/b ] && echo ready >>/log' >src/a/setup; echo 1 >src/a/data
    pack b 1 1 "" "hook>/usr/share/packs/hooks/b" "b>/bin/b"; printf '#!/bin/sh\n# after: /usr/lib/x /usr/share/data\necho hook >>/log\n' >src/b/hook; touch src/b/b
    pack c 1 1 "" "data>/usr/share/database"; echo >src/c/data
    ok 'inside install src/a && [ "$(tr "\n" " " <$R/log)" = "a ready hook " ]'
    ok 'inside install src/c && [ "$(wc -l <$R/log)" = 3 ]'
    ok 'inside remove a && [ "$(tail -n 1 $R/log)" = hook ] && [ "$(wc -l <$R/log)" = 4 ]'
    ok 'packs install src/a && grep -q "only root" out && [ "$(wc -l <$R/log)" = 4 ] && inside remove a'
    echo 'exit 3' >src/a/setup; ok '! inside install src/a && grep -q "setup/a failed" out && [ -e $R/usr/share/data/x ]'
fi

echo "packs: $count checks, $failed failed"
[ $failed = 0 ]
