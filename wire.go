package main

import (
	"encoding/binary"
	"hash/adler32"
	"regexp"
	"strings"
	"unicode/utf8"
)

const width = 288
const height = 96
const slots = 96

type packet struct {
	Slot                  int
	ID, Question, Context string
}

var validID = regexp.MustCompile("^[0-9]{1,14}-[0-9]{1,16}-[0-9]{1,9}$")

// Pixels are top-down BGRX. Each 3x3 cell holds three bits, MSB first.
// An invalid or partial frame is ignored, never submitted for inference.
func unpack(img []byte, w, h int) []byte {
	if len(img) < w*h*4 {
		return nil
	}
	var out []byte
	var acc uint32
	n := 0
	for y := 1; y < h; y += 3 {
		for x := 1; x < w; x += 3 {
			i := 4 * (y*w + x)
			for c := 2; c >= 0; c-- {
				acc = (acc << 1) | uint32(img[i+c]>>7)
				n++
				if n == 8 {
					out = append(out, byte(acc))
					n = 0
				}
			}
		}
	}
	return out
}
func hasMarker(img []byte) bool {
	b := unpack(img, 36, 3)
	return len(b) >= 4 && string(b[:4]) == "FLN1"
}
func decode(img []byte) (p packet, ok bool) {
	b := unpack(img, width, height)
	if len(b) < 11 || string(b[:4]) != "FLN1" || b[4] == 0 || b[4] > slots {
		return
	}
	end := 7 + int(binary.BigEndian.Uint16(b[5:7]))
	if end > 1127 || end+4 > len(b) || binary.BigEndian.Uint32(b[end:]) != adler32.Checksum(b[:end]) || !utf8.Valid(b[7:end]) {
		return
	}
	v := strings.SplitN(string(b[7:end]), "\n", 3)
	if len(v) != 3 || !validID.MatchString(v[0]) || strings.TrimSpace(v[1]) == "" || len(v[1]) > 440 || strings.IndexByte(string(b[7:end]), 0) >= 0 {
		return
	}
	return packet{int(b[4]), v[0], v[1], v[2]}, true
}
