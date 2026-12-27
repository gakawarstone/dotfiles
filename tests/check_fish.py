#!/usr/bin/env python3
"""Check the shared interactive fish config without touching personal state."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

source = Path(sys.argv[1]).resolve()
fish = sys.argv[2] if len(sys.argv) > 2 else '/usr/bin/fish'
with tempfile.TemporaryDirectory(prefix='fish-check-') as tmp:
    root = Path(tmp)
    config = root / '.config/fish'
    shutil.copytree(source, config, ignore=shutil.ignore_patterns('fish_variables', 'fish_history'))
    tools = root / 'tools'; tools.mkdir()
    for name in ('zoxide', 'starship'):
        p = tools / name; p.write_text('#!/bin/sh\nexit 0\n'); p.chmod(0o755)
    home_dir = lambda name: str(root / name)
    wrappers, nix = home_dir('.local/bin'), home_dir('.nix-profile/bin')
    npm, bun, cargo = home_dir('.npm-global/bin'), home_dir('.bun/bin'), home_dir('.cargo/bin')
    android = root / '.local/share/android-sdk'
    system = os.environ['PATH'] if len(sys.argv) > 2 else '/usr/bin:/bin'
    # The order an older session leaves behind, inside a `nix shell`.
    path = ':'.join((npm, bun, npm, cargo, wrappers, '/nix-shell/bin', nix, cargo, str(tools), system))
    env = dict(os.environ, HOME=tmp, USER='fish-check', XDG_CONFIG_HOME=str(root / '.config'), XDG_DATA_HOME=str(root / '.local/share'), XDG_CACHE_HOME=str(root / '.cache'), PATH=path, TERM='xterm-256color')
    for name in ('ANDROID_HOME', 'DOTNET_ROOT', 'NPM_CONFIG_PREFIX'):
        env.pop(name, None)

    def run(script):
        result = subprocess.run([fish, '-i', '-c', script], env=env, cwd=tmp, capture_output=True, text=True, timeout=15)
        if result.returncode != 0:
            raise RuntimeError('fish startup failed: ' + result.stderr)
        return result.stdout.splitlines()

    def check_path(expected):
        actual = run(r'string join \n $PATH')
        assert len(actual) == len(set(actual)), f'duplicates in PATH: {actual}'
        assert [entry for entry in actual if entry in expected] == expected, actual

    assert 'FISH_CONFIG_OK' in run('functions -q a; and functions -q csol; and functions -q cat; and test "$EDITOR" = nvim; and echo FISH_CONFIG_OK')
    check_path([wrappers, '/nix-shell/bin', nix, npm, bun, cargo, str(tools)])
    assert run('set -q ANDROID_HOME; or echo unset') == ['unset']
    assert run('set -q DOTNET_ROOT; or echo unset') == ['unset']
    assert run('echo $NPM_CONFIG_PREFIX') == [home_dir('.npm-global')]
    assert run('wt 2>/dev/null; echo $status')[-1] == '127'

    (android / 'platform-tools').mkdir(parents=True)
    check_path([wrappers, '/nix-shell/bin', nix, npm, bun, cargo, f'{android}/platform-tools', str(tools)])
    assert run('echo $ANDROID_HOME') == [str(android)]

    dotnet = root / '.nix-profile/share/dotnet'
    (root / '.nix-profile/bin').mkdir(parents=True)
    dotnet.mkdir(parents=True)
    assert run('echo $DOTNET_ROOT') == [str(dotnet)]
    print('fish startup, core aliases, PATH order and optional tools passed in isolation')
