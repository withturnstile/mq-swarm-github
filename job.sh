#!/bin/bash
# usage: job.sh <bench|langfuse|supabase|n8n|knip> <repeats> [cpus to allow]
set -u; J=$1; R=${2:-3}; W=${W:-$HOME/w}; mkdir -p $W; cd $W
export CI=true DO_NOT_TRACK=1 TURBO_TELEMETRY_DISABLED=1 COREPACK_ENABLE_DOWNLOAD_PROMPT=0 COREPACK_ENABLE_STRICT=0 DEBIAN_FRONTEND=noninteractive
psi(){ for k in cpu io memory; do awk -v k=$k '/^some/{split($5,a,"=");printf "%s ",a[2]}' /proc/pressure/$k 2>/dev/null || printf "0 "; done; }
t(){ local n=$1; shift; read a1 a2 a3 <<<"$(psi)"; local a=$(date +%s.%N); /usr/bin/time -f "user %U sys %S peakMB %M majfault %F" -o /tmp/t.txt bash -c "$*" > /tmp/$n.log 2>&1; local c=$?; local b=$(date +%s.%N); read b1 b2 b3 <<<"$(psi)"
 echo "STEP $n $(echo "$b-$a"|bc|cut -c1-6)s rc=$c $(tail -1 /tmp/t.txt) stalled cpu $(((b1-a1)/1000000)) io $(((b2-a2)/1000000)) mem $(((b3-a3)/1000000))"; }
S=""; [ $(id -u) = 0 ] || S=sudo
$S apt-get update -qq >/dev/null 2>&1; $S apt-get install -y -qq bc time curl git xz-utils zstd jq sysbench build-essential python3 >/dev/null 2>&1
echo "MACHINE $(nproc) cpu, $(free -m|awk '/Mem/{print $2}') MB, $(lscpu|grep 'Model name'|sed 's/.*: *//'|tr '\n' ' ')fam $(awk '/cpu family/{f=$4}/^model\t/{m=$3}/^stepping/{s=$3}END{print f"-"m"-"s}' /proc/cpuinfo) $(lscpu|grep -E 'Thread|L3'|tr -s ' '|tr '\n' ' ') vaes $(grep -c -m1 vaes /proc/cpuinfo) amx $(grep -c -m1 amx /proc/cpuinfo)"
node_(){ [ -d $W/node-$1 ] || { mkdir $W/node-$1; curl -fsSL https://nodejs.org/dist/v$1/node-v$1-linux-x64.tar.xz | tar xJ -C $W/node-$1 --strip-components=1; }; export PATH=$W/node-$1/bin:$PATH; npm i -g corepack >/dev/null 2>&1; }
get(){ [ -d $3 ] || { git init -q $3; git -C $3 fetch -q --depth 1 https://github.com/$1 $2; git -C $3 checkout -q FETCH_HEAD; }; }
case $J in
bench) curl -fsSL https://codeload.github.com/lockyer-labs/runnersbench/tar.gz/refs/heads/main | tar xz; cd runnersbench-main
 for i in $(seq $R); do BENCH_ONLY=${B:-cpu_single,cpu_multi,memory,compile_redis,posthog_lint,posthog_typecheck,zod_test,disk,fsync} python3 bench/run.py --output /tmp/b$i.json >/tmp/b$i.log 2>&1; echo "BENCH $(jq -c '.benchmarks // .' /tmp/b$i.json)"; done;;
langfuse) t clone "$(declare -f get); get langfuse/langfuse 83b7cf51e44c427abbcd1af4844bcc58685c9af9 lf"
 t codeql 'curl -fsSL https://github.com/github/codeql-action/releases/download/codeql-bundle-v2.26.1/codeql-bundle-linux64.tar.zst | tar --zstd -x'
 command -v cargo >/dev/null || t rust 'curl -fsSL https://sh.rustup.rs | sh -s -- -y --profile minimal'; export PATH=$HOME/.cargo/bin:$PWD/codeql:$PATH
 M=$(($(free -m|awk '/Mem/{print $2}')-1500)); for i in $(seq $R); do rm -rf db; t rs_db "codeql database create db --language=rust --build-mode=none --source-root lf --threads=0 --ram=$M"; t rs_an "codeql database analyze db codeql/rust-queries:codeql-suites/rust-code-scanning.qls --rerun --threads=0 --ram=$M --format=sarif-latest --output=o.sarif"; done; tail -5 /tmp/rs_an.log;;
supabase) node_ 26.13.1; t clone "$(declare -f get); get supabase/supabase cbd7f3af30f6a08ee24a97aafdc02e9ab5ea94b9 sb"; cd sb; t install 'corepack pnpm install --frozen-lockfile'; cd apps/studio; export NODE_OPTIONS=--max_old_space_size=3072
 for i in $(seq $R); do rm -rf node_modules/.vitest-cache node_modules/.vite coverage; t shard2 'corepack pnpm run test:ci --shard=2/4'; sed 's/\x1b\[[0-9;]*m//g' /tmp/shard2.log | grep -E 'Test Files|  Tests|Duration' | tail -3; done;;
n8n|knip) node_ 26.13.0; t clone "$(declare -f get); get n8n-io/n8n 21b2c0a0e0bf5611f33fe5c3efc2afb9b379e117 n8"; cd n8; t install 'corepack pnpm install --frozen-lockfile'; corepack enable; export PATH=$PWD/node_modules/.bin:$PATH
 if [ $J = knip ]; then for i in $(seq $R); do t knip 'corepack pnpm knip'; done; else
 NODE_OPTIONS=--max-old-space-size=6144 t build 'corepack pnpm turbo run build --filter=n8n... --concurrency=3'; cd packages/cli; export NODE_OPTIONS=--max-old-space-size=7168 COVERAGE_ENABLED=true
 for i in $(seq $R); do find ../.. -name .vitest-cache -maxdepth 6 -prune -exec rm -rf {} + 2>/dev/null; rm -rf coverage; t cli1 'corepack pnpm run test:unit --shard=1/2 --maxWorkers=100%'; sed 's/\x1b\[[0-9;]*m//g' /tmp/cli1.log | grep -E 'Test Files|  Tests|Duration' | tail -3; done; fi;;
story) node_ 24.22.1; t clone "$(declare -f get); get langfuse/langfuse 83b7cf51e44c427abbcd1af4844bcc58685c9af9 lf"; cd lf; corepack enable; export NODE_ENV=test; t install 'pnpm install'; cp .env.dev.example .env
 t prisma 'pnpm --filter=shared run db:generate'; for i in $(seq $R); do rm -rf web/node_modules/.cache web/storybook-static; t story 'pnpm --filter web run build-storybook'; tail -3 /tmp/story.log | cut -c1-200; done;;
esac
echo ALLDONE
