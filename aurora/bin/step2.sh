#!/bin/bash
# STEP 2 (inside SL7, with the run setup sourced): qlpctree.tar.gz -> pr_evt<E>/tracking-pr.root
#   step2.sh <qlpctree.tar.gz> <outdir> <sim|data>
# Standalone PR (wct-pr.jsonnet) with flat_tree=true: every tracking-pr.root also gets
# recTreeWireCell (all its trees as ONE flat CAF-style entry) for step 3; DL-vertex dump on
# unless DLVTX_DUMP=false.
set -u
TAR=${1:?tar}; OUT=${2:?outdir}; REAL=${3:?sim|data}; DUMP=${DLVTX_DUMP:-true}
# ai-helper issue 44: DLVTX_SPACE=true also writes T_dlvtx_space (the Bee points of the clusters
# touching a DL call's cloud).  Needs a toolkit with the dl_vtx_dump_space TLA; unset => the
# TLA is not passed at all, so older toolkits run unchanged.
SPACE_TLA=(); [ "${DLVTX_SPACE:-false}" = true ] && SPACE_TLA=(--tla-code dl_vtx_dump_space=true)
# ai-helper issue 48: WC_VERTEX_METHOD / WC_DV2_BUNDLE, when set, are passed as the vertex_method /
# dv2_bundle TLAs (toolkit >= 0.38.0: 'dv2_split_move' (default), 'dv2_snap', 'dv2_split', 'original';
# the bundle a wire-cell-data path such as dv2max/sbnd/aurora_space/bundle.json).  Unset => not passed,
# so the toolkit's defaults apply and older toolkits run unchanged.
VM_TLA=(); [ -n "${WC_VERTEX_METHOD:-}" ] && VM_TLA=(--tla-str vertex_method="$WC_VERTEX_METHOD")
[ -n "${WC_DV2_BUNDLE:-}" ] && VM_TLA+=(--tla-str dv2_bundle="$WC_DV2_BUNDLE")
# Per-event output directory template (toolkit Clus::per_event_name): the default 'pr_evt%1%'
# is the art event number alone, which COLLIDES inside a multi-reco1 unit (gen2 BNB 1M: event
# numbers restart at 1 in every subrun) -- run_pair.py sets WC_EVT_SUBDIR=pr_evt{run}_{subrun}_{event}
# for those.  Every name must start with pr_evt (collect-good.py, the keep modes, this script).
SUBDIR=${WC_EVT_SUBDIR:-pr_evt%1%}
# ai-helper issue 41: reco<->truth matching trees on MC (needs the step-1 labeler's
# truth_track table; written nowhere else).  WC_TRUTH_MATCH=0 turns it off.
TM=false; [ "$REAL" = sim ] && [ "${WC_TRUTH_MATCH:-1}" = 1 ] && TM=true
# ai-helper issue 52: the effective (non-box) fiducial volume of the taggers (WCT PR #555, toolkit with the
# curved_fv TLAs).  WC_CURVED_FV=true passes --tla-code curved_fv=true, WC_CURVED_FV_PROFILE (e.g. d50 = the
# job's own reality's measured surface) / WC_CURVED_FV_FORM (poly = PolyFiducial | trianglemesh) /
# WC_CURVED_FV_CUSHION / WC_CURVED_FV_MARGIN_Y / WC_CURVED_FV_MARGIN_Z (cm) are passed when set.
# Unset => nothing is passed, so older toolkits run unchanged.
FV_TLA=()
if [ "${WC_CURVED_FV:-}" = true ]; then
  FV_TLA=(--tla-code curved_fv=true)
  [ -n "${WC_CURVED_FV_PROFILE:-}" ] && FV_TLA+=(--tla-str curved_fv_profile="$WC_CURVED_FV_PROFILE")
  [ -n "${WC_CURVED_FV_FORM:-}" ] && FV_TLA+=(--tla-str curved_fv_form="$WC_CURVED_FV_FORM")
  [ -n "${WC_CURVED_FV_CUSHION:-}" ] && FV_TLA+=(--tla-code curved_fv_cushion="$WC_CURVED_FV_CUSHION")
  [ -n "${WC_CURVED_FV_MARGIN_Y:-}" ] && FV_TLA+=(--tla-code curved_fv_margin_y="$WC_CURVED_FV_MARGIN_Y")
  [ -n "${WC_CURVED_FV_MARGIN_Z:-}" ] && FV_TLA+=(--tla-code curved_fv_margin_z="$WC_CURVED_FV_MARGIN_Z")
fi
# ai-helper issue 52: BDT weight sets that replace the shipped ones (e.g. Xuyang's sbnd-wirecell-bdt
# releases).  WC_BDT_SETS = space-separated directories, each holding uboone/weights/<files under the
# shipped names>; relative entries are taken under WC_BDT_ROOT.  They go in FRONT of WIRECELL_PATH, so
# every file they hold wins and every other file still comes from wire-cell-data.  Each set must exist
# and each of its files must resolve into it (bdt.txt records where every weight file resolves); else rc 90.
BDT_DIRS=()
for d in ${WC_BDT_SETS:-}; do
  case $d in /*) ;; *) d=${WC_BDT_ROOT:?WC_BDT_ROOT needed for a relative WC_BDT_SETS entry}/$d ;; esac
  [ -d "$d/uboone/weights" ] || { echo "step2.sh: BDT set $d has no uboone/weights" >&2; exit 90; }
  BDT_DIRS+=("$d")
done
if [ ${#BDT_DIRS[@]} -gt 0 ]; then
  WIRECELL_PATH=$(IFS=:; echo "${BDT_DIRS[*]}"):$WIRECELL_PATH; export WIRECELL_PATH
fi
mkdir -p "$OUT" && cd "$OUT" || exit 2
if [ ${#BDT_DIRS[@]} -gt 0 ]; then
  : > bdt.txt
  for d in "${BDT_DIRS[@]}"; do
    for f in "$d"/uboone/weights/*; do
      b=$(basename "$f"); hit=
      for p in ${WIRECELL_PATH//:/ }; do [ -f "$p/uboone/weights/$b" ] && { hit=$p; break; }; done
      echo "$b $hit $(md5sum < "$hit/uboone/weights/$b" | cut -c1-12)" >> bdt.txt
      [ "$hit" = "$d" ] || { echo "step2.sh: BDT file $b resolves to '$hit', not $d" >&2; exit 90; }
    done
  done
fi
# Without these the DL vertex fails SILENTLY (WARN + traditional vertex, rc 0) -- refuse to run.
python3 -c "import importlib.util as u, sys; sys.exit(0 if all(u.find_spec(m) for m in ('SCN_Vertex', 'torch', 'sparseconvnet')) else 1)" \
  || { echo "step2.sh: SCN_Vertex/torch/sparseconvnet not importable (DL environment missing)" >&2; exit 97; }
wire-cell -l stdout -L debug -c pgrapher/experiment/sbnd/wct-pr.jsonnet \
  --tla-str input="$TAR" --tla-str reality="$REAL" \
  --tla-str evt_subdir="$SUBDIR" \
  ${VM_TLA[@]+"${VM_TLA[@]}"} ${FV_TLA[@]+"${FV_TLA[@]}"} --tla-code dl_vtx_dump="$DUMP" ${SPACE_TLA[@]+"${SPACE_TLA[@]}"} --tla-code flat_tree=true --tla-code truth_match=$TM > wct.log 2>&1
rc=$?
grep -c "DL vertex failed" wct.log > dl_fail
grep -c "RootFlatTreeVisitor.*no recTreeWireCell written" wct.log > flat_fail
# ai-helper issue 48: a missing BDT weight file only WARNs and skips that score (UbooneNueBDTScorer) -- refuse it
grep -cE "weight file not found|file not found .* skipping" wct.log > weights_fail
gzip -f wct.log
if [ $rc -eq 0 ]; then
  [ "$(cat dl_fail)" = 0 ] || { echo "step2.sh: DL vertex failed $(cat dl_fail) times" >&2; rc=94; }
  [ "$(cat weights_fail)" = 0 ] || { echo "step2.sh: weight file not found ($(cat weights_fail) log lines)" >&2; rc=91; }
  [ "$(cat flat_fail)" = 0 ] || { echo "step2.sh: recTreeWireCell not written for some event" >&2; rc=93; }
  ls pr_evt*/tracking-pr.root > /dev/null 2>&1 || { echo "step2.sh: no tracking-pr.root" >&2; rc=92; }
fi
exit $rc
