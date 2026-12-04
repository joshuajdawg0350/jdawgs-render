#!/usr/bin/env bash
# J-Dawgs sleep-video encode — the approved recipe, shared by the GitHub
# Actions workflow. Same filter chains as the approved local builds of
# 2026-12-03 (garden waterfall + aurora glacial). Do not re-decide settings
# here; expose them as environment variables instead.
#
# Required env:
#   VARIANT     garden | aurora
#   DURATION    seconds of output (default 240)
# Optional env:
#   CRF         default 28        PRESET   default veryfast
#   MUSIC_VOL   default 0.9       WATER_VOL default 0.35 (garden only)
#   FADE_IN     default 3         FADE_OUT  default 12
#   INPUT_VIDEO (garden) / INPUT_IMAGE + LOGO (aurora) / MUSIC (both)
#   OUT         output path (default output/sleep-encode-4K.mp4)
set -euo pipefail

VARIANT="${VARIANT:?set VARIANT to garden or aurora}"
DURATION="${DURATION:-240}"
CRF="${CRF:-28}"
PRESET="${PRESET:-veryfast}"
MUSIC_VOL="${MUSIC_VOL:-0.9}"
WATER_VOL="${WATER_VOL:-0.35}"
FADE_IN="${FADE_IN:-3}"
FADE_OUT="${FADE_OUT:-12}"
MUSIC="${MUSIC:?set MUSIC to the instrumental bed file}"
OUT="${OUT:-output/sleep-encode-4K.mp4}"
mkdir -p "$(dirname "$OUT")"

FADE_OUT_START=$(( DURATION - FADE_OUT ))
SURROUND='surround=chl_out=5.1:focus=0.4:fc_out=0.7:lfe_out=0.8'
BLUE_GRADE='colorbalance=rs=-0.08:gs=0.02:bs=0.30:rm=-0.05:gm=0.0:bm=0.18:rh=-0.05:gh=0.02:bh=0.25,eq=saturation=1.12'
FONT='/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

if [ "$VARIANT" = "garden" ]; then
  INPUT_VIDEO="${INPUT_VIDEO:?garden needs INPUT_VIDEO (clip with its water audio)}"
  FC="[0:a]volume=${WATER_VOL}[water];[1:a]volume=${MUSIC_VOL},afade=t=in:st=0:d=${FADE_IN},afade=t=out:st=${FADE_OUT_START}:d=${FADE_OUT}[music];[water][music]amix=inputs=2:duration=first:normalize=0,${SURROUND},alimiter=limit=0.9[a]"
  ffmpeg -y -i "$INPUT_VIDEO" -ss 0 -t "$DURATION" -i "$MUSIC" \
    -filter_complex "$FC" \
    -map 0:v -map '[a]' \
    -vf "scale=3840:2160:flags=lanczos,${BLUE_GRADE}" \
    -c:v libx264 -crf "$CRF" -preset "$PRESET" \
    -c:a aac -b:a 384k -movflags +faststart "$OUT"
elif [ "$VARIANT" = "aurora" ]; then
  INPUT_IMAGE="${INPUT_IMAGE:?aurora needs INPUT_IMAGE (the still)}"
  LOGO="${LOGO:?aurora needs LOGO (the chrome-J icon)}"
  FRAMES=$(( DURATION * 30 ))
  FC="[0:v]scale=3840:2160:flags=lanczos,zoompan=z='1+0.15*on/${FRAMES}':x='iw/2-(iw/zoom/2)':y='ih/2-(ih/zoom/2)':d=${FRAMES}:s=3840x2160:fps=30,eq=saturation=1.08[vid];[2:v]scale=150:-1[lg];[vid][lg]overlay=40:H-h-40,drawtext=fontfile=${FONT}:text='J-Dawgs Industries LLC':fontsize=44:fontcolor=white:x=215:y=H-100[vout];[1:a]volume=${MUSIC_VOL},afade=t=in:st=0:d=${FADE_IN},afade=t=out:st=${FADE_OUT_START}:d=${FADE_OUT},${SURROUND}[a]"
  ffmpeg -y -loop 1 -i "$INPUT_IMAGE" -ss 0 -t "$DURATION" -i "$MUSIC" -i "$LOGO" \
    -filter_complex "$FC" \
    -map '[vout]' -map '[a]' \
    -c:v libx264 -crf "$CRF" -preset "$PRESET" \
    -c:a aac -b:a 384k -movflags +faststart "$OUT"
else
  echo "VARIANT must be 'garden' or 'aurora'" >&2
  exit 1
fi

# House verification standard: 3840x2160 video, 6-channel (5.1) audio.
ffprobe -v error -show_entries stream=codec_type,width,height,channels -of default=noprint_wrappers=1 "$OUT"
echo "DONE -> $OUT ($(du -h "$OUT" | cut -f1))"
