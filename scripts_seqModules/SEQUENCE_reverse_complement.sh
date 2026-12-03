#!/bin/sh
set -e

#----------------------------------------------------------------------------------------------
# Generate reverse-complement versions of the sequence input.
#----------------------------------------------------------------------------------------------
printf '%s\n' "$1" | LC_ALL=C tr 'ATGCYRSWKMBVDHNatgcyrswmkvbvdhnEeFfIiJjLlOoPpQqXxZz' 'TACGRYSWMKVBHDNtacgryswmkvbhdn********************' | LC_ALL=C rev
