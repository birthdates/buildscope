NIM ?= nim
BIN := bin/buildscope
DEMO_DIR := demo
PORT ?= 8420

.PHONY: all build release test demo run clean

all: build

build:
	@mkdir -p bin
	$(NIM) c --nimcache:nimcache -o:$(BIN) src/buildscope.nim

release:
	@mkdir -p bin
	$(NIM) c -d:release --opt:speed --nimcache:nimcache -o:$(BIN) src/buildscope.nim

test:
	$(NIM) c -r --nimcache:nimcache tests/test_buildscope.nim

scan-demo: build
	./$(BIN) scan --dir $(DEMO_DIR)

demo: build
	@echo "Starting BuildScope demo at http://127.0.0.1:$(PORT)"
	./$(BIN) serve --dir $(DEMO_DIR) --port $(PORT)

run: build
	./$(BIN) serve --dir . --port $(PORT)

clean:
	rm -rf bin nimcache build
