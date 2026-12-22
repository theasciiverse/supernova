#!/bin/sh
# Windows ARM64 build, cross-compiled on Linux (Ubuntu, with fpc 3.2.2 to
# bootstrap and clang as the assembler). Free Pascal 3.2 has no
# aarch64-win64 target, so this builds the pinned Free Pascal development
# compiler's aarch64-win64 cross compiler and RTL from source (the route
# theasciiverse/gearhead-2 takes), then asciiverse/build.sh with it. Free
# Pascal links Windows programs itself; the result needs no DLLs beyond
# Windows' own. Leaves out/supernova.exe.
set -eu
cd "$(dirname "$0")/.."
FPC_COMMIT=d0a14166f127024ea86ab11db6027a0163c67a76
top=$PWD
fpcsrc=$top/build/fpc-src
fpcdir=$top/build/fpc
mkdir -p "$top/build/bin"
# the ARM64 Windows target assembles with clang, looked for as
# aarch64-win64-clang
printf '#!/bin/sh\nexec clang --target=aarch64-pc-windows-gnu "$@"\n' > "$top/build/bin/aarch64-win64-clang"
chmod 755 "$top/build/bin/aarch64-win64-clang"
export PATH="$top/build/bin:$PATH"
if ! ls "$fpcdir"/lib/fpc/*/ppcrossa64 >/dev/null 2>&1; then
  rm -rf "$fpcsrc" && mkdir -p "$fpcsrc"
  git -C "$fpcsrc" init -q
  git -C "$fpcsrc" fetch -q --depth 1 https://gitlab.com/freepascal.org/fpc/source.git "$FPC_COMMIT"
  git -C "$fpcsrc" checkout -q FETCH_HEAD
  # the development compiler turns s:=s+[x] on a large set into Include(s,x)
  # and then rejects it for ADPAR.PAS's Events:=Events+[Num] ("Variable
  # identifier expected"; 3.2.2 compiles it): keep the general set routine
  # instead, so the game's source stays as it is (a condition that never
  # holds there rather than a constant false, which would warn)
  sed -i 's/^\( *\)if left\.isequal(aktassignmentnode\.left) then$/\1if left.isequal(aktassignmentnode.left) and (left.nodetype=errorn) then/' "$fpcsrc/compiler/nadd.pas"
  grep -q 'and (left.nodetype=errorn) then$' "$fpcsrc/compiler/nadd.pas"
  make -C "$fpcsrc" -j"$(nproc)" crossall CPU_TARGET=aarch64 OS_TARGET=win64 FPC=ppcx64 OPT=-gl- >/dev/null
  make -C "$fpcsrc" crossinstall CPU_TARGET=aarch64 OS_TARGET=win64 FPC=ppcx64 INSTALL_PREFIX="$fpcdir" >/dev/null
fi
ppcdir=$(ls -d "$fpcdir"/lib/fpc/*/ | head -1)
FPC="${ppcdir}ppcrossa64" FPCFLAGS="-Twin64 -n -Fu${ppcdir}units/aarch64-win64/*" EXE=.exe \
  sh asciiverse/build.sh
