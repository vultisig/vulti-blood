"""Validate the pinned originals and extract reference constants independently."""
import sys
import ast
from hashlib import sha256
import os
from pathlib import Path
import re
import subprocess

REV = '3f6bfc16e1a3f8523e2858d2e237a0acfd4f8ab8'
HERE = Path(__file__).resolve().parent
REPO = Path(os.environ.get("VULTI_RUST") or sys.exit("Set VULTI_RUST to a clone of github.com/vultisig/vulti that holds 3f6bfc16"))
RUST = 'crates/vulti-core/src/'
APPLE = 'apple/Shared/Core/'


def originals(root):
    for package in ('vault', 'merge', 'actlog', 'emergency'):
        cargo = (root/f'harness-{package}/Cargo.toml').read_text()
        if not re.search(r'^vulti-core = .*rev = "' + REV + '"', cargo, re.M):
            raise ValueError('Check upstream version for '+package)
    files = {}
    for row in (HERE/'upstream.sha256').read_text().splitlines():
        digest, path = row.split()
        raw = subprocess.check_output(['git','-C',str(REPO),'show',REV+':'+path])
        if sha256(raw).hexdigest() != digest:
            raise ValueError('Wrong upstream object: '+path)
        files[Path(path).stem] = raw.decode()
    return files


def number(source, name):
    # Only literal nonnegative integer arithmetic in the pinned definitions.
    expression, = re.findall(r'\bconst '+name+r': \w+ = ([^;]+);', source)
    def value(node):
        if isinstance(node, ast.Constant) and type(node.value) is int:
            return node.value
        if isinstance(node, ast.Name):
            return number(source, node.id)
        if isinstance(node, ast.BinOp):
            a, b = value(node.left), value(node.right)
            if isinstance(node.op, ast.Add):
                return a+b
            if isinstance(node.op, ast.Mult):
                return a*b
        raise ValueError(expression)
    return value(ast.parse(expression, mode='eval').body)


def constants(files):
    c = {}
    for stem, fields in (
        ('emergency','EMERGENCY_ID SPARE_ID MIN_PASSPHRASE VERSION VERSION_WITH_SPARE OLD_VERSION OLD_VERSION_WITH_SPARE LEN OLD_LEN SEALED_LEN OLD_SEALED_LEN SEALED_FORMAT OLD_SEALED_FORMAT BODY OLD_BODY'),
        ('cosign','FIRST LAST'), ('backup','PREAMBLE_LEN MAX_HEADER MAX_PUBLIC'), ('blob','MAX_BLOB')):
        for key in fields.split():
            c[key] = number(files[stem], key)
    c['BACKUP_VERSION'] = number(files['backup'],'VERSION')
    magic, = re.findall(r'const MAGIC: .* = b"([A-Z]{8})";',files['backup'])
    c['MAGIC'] = int.from_bytes(magic.encode(),'big')
    c['MAX_PRELUDE'] = c['MAX_HEADER'] + 4 + c['MAX_PUBLIC']
    c['SPARE_TEXT'] = c['LEN'] + c['SEALED_LEN']
    c['OLD_SPARE_TEXT'] = c['OLD_LEN'] + c['OLD_SEALED_LEN']
    a, b = re.search(r'!\((\d+)\.\.=(\d+)\).contains\(&bytes\[1\]\)',files['emergency']).groups()
    c['MIN_COST'], c['MAX_COST'] = int(a), int(b)
    c['LIFE'] = int(re.search(r'let lifetime: TimeInterval = (\d+)',files['CodeAsks']).group(1))
    days, hours, seconds = re.search(r'let remindAfter: UInt64 = (\d+) \* (\d+) \* (\d+)',files['Storage']).groups()
    c['REMINDER'] = int(days)*int(hours)*int(seconds)
    return c
