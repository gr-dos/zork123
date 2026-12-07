# Package the original Zork I, II and III story files (stories.lock) as
# a reproducible release ZIP for z16 and GR-DOS.
#   make                 stage build/stage/ZORK123 and write
#                        build/dist/zork123-VERSION.zip and its .sha256
#   make test            check the reference stories, the upstream copies,
#                        the ZIP and its reproducibility, the z16 cache
#                        and the release script, and play every game to
#                        its maximum score with the pinned z16's host
#                        build
#   make test-dos        the same games with the released z16.exe under
#                        DOSBox-X (an 8086)
#   make check-upstream  download the stories again from their pinned
#                        upstream commits and compare with reference/
#   make clean           remove what make wrote (fetched z16 is kept)
#   make distclean       remove build/ entirely
#
# Nothing is compiled to make the package: the story files are copied
# from reference/ unchanged. The tests need a C compiler (z16's host
# build), git, curl and python3; test-dos needs dosbox-x.

VERSION := $(shell cat VERSION)
NAME    := zork123-$(VERSION)
# the ZIP's one top-level directory: an 8.3 name, the same in every
# version (the version is in the ZIP's name and README.TXT)
TOP     := ZORK123
STAGE   := build/stage/$(TOP)
DIST    := build/dist
ZIP     := $(DIST)/$(NAME).zip

# Every ZIP entry has the time of the commit that last changed VERSION:
# the same for a pull request's CI, its merge to main and the release
# tag, so each of them makes the same bytes. A shallow clone cannot tell
# which commit that is: fetch the history, or give SOURCE_DATE_EPOCH.
ifeq ($(origin SOURCE_DATE_EPOCH),undefined)
SHALLOW := $(shell git rev-parse --is-shallow-repository 2>/dev/null)
SOURCE_DATE_EPOCH := $(if $(filter false,$(SHALLOW)),$(shell git log -1 --format=%ct -- VERSION))
endif
export SOURCE_DATE_EPOCH

STORIES := $(STAGE)/ZORK1.Z3 $(STAGE)/ZORK2.Z3 $(STAGE)/ZORK3.Z3
TEXTS   := $(STAGE)/README.TXT $(STAGE)/PROVENAN.TXT $(STAGE)/LICENSE.TXT
REFS    := $(wildcard reference/*)

Z16DIR  := build/z16
Z16HOST := $(Z16DIR)/src/build/host/z16
Z16EXE  := $(Z16DIR)/z16.exe

all: dist

build/checked: $(REFS) stories.lock scripts/check-stories
	scripts/check-stories reference
	@mkdir -p build && touch $@

$(STAGE)/ZORK%.Z3: reference/zork%.z3 build/checked
	@mkdir -p $(STAGE)
	cp $< $@

# DOS text files: CR LF line ends; @VERSION@ is the version.
$(STAGE)/%.TXT: dist/%.TXT VERSION
	@mkdir -p $(STAGE)
	sed -e 's/@VERSION@/$(VERSION)/g' -e 's/$$/\r/' $< > $@
$(STAGE)/LICENSE.TXT: reference/zork1.LICENSE build/checked
	@mkdir -p $(STAGE)
	sed -e 's/$$/\r/' $< > $@

stage: $(STORIES) $(TEXTS)

$(ZIP): $(STORIES) $(TEXTS) scripts/mkzip scripts/check-dist
	@test -n "$(SOURCE_DATE_EPOCH)" || { echo 'no SOURCE_DATE_EPOCH: not a full git clone (git fetch --unshallow), so set it' >&2; exit 1; }
	@mkdir -p $(DIST)
	scripts/mkzip $@ $(STAGE)
	cd $(DIST) && sha256sum $(NAME).zip > $(NAME).zip.sha256
	scripts/check-dist $@ $(VERSION)

dist: $(ZIP)

# The ZIP made again from a copy of the tree, elsewhere, with another
# umask, must be the same bytes.
test-repro: $(ZIP)
	rm -rf build/repro && mkdir -p build/repro
	cp -R $(STAGE) build/repro/
	chmod -R go-rwx build/repro/$(TOP)
	touch build/repro/$(TOP)/*
	scripts/mkzip build/repro/$(NAME).zip build/repro/$(TOP)
	cmp $(ZIP) build/repro/$(NAME).zip
	@echo "ok: $(NAME).zip is reproducible"

check-upstream:
	scripts/fetch-upstream --compare build/upstream
	scripts/check-stories build/upstream

# The pinned z16, checked on every run however recent the files are: a
# cached z16.exe is fetched again unless it has the pinned SHA-256, the
# source is restored to the pinned commit if it was changed, and the host
# program is always built again from it (a few seconds), so neither a
# changed source nor a changed program outlives the next run.
z16-host:
	scripts/fetch-z16 src $(Z16DIR)
	$(MAKE) -C $(Z16DIR)/src -B host

z16-exe:
	scripts/fetch-z16 exe $(Z16DIR)

# fetch-z16 against tampered copies, offline (tests/cache.sh)
test-cache: z16-host z16-exe
	sh tests/cache.sh $(Z16DIR)

# scripts/release against a fake GitHub (tests/gh-stub)
test-release: $(ZIP)
	sh tests/release.sh

test: build/checked check-upstream $(ZIP) test-repro test-cache test-release z16-host
	sh tests/walk.sh $(Z16HOST) $(STAGE)

test-dos: $(STORIES) z16-exe
	sh tests/dos.sh $(Z16EXE) $(STAGE)

clean:
	rm -rf build/stage build/dist build/repro build/upstream build/checked

distclean:
	rm -rf build

.PHONY: all stage dist test test-repro test-cache test-release test-dos check-upstream \
        z16-host z16-exe clean distclean
.DELETE_ON_ERROR:
