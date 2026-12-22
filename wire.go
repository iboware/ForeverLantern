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

// FLN2 uses the known header as a color reference on each display. The
// relative levels survive gamma changes. Never guess a missing bit.
type palette [3]int

func cardPalette(img []byte, stride int) (palette, bool) {
	var threshold palette
	if stride < 22 || len(img) < stride*2*4 {
		return threshold, false
	}
	const magic = "FLN2"
	for channel := range 3 {
		low, high, maxLow, minHigh := 256, -1, -1, 256
		for bit := channel; bit < 32; bit += 3 {
			i := 4*(stride+2*(bit/3)+1) + 2 - channel
			v := int(img[i])
			if magic[bit/8]&(128>>(bit%8)) == 0 {
				low = min(low, v)
				maxLow = max(maxLow, v)
			} else {
				high = max(high, v)
				minHigh = min(minHigh, v)
			}
		}
		if minHigh-maxLow < 3 || high-low > 52 || high > 180 || maxLow-low > 8 || high-minHigh > 8 {
			return threshold, false
		}
		threshold[channel] = (maxLow + minHigh) / 2
	}
	return threshold, true
}

func cardBytes(img []byte, stride, y, columns int, levels palette) []byte {
	out := make([]byte, columns*3/8)
	for bit := 0; bit < len(out)*8; bit++ {
		c := bit % 3
		i := 4*(y*stride+2*(bit/3)+1) + 2 - c
		if int(img[i]) > levels[c] {
			out[bit/8] |= 128 >> (bit % 8)
		}
	}
	return out
}

func cardData(img []byte) []byte {
	if len(img) < width*height*4 {
		return nil
	}
	levels, ok := cardPalette(img, width)
	if !ok {
		return nil
	}
	b := cardBytes(img, width, 1, 120, levels)
	if string(b[:4]) != "FLN2" {
		return nil
	}
	size := 11 + int(binary.BigEndian.Uint16(b[5:7]))
	if size > 1131 {
		return nil
	}
	rows := 2 * max(4, (size+89)/90)
	for row := 1; row < rows && len(b) < size; row++ {
		y := row*2 + 1
		if row >= rows/2 {
			y += 24
		}
		b = append(b, cardBytes(img, width, y, 120, levels)...)
	}
	return b
}

func hasMarker(img []byte) bool {
	if levels, ok := cardPalette(img, 36); ok {
		return string(cardBytes(img, 36, 1, 16, levels)[:4]) == "FLN2"
	}
	b := unpack(img, 36, 3)
	return len(b) >= 4 && string(b[:4]) == "FLN1"
}
func decode(img []byte) (p packet, ok bool) {
	b := cardData(img)
	if b == nil {
		// Keep accepting requests from game sessions still using the old UI.
		b = unpack(img, width, height)
		if len(b) < 11 || string(b[:4]) != "FLN1" {
			return
		}
	}
	if len(b) < 11 || b[4] == 0 || b[4] > slots {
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
