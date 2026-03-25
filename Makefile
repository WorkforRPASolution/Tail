CC_NATIVE = gcc
CC_MINGW = i686-w64-mingw32-gcc
CFLAGS = -O2 -Wall
SRC = src/tail.c

.PHONY: native cross clean

native: build/tail
cross: build/tail.exe

build/tail: $(SRC)
	$(CC_NATIVE) $(CFLAGS) -o $@ $<

build/tail.exe: $(SRC)
	$(CC_MINGW) -static $(CFLAGS) -o $@ $<

clean:
	rm -f build/tail build/tail.exe
