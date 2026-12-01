# ai-helper #52: run setup for WCLocal2026Nov30-Aurora (sourced inside SL7; site/aurora.sh: WC_SL7_SETUP=<this file>).
# = the Nov16 setup (setup-aurora-wclocal-nov16.sh) with
#   WCT PR #555 head 27475fb8 ($Y/opt-nov30, worktree $Y/wct-nov30; base master f604f815 = 0.38.0 + build-only commits),
#   larwirecell ad5d942 = the Nov16 copies with their RPATH pointed at $Y/opt-nov30/lib,
#   wire-cell-data abdfb9f (worktree $Y/wcd-nov30: the d50 effective-boundary surfaces; + the untracked
#     uboone/weights/XGB_nue_seed2_0923.xml as in every Aurora wire-cell-data tree),
#   the release physics settings (../release/wclocal-nov30.env) and WC_BDT_ROOT = sbnd-wirecell-bdt 0f13988 releases/.
Y=/lus/flare/projects/neutrinoGPU/yuhw
export WC_OPT=${WC_OPT:-$Y/opt-nov30} WC_WCT_SRC=${WC_WCT_SRC:-$Y/wct-nov30}
HERE_NOV30=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
source "$HERE_NOV30/setup-aurora-run.sh"
export WCD=$Y/wcd-nov30
export WIRECELL_PATH=$(echo "$WIRECELL_PATH" | sed "s#$Y/wire-cell-data\(/\|:\|\$\)#$WCD\1#g")
export PYTHONPATH=$PYTHONPATH:$Y/products/dv2-extra-py39/site
export DV2_THREADS=1 DV2_STRICT=1 GODEBUG=asyncpreemptoff=1
source "$HERE_NOV30/../release/wclocal-nov30.env"
export WC_BDT_ROOT=${WC_BDT_ROOT:-$Y/sbnd-wirecell-bdt/releases}
