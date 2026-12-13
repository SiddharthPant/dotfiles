#!/bin/sh
set -eu
umask 077
source_file=$(dirname "$0")/clipboard.cpp
binary="$XDG_RUNTIME_DIR/qs-clipboard-helper"
if [ ! -x "$binary" ] || [ "$source_file" -nt "$binary" ]; then
	trap 'rm -- "$binary.$$"' EXIT
	# Pass each Qt flag separately without relying on shell word splitting.
	pkg-config --cflags --libs Qt6Gui |
		xargs c++ -std=c++17 -fPIC "$source_file" -o "$binary.$$"
	mv -- "$binary.$$" "$binary"
	trap - EXIT
fi
exec "$binary"
