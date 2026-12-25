CC ?= gcc
CFLAGS ?= -Wall -Wextra -O2

BIN_DIR := board/rootfs-overlay/usr/bin

.PHONY: all clean

all: $(BIN_DIR)/veycore $(BIN_DIR)/veytop

$(BIN_DIR)/veycore: board/src/veycore.c
	$(CC) $(CFLAGS) -o $@ $<

$(BIN_DIR)/veytop: board/veytrix/src/veytop.c
	$(CC) $(CFLAGS) -o $@ $<

clean:
	rm -f $(BIN_DIR)/veytop
