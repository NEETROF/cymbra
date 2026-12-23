# usage: shot.sh <drawing name>... ; needs Bravura.otf and MaterialIcons-Regular.otf in the work folder's local/
cd "${CYMBRA_DESIGN_WORK:-$(dirname "$0")/.work}/local" || exit 1
for f in "$@"; do s=$(sed -n 's/.*relative; width: \([0-9]*\)px; height: \([0-9]*\)px.*/\1,\2/p' $f.html | head -1); "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome" --headless=new --disable-gpu --hide-scrollbars --allow-file-access-from-files --user-data-dir=../chr --window-size=$s --virtual-time-budget=3000 --screenshot=$f.png "file://$PWD/$f.html" >/dev/null 2>&1; done; ls *.png | wc -l
