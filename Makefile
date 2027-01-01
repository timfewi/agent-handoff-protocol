PREFIX ?= /usr/local
BLOOD ?= blood
export BLOOD_TOOLCHAIN_AUTO = 0

.PHONY: all check install clean
all: build/handoff-check

build/handoff-check: $(wildcard src/*.blood) package.blood package.lock Makefile
	mkdir -p build
	$(BLOOD) --frozen build handoff.main -o $@

check: all
	$(BLOOD) --frozen check
	$(BLOOD) --frozen lint
	umask 077 && $(BLOOD) --frozen test
	build/handoff-check < trace.jsonl
	if printf '%s\n' '{}' | build/handoff-check; then exit 1; else test $$? -eq 1; fi

install: all
	install -Dm755 build/handoff-check "$(DESTDIR)$(PREFIX)/bin/handoff-check"
	install -Dm644 message.schema.json "$(DESTDIR)$(PREFIX)/share/agent-handoff-protocol/message.schema.json"

clean:
	rm -f build/handoff-check
