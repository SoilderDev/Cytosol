#!/bin/bash
# Tests bin/packs on this Linux, in a temporary directory:  tests/packs.sh
set -u
cd "$(dirname "$0")/.."
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
gcc -std=gnu11 -g -Wall -Wextra -Werror -fsanitize=address,undefined -o "$T/packs" bin/packs/*.c || exit 1
export ASAN_OPTIONS=detect_leaks=0
cd "$T"
R=$T/root
failed=0 count=0

ok() { count=$((count + 1)); eval "$1" || { echo "FAILED (line ${BASH_LINENO[0]}): $1"; failed=$((failed + 1)); }; }
packs() { ./packs -r "$R" -p "$T/repo" "$@" >out 2>&1; local code=$?; ! grep -q "Sanitizer\|runtime error" out || { cat out; failed=$((failed + 1)); }; return $code; }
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

echo "packs: $count checks, $failed failed"
[ $failed = 0 ]
