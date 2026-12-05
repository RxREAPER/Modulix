#!/usr/bin/env bash
# Generate loop assets from the original recordings. Requires ffmpeg
# with libvorbis; retain the source MP3s for reproducibility.
set -euo pipefail
mkdir -p assets/audio/seamless
for source in assets/audio/*.mp3; do
  name=$(basename "$source" .mp3)
  ffmpeg -v error -y -i "$source" -i "$source" \
    -filter_complex '[0:a]silenceremove=start_periods=1:start_duration=0.1:start_threshold=-55dB,areverse,silenceremove=start_periods=1:start_duration=0.1:start_threshold=-55dB,areverse,atrim=start=2,asetpts=PTS-STARTPTS[tail];[1:a]silenceremove=start_periods=1:start_duration=0.1:start_threshold=-55dB,atrim=end=2,asetpts=PTS-STARTPTS[head];[tail][head]acrossfade=d=2:c1=qsin:c2=qsin[out]' \
    -map '[out]' -c:a libvorbis -q:a 5 "assets/audio/seamless/$name.ogg"
done

# Keyboard recordings naturally contain gaps between keystrokes. Add a quiet
# continuous soft white-noise bed, then crossfade the resulting loop boundary again.
tmpdir=$(mktemp -d)
trap 'rm -rf "$tmpdir"' EXIT
ffmpeg -v error -y -i assets/audio/seamless/city_keyboard.ogg \
  -stream_loop -1 -i assets/audio/seamless/meditation_white_noise.ogg \
  -filter_complex '[1:a]volume=0.035[bed];[0:a][bed]amix=inputs=2:duration=first:normalize=0[out]' \
  -map '[out]' -c:a pcm_s16le "$tmpdir/keyboard-mix.wav"
ffmpeg -v error -y -i "$tmpdir/keyboard-mix.wav" -i "$tmpdir/keyboard-mix.wav" \
  -filter_complex '[0:a]atrim=start=2,asetpts=PTS-STARTPTS[tail];[1:a]atrim=end=2,asetpts=PTS-STARTPTS[head];[tail][head]acrossfade=d=2:c1=qsin:c2=qsin[out]' \
  -map '[out]' -c:a libvorbis -q:a 5 assets/audio/seamless/city_keyboard.ogg
