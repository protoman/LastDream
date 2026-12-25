DASM = dasm
SRC  = $(wildcard src/*.asm src/*.inc)
ROMS = bin/last_dream_3e.bin bin/last_dream_3f.bin bin/last_dream_sb.bin

all: $(ROMS)

gen/map.inc gen/town.inc gen/mapinfo.inc: tools/mkmap.py
	python3 tools/mkmap.py gen

# the battle / talk art, the hero frames (game/)
ART = gen/art_tab.inc gen/art_dat.inc gen/art_ids.inc gen/talk_tab.inc gen/talk_dat.inc gen/talk_npcs.inc gen/hero.inc
$(ART): tools/mkart.py
	python3 tools/mkart.py gen

bin/last_dream_3e.bin: $(SRC) gen/map.inc
	@mkdir -p bin
	cd src && $(DASM) main.asm -f3 -DMAPPER=0 -I../gen -o../$@ -l../bin/3e.lst -s../bin/3e.sym
bin/last_dream_3f.bin: $(SRC) gen/map.inc
	@mkdir -p bin
	cd src && $(DASM) main.asm -f3 -DMAPPER=1 -I../gen -o../$@ -l../bin/3f.lst -s../bin/3f.sym
bin/last_dream_sb.bin: $(SRC) gen/map.inc
	@mkdir -p bin
	cd src && $(DASM) main.asm -f3 -DMAPPER=2 -I../gen -o../$@ -l../bin/sb.lst -s../bin/sb.sym

run-3e: bin/last_dream_3e.bin
	stella -bs 3E $<
run-3f: bin/last_dream_3f.bin
	stella -bs 3F $<
run-sb: bin/last_dream_sb.bin
	stella -bs SB $<

clean:
	rm -rf bin gen

# screenshot builds: skip the test screen
shots: $(SRC) gen/map.inc
	@mkdir -p bin
	cd src && $(DASM) main.asm -f3 -DMAPPER=0 -DAUTOSTART=1 -I../gen -o../bin/shot_3e.bin >/dev/null
	cd src && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -I../gen -o../bin/shot_3f.bin >/dev/null
	cd src && $(DASM) main.asm -f3 -DMAPPER=2 -DAUTOSTART=1 -I../gen -o../bin/shot_sb.bin >/dev/null

demos: $(SRC) gen/map.inc
	cd src && $(DASM) main.asm -f3 -DMAPPER=0 -DAUTOSTART=1 -DDEMO=2 -I../gen -o../bin/demo_3e.bin >/dev/null
	cd src && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -DDEMO=1 -I../gen -o../bin/demo_3f.bin >/dev/null
	cd src && $(DASM) main.asm -f3 -DMAPPER=2 -DAUTOSTART=1 -DDEMO=1 -I../gen -o../bin/demo_sb.bin >/dev/null

# release/: the three ROMs for the SD card (no test or demo builds)
release: bin/last_dream.bin
	@mkdir -p release
	cp bin/last_dream.bin release/last_dream.bin
	cd release && sha256sum last_dream.bin > SHA256SUMS

# textured build (3E only): separate source tree, separate ROM name
gen_gfx/map.inc gen_gfx/glyphs.inc gen_gfx/mapinfo.inc: tools/mkgfx.py
	python3 tools/mkgfx.py gen_gfx
gfx: bin/last_dream_3e_gfx.bin
bin/last_dream_3e_gfx.bin: $(wildcard gfx/*) gen_gfx/map.inc gen_gfx/glyphs.inc
	@mkdir -p bin
	cd gfx && $(DASM) main.asm -f3 -I../gen_gfx -o../$@ -l../bin/3e_gfx.lst -s../bin/3e_gfx.sym
shots-gfx: $(wildcard gfx/*) gen_gfx/map.inc gen_gfx/glyphs.inc
	cd gfx && $(DASM) main.asm -f3 -DAUTOSTART=1 -I../gen_gfx -o../bin/shot_3e_gfx.bin >/dev/null
	cd gfx && $(DASM) main.asm -f3 -DAUTOSTART=1 -DDEMO=2 -I../gen_gfx -o../bin/demo_3e_gfx.bin >/dev/null

# textured builds for 3F and SuperBank (pre-rendered, no RAM needed)
gen_rom/banks.bin gen_rom/mapinfo.inc gen_rom/sprite.inc: tools/mkrom.py tools/mkgfx.py
	python3 tools/mkrom.py gen gen_rom
bin/last_dream_3f_gfx.bin: $(wildcard gfx_rom/*) gen_rom/banks.bin
	@mkdir -p bin
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=1 -I../gen_rom -o../bin/eng_3f.bin -l../bin/3f_gfx.lst -s../bin/3f_gfx.sym
	python3 tools/mkrom.py pack 3f bin/eng_3f.bin $@ gen_rom
bin/last_dream_sb_gfx.bin: $(wildcard gfx_rom/*) gen_rom/banks.bin
	@mkdir -p bin
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=2 -I../gen_rom -o../bin/eng_sb.bin -l../bin/sb_gfx.lst -s../bin/sb_gfx.sym
	python3 tools/mkrom.py pack sb bin/eng_sb.bin $@ gen_rom
gfx-rom: bin/last_dream_3f_gfx.bin bin/last_dream_sb_gfx.bin
shots-rom: gen_rom/banks.bin $(wildcard gfx_rom/*)
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -I../gen_rom -o../bin/eng_3f_s.bin >/dev/null
	python3 tools/mkrom.py pack 3f bin/eng_3f_s.bin bin/shot_3f_gfx.bin gen_rom
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=2 -DAUTOSTART=1 -I../gen_rom -o../bin/eng_sb_s.bin >/dev/null
	python3 tools/mkrom.py pack sb bin/eng_sb_s.bin bin/shot_sb_gfx.bin gen_rom
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -DDEMO=1 -I../gen_rom -o../bin/eng_3f_d.bin >/dev/null
	python3 tools/mkrom.py pack 3f bin/eng_3f_d.bin bin/demo_3f_gfx.bin gen_rom
	cd gfx_rom && $(DASM) main.asm -f3 -DMAPPER=2 -DAUTOSTART=1 -DDEMO=1 -I../gen_rom -o../bin/eng_sb_d.bin >/dev/null
	python3 tools/mkrom.py pack sb bin/eng_sb_d.bin bin/demo_sb_gfx.bin gen_rom

# table driven kernel, 3F only (game/)
GAME = $(wildcard game/*.asm game/*.inc)
bin/last_dream.bin: $(GAME) gen/map.inc gen/town.inc $(ART)
	@mkdir -p bin
	cd game && $(DASM) main.asm -f3 -DMAPPER=1 -I../gen -o../$@ -l../bin/last_dream.lst -s../bin/last_dream.sym
game: bin/last_dream.bin
shots-game: $(GAME) gen/map.inc gen/town.inc $(ART)
	cd game && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -I../gen -o../bin/shot_3f_tbl.bin -s../bin/shot_3f_tbl.sym >/dev/null
	cd game && $(DASM) main.asm -f3 -DMAPPER=1 -DAUTOSTART=1 -DDEMO=1 -I../gen -o../bin/demo_3f_tbl.bin >/dev/null
