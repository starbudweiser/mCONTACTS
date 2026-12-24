#!/bin/zsh
# Compile l'édition DEV, la copie dans la VM et y lance l'essai d'écriture réelle (`--storetest`).
cd "${0:A:h}/../.."; V="macOS Sequoia"; R="essai-$(date +%s).txt"
DEV=1 ./build_app.sh 2>&1 | grep -E " error:|^OK"
ditto -c -k --keepParent "dev/work/build/mCONTACTS DEV.app" dev/work/build/essai.zip
tctl cp dev/work/build/essai.zip "$V:mcontacts.zip"
tctl exec "$V" --timeout 60 -- sh -c "ditto -x -k mcontacts.zip . && open -n 'mCONTACTS DEV.app' --args --storetest /tmp/$R; i=0; while [ ! -f /tmp/$R ] && [ \$i -lt 50 ]; do sleep 1; i=\$((i+1)); done; cat /tmp/$R"
