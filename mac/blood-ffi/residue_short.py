#!/usr/bin/env python3
"""The file residue_short.c reads: one text of 16 letters. Made up: nobody's.

  residue_short.py > file"""
import sys
sys.dont_write_bytecode = True
from residue_opening import plain
plain("short", b"sixteen letters!")
plain("short,text", b"sixteen letters!")
