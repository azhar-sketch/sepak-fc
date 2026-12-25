#!/bin/sh
# Makes sounds/ from the recordings of Sepak FC (../bunyi2, all CC0): brings them
# to one loudness, since a sound can only be turned down when it plays, and gives
# the whistle a little of the stadium. Needs ffmpeg. Run it in freekick/.
set -e
from=../bunyi2
one() { # name, gain in dB, more filters, channels, bit rate
    ffmpeg -y -loglevel error -i "$from/$1.mp3" -af "volume=$2dB${3:+,$3},alimiter=limit=0.85:level=false" \
        -ac "${4:-1}" -ar 44100 -b:a "${5:-64k}" -map_metadata -1 "sounds/$1.mp3"
}
echo="aecho=0.9:0.9:90|210:0.16|0.09"
mkdir -p sounds
one amb 8 "" 2 80k
one gemuruh 8 "" 2 80k
for n in gol lega sorak sorak2 boo keluh tepuk; do one $n 5 "" 2 80k; done
for n in gendang1 gendang2 gendang3; do one $n 4 "" 2 80k; done
one wisel1 17 "$echo"
one wisel2 17 "$echo"
one wisel3 17 "$echo"
for n in sepak1 sepak2 sepak3; do one $n 2; done
one jaring 11
one tiang 6
one tangkap 4
one badan 5
one badan2 2
one rumput 0
one ketik 4
cp $from/KREDIT.txt sounds/KREDIT.txt
