#!/usr/bin/env bash
#
# alac2flac.sh - convert one ALAC .m4a file to FLAC, then remove the original.
#
# Usage:
#   alac2flac.sh FILE.m4a
#   find . -iname '*.m4a' -exec ~/scripts/alac2flac.sh {} \;
#
# The original is removed only after the FLAC has been decoded and its audio
# matches the original exactly. Files that aren't ALAC (e.g. AAC) are skipped,
# and an existing .flac is never overwritten.
#
# Exit status: 0 = converted or skipped as not ALAC, 1 = error (original kept)

set -uo pipefail

die() {
	printf 'ERROR: %s\n' "$*" >&2
	exit 1
}

# ffmpeg can exit with status 0 even after hitting damaged audio, so any error
# message it prints is treated as a failure, not just a non-zero exit status.

# Checksum of the decoded audio. Fails if ffmpeg reports any error.
audio_md5() {
	local result
	result=$(ffmpeg -nostdin -v error -i "file:$1" \
		-map 0:a:0 -c:a pcm_s32le -f md5 - 2>&1) || return 1
	[[ $result =~ ^MD5=[0-9a-f]{32}$ ]] || return 1
	printf '%s\n' "$result"
}

[[ $# -eq 1 ]] || die "usage: ${0##*/} FILE.m4a"

for cmd in ffmpeg ffprobe; do
	command -v "$cmd" >/dev/null || die "$cmd not found, please install ffmpeg"
done

src=$1
[[ -f $src ]] || die "not a file: $src"
[[ ${src,,} == *.m4a ]] || die "not an .m4a file: $src"

out="${src%.*}.flac"
tmp="$out.part.$$"

codec=$(ffprobe -v error -select_streams a:0 \
	-show_entries stream=codec_name -of csv=p=0 "file:$src") \
	|| die "cannot read: $src"
codec=${codec%%[$',\n']*}

if [[ $codec != alac ]]; then
	printf 'Skipped (%s): %s\n' "${codec:-no audio}" "$src"
	exit 0
fi

[[ ! -e $out ]] || die "already exists, original kept: $out"

trap 'rm -f -- "$tmp"' EXIT
trap 'exit 1' INT TERM HUP

# Audio to FLAC, cover art copied as is, tags carried over.
errors=$(ffmpeg -nostdin -v error -i "file:$src" \
	-map 0:a:0 -map '0:v:0?' -c:a flac -c:v copy \
	-metadata major_brand= -metadata minor_version= -metadata compatible_brands= \
	-f flac "file:$tmp" 2>&1) \
	|| die "conversion failed, original kept: $src"$'\n'"$errors"
[[ -z $errors ]] \
	|| die "ffmpeg reported errors, original kept: $src"$'\n'"$errors"

src_md5=$(audio_md5 "$src") || die "cannot verify, original kept: $src"
out_md5=$(audio_md5 "$tmp") || die "cannot verify, original kept: $src"
[[ -n $src_md5 && $src_md5 == "$out_md5" ]] \
	|| die "audio mismatch, original kept: $src"

touch -r "$src" -- "$tmp"   # keep the original modification time
mv -n -- "$tmp" "$out"
[[ -f $out && ! -e $tmp ]] || die "could not create, original kept: $out"

rm -f -- "$src" || die "converted, but could not remove: $src"
printf 'Converted: %s\n' "$out"
