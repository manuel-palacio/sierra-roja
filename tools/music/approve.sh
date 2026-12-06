#!/usr/bin/env bash
# Makes an approved take ready for the game: assets/audio/<cue>.ogg at -18 LUFS.
#   bash tools/music/approve.sh music-title 1          # a loop
#   bash tools/music/approve.sh music-win 1 sting      # played once
# Takes end like songs, fading into silence. A loop is cut 5 s before its final silence and its
# last 2 s are cross-faded into its first 2 s, so the end flows into the start. A sting is kept
# whole with a short fade at its end.
set -euo pipefail
cd "$(dirname "$0")/../.."
cue=$1 take=$2 kind=${3:-loop} xf=2
src="music-out/${cue}-take${take}.wav"
[ -f "$src" ] || { echo "no $src" >&2; exit 1; }
dur=$(ffprobe -v error -show_entries format=duration -of csv=p=0 "$src")
FF=(ffmpeg -y -hide_banner -loglevel error)
out="assets/audio/${cue//-/_}.ogg"
if [ "$kind" = sting ]; then
  fade=$(awk -v d="$dur" 'BEGIN{print d - 1.5}')
  "${FF[@]}" -i "$src" -af "afade=t=out:st=${fade}:d=1.5,loudnorm=I=-18:TP=-1.5:LRA=11,aresample=44100" \
    -c:a vorbis -strict experimental -ac 2 -q:a 3 "$out"
  echo "${cue}: take ${take}, a sting of ${dur} s -> ${out}"
  exit 0
fi
last_silence=$(ffmpeg -nostats -i "$src" -af silencedetect=n=-40dB:d=1.5 -f null - 2>&1 \
  | grep -oE "silence_start: [0-9.]+" | tail -1 | awk '{print $2}' || true)
end=$(awk -v s="${last_silence:-$dur}" 'BEGIN{print s - 5}')
"${FF[@]}" -i "$src" -filter_complex \
  "[0:a]atrim=0:${end},asetpts=PTS-STARTPTS,asplit[a][b];[a]atrim=0:${xf},asetpts=PTS-STARTPTS[head];[b]atrim=start=${xf},asetpts=PTS-STARTPTS[body];[body][head]acrossfade=d=${xf}:c1=tri:c2=tri,loudnorm=I=-18:TP=-1.5:LRA=11,aresample=44100" \
  -c:a vorbis -strict experimental -ac 2 -q:a 3 "$out"
echo "${cue}: take ${take}, looped at ${end} s -> ${out}"
