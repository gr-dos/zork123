# Package the original Zork I, II and III story files (stories.lock) as
# a reproducible release ZIP for z16 and GR-DOS.
#   make                 stage the games root in build/stage/root (the
#                        launchers ZORK1.BAT, ZORK2.BAT and ZORK3.BAT
#                        beside the resource directory ZORK123) and
#                        write build/dist/zork123-VERSION.zip and its
#                        .sha256
#   make test            check the reference stories, the upstream copies,
#                        the ZIP and its reproducibility, the z16 cache
#                        and the release script, and play every game to
#                        its maximum score with the pinned z16's host
#                        build
#   make test-dos        the same games with the released z16.exe under
#                        DOSBox-X (an 8086), directly and through the
#                        ZIP's launchers, in place and relocated
#   make check-upstream  download the stories and the ZIL sources again
#                        from their pinned upstream commits and compare
#                        with reference/
#   make m2              translate the ZIL sources (reference/zil) to
#                        Inform 6 and compile the three ports with the
#                        pinned Inform 6, into build/m2 (m2/DESIGN.md)
#   make test-m2         play each port and its original side by side and
#                        compare the transcripts (walkthroughs and save
#                        sessions); also the translator's fixtures
#                        (test-zil2inf), incremental builds
#                        (test-m2-build) and a second build compared byte
#                        for byte (test-m2-repro), and the profiler
#                        (test-m2-profile). dfrotz is used when
#                        installed; M2_REQUIRE_DFROTZ=1 requires it
#   make hwkit           the kit for testing the M2 ports on a real DOS
#                        machine (hwkit/README.txt), in build/hwkit
#   make test-hwkit      check the kit (tests/hwkit.sh): its files, the
#                        README, CHECK.SH, and TEST.BAT under DOSBox-X
#                        when installed; HWKIT_REQUIRE_DOS=1 requires it
#   make clean           remove what make wrote (fetched z16 is kept)
#   make distclean       remove build/ entirely
#
# Nothing is compiled to make the package: the story files are copied
# from reference/ unchanged. The tests need a C compiler (z16's host
# build), git, curl and python3; test-dos needs dosbox-x. make m2 needs
# a C compiler (Inform 6), git, python3 and patch.

VERSION := $(shell cat VERSION)
NAME    := zork123-$(VERSION)
# The ZIP's root is a games root (GR-DOS's GAMES, gr-dos/gr-dos#133):
# the launchers, and beside them the resource directory, an 8.3 name
# that is the same in every version (the version is in the ZIP's name
# and README.TXT).
ROOT    := build/stage/root
TOP     := ZORK123
STAGE   := $(ROOT)/$(TOP)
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
TEXTS   := $(STAGE)/README.TXT $(STAGE)/PROVENAN.TXT $(STAGE)/LICENSE.TXT \
           $(STAGE)/ZORK123.LIC
LAUNCH  := $(ROOT)/ZORK1.BAT $(ROOT)/ZORK2.BAT $(ROOT)/ZORK3.BAT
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
# Microsoft's license, for the story files
$(STAGE)/LICENSE.TXT: reference/zork1.LICENSE build/checked
	@mkdir -p $(STAGE)
	sed -e 's/$$/\r/' $< > $@
# this repository's license, for the launchers and the packaging
$(STAGE)/ZORK123.LIC: LICENSE
	@mkdir -p $(STAGE)
	sed -e 's/$$/\r/' $< > $@

# The launchers, from dist/LAUNCH.BAT: @N@ is the game's number, @GAME@
# its Roman numeral; CR LF line ends.
$(ROOT)/ZORK%.BAT: dist/LAUNCH.BAT VERSION scripts/launcher
	@mkdir -p $(ROOT)
	scripts/launcher $* $(VERSION) < $< > $@

stage: $(STORIES) $(TEXTS) $(LAUNCH)

$(ZIP): $(STORIES) $(TEXTS) $(LAUNCH) scripts/mkzip scripts/check-dist scripts/check-launcher \
        scripts/launcher LICENSE
	@test -n "$(SOURCE_DATE_EPOCH)" || { echo 'no SOURCE_DATE_EPOCH: not a full git clone (git fetch --unshallow), so set it' >&2; exit 1; }
	@mkdir -p $(DIST)
	scripts/mkzip $@ $(ROOT)
	cd $(DIST) && sha256sum $(NAME).zip > $(NAME).zip.sha256
	scripts/check-dist $@ $(VERSION)

dist: $(ZIP)

# The ZIP made again from a copy of the tree, elsewhere, with another
# umask, must be the same bytes.
test-repro: $(ZIP)
	rm -rf build/repro && mkdir -p build/repro
	cp -R $(ROOT) build/repro/root
	chmod -R go-rwx build/repro/root
	find build/repro/root -exec touch {} +
	scripts/mkzip build/repro/$(NAME).zip build/repro/root
	cmp $(ZIP) build/repro/$(NAME).zip
	@echo "ok: $(NAME).zip is reproducible"

check-upstream:
	scripts/fetch-upstream --compare build/upstream
	scripts/check-stories build/upstream
	scripts/fetch-zil --compare build/upstream/zil
	scripts/check-sources build/upstream/zil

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

# scripts/check-dist against broken packages (tests/dist.sh)
test-dist: $(ZIP)
	sh tests/dist.sh

test: build/checked check-upstream $(ZIP) test-repro test-dist test-cache test-release z16-host
	sh tests/walk.sh $(Z16HOST) $(STAGE)

test-dos: $(ZIP) z16-exe
	sh tests/dos.sh $(Z16EXE) $(ZIP)

# ---- M2: the games translated from Infocom's ZIL source to Inform 6
# (m2/DESIGN.md). Each port is compiled with the pinned Inform 6 alone:
#   reference/zil/GAME  the pinned source (sources.lock), copied to
#                       build/m2/src/GAME and patched (m2/patches)
#   build/m2/GAME.order its objects and flags numbered as the original
#                       story numbers them (scripts/zil-order)
#   build/m2/GAME.inf   the translation (scripts/zil2inf)
#   build/m2/GAME.z3    the story
# A port names its own release (M2_RELEASE) and, as serial number, the
# date of SOURCE_DATE_EPOCH, so the same tree makes the same bytes.
# What make cannot see by file times is kept in stamps whose contents are
# what they stand for, rewritten only when that changes (m2-stamp):
#   build/m2/GAME.patch-id  the SHA-256 of m2/patches/GAME.patch, or none
#   build/m2/release-id     the release and serial number
# so adding, changing or removing a patch, or another release or
# SOURCE_DATE_EPOCH, makes again exactly what it changes.
M2         := build/m2
INFORM6DIR := build/inform6
INFORM6    := $(INFORM6DIR)/inform6
M2_RELEASE := 1
M2_SERIAL   = $(if $(SOURCE_DATE_EPOCH),$(shell date -u -d @$(SOURCE_DATE_EPOCH) +%y%m%d))
M2_GAMES   := zork1 zork2 zork3
M2_STORIES := $(M2_GAMES:%=$(M2)/%.z3)
M2_SOURCES := $(wildcard reference/zil/*/*)

# the compiler is checked (and built) on every run; the stories are made
# again only if the program changed
$(INFORM6): FORCE
	scripts/fetch-inform6 $(INFORM6DIR)

$(M2)/checked: $(M2_SOURCES) sources.lock scripts/check-sources
	scripts/check-sources reference/zil
	@mkdir -p $(M2) && touch $@

# STAMP from the text on standard input, if that changed
m2-stamp = { mkdir -p $(@D) && cat > $@.tmp; } && if cmp -s $@.tmp $@; then rm $@.tmp; else mv $@.tmp $@; fi

$(M2)/%.patch-id: FORCE
	@if [ -f m2/patches/$*.patch ]; then sha256sum m2/patches/$*.patch; else echo "no m2/patches/$*.patch"; fi | $(m2-stamp)

$(M2)/release-id: FORCE
	@echo "release $(M2_RELEASE) serial $(M2_SERIAL)" | $(m2-stamp)

$(M2)/src/%/.patched: $(M2)/checked $(M2)/%.patch-id
	rm -rf $(M2)/src/$*
	@mkdir -p $(M2)/src
	cp -R reference/zil/$* $(M2)/src/$*
	if [ -f m2/patches/$*.patch ]; then patch -s -p1 -d $(M2)/src/$* < m2/patches/$*.patch; fi
	touch $@

$(M2)/%.order: $(M2)/src/%/.patched reference/%.z3 build/checked scripts/zil-order scripts/zil2inf
	python3 -I scripts/zil-order $(M2)/src/$*/$*.zil reference/$*.z3 > $@

$(M2)/%.inf: $(M2)/%.order $(M2)/release-id scripts/zil2inf
	@test -n "$(SOURCE_DATE_EPOCH)" || { echo 'no SOURCE_DATE_EPOCH: not a full git clone (git fetch --unshallow), so set it' >&2; exit 1; }
	python3 -I scripts/zil2inf --release $(M2_RELEASE) --serial $(M2_SERIAL) \
	    --order $< --abbreviations $(M2)/src/$*/$*freq.xzap $(M2)/src/$*/$*.zil $@

# Inform's warnings are the translation's unused locals and the like
$(M2)/%.z3: $(M2)/%.inf $(INFORM6)
	$(INFORM6) -w -e $< $@.tmp > $@.log || { cat $@.log >&2; exit 1; }
	mv $@.tmp $@

m2: $(M2_STORIES)

# kept between runs (make would remove them as intermediate files)
.PRECIOUS: $(M2)/src/%/.patched $(M2)/%.order $(M2)/%.inf $(M2)/%.patch-id

# dfrotz, the second interpreter, is used when it is installed; with
# M2_REQUIRE_DFROTZ=1 (as CI runs) a missing one fails instead of skipping
M2_DFROTZ = $(shell command -v dfrotz 2>/dev/null)
m2-dfrotz = if [ -z "$(M2_DFROTZ)" ] && [ "$(M2_REQUIRE_DFROTZ)" = 1 ]; then \
	    echo "no dfrotz, and M2_REQUIRE_DFROTZ=1" >&2; exit 1; fi; \
	    if [ -z "$(M2_DFROTZ)" ]; then echo "skip: no dfrotz, so $(1) with z16 only"; fi

# the translator's fixtures (tests/zil2inf), with each interpreter
test-zil2inf: $(INFORM6) z16-host
	@$(call m2-dfrotz,the zil2inf fixtures)
	sh tests/zil2inf.sh $(INFORM6) z16=$(Z16HOST) $(if $(M2_DFROTZ),dfrotz=$(M2_DFROTZ))

# the build itself, in a copy of the tree: the cached compiler, and what
# make builds again when a patch, the release or the date changes
test-m2-build: $(M2_STORIES)
	sh tests/m2-build.sh $(INFORM6DIR)

# The ports made again in another directory, with another copy of the
# compiler fetched and built there, must be the same bytes.
test-m2-repro: $(M2_STORIES)
	rm -rf build/m2-repro
	$(MAKE) --no-print-directory M2=build/m2-repro/m2 INFORM6DIR=build/m2-repro/inform6 m2
	cd $(M2) && sha256sum $(M2_GAMES:%=%.z3) > ../m2-repro/SHA256SUMS
	cd build/m2-repro/m2 && sha256sum -c ../SHA256SUMS
	@echo "ok: the M2 ports are reproducible"

# the profiler (m2/profile, m2/PERFORMANCE.md): its decoder and analyser
# against fixtures, then a run on every walkthrough, which also checks
# each game is played through before it counts anything
test-m2-profile: $(M2_STORIES) z16-host
	python3 -I m2/profile/test_profile.py
	m2/profile/run build/m2-profile

# each port against its original, with z16 (to the maximum score) and
# dfrotz, and the checks above
test-m2: $(M2_STORIES) z16-host test-zil2inf test-m2-build test-m2-repro test-m2-profile
	sh tests/m2.sh z16 $(Z16HOST) $(M2)
	@$(call m2-dfrotz,the differential tests)
	$(if $(M2_DFROTZ),sh tests/m2.sh dfrotz $(M2_DFROTZ) $(M2))

# The hardware test kit: the ports, the originals, z16.exe, the sessions
# and their transcripts from the host z16, and the checklist
# (hwkit/README.txt); scripts/mkhwkit
hwkit: $(M2_STORIES) $(ZIP) z16-host z16-exe
	scripts/mkhwkit build/hwkit $(Z16HOST) $(Z16EXE) $(M2) $(ZIP) $(M2_RELEASE) $(M2_SERIAL)

test-hwkit: hwkit
	sh tests/hwkit.sh build/hwkit $(Z16HOST) $(M2_RELEASE) $(M2_SERIAL)

FORCE:

clean:
	rm -rf build/stage build/dist build/repro build/upstream build/checked $(M2) build/m2-repro build/m2-profile build/hwkit

distclean:
	rm -rf build

.PHONY: all stage dist test test-repro test-dist test-cache test-release test-dos check-upstream \
        z16-host z16-exe m2 test-m2 test-zil2inf test-m2-build test-m2-repro test-m2-profile hwkit test-hwkit \
        FORCE clean distclean
.DELETE_ON_ERROR:
