# PSX movies (MSU-1)

Two FMVs from the PSX *Final Fantasy Anthology* disc play through MSU-1.
No video or audio is in this repository: you make the files from your own disc.

| Id | Movie | Plays | Audio track |
|---|---|---|---|
| 0 | OPENING.STR (3:16, staff credits, ends on the logo) | at power-on, before the title | 101 |
| 1 | ENDING.STR (3:32) | event command $bb, before "The End" | 102 |

The disc's third movie, OPERA.STR, is a trailer and is not used.

Start skips a movie (it must be released first). Without MSU-1, or without the
.msu file, the game plays normally.

## Making the files

1. Extract the movies from the disc image (MODE2/2352 .bin):

       python3 tools/psx_ls.py disc.bin        # lists files with their LBA and size
       python3 tools/psx_extract.py disc.bin str/ 34288:60342272:OPENING.STR \
           63752:65126400:ENDING.STR

   (These LBAs are for the USA Rev 1 disc. Take them from psx_ls.py for others.)

2. Convert them (needs ffmpeg, numpy and Pillow):

       python3 tools/movie_convert.py str/ out/ ff6-en

   This writes out/ff6-en.msu (about 165 MB), out/ff6-en-101.pcm and out/ff6-en-102.pcm.

3. Put the .msu and .pcm files next to the ROM, named like the ROM
   (ff6-en.sfc → ff6-en.msu, ff6-en-101.pcm, ...).

## Format

224x120 pixels (28x15 8bpp tiles) and 256 colors per frame, 15 fps (4 SNES
frames per frame). The audio is sped up by 60.0988/60 so it stays in sync
with the NTSC frame rate. See tools/movie_convert.py and src/ex/movie.asm.

The player can be turned off with `EXTRA_ASMFLAGS="-D MOVIES=0"`.
