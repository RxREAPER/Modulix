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
