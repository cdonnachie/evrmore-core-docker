#!/bin/sh
# evrmore-cli in this container, pointed at the node's data directory.
#
# Without -datadir it looks for $HOME/.evrmore, tries to create it, and fails: the container
# runs as an unprivileged user and the only writable path is the mounted data volume. The
# error it gives in that case names boost::filesystem rather than the real problem, so this
# wrapper supplies the directory instead of leaving it to be discovered the hard way.
#
# The directory is passed first, so an explicit -datadir later on the command line still wins.
# Reading the configuration there also gives the CLI the chain, RPC port and credentials, so
# no -testnet or -rpc* arguments are needed either.
exec evrmore-cli-bin -datadir="${EVRMORE_DATA:-/data/evrmore}" "$@"
