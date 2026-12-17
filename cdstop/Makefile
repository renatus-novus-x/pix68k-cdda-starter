# CDSTOP.X build (elf2x68k / m68k-xelf toolchain; m68k-xelf-gcc on PATH,
# or override with: make CC=/path/to/m68k-xelf-gcc)
CC = m68k-xelf-gcc

CDSTOP.X: cdstop.c
	$(CC) -Wall -O2 -o $@ cdstop.c

clean:
	-rm -f CDSTOP.X CDSTOP.X.elf
